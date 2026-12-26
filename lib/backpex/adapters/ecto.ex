# quokka:skip-module-directive-reordering
defmodule Backpex.Adapters.Ecto do
  @config_schema [
    repo: [
      doc: "The `Ecto.Repo` that will be used to perform CRUD operations for the given schema.",
      type: :atom,
      required: true
    ],
    schema: [
      doc: "The `Ecto.Schema` for the resource.",
      type: :atom,
      required: true
    ],
    update_changeset: [
      doc: """
      Changeset to use when updating items. Additional metadata is passed as a keyword list via the third parameter:
      - `:assigns` - the assigns
      - `:target` - the name of the `form` target that triggered the changeset call. Default to `nil` if the call was not triggered by a form field.
      """,
      type: {:fun, 3},
      default: &__MODULE__.default_changeset/3
    ],
    create_changeset: [
      doc: """
      Changeset to use when creating items. Additional metadata is passed as a keyword list via the third parameter:
      - `:assigns` - the assigns
      - `:target` - the name of the `form` target that triggered the changeset call. Default to `nil` if the call was not triggered by a form field.
      """,
      type: {:fun, 3},
      default: &__MODULE__.default_changeset/3
    ]
  ]

  @moduledoc """
  The `Backpex.Adapter` to connect your `Backpex.LiveResource` to an `Ecto.Schema`.

  It builds and runs all queries of a LiveResource. It turns the expressions of filters and metrics (see
  `Backpex.Expr`) into `where` clauses, and the aggregates of metrics (see `Backpex.Metric`) into aggregate functions.

  ## Expressions

  The adapter checks the fields of expressions and casts their values with `Backpex.Resource.cast_expr/2` and its
  `describe/2`. Fields of an expression are fields of the schema. A path through relationships to one item, such as
  `author.name`, joins the relationships with left joins, which every expression with the same path shares. The joins
  are named after their path, e.g. `:backpex_author` for `author` and `:backpex_author__company` for `author.company`.
  `exists/2` becomes a subquery of the primary keys of the items with a matching related item, so it doesn't duplicate
  items. `contains/2`, `starts_with/2` and `ends_with/2` become `like`, or `ilike` with `ignore_case: true`, and
  `concat/2` becomes `concat_ws`.

  `Backpex.Expr.native/3` takes an `Ecto.Query.dynamic/2` expression for this adapter, e.g. for a fragment of SQL. Its
  positional binding is the schema of the resource, which is also named after the schema, e.g. `:post` for
  `MyApp.Post`. With `uses: [:author]`, the expression can use the join of a path by its name:

      Backpex.Expr.native(Backpex.Adapters.Ecto, dynamic([post], fragment("lower(?)", post.title) == ^title))

      Backpex.Expr.native(
        Backpex.Adapters.Ecto,
        dynamic([backpex_author: a], fragment("concat_ws(' ', ?, ?)", a.first_name, a.last_name)),
        uses: [:author]
      )

  Computed values (see `c:Backpex.LiveResource.computed/1`) are merged into the selected items, so their names have to
  be fields of the schema, e.g. `field :full_name, :string, virtual: true`. The relationships
  to load (see `c:Backpex.LiveResource.load/1`) are preloaded. A query of `Backpex.Query.related/1` becomes the preload
  query of its relationship.

  These options and callbacks take Ecto queries, so only this adapter understands them:

    * the `:options_query` option of association fields, which receives an `Ecto.Query`
    * the `:select` option of metrics, an `Ecto.Query.dynamic/2` expression to select instead of an aggregate

  ## Search

  Searchable fields are compared to the search string with `ilike`. Columns that are not strings, such as numbers or
  dates, and computed values are cast to text first. The characters `%`, `_` and `\\` in a search match literally. A
  field can return its own condition with `c:Backpex.Field.search_condition/3`.

  The options of association fields can also be searched by a virtual field that the `:options_query` of the field
  fills with `select_merge`.

  ## `adapter_config`

  #{NimbleOptions.docs(@config_schema)}

  > ### Work in progress {: .warning}
  >
  > The `Backpex.Adapters.Ecto` is still under development and may change in future updates.
  """

  use Backpex.Adapter, config_schema: @config_schema, supports: :all
  import Ecto.Query

  alias Backpex.Adapters.Ecto.Where
  alias Backpex.Expr.Aggregate
  alias Backpex.Expr.Call
  alias Backpex.Expr.Native
  alias Backpex.Expr.Ref
  alias Backpex.Query

  # The name of the common table expression of the primary keys of the items of a page, see `apply_page/3`.
  @page "backpex_page"

  @doc false
  def default_changeset(item, attrs, _metadata), do: Ecto.Changeset.cast(item, attrs, [])

  @doc """
  Takes the `:options_query` of association fields into the query, see `c:Backpex.Adapter.put_field_options/2`.
  """
  @impl Backpex.Adapter
  def put_field_options(%Query{from: [name], resource: live_resource} = query, {name, field_options} = field) do
    schema = live_resource.adapter_config(:schema)
    queryable = association_queryable(schema, field)
    assigns = Map.get(query.context, :assigns, %{})

    # The options query runs when the query is read. The query it returns now is part of the key of the query, so the
    # key changes with the assigns the options query depends on.
    query
    |> Query.put_native(:options_query, Map.get(field_options, :options_query))
    |> Query.put_native(:options_key, maybe_options_query(from(queryable), field_options, assigns))
  end

  def put_field_options(%Query{} = query, _field), do: query

  @doc """
  Returns the items of the query, see `c:Backpex.Adapter.read/1`.
  """
  @impl Backpex.Adapter
  def read(%Query{resource: live_resource} = query) do
    repo = live_resource.adapter_config(:repo)

    query
    |> to_ecto_query()
    |> repo.all()
    |> then(fn items -> {:ok, items} end)
  end

  @doc """
  Returns the number of items of the query, see `c:Backpex.Adapter.count/1`.
  """
  @impl Backpex.Adapter
  def count(%Query{resource: live_resource} = query) do
    repo = live_resource.adapter_config(:repo)

    query
    |> to_ecto_query()
    |> exclude(:preload)
    |> exclude(:select)
    |> subquery()
    |> repo.aggregate(:count)
    |> then(fn count -> {:ok, count} end)
  end

  @doc """
  Returns the values of the aggregates of the query, see `c:Backpex.Adapter.aggregate/1`.

  An aggregate may be a `Backpex.Expr.native/2` expression of this adapter, an `Ecto.Query.dynamic/2` expression to
  select, usually an aggregate function. Each aggregate is computed with its own query.
  """
  @impl Backpex.Adapter
  def aggregate(%Query{resource: live_resource, aggregates: aggregates} = query) do
    repo = live_resource.adapter_config(:repo)

    query = Query.unset(query, [:aggregates])

    {:ok,
     Map.new(aggregates, fn %{name: name, aggregate: aggregate, where: where} ->
       # The aggregates of related items this aggregate reads are joined with the ones of the query.
       {base, joined} = build_ecto_query(query, [aggregate_expression(aggregate), where])

       base =
         base
         |> exclude(:select)
         |> exclude(:preload)
         |> exclude(:group_by)
         |> exclude(:order_by)

       {ecto_query, value} = aggregate_dynamic(base, aggregate, joined)

       data =
         ecto_query
         |> Where.where_expr(where, joined)
         |> select(^value)
         |> repo.one()

       {name, data}
     end)}
  end

  defp aggregate_expression({_kind, %_struct{} = expression}), do: expression
  defp aggregate_expression(_aggregate), do: nil

  # An aggregate, see `t:Backpex.Metric.aggregate/0`, with the query and the joins its value needs. `joined` are the
  # joined aggregates of the query.
  defp aggregate_dynamic(ecto_query, %Native{adapter: __MODULE__} = native, joined),
    do: Where.value(ecto_query, native, joined)

  defp aggregate_dynamic(ecto_query, :count, _joined), do: {ecto_query, dynamic(count())}

  defp aggregate_dynamic(ecto_query, {kind, field}, joined) when is_atom(field),
    do: aggregate_dynamic(ecto_query, {kind, Backpex.Expr.ref(field)}, joined)

  defp aggregate_dynamic(ecto_query, {kind, %struct{} = expression}, joined)
       when kind in [:count, :sum, :avg, :min, :max] and struct in [Ref, Call, Aggregate] do
    {ecto_query, value} = Where.value(ecto_query, expression, joined)

    case kind do
      :count -> {ecto_query, dynamic(count(^value))}
      :sum -> {ecto_query, dynamic(sum(^value))}
      :avg -> {ecto_query, dynamic(avg(^value))}
      :min -> {ecto_query, dynamic(min(^value))}
      :max -> {ecto_query, dynamic(max(^value))}
    end
  end

  defp aggregate_dynamic(_ecto_query, aggregate, _joined) do
    raise ArgumentError, "expected an aggregate such as :count or {:sum, :field}, got: #{inspect(aggregate)}"
  end

  @doc """
  Returns a new struct of the schema.
  """
  @impl Backpex.Adapter
  def new_item(_assigns, live_resource) do
    struct(live_resource.adapter_config(:schema))
  end

  @doc """
  Returns the description of the schema of the resource, or of the schema at the end of the associations in `path`. See
  `c:Backpex.Adapter.describe/2`.
  """
  @impl Backpex.Adapter
  def describe(path, live_resource) do
    path
    |> Enum.reduce_while(live_resource.adapter_config(:schema), fn name, schema ->
      case schema.__schema__(:association, name) do
        nil -> {:halt, nil}
        association -> {:cont, related_schema(schema, association)}
      end
    end)
    |> describe_schema()
  end

  defp related_schema(_owner, %{related: related}), do: related

  defp related_schema(owner, %Ecto.Association.HasThrough{through: through}) do
    Enum.reduce(through, owner, fn name, schema -> related_schema(schema, schema.__schema__(:association, name)) end)
  end

  defp describe_schema(nil = _schema), do: nil

  defp describe_schema(schema) do
    %Backpex.Adapter.Description{
      primary_key: schema.__schema__(:primary_key),
      fields: :fields |> schema.__schema__() |> Map.new(&{&1, field_info(schema, &1)}),
      relationships: :associations |> schema.__schema__() |> Map.new(&{&1, association_info(schema, &1)})
    }
  end

  # The SQL adapters of Ecto store a `:binary_id` as a UUID, so values are cast with `Ecto.UUID`, which refuses other
  # strings instead of letting the database raise.
  defp field_info(schema, name) do
    type = schema.__schema__(:type, name)
    cast_type = if type == :binary_id, do: Ecto.UUID, else: type

    %{type: cast_type, primitive: Ecto.Type.type(type)}
  end

  defp association_info(owner, name) when is_atom(name),
    do: association_info(owner, owner.__schema__(:association, name))

  defp association_info(owner, association) do
    %{
      field: association.field,
      cardinality: association.cardinality,
      owner_key: association.owner_key,
      related_key: Map.get(association, :related_key),
      primary_key: owner |> related_schema(association) |> then(& &1.__schema__(:primary_key)),
      through: through_info(owner, association)
    }
  end

  defp through_info(owner, %Ecto.Association.HasThrough{through: through}) do
    {associations, _related} =
      Enum.map_reduce(through, owner, fn name, schema ->
        association = schema.__schema__(:association, name)

        {association_info(schema, association), related_queryable(schema, association)}
      end)

    associations
  end

  defp through_info(_owner, _association), do: []

  defp maybe_options_query(query, %{options_query: options_query}, assigns) when is_function(options_query, 2),
    do: options_query.(query, assigns)

  defp maybe_options_query(query, _field_options, _assigns), do: query

  # The database applies a `where` before `limit` and `offset`, so the filter of a query keeps a limit or offset of the
  # options query in a subquery. Otherwise an item the options query doesn't return would pass the filter, e.g. when an
  # association field checks that a submitted id is an option.
  defp keep_options_limit(%Ecto.Query{limit: nil, offset: nil} = ecto_query, _queryable, _query), do: ecto_query
  defp keep_options_limit(ecto_query, _queryable, %Query{filter: nil}), do: ecto_query

  defp keep_options_limit(ecto_query, queryable, _query) do
    primary_key = queryable |> schema_module() |> get_primary_key_field()

    option_keys =
      ecto_query
      |> exclude(:select)
      |> exclude(:preload)
      |> select([option], field(option, ^primary_key))

    from(option in queryable, where: field(option, ^primary_key) in subquery(option_keys))
  end

  defp string_field?(queryable, field_name) do
    case schema_module(queryable).__schema__(:type, field_name) do
      nil -> false
      type -> Ecto.Type.type(type) == :string
    end
  end

  @doc """
  Deletes multiple items.
  """
  @impl Backpex.Adapter
  def delete_all(items, live_resource) do
    schema = live_resource.adapter_config(:schema)
    repo = live_resource.adapter_config(:repo)
    primary_key = live_resource.config(:primary_key)

    result =
      schema
      |> where([item], field(item, ^primary_key) in ^Enum.map(items, &Map.get(&1, primary_key)))
      |> select([item], item)
      |> repo.delete_all()

    case result do
      {_count, deleted_items} when is_list(deleted_items) ->
        {:ok, deleted_items}

      {_count, _deleted_items} ->
        {:ok, []}
    end
  rescue
    error ->
      if foreign_key_violation?(error), do: {:error, :foreign_key_violation}, else: reraise(error, __STACKTRACE__)
  end

  # `Postgrex.Error` is matched as a map, so Backpex compiles in an app without the optional `postgrex`.
  defp foreign_key_violation?(%{__struct__: Postgrex.Error, postgres: %{code: :foreign_key_violation}}), do: true
  defp foreign_key_violation?(%Ecto.ConstraintError{type: :foreign_key}), do: true
  defp foreign_key_violation?(_error), do: false

  @doc """
  Inserts given item.
  """
  @impl Backpex.Adapter
  def insert(item, live_resource) do
    repo = live_resource.adapter_config(:repo)

    repo.insert(item)
  end

  @doc """
  Updates given item.
  """
  @impl Backpex.Adapter
  def update(item, live_resource) do
    repo = live_resource.adapter_config(:repo)

    repo.update(item)
  end

  @doc """
  Updates given items.
  """
  @impl Backpex.Adapter
  def update_all(items, changes, live_resource) do
    repo = live_resource.adapter_config(:repo)
    schema = live_resource.adapter_config(:schema)
    primary_key = live_resource.config(:primary_key)

    {count, _items} =
      schema
      |> where([i], field(i, ^primary_key) in ^Enum.map(items, &Map.get(&1, primary_key)))
      |> repo.update_all(set: Map.to_list(changes))

    {:ok, count}
  end

  @doc """
  Applies a change to a given item.
  """
  @impl Backpex.Adapter
  def change(item, attrs, fields, assigns, live_resource, opts) do
    assocs = Keyword.get(opts, :assocs, [])
    target = Keyword.get(opts, :target)
    action = Keyword.get(opts, :action, :validate)
    metadata = Backpex.Resource.build_changeset_metadata(assigns, target)
    changeset_function = get_changeset_function(assigns.live_action, live_resource, assigns)

    item
    |> Ecto.Changeset.change()
    |> before_changesets(attrs, metadata, fields, assigns)
    |> put_assocs(assocs)
    |> changeset_function.(attrs, metadata)
    |> Map.put(:action, action)
  end

  defp get_changeset_function(:new, live_resource, _assigns), do: live_resource.adapter_config(:create_changeset)
  defp get_changeset_function(:edit, live_resource, _assigns), do: live_resource.adapter_config(:update_changeset)
  # TODO: find solution for this workaround
  defp get_changeset_function(:index, live_resource, _assigns), do: live_resource.adapter_config(:update_changeset)
  defp get_changeset_function(:resource_action, _live_resource, assigns), do: assigns.changeset_function

  defp before_changesets(changeset, attrs, metadata, fields, assigns) do
    Enum.reduce(fields, changeset, fn {_name, field_options} = field, acc ->
      field_options.module.before_changeset(acc, attrs, metadata, field, assigns)
    end)
  end

  defp put_assocs(changeset, assocs) do
    Enum.reduce(assocs, changeset, fn {key, value}, acc ->
      Ecto.Changeset.put_assoc(acc, key, value)
    end)
  end

  @doc """
  Puts the associated items into the changeset with `Ecto.Changeset.put_assoc/4`.
  """
  @impl Backpex.Adapter
  def put_assoc(changeset, name, value, _live_resource) do
    Ecto.Changeset.put_assoc(changeset, name, value)
  end

  @doc """
  Gets name by schema. This is the last part of the module name as a lowercase atom.

  TODO: Make this private once all fields are using the adapter abstractions.
  """
  # sobelow_skip ["DOS.StringToAtom"]
  def name_by_schema(schema) do
    schema
    |> Module.split()
    |> List.last()
    |> String.downcase()
    # credo:disable-for-next-line Credo.Check.Warning.UnsafeToAtom
    |> String.to_atom()
  end

  # --- PRIVATE

  defp fetch_association!(schema, {name, field_options} = _field) do
    with nil <- schema.__schema__(:association, name) do
      name_str = name |> Atom.to_string()
      without_id = String.replace(name_str, ~r/_id$/, "")

      raise """
      The field "#{name}"" is not an association but used as if it were one with the field module #{inspect(field_options.module)}.
      #{if without_id == name_str,
        do: "",
        else: """
        You are using a field ending with _id. Please make sure to use the correct field name for the association. Try using the name of the association, maybe "#{without_id}"?
        """}.
      """
    end
  end

  defp association_queryable(schema, field) do
    related_queryable(schema, fetch_association!(schema, field))
  end

  defp related_queryable(owner, %Ecto.Association.HasThrough{through: through}) do
    Enum.reduce(through, owner, fn name, schema -> related_queryable(schema, schema.__schema__(:association, name)) end)
  end

  defp related_queryable(_owner, %{queryable: queryable}), do: queryable

  def get_primary_key_field(schema)

  def get_primary_key_field(%{__struct__: struct}) when is_atom(struct), do: get_primary_key_field(struct)

  def get_primary_key_field(module) when is_atom(module) do
    resolve_primary_key(&module.__schema__/1)
  end

  def get_primary_key_field(%{__schema__: schema_getter}) when is_function(schema_getter, 1) do
    resolve_primary_key(schema_getter)
  end

  defp resolve_primary_key(schema_getter) when is_function(schema_getter, 1) do
    case schema_getter.(:primary_key) do
      [id] -> id
      [] -> raise_no_primary_key_error()
      _multiple -> raise_compound_primary_key_error()
    end
  end

  defp raise_no_primary_key_error do
    raise ArgumentError, "No primary key found. Please define a primary key in your schema."
  end

  defp raise_compound_primary_key_error do
    raise ArgumentError, "Compound primary keys are not supported. Please use a single primary key."
  end

  # The preloads of the relationships to load, nested like them. A query of `Backpex.Query.related/1` becomes the
  # preload query of its relationship.
  defp preloads(schema, load) do
    Enum.map(load, fn
      name when is_atom(name) ->
        name

      {name, %Query{} = related} ->
        {name, related_ecto_query(path_queryable(schema, [name]), related)}

      {name, nested} ->
        {name, preloads(path_queryable(schema, [name]), List.wrap(nested))}
    end)
  end

  defp related_ecto_query(schema, %Query{} = related) do
    {ecto_query, joined} =
      schema
      |> from(as: ^name_by_schema(schema))
      |> Where.join_aggregates(aggregate_expressions(related))

    ecto_query
    |> merge_computed(related, joined)
    |> Where.where_expr(related.filter, joined)
    |> apply_sorts(related, schema, joined)
    |> preload(^preloads(schema, related.load))
  end

  defp merge_computed(ecto_query, %Query{computed: computed}, _joined) when computed == %{}, do: ecto_query

  defp merge_computed(ecto_query, %Query{computed: computed}, joined) do
    {values, ecto_query} =
      Enum.map_reduce(computed, ecto_query, fn {name, expression}, ecto_query ->
        {ecto_query, value} = Where.value(ecto_query, expression, joined)
        {{name, value}, ecto_query}
      end)

    select_merge(ecto_query, ^Map.new(values))
  end

  # The expressions of a query that may read aggregates, which `Backpex.Adapters.Ecto.Where.join_aggregates/3` joins
  # before any of them is built, so that all aggregates of a group share a join: the computed values, the filter, the
  # values of related items that sorts and the search refer to, and the conditions of the search.
  defp aggregate_expressions(%Query{computed: computed} = query) do
    [filter | related] = condition_expressions(query)

    [filter | Map.values(computed) ++ related]
  end

  # The expressions of `aggregate_expressions/1` that decide which items a query returns and in which order.
  defp condition_expressions(%Query{filter: filter, search: search} = query) do
    sort_targets = query |> Query.sorts() |> Enum.map(fn {ref, _direction} -> ref end)
    search_targets = if search, do: search.targets, else: []

    related =
      Enum.flat_map(sort_targets ++ search_targets, fn
        %Ref{} = ref -> query |> Query.computed_expr(ref) |> List.wrap()
        condition -> [condition]
      end)

    [filter | related]
  end

  # --- QUERIES

  @doc """
  Returns the `Ecto.Query` the adapter runs for the `Backpex.Query`, e.g. to stream the items of an export with
  `c:Ecto.Repo.stream/2`.
  """
  @spec ecto_query(Query.t()) :: Ecto.Query.t()
  def ecto_query(%Query{} = query), do: to_ecto_query(query)

  defp to_ecto_query(%Query{} = query), do: query |> build_ecto_query() |> elem(0)

  # The query of the items of the resource, with its joined aggregates. `expressions` are further expressions whose
  # aggregates the query joins, e.g. the ones of a metric.
  defp build_ecto_query(query, expressions \\ [])

  defp build_ecto_query(%Query{from: []} = query, expressions) do
    schema = query.resource.adapter_config(:schema)

    schema
    |> from(as: ^name_by_schema(schema))
    |> preload(^preloads(schema, query.load))
    |> apply_query(query, schema, expressions)
  end

  # The query of related items, e.g. the options of an association field.
  defp build_ecto_query(%Query{from: path, resource: live_resource} = query, expressions) do
    queryable = path_queryable(live_resource.adapter_config(:schema), path)
    assigns = Map.get(query.context, :assigns, %{})

    queryable
    |> from()
    |> maybe_options_query(%{options_query: Map.get(query.native, :options_query)}, assigns)
    |> Ecto.Queryable.to_query()
    |> keep_options_limit(queryable, query)
    |> name_root(queryable |> schema_module() |> name_by_schema())
    |> preload(^preloads(queryable, query.load))
    |> apply_query(query, queryable, expressions)
  end

  # The first binding of related items is named after their schema, like the one of the items of a resource, so a native
  # expression of a computed value can refer to it in both. It is named after the `:options_query` ran, which may name
  # the first binding itself or give the name to a join. The query then keeps its names.
  defp name_root(%Ecto.Query{from: %{as: nil}} = ecto_query, name) do
    if has_named_binding?(ecto_query, name), do: ecto_query, else: from(ecto_query, as: ^name)
  end

  defp name_root(ecto_query, _name), do: ecto_query

  defp apply_query(ecto_query, %Query{} = query, schema, expressions) do
    # Further expressions read their aggregates for all items of the query.
    if expressions == [] and page_aggregates?(ecto_query, query, schema) do
      apply_page(ecto_query, query, schema)
    else
      {ecto_query, joined} = Where.join_aggregates(ecto_query, aggregate_expressions(query) ++ expressions)

      ecto_query =
        ecto_query
        |> merge_computed(query, joined)
        |> apply_conditions(query, schema, joined)

      {ecto_query, joined}
    end
  end

  defp apply_conditions(ecto_query, %Query{} = query, schema, joined) do
    ecto_query
    |> Where.where_expr(query.filter, joined)
    |> apply_search(query, schema, joined)
    |> apply_sorts(query, schema, joined)
    |> apply_offset_limit(query)
  end

  # Whether the query selects aggregates for a limited number of items, which `apply_page/3` then aggregates the
  # related items of. The query of a page finds its items by their primary key, so it needs a query that returns every
  # item once, e.g. not an options query with a join.
  defp page_aggregates?(%Ecto.Query{} = ecto_query, %Query{limit: limit, computed: computed}, schema) do
    is_integer(limit) and is_atom(schema) and match?([_primary_key], schema.__schema__(:primary_key)) and
      match?(
        %Ecto.Query{
          joins: [],
          select: nil,
          distinct: nil,
          group_bys: [],
          havings: [],
          combinations: [],
          limit: nil,
          offset: nil,
          with_ctes: nil
        },
        ecto_query
      ) and Enum.any?(computed, fn {_name, expression} -> Where.aggregates?(expression) end)
  end

  # The items of a page with their aggregates. The common table expression `backpex_page` finds the primary keys of the
  # items of the page: it applies the filter, the search, the sorts, the offset and the limit, and joins only the
  # aggregates these read, over all items. The query then selects the items of these keys in the order of the sorts,
  # and the aggregates it selects only aggregate the related items of these keys. So the cost of an aggregate that is
  # only selected grows with the page, not with the table.
  defp apply_page(ecto_query, %Query{computed: computed} = query, schema) do
    primary_key = get_primary_key_field(schema)

    {keys, joined} = ecto_query |> exclude(:preload) |> Where.join_aggregates(condition_expressions(query))

    keys =
      keys
      |> apply_conditions(query, schema, joined)
      |> select([item], %{key: field(item, ^primary_key)})

    page = from(page in @page, select: page.key)
    {ecto_query, joined} = Where.join_aggregates(ecto_query, Map.values(computed), of: page)

    ecto_query =
      ecto_query
      |> with_cte(@page, as: ^keys)
      |> where([item], field(item, ^primary_key) in subquery(page))
      |> merge_computed(query, joined)
      |> apply_sorts(query, schema, joined)

    {ecto_query, joined}
  end

  # The expression of a ref: a computed value of the query, or the column of a field.
  defp resolve(ecto_query, %Query{} = query, ref, joined) do
    case Query.computed_expr(query, ref) do
      nil -> {:column, Where.field(ecto_query, ref)}
      expression -> {:computed, Where.value(ecto_query, expression, joined)}
    end
  end

  defp apply_search(ecto_query, %Query{search: nil}, _schema, _joined), do: ecto_query

  defp apply_search(
         ecto_query,
         %Query{from: [], search: %{term: term}, resource: live_resource} = query,
         schema,
         joined
       ) do
    case live_resource.config(:full_text_search) do
      nil ->
        search_targets(ecto_query, query, schema, joined)

      full_text_search ->
        schema_name = name_by_schema(schema)

        where(
          ecto_query,
          [{^schema_name, schema_name}],
          fragment("? @@ websearch_to_tsquery(?)", field(schema_name, ^full_text_search), ^term)
        )
    end
  end

  defp apply_search(ecto_query, query, schema, joined), do: search_targets(ecto_query, query, schema, joined)

  # An item matches if any target contains the search term, ignoring the case.
  defp search_targets(ecto_query, %Query{search: %{targets: []}}, _schema, _joined), do: ecto_query

  defp search_targets(ecto_query, %Query{search: %{term: term, targets: targets}} = query, schema, joined) do
    pattern = Where.pattern(:contains, term)

    # A field contains the term, any other target is a condition of its own.
    {conditions, ecto_query} =
      Enum.map_reduce(targets, ecto_query, fn
        %Ref{} = ref, ecto_query ->
          ref_search(ecto_query, query, ref, schema, pattern, joined)

        condition, ecto_query ->
          {ecto_query, condition} = Where.value(ecto_query, condition, joined)
          {condition, ecto_query}
      end)

    condition = Enum.reduce(conditions, fn condition, acc -> dynamic(^acc or ^condition) end)

    where(ecto_query, ^condition)
  end

  # Searches the column of a ref, cast to text unless it is a string, or a computed value as text.
  defp ref_search(ecto_query, query, %Ref{path: path, name: name} = ref, schema, pattern, joined) do
    case resolve(ecto_query, query, ref, joined) do
      {:column, {joined_query, column}} ->
        cond do
          path == [] and query.from != [] and not column?(schema, name) ->
            {selected_search(ecto_query, schema, name, pattern), ecto_query}

          string_field?(path_queryable(schema, path), name) ->
            {dynamic(ilike(^column, ^pattern)), joined_query}

          true ->
            {dynamic(ilike(fragment("CAST(? AS TEXT)", ^column), ^pattern)), joined_query}
        end

      {:computed, {ecto_query, value}} ->
        {dynamic(ilike(fragment("CAST(? AS TEXT)", ^value), ^pattern)), ecto_query}
    end
  end

  # A field of an option that is no column, e.g. a virtual field the `:options_query` fills with `select_merge`, exists
  # only in the result of the options query. So it is searched in the options query as a subquery.
  defp selected_search(ecto_query, schema, name, pattern) do
    primary_key = schema |> schema_module() |> get_primary_key_field()
    options = ecto_query |> exclude(:preload) |> exclude(:order_by) |> subquery()

    matching_keys =
      from(option in options,
        where: ilike(fragment("CAST(? AS TEXT)", field(option, ^name)), ^pattern),
        select: field(option, ^primary_key)
      )

    dynamic([option], field(option, ^primary_key) in subquery(matching_keys))
  end

  defp column?(queryable, name), do: name in schema_module(queryable).__schema__(:query_fields)

  # The schema of the `:queryable` of an association, which is a tuple for an association with a source of its own.
  defp schema_module({_source, schema}), do: schema
  defp schema_module(schema), do: schema

  defp path_queryable(schema, path) do
    Enum.reduce(path, schema, fn name, schema -> related_queryable(schema, fetch_association!(schema, {name, %{}})) end)
  end

  defp apply_sorts(ecto_query, %Query{} = query, schema, joined) do
    query
    |> Query.sorts()
    |> Enum.reduce(ecto_query, fn {ref, direction}, ecto_query ->
      case resolve(ecto_query, query, ref, joined) do
        {:column, {ecto_query, column}} ->
          order_by(ecto_query, ^[{column_direction(ref, direction, schema), column}])

        {:computed, {ecto_query, value}} ->
          order_by(ecto_query, ^[{direction, value}])
      end
    end)
  end

  # A primary key is never NULL, so NULLS FIRST/LAST would only keep the database from using its index.
  defp column_direction(%Ref{path: [], name: name}, direction, schema) when is_atom(schema) do
    if name in schema.__schema__(:primary_key), do: without_nulls(direction), else: direction
  end

  defp column_direction(_ref, direction, _schema), do: direction

  defp without_nulls(direction) when direction in [:asc_nulls_first, :asc_nulls_last], do: :asc
  defp without_nulls(direction) when direction in [:desc_nulls_first, :desc_nulls_last], do: :desc
  defp without_nulls(direction), do: direction

  defp apply_offset_limit(ecto_query, %Query{offset: offset, limit: limit}) do
    ecto_query
    |> then(&if(offset, do: offset(&1, ^offset), else: &1))
    |> then(&if(limit, do: limit(&1, ^limit), else: &1))
  end
end
