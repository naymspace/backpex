defmodule Backpex.Adapters.Ecto.Where do
  @moduledoc false
  # Turns a `Backpex.Expr` into a `where` clause of an Ecto query.
  #
  # Fields of the items are fields of the first binding. A path through relationships to one item joins them with left
  # joins, named after the path, so every expression that uses the same path shares the join. `exists` becomes a
  # subquery of the primary keys of the items with a matching related item, so it never duplicates items.
  #
  # An aggregate is a left join of a subquery of the values of the related items. `join_aggregates/3` joins the
  # aggregates of expressions and returns the joined aggregates: a map of `{binding, aggregate}` to the name of the join
  # and the key of the value in it. `where_expr/3` and `value/3` take this map and join the aggregates it lacks. The
  # subquery aggregates the related items of all items, or with `:of` only the ones of the items with the given
  # primary keys, e.g. the items of a page.

  import Ecto.Query

  alias Backpex.Expr
  alias Backpex.Expr.Aggregate
  alias Backpex.Expr.Call
  alias Backpex.Expr.Exists
  alias Backpex.Expr.Native
  alias Backpex.Expr.Ref

  @comparisons [:==, :!=, :<, :<=, :>, :>=]
  @integer_range -2_147_483_648..2_147_483_647//1
  @bigint_min -9_223_372_036_854_775_808
  @bigint_max 9_223_372_036_854_775_807
  @flipped %{:== => :==, :!= => :!=, :< => :>, :<= => :>=, :> => :<, :>= => :<=}
  @string_functions [:contains, :starts_with, :ends_with]
  @arithmetic [:+, :-, :*, :/]
  @seconds %{second: 1, minute: 60, hour: 3600, day: 86_400}

  # The names of the joins of aggregates and the keys of their values are a fixed set, taken in the order of the joins
  # of a query. Names made of the aggregates would be new atoms for every value in a `:where`, and atoms are never
  # freed.
  @max_aggregates 100
  # credo:disable-for-lines:2 Credo.Check.Warning.UnsafeToAtom
  @aggregate_names Enum.map(1..@max_aggregates, &String.to_atom("backpex_aggregates_#{&1}"))
  @value_keys Enum.map(1..@max_aggregates, &String.to_atom("value_#{&1}"))

  # An expression that stands for a value, e.g. in a comparison such as `likes - dislikes > 10`.
  defguardp value_expression?(arg) when is_struct(arg, Call) or is_struct(arg, Aggregate) or is_struct(arg, Native)

  @doc """
  Adds the expression to the query as a `where` clause. Keeps the query for a `nil` expression. `aggregates` are the
  joined aggregates of `join_aggregates/3`.
  """
  def where_expr(query, expression, aggregates \\ %{})

  def where_expr(_query, %Ecto.Query.DynamicExpr{} = expression, _aggregates) do
    raise ArgumentError, """
    expected an expression, got an Ecto dynamic expression: #{inspect(expression)}

    Wrap it with Backpex.Expr.native(Backpex.Adapters.Ecto, dynamic(...)), see Backpex.Expr.
    """
  end

  def where_expr(query, expression, aggregates) do
    case Expr.normalize(expression) do
      nil ->
        query

      expression ->
        query = Ecto.Queryable.to_query(query)
        binding = {:root, schema(query)}
        {query, aggregates} = join_missing(query, binding, aggregates, [expression])
        {query, condition} = to_dynamic(expression, query, binding, aggregates)

        where(query, ^condition)
    end
  end

  @doc """
  Returns the query with the joins of the path of the ref and a dynamic expression of its field, e.g. to sort by it.
  """
  def field(query, %Ref{} = ref) do
    query = Ecto.Queryable.to_query(query)

    field(ref, query, {:root, schema(query)})
  end

  @doc """
  Returns the query with the joins the expression needs and a dynamic expression of its value, e.g. of a computed
  value: a field, `concat`, a condition or a native expression. `aggregates` are the joined aggregates of
  `join_aggregates/3`.
  """
  def value(query, expression, aggregates \\ %{}) do
    query = Ecto.Queryable.to_query(query)
    binding = {:root, schema(query)}
    {query, aggregates} = join_missing(query, binding, aggregates, [expression])

    value(expression, query, binding, aggregates)
  end

  @doc """
  Returns the query with the left joins of the relationships of `path` and the name of the binding at its end, e.g.
  `:backpex_author` for `[:author]`, or `nil` for an empty path.
  """
  def binding(query, path) do
    query = Ecto.Queryable.to_query(query)

    case join_path(query, path, {:root, schema(query)}, :left) do
      {query, {:root, _schema}} -> {query, nil}
      {query, {name, _schema}} -> {query, name}
    end
  end

  @doc """
  Returns the query with one left join for every group of aggregates of the expressions that share the relationships,
  the kind, the `:where` and the `:sort`, e.g. the title and the likes of the post with the most likes, and the joined
  aggregates. `where_expr/3` and `value/3` take them to read the values of the aggregates from the joins.

  The subqueries aggregate the related items of all items. With `of: keys`, a query of primary keys of items, they only
  aggregate the related items of these items, so the values of all other items of the query are `nil`.
  """
  def join_aggregates(query, expressions, opts \\ []) do
    query = Ecto.Queryable.to_query(query)

    join_missing(query, {:root, schema(query)}, %{}, expressions, Keyword.get(opts, :of))
  end

  @doc """
  Returns whether `join_aggregates/3` joins an aggregate for the expression.
  """
  def aggregates?(expression), do: aggregates(expression) != []

  # Joins the aggregates of the expressions that are not joined yet, one join for every group. `of` is a query of the
  # primary keys of the items to aggregate the related items of, or `nil` for all items.
  defp join_missing(query, {binding_name, schema} = binding, joined, expressions, of \\ nil) do
    expressions
    |> Enum.flat_map(&aggregates/1)
    |> Enum.uniq()
    |> Enum.reject(&is_map_key(joined, {binding_name, &1}))
    |> Enum.group_by(&aggregate_group/1)
    |> Enum.reduce({query, joined}, fn {_group, aggregates}, {query, joined} ->
      name = free_aggregate_name!(query)
      keys = value_keys!(aggregates)
      primary_key = primary_key!(schema)
      subquery = aggregates |> aggregate_subquery(keys, schema, primary_key) |> aggregate_of(of, primary_key)

      joined =
        aggregates
        |> Enum.zip(keys)
        |> Map.new(fn {aggregate, key} -> {{binding_name, aggregate}, {name, key}} end)
        |> Map.merge(joined)

      {join_aggregate(query, binding, name, subquery, primary_key), joined}
    end)
  end

  # The aggregates an expression reads from joins of the binding it belongs to. The ones in an `exists` or in another
  # aggregate belong to the subquery of that.
  defp aggregates(%Aggregate{} = aggregate), do: [aggregate]
  defp aggregates(%Call{args: args}), do: Enum.flat_map(args, &aggregates/1)
  defp aggregates(_expression), do: []

  defp free_aggregate_name!(query) do
    Enum.find(@aggregate_names, &(not has_named_binding?(query, &1))) ||
      raise ArgumentError,
            "expected at most #{@max_aggregates} joins of aggregates in a query, see Backpex.Expr.aggregate/3. " <>
              "Aggregates that only differ in their :value share a join"
  end

  defp value_keys!(aggregates) do
    count = length(aggregates)

    if count > @max_aggregates do
      raise ArgumentError,
            "expected at most #{@max_aggregates} aggregates that only differ in their :value, got: #{count}, " <>
              "see Backpex.Expr.aggregate/3"
    end

    Enum.take(@value_keys, count)
  end

  defp value(%Ref{} = ref, query, binding, _aggregates), do: field(ref, query, binding)

  defp value(%Call{name: operator, args: [left, right]}, query, binding, aggregates) when operator in @arithmetic do
    {query, left} = operand(left, query, binding, aggregates)
    {query, right} = operand(right, query, binding, aggregates)

    {query, arithmetic(operator, left, right)}
  end

  defp value(%Call{name: :datetime_diff, args: [left, right], opts: opts}, query, binding, aggregates) do
    {query, left} = operand(left, query, binding, aggregates)
    {query, right} = operand(right, query, binding, aggregates)
    seconds = Map.fetch!(@seconds, Keyword.fetch!(opts, :unit))

    # An integer, so that e.g. its sum is an integer, too.
    {query, dynamic(fragment("CAST(TRUNC(EXTRACT(EPOCH FROM (? - ?)) / ?) AS integer)", ^left, ^right, ^seconds))}
  end

  defp value(%Call{name: :to_string, args: [value]}, query, binding, aggregates) do
    {query, value} = operand(value, query, binding, aggregates)

    {query, dynamic(fragment("CAST(? AS TEXT)", ^value))}
  end

  defp value(%Call{name: :concat, args: parts, opts: opts}, query, binding, aggregates) do
    separator = Keyword.get(opts, :separator, "")

    {texts, query} = Enum.map_reduce(parts, query, &text(&1, &2, binding, aggregates))

    # `concat_ws` leaves out NULL. Joining the parts one by one, an empty string of the parts before stands for NULL.
    joined =
      Enum.reduce(texts, nil, fn
        text, nil -> text
        text, joined -> dynamic(fragment("concat_ws(?, NULLIF(?, ''), ?)", ^separator, ^joined, ^text))
      end)

    {query, joined || dynamic(fragment("''"))}
  end

  # An aggregate is a subquery of the values of the related items by the primary key of the items, left joined to the
  # items. Its value is read from the join of its group, see `join_missing/4`.
  defp value(%Aggregate{kind: kind} = aggregate, query, {binding, _schema}, aggregates) do
    {name, key} = Map.fetch!(aggregates, {binding, aggregate})

    case kind do
      :count -> {query, dynamic([{^name, aggregate}], coalesce(field(aggregate, ^key), 0))}
      _kind -> {query, dynamic([{^name, aggregate}], field(aggregate, ^key))}
    end
  end

  defp value(%struct{} = expression, query, binding, aggregates) when struct in [Call, Exists, Native],
    do: to_dynamic(expression, query, binding, aggregates)

  defp value(value, _query, _binding, _aggregates) do
    raise ArgumentError, "expected an expression such as a field or concat(...) as a value, got: #{inspect(value)}"
  end

  # The values of aggregates of one group under their keys, by the primary key of the items.
  defp aggregate_subquery([%Aggregate{path: path} = aggregate | _rest] = aggregates, keys, schema, primary_key) do
    {subquery, target} = schema |> from() |> join_path(path, {:root, schema}, :inner)
    where = Expr.normalize(aggregate.where)
    {subquery, joined} = join_missing(subquery, target, %{}, [where | Enum.map(aggregates, & &1.value)])
    subquery = if where, do: where_in_binding(subquery, where, target, joined), else: subquery

    {values, subquery} =
      aggregates
      |> Enum.zip(keys)
      |> Enum.map_reduce(subquery, fn {aggregate, key}, subquery ->
        {subquery, value} = aggregate_value(aggregate, subquery, target, joined)
        {{key, value}, subquery}
      end)

    select = Map.new([{:key, dynamic([item], field(item, ^primary_key))} | values])

    aggregate_select(subquery, aggregate, target, select, primary_key)
  end

  defp aggregate_of(subquery, nil = _of, _primary_key), do: subquery

  defp aggregate_of(subquery, of, primary_key), do: where(subquery, [item], field(item, ^primary_key) in subquery(of))

  defp aggregate_value(%Aggregate{kind: :count}, subquery, _target, _joined), do: {subquery, dynamic(count())}

  defp aggregate_value(%Aggregate{kind: :first, value: value}, subquery, target, joined),
    do: value(value, subquery, target, joined)

  defp aggregate_value(%Aggregate{kind: kind, value: value}, subquery, target, joined) do
    {subquery, value} = value(value, subquery, target, joined)

    case kind do
      :sum -> {subquery, dynamic(sum(^value))}
      :avg -> {subquery, dynamic(avg(^value))}
      :min -> {subquery, dynamic(min(^value))}
      :max -> {subquery, dynamic(max(^value))}
    end
  end

  # The values of the first related item of every item, after the sort: PostgreSQL keeps the first row of every primary
  # key with `DISTINCT ON`.
  defp aggregate_select(subquery, %Aggregate{kind: :first, sort: sort}, target, select, primary_key) do
    sort
    |> Enum.reduce(distinct(subquery, [item], field(item, ^primary_key)), fn {ref, direction}, subquery ->
      {subquery, field} = field(ref, subquery, target)
      order_by(subquery, ^[{direction, field}])
    end)
    |> select(^select)
  end

  defp aggregate_select(subquery, _aggregate, _target, select, primary_key) do
    subquery
    |> group_by([item], field(item, ^primary_key))
    |> select(^select)
  end

  defp join_aggregate(query, {:root, _schema}, name, subquery, primary_key) do
    join(query, :left, [item], aggregate in subquery(subquery),
      as: ^name,
      on: aggregate.key == field(item, ^primary_key)
    )
  end

  defp join_aggregate(query, {binding, _schema}, name, subquery, primary_key) do
    join(query, :left, [{^binding, item}], aggregate in subquery(subquery),
      as: ^name,
      on: aggregate.key == field(item, ^primary_key)
    )
  end

  # Aggregates of one group differ in their value only.
  defp aggregate_group(%Aggregate{kind: kind, path: path, where: where, sort: sort}), do: {kind, path, where, sort}

  # A part of `concat` as text.
  defp text(part, query, _binding, _aggregates) when is_binary(part),
    do: {dynamic(fragment("CAST(? AS TEXT)", ^part)), query}

  defp text(part, query, binding, aggregates) do
    {query, value} = value(part, query, binding, aggregates)

    {dynamic(fragment("CAST(? AS TEXT)", ^value)), query}
  end

  # A binding is `{:root, schema}` for the first binding or `{name, schema}` for a named one. A native expression gets
  # the joins of the paths it uses.
  defp to_dynamic(
         %Native{adapter: Backpex.Adapters.Ecto, expr: %Ecto.Query.DynamicExpr{} = expression, uses: uses},
         query,
         binding,
         _aggregates
       ) do
    query = Enum.reduce(uses, query, fn path, query -> query |> join_path(path, binding, :left) |> elem(0) end)

    {query, expression}
  end

  defp to_dynamic(%Native{} = expression, _query, _binding, _aggregates) do
    raise ArgumentError,
          "expected a native expression of Backpex.Adapters.Ecto with an Ecto dynamic expression, got: " <>
            inspect(expression)
  end

  defp to_dynamic(%Call{name: :and, args: []}, query, _binding, _aggregates), do: {query, dynamic(true)}
  defp to_dynamic(%Call{name: :or, args: []}, query, _binding, _aggregates), do: {query, dynamic(false)}

  defp to_dynamic(%Call{name: operator, args: [expression | expressions]}, query, binding, aggregates)
       when operator in [:and, :or] do
    {query, condition} = to_dynamic(expression, query, binding, aggregates)

    Enum.reduce(expressions, {query, condition}, fn expression, {query, condition} ->
      {query, next} = to_dynamic(expression, query, binding, aggregates)

      case operator do
        :and -> {query, dynamic(^condition and ^next)}
        :or -> {query, dynamic(^condition or ^next)}
      end
    end)
  end

  defp to_dynamic(%Call{name: :not, args: [expression]}, query, binding, aggregates) do
    {query, condition} = to_dynamic(expression, query, binding, aggregates)

    {query, dynamic(not (^condition))}
  end

  defp to_dynamic(%Call{name: :is_nil, args: [%Ref{} = ref]}, query, binding, _aggregates) do
    {query, field} = field(ref, query, binding)

    {query, dynamic(is_nil(^field))}
  end

  defp to_dynamic(%Call{name: operator, args: [left, right]}, query, binding, aggregates)
       when operator in @comparisons and (value_expression?(left) or value_expression?(right)) do
    {query, left} = operand(left, query, binding, aggregates)
    {query, right} = operand(right, query, binding, aggregates)

    {query, compare_fields(operator, left, right)}
  end

  defp to_dynamic(%Call{name: operator, args: [%Ref{} = left, %Ref{} = right]}, query, binding, _aggregates)
       when operator in @comparisons do
    {query, left} = field(left, query, binding)
    {query, right} = field(right, query, binding)

    {query, compare_fields(operator, left, right)}
  end

  defp to_dynamic(%Call{name: operator, args: [%Ref{} = ref, value]}, query, binding, _aggregates)
       when operator in @comparisons do
    {query, {{_kind, schema} = binding, name}} = resolve(ref, query, binding)

    # Postgres takes the type of a parameter from the column, so a parameter beyond the range of an integer column
    # would fail to encode. A bigint parameter compares with every integer column.
    if is_integer(value) and value not in @integer_range and integer_field?(schema, name) do
      {operator, value} = limit_comparison(operator, value)

      {query, compare_bigint(operator, field_dynamic(binding, name), value)}
    else
      {query, compare(operator, binding, name, value)}
    end
  end

  defp to_dynamic(%Call{name: operator, args: [value, %Ref{} = ref]} = call, query, binding, aggregates)
       when operator in @comparisons do
    to_dynamic(%{call | name: Map.fetch!(@flipped, operator), args: [ref, value]}, query, binding, aggregates)
  end

  defp to_dynamic(%Call{name: :in, args: [%Ref{} = ref, values]} = call, query, binding, _aggregates)
       when is_list(values) do
    # As in SQL, `nil` would never match, and in a negated expression it would keep no items at all.
    if nil in values do
      raise ArgumentError,
            "expected the values of in not to contain nil, got: #{inspect(call)}. " <>
              "Combine the expression with is_nil(#{ref.name}) in an or instead"
    end

    {query, {binding, name}} = resolve(ref, query, binding)

    {query, in_values(binding, name, values)}
  end

  defp to_dynamic(%Call{name: function, args: [%Ref{} = ref, value], opts: opts}, query, binding, _aggregates)
       when function in @string_functions and is_binary(value) do
    {query, field} = field(ref, query, binding)
    pattern = pattern(function, value)

    if Keyword.get(opts, :ignore_case, false) do
      {query, dynamic(ilike(^field, ^pattern))}
    else
      {query, dynamic(like(^field, ^pattern))}
    end
  end

  defp to_dynamic(
         %Exists{path: [_relationship | _rest] = path, where: expression},
         query,
         {_kind, schema} = binding,
         _aggregates
       ) do
    primary_key = primary_key!(schema)

    {subquery, target} =
      from(item in schema, select: field(item, ^primary_key))
      |> join_path(path, {:root, schema}, :inner)

    subquery =
      case Expr.normalize(expression) do
        nil ->
          subquery

        expression ->
          {subquery, joined} = join_missing(subquery, target, %{}, [expression])
          where_in_binding(subquery, expression, target, joined)
      end

    {query, in_subquery(binding, primary_key, subquery)}
  end

  defp to_dynamic(expression, _query, _binding, _aggregates) do
    raise ArgumentError, "unsupported expression: #{inspect(expression)}, see Backpex.Expr"
  end

  defp where_in_binding(query, expression, binding, aggregates) do
    {query, condition} = to_dynamic(expression, query, binding, aggregates)

    where(query, ^condition)
  end

  # A side of a comparison or of arithmetic: a field, a value expression or a value, which Ecto takes as a parameter.
  defp operand(%Ref{} = ref, query, binding, _aggregates), do: field(ref, query, binding)

  defp operand(%struct{} = expression, query, binding, aggregates) when struct in [Call, Aggregate, Native],
    do: value(expression, query, binding, aggregates)

  defp operand(value, query, _binding, _aggregates), do: {query, value}

  defp arithmetic(operator, left, right) do
    case operator do
      :+ -> dynamic(^left + ^right)
      :- -> dynamic(^left - ^right)
      :* -> dynamic(^left * ^right)
      :/ -> dynamic(^left / ^right)
    end
  end

  defp field(ref, query, binding) do
    {query, {binding, name}} = resolve(ref, query, binding)

    {query, field_dynamic(binding, name)}
  end

  # Returns the binding of the field of the ref, after joining the relationships of its path.
  defp resolve(%Ref{path: path, name: name}, query, binding) do
    {query, binding} = join_path(query, path, binding, :left)

    {query, {binding, name}}
  end

  defp join_path(query, path, binding, qualifier) do
    Enum.reduce(path, {query, binding}, fn relationship, {query, {_kind, schema} = binding} ->
      association = association!(schema, relationship)

      if qualifier == :left and association.cardinality != :one do
        raise ArgumentError,
              "expected #{inspect(relationship)} to be a relationship to one item in a path of #{inspect(schema)}, " <>
                "use exists(#{relationship}, ...) for a relationship to many items"
      end

      name = binding_name(binding, relationship)

      query =
        if has_named_binding?(query, name), do: query, else: join_assoc(query, qualifier, binding, relationship, name)

      {query, {name, related!(schema, association)}}
    end)
  end

  # The names come from the relationships of the schemas, so there are only as many as the schemas have.
  # sobelow_skip ["DOS.StringToAtom"]
  defp binding_name({binding, _schema}, relationship) do
    name = if binding == :root, do: "backpex_#{relationship}", else: "#{binding}__#{relationship}"

    # credo:disable-for-next-line Credo.Check.Warning.UnsafeToAtom
    String.to_atom(name)
  end

  defp join_assoc(query, :left, {:root, _schema}, relationship, name),
    do: join(query, :left, [item], related in assoc(item, ^relationship), as: ^name)

  defp join_assoc(query, :left, {binding, _schema}, relationship, name),
    do: join(query, :left, [{^binding, item}], related in assoc(item, ^relationship), as: ^name)

  defp join_assoc(query, :inner, {:root, _schema}, relationship, name),
    do: join(query, :inner, [item], related in assoc(item, ^relationship), as: ^name)

  defp join_assoc(query, :inner, {binding, _schema}, relationship, name),
    do: join(query, :inner, [{^binding, item}], related in assoc(item, ^relationship), as: ^name)

  defp association!(nil = _schema, relationship) do
    raise ArgumentError, "expected a query of an Ecto schema to join #{inspect(relationship)}"
  end

  defp association!(schema, relationship) do
    schema.__schema__(:association, relationship) ||
      raise ArgumentError, "expected #{inspect(schema)} to have an association #{inspect(relationship)}"
  end

  defp related!(_schema, %{related: related}), do: related

  defp related!(schema, %Ecto.Association.HasThrough{through: through}) do
    Enum.reduce(through, schema, fn relationship, schema -> related!(schema, association!(schema, relationship)) end)
  end

  defp primary_key!(schema) do
    case schema.__schema__(:primary_key) do
      [primary_key] ->
        primary_key

      primary_key ->
        raise ArgumentError, "expected #{inspect(schema)} to have one primary key, got: #{inspect(primary_key)}"
    end
  end

  defp schema(%Ecto.Query{from: %{source: {_source, schema}}}) when is_atom(schema), do: schema
  defp schema(_query), do: nil

  defp field_dynamic({:root, _schema}, name), do: dynamic([item], field(item, ^name))
  defp field_dynamic({binding, _schema}, name), do: dynamic([{^binding, item}], field(item, ^name))

  defp compare_fields(operator, left, right) do
    case operator do
      :== -> dynamic(^left == ^right)
      :!= -> dynamic(^left != ^right)
      :< -> dynamic(^left < ^right)
      :<= -> dynamic(^left <= ^right)
      :> -> dynamic(^left > ^right)
      :>= -> dynamic(^left >= ^right)
    end
  end

  # The value is compared to the field itself, not to a dynamic of it, so Ecto casts the value to the type of the field.
  defp compare(operator, {:root, _schema}, name, value) do
    case operator do
      :== -> dynamic([item], field(item, ^name) == ^value)
      :!= -> dynamic([item], field(item, ^name) != ^value)
      :< -> dynamic([item], field(item, ^name) < ^value)
      :<= -> dynamic([item], field(item, ^name) <= ^value)
      :> -> dynamic([item], field(item, ^name) > ^value)
      :>= -> dynamic([item], field(item, ^name) >= ^value)
    end
  end

  defp compare(operator, {binding, _schema}, name, value) do
    case operator do
      :== -> dynamic([{^binding, item}], field(item, ^name) == ^value)
      :!= -> dynamic([{^binding, item}], field(item, ^name) != ^value)
      :< -> dynamic([{^binding, item}], field(item, ^name) < ^value)
      :<= -> dynamic([{^binding, item}], field(item, ^name) <= ^value)
      :> -> dynamic([{^binding, item}], field(item, ^name) > ^value)
      :>= -> dynamic([{^binding, item}], field(item, ^name) >= ^value)
    end
  end

  defp compare_bigint(operator, field, value) do
    case operator do
      :== -> dynamic(^field == type(^value, :integer))
      :!= -> dynamic(^field != type(^value, :integer))
      :< -> dynamic(^field < type(^value, :integer))
      :<= -> dynamic(^field <= type(^value, :integer))
      :> -> dynamic(^field > type(^value, :integer))
      :>= -> dynamic(^field >= type(^value, :integer))
    end
  end

  defp integer_field?(nil = _schema, _name), do: false
  defp integer_field?(schema, name), do: schema.__schema__(:type, name) in [:integer, :id]

  # Every integer in the database is within the range of a bigint, so a comparison with an integer beyond it becomes a
  # comparison with the bound of a bigint that keeps the same items. Like the comparison, it doesn't keep items whose
  # field is `nil`.
  defp limit_comparison(operator, value) when value > @bigint_max do
    if operator in [:<, :<=, :!=], do: {:<=, @bigint_max}, else: {:>, @bigint_max}
  end

  defp limit_comparison(operator, value) when value < @bigint_min do
    if operator in [:>, :>=, :!=], do: {:>=, @bigint_min}, else: {:<, @bigint_min}
  end

  defp limit_comparison(operator, value), do: {operator, value}

  defp in_values({:root, _schema}, name, values), do: dynamic([item], field(item, ^name) in ^values)
  defp in_values({binding, _schema}, name, values), do: dynamic([{^binding, item}], field(item, ^name) in ^values)

  defp in_subquery({:root, _schema}, primary_key, subquery),
    do: dynamic([item], field(item, ^primary_key) in subquery(subquery))

  defp in_subquery({binding, _schema}, primary_key, subquery),
    do: dynamic([{^binding, item}], field(item, ^primary_key) in subquery(subquery))

  @doc """
  Returns the `LIKE` pattern of `contains`, `starts_with` or `ends_with` for a value. The default escape character of
  PostgreSQL is the backslash, so escaping `\\`, `%` and `_` with it makes `LIKE` and `ILIKE` match them literally.
  """
  def pattern(function, value) do
    escaped = String.replace(value, ["\\", "%", "_"], &("\\" <> &1))

    case function do
      :contains -> "%" <> escaped <> "%"
      :starts_with -> escaped <> "%"
      :ends_with -> "%" <> escaped
    end
  end
end
