defmodule Backpex.Adapters.EctoTest do
  use ExUnit.Case, async: true

  import Backpex.Expr, only: [expr: 1]
  import Ecto.Query

  alias Backpex.Adapters.Ecto, as: EctoAdapter
  alias Backpex.Expr
  alias Backpex.Metrics.Value
  alias Backpex.Query
  alias Backpex.Resource

  defmodule TestUser do
    use Ecto.Schema

    @primary_key {:id, :id, autogenerate: false}
    schema "users" do
      field :title, :string
      field :name, :string
      field :age, :integer
      field :active, :boolean
    end
  end

  defmodule TestTag do
    use Ecto.Schema

    schema "tags" do
      field :name, :string
    end
  end

  defmodule TestPostTag do
    use Ecto.Schema

    schema "posts_tags" do
      belongs_to :post, Backpex.Adapters.EctoTest.TestPost
      belongs_to :tag, Backpex.Adapters.EctoTest.TestTag
    end
  end

  defmodule TestPost do
    use Ecto.Schema

    schema "posts" do
      field :title, :string
      belongs_to :user, Backpex.Adapters.EctoTest.TestUser
      has_many :post_tags, Backpex.Adapters.EctoTest.TestPostTag, foreign_key: :post_id
      has_many :tags, through: [:post_tags, :tag]
    end
  end

  defmodule FakeRepo do
    @moduledoc false
    # Reports every call as `{:repo, function, query}`. Returns what the test put into the process dictionary under
    # `{FakeRepo, function}`, or calls it with the query if it is a function.
    def all(query), do: reply(:all, query)
    def one(query), do: reply(:one, query)
    def aggregate(query, :count), do: reply(:aggregate, query)
    def delete_all(query), do: reply(:delete_all, query)

    defp reply(function, query) do
      send(self(), {:repo, function, query})

      case Process.get({__MODULE__, function}) do
        fun when is_function(fun, 1) -> fun.(query)
        result -> result
      end
    end
  end

  defmodule FakeLiveResource do
    @moduledoc false
    # Defines the `config/1` and `adapter_config/1` of a LiveResource of the `:schema` that reads with the `FakeRepo`.
    # Takes the `:full_text_search` and overridable `computed/1` and `load/1` callbacks.
    defmacro __using__(opts) do
      quote do
        @schema Keyword.fetch!(unquote(opts), :schema)
        @full_text_search Keyword.get(unquote(opts), :full_text_search)

        def config(:primary_key), do: :id
        def config(:full_text_search), do: @full_text_search
        def config(:order_nulls), do: nil
        def config(:adapter), do: Backpex.Adapters.Ecto
        def adapter_config(:schema), do: @schema
        def adapter_config(:repo), do: Backpex.Adapters.EctoTest.FakeRepo

        def computed(_assigns), do: []
        def load(_assigns), do: []

        defoverridable computed: 1, load: 1
      end
    end
  end

  defmodule PostLive do
    @moduledoc false
    use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestPost
  end

  defmodule UserLive do
    @moduledoc false
    use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestUser
  end

  defmodule FullTextUserLive do
    @moduledoc false
    use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestUser, full_text_search: :title
  end

  defmodule ComputedUserLive do
    @moduledoc false
    use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestUser

    # A native value named like the primary key, a native value and a value of `Backpex.Expr`.
    def computed(_assigns) do
      [
        id: Expr.native(Backpex.Adapters.Ecto, dynamic([testuser: u], fragment("upper(?)", u.name))),
        upper_name: Expr.native(Backpex.Adapters.Ecto, dynamic([testuser: u], fragment("UPPER(?)", u.name))),
        label: expr(concat([name, title], " "))
      ]
    end
  end

  defmodule AuthorPostLive do
    @moduledoc false
    use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestPost

    def load(_assigns), do: [user: Query.related(computed: [label: expr(concat([title, name], ": "))])]
  end

  defmodule TestFilter do
    @moduledoc false
    @behaviour Backpex.Filter

    @impl Backpex.Filter
    def label, do: "Test Filter"

    @impl Backpex.Filter
    def can?(_assigns), do: true

    @impl Backpex.Filter
    def condition({field, _config}, value, _assigns), do: expr(ref(^field) == ^value)

    @impl Backpex.Filter
    def render(assigns), do: assigns

    @impl Backpex.Filter
    def render_form(assigns), do: assigns
  end

  defmodule TestRangeFilter do
    @moduledoc false
    @behaviour Backpex.Filter

    @impl Backpex.Filter
    def label, do: "Test Range Filter"

    @impl Backpex.Filter
    def can?(_assigns), do: true

    @impl Backpex.Filter
    def condition({field, _config}, %{"start" => start_val, "end" => end_val}, _assigns) do
      expr(ref(^field) >= ^start_val and ref(^field) <= ^end_val)
    end

    @impl Backpex.Filter
    def render(assigns), do: assigns

    @impl Backpex.Filter
    def render_form(assigns), do: assigns
  end

  # The query of the resource without search, filters, sorts and pagination.
  defp base_query(schema \\ TestUser), do: from(schema, as: ^EctoAdapter.name_by_schema(schema))

  describe "read/1 search (without full text search configured)" do
    test "adds ilike condition for one field" do
      query = search_query("foo", title: %{module: Backpex.Fields.Text})

      assert [%{expr: ilike_expr}] = query.wheres
      assert match?({:ilike, _, _}, ilike_expr)

      expr_str = Macro.to_string(ilike_expr)
      assert expr_str =~ "title"
    end

    test "chains ilike conditions with OR for multiple fields" do
      query = search_query("bar", title: %{module: Backpex.Fields.Text}, name: %{module: Backpex.Fields.Text})

      assert [%{expr: or_expr}] = query.wheres
      assert match?({:or, _, _}, or_expr)

      expr_str = Macro.to_string(or_expr)
      assert expr_str =~ "title"
      assert expr_str =~ "name"
    end

    test "returns original query when no searchable fields provided" do
      assert search_query("baz", []) == base_query()
    end

    test "returns original query when empty search string provided" do
      assert search_query("", title: %{module: Backpex.Fields.Text}) == base_query()
    end

    test "searches a computed value as text" do
      query = search_query("qux", [upper_name: %{module: Backpex.Fields.Text}], ComputedUserLive)

      assert [%{expr: {:ilike, _meta, [{:fragment, _fragment_meta, parts}, _search]}}] = query.wheres
      assert [raw: "CAST(", expr: computed, raw: " AS TEXT)"] = parts
      assert Macro.to_string(computed) =~ "UPPER("
    end

    test "casts a column that is not a string to text" do
      query = search_query("42", age: %{module: Backpex.Fields.Number})

      assert [%{expr: {:ilike, _meta, [{:fragment, _fragment_meta, parts}, _search]}}] = query.wheres
      assert [raw: "CAST(", expr: _column, raw: " AS TEXT)"] = parts
    end

    test "uses the search condition of the field module" do
      defmodule ExactSearchField do
        @moduledoc false
        def association?(_field), do: false

        def display_field({name, _field_options}), do: name

        def search_condition(_field, ref, term), do: expr(ref(^ref.path, ^ref.name) == ^term)
      end

      fields = [name: %{module: ExactSearchField, searchable: true}]

      query =
        fields
        |> Resource.items_query(%{live_action: :index}, UserLive)
        |> Backpex.LiveResource.filter_query(%{query_options: %{search: "Ann"}, fields: fields, filters: []})
        |> EctoAdapter.ecto_query()

      assert [%{expr: {:==, _meta, _args}, params: [{"Ann", _type}]}] = query.wheres
    end

    test "takes a search condition of a field with computed values" do
      condition = Expr.native(EctoAdapter, dynamic([item], fragment("upper(?)", item.name) == ^"ANN"))

      query =
        []
        |> Resource.items_query(%{live_action: :index}, ComputedUserLive)
        |> Query.search("Ann", [:label, condition])
        |> EctoAdapter.ecto_query()

      assert [%{expr: {:or, _meta, [_label, _condition]}}] = query.wheres
    end

    test "takes a native search condition of a field and ORs it with the other targets" do
      condition = Expr.native(EctoAdapter, dynamic([item], fragment("upper(?)", item.name) == ^"ANN"))

      query =
        []
        |> Resource.items_query(%{live_action: :index}, UserLive)
        |> Query.search("Ann", [:title, condition])
        |> EctoAdapter.ecto_query()

      assert [%{expr: {:or, _meta, [{:ilike, _ilike_meta, _ilike}, {:==, _eq_meta, _eq}]}}] = query.wheres
    end

    test "searches the display field of an association field on the join of its path" do
      query = search_query("Ann", [user: %{module: Backpex.Fields.BelongsTo, display_field: :name}], PostLive)

      assert [%{as: :backpex_user}] = query.joins
      assert [%{expr: {:ilike, _meta, [column, _search]}}] = query.wheres
      assert Macro.to_string(column) == "&1.name()"
    end

    test "casts a field of unknown type to text" do
      query = UserLive |> Query.new() |> Query.search("Ann", [:likes_count]) |> ecto_query()

      assert [%{expr: {:ilike, _meta, [{:fragment, _fragment_meta, _args}, _search]}}] = query.wheres
    end

    test "escapes LIKE wildcards and backslashes of the search for fields and computed values" do
      fields = [name: %{module: Backpex.Fields.Text}, upper_name: %{module: Backpex.Fields.Text}]
      query = search_query("50%_a\\", fields, ComputedUserLive)

      assert [%{params: params}] = query.wheres
      assert Enum.map(params, &elem(&1, 0)) == ["%50\\%\\_a\\\\%", "%50\\%\\_a\\\\%"]
    end
  end

  describe "read/1 search (with full text search configured)" do
    test "returns original query on empty search string" do
      assert search_query("", [], FullTextUserLive) == base_query()
    end

    test "adds tsquery fragment for non-empty search string" do
      query = search_query("hello world", [], FullTextUserLive)

      assert [%{expr: fragment_expr}] = query.wheres
      assert match?({:fragment, _, _}, fragment_expr)

      expr_str = Macro.to_string(fragment_expr)
      assert expr_str =~ "websearch_to_tsquery"
      assert expr_str =~ "@@"
      assert expr_str =~ "title"
    end
  end

  # Searches the fields like the index view, see `Backpex.LiveResource.filter_query/2`.
  defp search_query(search, fields, live_resource \\ UserLive) do
    fields
    |> Backpex.Resource.items_query(%{live_action: :index}, live_resource)
    |> Query.search(search, Enum.map(fields, &Backpex.LiveResource.field_ref/1))
    |> EctoAdapter.ecto_query()
  end

  describe "read/1 sorting" do
    test "uses the database default for NULL values without a nulls option" do
      for direction <- [:asc, :desc] do
        query = index_query([name: %{module: Backpex.Fields.Text}], order_by: :name, order_direction: direction)

        assert %{order_bys: [%{expr: [{^direction, order_expression}]}]} = query
        assert Macro.to_string(order_expression) =~ "name"
      end
    end

    test "applies the nulls option to both directions" do
      expected = [
        {:default, :asc, :asc},
        {:default, :desc, :desc},
        {:first, :asc, :asc_nulls_first},
        {:first, :desc, :desc_nulls_first},
        {:last, :asc, :asc_nulls_last},
        {:last, :desc, :desc_nulls_last},
        {:smallest, :asc, :asc_nulls_first},
        {:smallest, :desc, :desc_nulls_last}
      ]

      for {nulls, direction, expected_direction} <- expected do
        fields = [name: %{module: Backpex.Fields.Text, order_nulls: nulls}]
        query = index_query(fields, order_by: :name, order_direction: direction)

        assert %{order_bys: [%{expr: [{^expected_direction, _order_expression}]}]} = query
      end
    end

    test "orders by a computed value" do
      fields = [upper_name: %{module: Backpex.Fields.Text, order_nulls: :first}]

      query = index_query(fields, [order_by: :upper_name, order_direction: :asc], ComputedUserLive)

      assert %{order_bys: [%{expr: [{:asc_nulls_first, order_expression}]}]} = query
      assert Macro.to_string(order_expression) =~ "UPPER("
    end

    test "orders an association field by a computed value of the related items in load/1" do
      fields = [user: %{module: Backpex.Fields.BelongsTo, display_field: :label, order_nulls: :last}]

      query = index_query(fields, [order_by: :user, order_direction: :desc], AuthorPostLive)

      assert [%{as: :backpex_user}] = query.joins
      assert %{order_bys: [%{expr: [{:desc_nulls_last, order_expression}]}]} = query
      assert Macro.to_string(order_expression) =~ "concat_ws"
      assert Macro.to_string(order_expression) =~ "&1.title()"
    end

    test "orders an association field by its display_field on the binding of the association" do
      fields = [user: %{module: Backpex.Fields.BelongsTo, display_field: :name}]

      query = index_query(fields, [order_by: :user, order_direction: :asc], PostLive)

      assert %{order_bys: [%{expr: [{:asc, order_expression}]}]} = query
      assert Macro.to_string(order_expression) == "&1.name()"
    end

    test "applies order by a column that is not a declared field" do
      # :id is not among the declared fields, which is the case for the default
      # init_order of %{by: :id, direction: :asc} on virtually every live resource.
      query = index_query([name: %{module: Backpex.Fields.Text}], order_by: :id, order_direction: :asc)

      assert %{order_bys: [%{expr: [{:asc, order_expression}]}]} = query
      assert Macro.to_string(order_expression) =~ "id"
    end

    test "ignores the nulls option for the primary key" do
      fields = [id: %{module: Backpex.Fields.Text, order_nulls: :last}]

      assert %{order_bys: [%{expr: [{:desc, _id}]}]} = index_query(fields, order_by: :id, order_direction: :desc)
      assert %{order_bys: [%{expr: [{:asc, _id}]}]} = sort_query(id: :asc_nulls_first)
    end

    test "applies the nulls option to a computed value named like the primary key" do
      fields = [id: %{module: Backpex.Fields.Text, order_nulls: :first}]

      assert %{order_bys: [%{expr: [{:asc_nulls_first, _computed}]}]} =
               index_query(fields, [order_by: :id, order_direction: :asc], ComputedUserLive)
    end

    test "applies the nulls option to the primary key of an association" do
      fields = [user: %{module: Backpex.Fields.BelongsTo, display_field: :id, order_nulls: :first}]

      query = index_query(fields, [order_by: :user, order_direction: :asc], PostLive)

      assert %{order_bys: [%{expr: [{:asc_nulls_first, order_expression}]}]} = query
      assert Macro.to_string(order_expression) == "&1.id()"
    end

    test "raises when the sort is malformed instead of silently dropping the sort" do
      assert_raise ArgumentError, ~r/expected a field and a direction such as {:title, :asc}, got: :id/, fn ->
        sort_query([:id])
      end
    end

    test "applies the sorts of the query instead of its default sorts" do
      assert %{order_bys: [%{expr: [{:desc, name}]}]} =
               UserLive |> Query.new() |> Query.default_sort(id: :asc) |> Query.sort(name: :desc) |> ecto_query()

      assert Macro.to_string(name) == "&0.name()"
    end
  end

  describe "read/1 pagination" do
    test "applies limit and offset from pagination" do
      query = index_query([], page: 3, per_page: 10)

      # Limit and offset are stored as pinned params
      assert %{limit: %{params: [{10, :integer}]}} = query
      assert %{offset: %{params: [{20, :integer}]}} = query
    end

    test "applies first page correctly with zero offset" do
      query = index_query([], page: 1, per_page: 25)

      assert %{limit: %{params: [{25, :integer}]}} = query
      assert %{offset: %{params: [{0, :integer}]}} = query
    end

    test "applies simple limit without pagination" do
      query = UserLive |> Query.new() |> Query.limit(5) |> ecto_query()

      assert %{limit: %{params: [{5, :integer}]}} = query
      assert query.offset == nil
    end

    test "returns original query for an empty query" do
      assert UserLive |> Query.new() |> ecto_query() == base_query()
    end
  end

  # The query of the index view, see `Backpex.LiveResource.index_query/2`.
  defp index_query(fields, query_options, live_resource \\ UserLive) do
    query_options = Map.merge(%{order_by: :id, order_direction: :asc, page: 1, per_page: 15}, Map.new(query_options))

    ecto_query(
      Backpex.LiveResource.index_query(
        %{
          live_resource: live_resource,
          live_action: :index,
          fields: fields,
          filters: [],
          filter_values: %{},
          init_order: %{by: :id, direction: :asc},
          query_options: query_options
        },
        fields
      )
    )
  end

  defp sort_query(sorts), do: UserLive |> Query.new() |> Query.sort(sorts) |> ecto_query()

  defp ecto_query(query), do: EctoAdapter.ecto_query(query)

  describe "read/1 filters" do
    test "returns original query when filter_values is empty" do
      assert filter_values_query(%{}, []) == base_query()
    end

    test "applies single filter correctly" do
      query = filter_values_query(%{active: true}, active: %{module: TestFilter})

      assert [%{expr: where_expr}] = query.wheres
      assert match?({:==, _, _}, where_expr)

      expr_str = Macro.to_string(where_expr)
      assert expr_str =~ "active"
    end

    test "applies multiple filters with AND logic" do
      filter_values = %{
        active: true,
        age: %{"start" => 18, "end" => 65}
      }

      filter_configs = [
        active: %{module: TestFilter},
        age: %{module: TestRangeFilter}
      ]

      query = filter_values_query(filter_values, filter_configs)

      # One where clause: active == true and (age >= 18 and age <= 65)
      assert [%{expr: {:and, _meta, _args} = where_expr, params: params}] = query.wheres
      assert Macro.to_string(where_expr) =~ "active"
      assert Macro.to_string(where_expr) =~ "age"
      assert Enum.map(params, &elem(&1, 0)) == [true, 18, 65]
    end

    test "passes assigns to the condition function of the filter" do
      defmodule AssignsCapturingFilter do
        @moduledoc false
        @behaviour Backpex.Filter

        @impl Backpex.Filter
        def label, do: "Assigns Filter"

        @impl Backpex.Filter
        def condition(_field, _value, assigns), do: expr(id == ^Map.get(assigns, :user_id, 0))

        @impl Backpex.Filter
        def render(assigns), do: assigns

        @impl Backpex.Filter
        def render_form(assigns), do: assigns

        @impl Backpex.Filter
        def can?(_assigns), do: true
      end

      filter_values = %{owner: "any"}
      filter_configs = [owner: %{module: AssignsCapturingFilter}]

      query = filter_values_query(filter_values, filter_configs, %{user_id: 42})

      assert [%{expr: _where_expr, params: params}] = query.wheres
      # The params should contain the user_id from assigns
      assert Enum.any?(params, fn {val, _type} -> val == 42 end)
    end

    test "skips filters without matching config" do
      query = filter_values_query(%{active: true, unknown: "value"}, active: %{module: TestFilter})

      # Only one filter applied (active), unknown is skipped
      assert [%{expr: where_expr}] = query.wheres
      assert match?({:==, _, _}, where_expr)
    end

    test "turns each expression into a where clause on the schema" do
      expected = [
        {expr(age == 1), "&0.age() == ^0", [1]},
        {expr(age != 1), "&0.age() != ^0", [1]},
        {expr(age < 1), "&0.age() < ^0", [1]},
        {expr(age <= 1), "&0.age() <= ^0", [1]},
        {expr(age > 1), "&0.age() > ^0", [1]},
        {expr(age >= 1), "&0.age() >= ^0", [1]},
        {expr(1 < age), "&0.age() > ^0", [1]},
        {expr(age in [1, 2]), "&0.age() in ^0", [[1, 2]]},
        {expr(is_nil(name)), "is_nil(&0.name())", []},
        {expr(not (active == true)), "not (&0.active() == ^0)", [true]},
        {expr(age >= 18 and age <= 65), "&0.age() >= ^0 and &0.age() <= ^1", [18, 65]},
        {expr(name == "Ann" or is_nil(name)), "&0.name() == ^0 or is_nil(&0.name())", ["Ann"]},
        {expr(title == name), "&0.title() == &0.name()", []},
        {expr(contains(name, "a%")), "like(&0.name(), ^0)", ["%a\\%%"]},
        {expr(starts_with(name, "A", ignore_case: true)), "ilike(&0.name(), ^0)", ["A%"]},
        {[name: "Ann"], "&0.name() == ^0", ["Ann"]},
        {%Expr.Call{name: :or, args: []}, "false", []}
      ]

      for {condition, expected_expr, expected_params} <- expected do
        query = filter_query(condition)

        assert [%{expr: expr, params: params}] = query.wheres
        assert Macro.to_string(expr) == expected_expr
        assert Enum.map(params, &elem(&1, 0)) == expected_params
      end

      # Older Ecto versions leave out a `where: true`, newer ones keep it.
      wheres = filter_query(%Expr.Call{name: :and, args: []}).wheres
      assert Enum.map(wheres, &Macro.to_string(&1.expr)) in [[], ["true"]]
    end

    test "casts the values of an expression to the type of the field" do
      assert [%{params: [{42, {0, :age}}]}] = filter_query(expr(age == "42")).wheres
      assert [%{params: [{[1, 2], {:in, {0, :age}}}]}] = filter_query(expr(age in ["1", "2"])).wheres
    end

    test "compares an integer field with an integer beyond the range of an integer as a bigint" do
      huge = 10 ** 20

      expected = [
        {expr(age < 3_000_000_000), "&0.age() < type(^0, :integer)", [3_000_000_000]},
        {expr(age >= ^huge), "&0.age() > type(^0, :integer)", [9_223_372_036_854_775_807]},
        {expr(age <= ^huge), "&0.age() <= type(^0, :integer)", [9_223_372_036_854_775_807]},
        {expr(age != ^huge), "&0.age() <= type(^0, :integer)", [9_223_372_036_854_775_807]},
        {expr(not (age < 3_000_000_000)), "not (&0.age() < type(^0, :integer))", [3_000_000_000]},
        {expr(id >= ^huge), "&0.id() > type(^0, :integer)", [9_223_372_036_854_775_807]},
        {expr(age <= ^(-huge)), "&0.age() < type(^0, :integer)", [-9_223_372_036_854_775_808]},
        {expr(age > ^(-huge)), "&0.age() >= type(^0, :integer)", [-9_223_372_036_854_775_808]},
        {expr(age == ^(-huge)), "&0.age() < type(^0, :integer)", [-9_223_372_036_854_775_808]},
        {expr(age < "3000000000"), "&0.age() < type(^0, :integer)", [3_000_000_000]},
        {expr(3_000_000_000 > age), "&0.age() < type(^0, :integer)", [3_000_000_000]}
      ]

      assert_wheres(expected)
    end

    test "compares an integer field of a related item with an integer beyond the range of an integer as a bigint" do
      query = filter_query(expr(user.age < 3_000_000_000), PostLive)

      assert [%{expr: expr, params: [{3_000_000_000, :integer}]}] = query.wheres
      assert Macro.to_string(expr) == "&1.age() < type(^0, :integer)"
    end

    test "leaves integers within the range of an integer, other fields and other values to the cast of the field" do
      assert [%{params: [{2_147_483_647, {0, :age}}]}] = filter_query(expr(age <= 2_147_483_647)).wheres
      assert [%{params: [{3_000_000_000, {0, :title}}]}] = filter_query(expr(title >= 3_000_000_000)).wheres
      assert [%{params: [{2.5, {0, :age}}]}] = filter_query(expr(age >= 2.5)).wheres
    end

    test "takes native Ecto dynamic expressions" do
      native = Expr.native(EctoAdapter, dynamic([testuser: u], u.age > ^18))
      query = filter_query(Expr.any([native, expr(is_nil(age))]))

      assert [%{expr: expr, params: [{18, _type}]}] = query.wheres
      assert Macro.to_string(expr) == "&0.age() > ^0 or is_nil(&0.age())"
    end

    test "keeps the query without an expression" do
      assert filter_query(nil).wheres == []
    end

    test "raises for nil in the values of in, also when it is negated" do
      for condition <- [expr(age in [1, nil]), expr(age not in [nil])] do
        assert_raise ArgumentError, ~r/not to contain nil.*is_nil\(age\)/, fn -> filter_query(condition) end
      end
    end

    test "raises for the condition tuples of earlier versions and for unsupported expressions" do
      assert_raise ArgumentError,
                   ~r/expected an expression such as expr\(published == true\), got: {:==, :name, "A"}/,
                   fn ->
                     filter_query({:==, :name, "A"})
                   end

      assert_raise ArgumentError, ~r/unsupported expression/, fn ->
        filter_query(%Expr.Call{name: :like, args: [Expr.ref(:name), "A%"]})
      end
    end

    test "raises with a hint to wrap an Ecto dynamic expression" do
      assert_raise ArgumentError, ~r/Backpex.Expr.native\(Backpex.Adapters.Ecto, dynamic/, fn ->
        filter_query(dynamic([testuser: u], u.age > 18))
      end
    end

    test "keeps the items with a matching associated item through a subquery, without a join" do
      query = filter_query(expr(exists(tags, id in [1, 2])), PostLive)

      assert %{joins: [], distinct: nil, wheres: [where]} = query
      assert %{expr: {:in, _meta, [_id, {:subquery, 0}]}, subqueries: [%Ecto.SubQuery{query: subquery}]} = where
      assert [%{as: :backpex_tags}] = subquery.joins
    end

    test "joins the relationships of a path to one item" do
      query = filter_query(expr(user.name == "Ann"), PostLive)

      assert [%{as: :backpex_user, qual: :left}] = query.joins
      assert [%{expr: expr, params: [{"Ann", {1, :name}}]}] = query.wheres
      assert Macro.to_string(expr) == "&1.name() == ^0"
    end

    defp assert_wheres(expected) do
      for {condition, expected_expr, expected_params} <- expected do
        assert [%{expr: expr, params: params}] = filter_query(condition).wheres
        assert {condition, Macro.to_string(expr)} == {condition, expected_expr}
        assert Enum.map(params, &elem(&1, 0)) == expected_params
      end
    end

    defp filter_query(condition, live_resource \\ UserLive) do
      live_resource |> Query.new() |> Query.filter(condition) |> ecto_query()
    end

    # Applies the filter values like the index view, see `Backpex.LiveResource.filter_query/2`.
    defp filter_values_query(filter_values, filters, assigns \\ %{}) do
      assigns =
        Map.merge(assigns, %{
          live_resource: UserLive,
          fields: [],
          filters: filters,
          filter_values: filter_values,
          query_options: %{}
        })

      UserLive
      |> Query.new(%{assigns: assigns})
      |> Backpex.LiveResource.filter_query(assigns)
      |> ecto_query()
    end
  end

  describe "describe/2" do
    test "describes the primary key, the fields with their types and the associations of the schema" do
      assert %Backpex.Adapter.Description{primary_key: [:id], fields: fields, relationships: relationships} =
               EctoAdapter.describe([], PostLive)

      assert fields.title == %{type: :string, primitive: :string}
      assert fields.user_id == %{type: :id, primitive: :id}

      assert relationships.user == %{
               field: :user,
               cardinality: :one,
               owner_key: :user_id,
               related_key: :id,
               primary_key: [:id],
               through: []
             }

      assert Map.keys(relationships) |> Enum.sort() == [:post_tags, :tags, :user]
    end

    test "describes the associations a through association goes through" do
      %{relationships: %{tags: tags}} = EctoAdapter.describe([], PostLive)

      assert %{field: :tags, cardinality: :many, through: [pivot, child]} = tags
      assert %{field: :post_tags, cardinality: :many, owner_key: :id, related_key: :post_id} = pivot
      assert %{field: :tag, cardinality: :one, owner_key: :tag_id, related_key: :id, primary_key: [:id]} = child
    end

    test "describes the schema at the end of a path, also through a through association" do
      assert %{fields: %{age: %{type: :integer}}} = EctoAdapter.describe([:user], PostLive)
      assert %{fields: %{name: %{type: :string}}, relationships: %{}} = EctoAdapter.describe([:tags], PostLive)
      assert EctoAdapter.describe([:title], PostLive) == nil
      assert EctoAdapter.describe([:user, :unknown], PostLive) == nil
    end
  end

  describe "default_changeset/3" do
    test "casts no attrs, so a LiveResource lists the fields it accepts in changesets of its own" do
      assert EctoAdapter.default_changeset(%TestPost{}, %{"title" => "New"}, []).changes == %{}
    end
  end

  describe "new_item/2" do
    test "returns a new struct of the schema" do
      assert EctoAdapter.new_item(%{}, PostLive) == %TestPost{}
    end
  end

  describe "options" do
    @user_field {:user, %{module: Backpex.Fields.BelongsTo, display_field: :name}}

    test "lists the associated items with the options query of the field" do
      Process.put({FakeRepo, :all}, [%TestUser{id: 1}])
      options_query = fn query, assigns -> where(query, [u], u.age > ^assigns.min_age) end
      field = {:user, %{module: Backpex.Fields.BelongsTo, display_field: :name, options_query: options_query}}

      assert Resource.list_options(field, [], %{min_age: 18}, PostLive) == {:ok, [%TestUser{id: 1}]}

      assert_received {:repo, :all, query}
      assert %{from: %{source: {"users", TestUser}, as: :testuser}, wheres: [%{params: [{18, _type}]}]} = query
    end

    test "raises for a field that is no association, with a hint for a name that ends with _id" do
      options = %{module: Backpex.Fields.BelongsTo, display_field: :name}

      assert_raise RuntimeError, ~r/The field "user_id".* is not an association .* maybe "user"\?/s, fn ->
        Resource.list_options({:user_id, options}, [], %{}, PostLive)
      end

      error = assert_raise RuntimeError, fn -> Resource.list_options({:title, options}, [], %{}, PostLive) end
      refute error.message =~ "ending with _id"
    end

    test "lists the items with the given ids and ignores invalid ids" do
      Resource.list_options(@user_field, [ids: ["1", 2, "invalid", %{"id" => "3"}]], %{}, PostLive)

      assert_received {:repo, :all, %{wheres: [%{params: [{[1, 2], _type}]}]}}
    end

    test "lists the items whose given key has one of the ids" do
      Resource.list_options(@user_field, [ids: ["1"], key: :age], %{}, PostLive)

      assert_received {:repo, :all, %{wheres: [%{expr: expr, params: [{[1], _type}]}]}}
      assert Macro.to_string(expr) =~ ".age()"
    end

    test "keeps the limit and offset of the options query when it lists the items with the given ids" do
      field =
        {:user,
         %{
           module: Backpex.Fields.BelongsTo,
           display_field: :name,
           options_query: fn query, _assigns -> limit(query, 1) end
         }}

      Resource.list_options(field, [ids: ["2"]], %{}, PostLive)

      assert_received {:repo, :all, %{limit: nil, wheres: [options, ids]}}
      assert [%{query: %{limit: %{expr: 1}}}] = options.subqueries
      assert [{[2], _type}] = ids.params
    end

    test "lists the items with the given ids by the primary key of the associated schema" do
      defmodule TestAuthor do
        use Ecto.Schema

        @primary_key {:uuid, :binary_id, autogenerate: false}
        schema "authors" do
          field :name, :string
        end
      end

      defmodule TestComment do
        use Ecto.Schema

        schema "comments" do
          belongs_to :author, TestAuthor, references: :uuid, type: :binary_id
        end
      end

      defmodule CommentLive do
        @moduledoc false
        use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestComment
      end

      uuid = "5b0a3b7e-0c3d-4b5e-9a3f-2f1d0c6e8a91"
      field = {:author, %{module: Backpex.Fields.BelongsTo, display_field: :name}}

      Resource.list_options(field, [ids: [uuid, 1, "invalid"]], %{}, CommentLive)

      assert_received {:repo, :all, %{wheres: [%{expr: expr, params: [{[^uuid], _type}]}]}}
      assert Macro.to_string(expr) =~ "&0.uuid()"
    end

    test "limits the ids after the options query, even if it ignores or widens the query it receives" do
      for options_query <- [
            fn _query, _assigns -> from(u in TestUser, where: u.age > 18) end,
            fn query, _assigns -> or_where(query, [u], u.age > 18) end
          ] do
        field = {:user, %{module: Backpex.Fields.BelongsTo, display_field: :name, options_query: options_query}}

        Resource.list_options(field, [ids: ["1"]], %{}, PostLive)

        assert_received {:repo, :all, %{wheres: wheres}}
        assert %{op: :and, params: [{[1], _type}]} = List.last(wheres)
      end
    end

    test "searches the display field, then skips and limits the items" do
      Resource.list_options(@user_field, [search: "ann", offset: 10, limit: 5], %{}, PostLive)

      assert_received {:repo, :all, query}
      assert %{wheres: [%{expr: {:ilike, _meta, [column, _search]}, params: [{"%ann%", _type}]}]} = query
      assert Macro.to_string(column) == "&0.name()"
      assert %{offset: %{params: [{10, :integer}]}, limit: %{params: [{5, :integer}]}} = query
    end

    test "computes and searches the computed values of the relationship in load/1" do
      field = {:user, %{module: Backpex.Fields.BelongsTo, display_field: :label}}

      Resource.list_options(field, [search: "ann"], %{}, AuthorPostLive)

      assert_received {:repo, :all, query}
      assert %{select: %{expr: {:merge, _meta, [_item, {:%{}, _map_meta, [label: _label]}]}}} = query
      assert [%{expr: {:ilike, _ilike_meta, [{:fragment, _fragment_meta, parts}, _search]}}] = query.wheres
      assert [raw: "CAST(", expr: label, raw: " AS TEXT)"] = parts
      assert Macro.to_string(label) =~ "concat_ws"
    end

    test "leaves the binding to the options query of the field, also for a search" do
      options_query = fn query, _assigns -> from(u in query, as: :testuser, where: u.age > 18) end
      field = {:user, %{module: Backpex.Fields.BelongsTo, display_field: :name, options_query: options_query}}

      Resource.list_options(field, [search: "ann"], %{}, PostLive)

      assert_received {:repo, :all, %{from: %{as: :testuser}, wheres: [_age, _search]}}
    end

    test "changes the key of the options with the assigns the options query depends on" do
      options_query = fn query, assigns -> where(query, [u], u.age > ^assigns.min_age) end
      field = {:user, %{module: Backpex.Fields.BelongsTo, display_field: :name, options_query: options_query}}

      assert Resource.options_key(field, %{min_age: 18, other: 1}, PostLive) ==
               Resource.options_key(field, %{min_age: 18, other: 2}, PostLive)

      refute Resource.options_key(field, %{min_age: 18}, PostLive) ==
               Resource.options_key(field, %{min_age: 21}, PostLive)
    end

    test "ignores an empty search" do
      Resource.list_options(@user_field, [search: " "], %{}, PostLive)

      assert_received {:repo, :all, %{wheres: []}}
    end

    test "lists the items at the end of a through association" do
      field = {:tags, %{module: Backpex.Fields.HasManyThrough, display_field: :name}}

      Resource.list_options(field, [], %{}, PostLive)

      assert_received {:repo, :all, %{from: %{source: {"tags", TestTag}}}}
    end

    test "runs every distinct query of list_options_by_key/4 once" do
      Process.put({FakeRepo, :all}, fn %{wheres: [%{params: [{user_id, _type}]}]} -> [%TestUser{id: user_id}] end)
      options_query = fn query, assigns -> where(query, [u], u.id == ^assigns.user_id) end
      field = {:user, %{module: Backpex.Fields.BelongsTo, display_field: :name, options_query: options_query}}
      assigns_by_key = %{a: %{user_id: 1}, b: %{user_id: 2}, c: %{user_id: 1}}

      assert Resource.list_options_by_key(field, [], assigns_by_key, PostLive) ==
               {:ok, %{a: [%TestUser{id: 1}], b: [%TestUser{id: 2}], c: [%TestUser{id: 1}]}}

      assert_received {:repo, :all, _query}
      assert_received {:repo, :all, _query}
      refute_received {:repo, :all, _query}
    end

    test "counts the items of count_options/4 without offset and limit" do
      Process.put({FakeRepo, :aggregate}, 3)

      assert Resource.count_options(@user_field, [search: "ann", offset: 10, limit: 5], %{}, PostLive) == {:ok, 3}

      assert_received {:repo, :aggregate, %Ecto.SubQuery{query: query}}
      assert %{offset: nil, limit: nil, wheres: [%{params: [{"%ann%", _type}]}]} = query
    end
  end

  describe "aggregate/1" do
    test "selects the aggregate of the metric for the items matching the query" do
      expected = [
        {:count, "count()"},
        {{:count, :title}, "count(&0.title())"},
        {{:sum, :id}, "sum(&0.id())"},
        {{:avg, :id}, "avg(&0.id())"},
        {{:min, :id}, "min(&0.id())"},
        {{:max, :id}, "max(&0.id())"}
      ]

      for {aggregate, expected_select} <- expected do
        Process.put({FakeRepo, :one}, 3)

        assert %{value: 3} = metric(%{module: Value, aggregate: aggregate})
        assert_received {:repo, :one, query}
        assert %{preloads: [], group_bys: [], joins: [], wheres: [_search]} = query
        assert Macro.to_string(query.select.expr) == expected_select
      end
    end

    test "aggregates the values of expressions" do
      Process.put({FakeRepo, :one}, 3)

      assert %{value: 3} = metric(%{module: Value, aggregate: {:sum, expr(id * 2)}})
      assert_received {:repo, :one, query}
      assert Macro.to_string(query.select.expr) == "sum(&0.id() * ^0)"

      metric(%{module: Value, aggregate: {:max, expr(user.name)}})
      assert_received {:repo, :one, %{joins: [%{as: :backpex_user}]}}
    end

    test "limits the items with the where condition of the metric" do
      metric(%{module: Value, aggregate: :count, where: expr(title == "Hello")})

      assert_received {:repo, :one, %{wheres: [_search, %{expr: expr, params: [{"Hello", _type}]}]}}
      assert Macro.to_string(expr) == "&0.title() == ^0"
    end

    test "selects the select expression of the metric instead of an aggregate" do
      metric(%{module: Value, select: dynamic([p], count(p.id))})

      assert_received {:repo, :one, query}
      assert Macro.to_string(query.select.expr) == "count(&0.id())"
    end

    test "joins the paths a native aggregate uses under their names" do
      authors = Expr.native(EctoAdapter, dynamic([backpex_user: u], count(u.id)), uses: [:user])

      metric(%{module: Value, aggregate: authors}, fn query -> Query.unset(query, [:load]) end)

      assert_received {:repo, :one, %{joins: [%{as: :backpex_user, qual: :left}]} = query}
      assert Macro.to_string(query.select.expr) == "count(&1.id())"
    end

    test "ignores the sort, the offset and the limit" do
      metric(%{module: Value, aggregate: {:sum, :id}}, fn query ->
        query |> Query.sort(title: :asc) |> Query.offset(20) |> Query.limit(10)
      end)

      assert_received {:repo, :one, query}
      assert %{order_bys: [], limit: nil, offset: nil, wheres: [_search]} = query
    end

    test "drops the default sort from the aggregate" do
      query = PostLive |> Query.new(%{assigns: %{live_action: :index}}) |> Query.default_sort(title: :asc)

      Resource.metrics([value: %{module: Value, aggregate: :count}], query, %{live_action: :index})

      assert_received {:repo, :one, %{order_bys: []}}
    end

    test "raises for an aggregate the adapter doesn't know" do
      query = %{Query.new(PostLive) | aggregates: [%{name: :median, aggregate: {:median, expr(id)}, where: nil}]}

      assert_raise ArgumentError, ~r/expected an aggregate such as :count or {:sum, :field}, got: {:median/, fn ->
        EctoAdapter.aggregate(query)
      end
    end

    test "raises for a metric without an aggregate" do
      assert_raise ArgumentError, ~r/expected the metric to have an :aggregate option/, fn ->
        metric(%{module: Value})
      end

      assert_raise ArgumentError, ~r/expected an aggregate such as :count or {:sum, :field}, got: :sum/, fn ->
        metric(%{module: Value, aggregate: :sum})
      end
    end

    # The data of the metric for the items of the resource that match a search, see `Backpex.Resource.metrics/3`.
    defp metric(metric, fun \\ & &1) do
      fields = [title: %{module: Backpex.Fields.Text}, user: %{module: Backpex.Fields.BelongsTo, display_field: :name}]
      assigns = %{live_action: :index}

      query =
        fields
        |> Resource.items_query(assigns, PostLive)
        |> Query.search("Ann", [:title])
        |> fun.()

      Resource.metrics([value: metric], query, assigns)
    end
  end

  describe "field_config_schema/0" do
    test "adds no options to fields" do
      assert EctoAdapter.field_config_schema() == []
    end
  end

  describe "read/1 computed values and loads" do
    test "merges the computed values into the selected items" do
      query = [] |> Resource.items_query(%{}, ComputedUserLive) |> ecto_query()

      assert %{select: %{expr: {:merge, _meta, [_item, {:%{}, _map_meta, values}]}}} = query
      assert values |> Keyword.keys() |> Enum.sort() == [:id, :label, :upper_name]
      assert Macro.to_string(values[:label]) =~ "concat_ws"
    end

    test "joins the paths a native computed value uses under their names" do
      defmodule UsesPostLive do
        @moduledoc false
        use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestPost

        def computed(_assigns) do
          [label: Expr.native(EctoAdapter, dynamic([backpex_user: u], fragment("upper(?)", u.name)), uses: [:user])]
        end
      end

      query = [] |> Resource.items_query(%{}, UsesPostLive) |> ecto_query()

      assert [%{as: :backpex_user, qual: :left}] = query.joins
    end

    test "joins an aggregate as a subquery of the related items by the primary key of the items" do
      defmodule AggregatePostLive do
        @moduledoc false
        use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestPost

        def computed(_assigns) do
          [
            tag_count: Expr.aggregate(:count, :tags),
            first_tag: Expr.aggregate(:first, :tags, value: expr(name), sort: [name: :asc])
          ]
        end
      end

      query = [] |> Resource.items_query(%{}, AggregatePostLive) |> ecto_query()

      assert [first_join, count_join] = Enum.sort_by(query.joins, &is_nil(&1.source.query.distinct))
      assert %{qual: :left, source: %Ecto.SubQuery{query: %{group_bys: [_id], distinct: nil}}} = count_join
      assert %{qual: :left, source: %Ecto.SubQuery{query: %{group_bys: [], distinct: %{expr: [_id]}}}} = first_join
    end

    test "shares one join for the aggregates of the same relationships, kind, where and sort" do
      defmodule SharedAggregatePostLive do
        @moduledoc false
        use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestPost

        def computed(_assigns) do
          name = expr(name)
          id = expr(id)
          tag_count = Expr.aggregate(:count, :tags)

          [
            first_tag: Expr.aggregate(:first, :tags, value: name, sort: [name: :asc]),
            first_tag_id: Expr.aggregate(:first, :tags, value: id, sort: [name: :asc]),
            tag_count: tag_count,
            # Arithmetic of two aggregates of the same group, and an aggregate with another sort.
            tag_count_twice: expr(^tag_count + ^tag_count),
            last_tag: Expr.aggregate(:first, :tags, value: Expr.ref(:name), sort: [name: :desc])
          ]
        end
      end

      query =
        []
        |> Resource.items_query(%{}, SharedAggregatePostLive)
        |> Query.sort(first_tag: :asc)
        |> Query.search("x", [:first_tag_id])
        |> ecto_query()

      assert [first_tags, count, last_tags] =
               query.joins
               |> Enum.map(& &1.source.query)
               |> Enum.sort_by(&(&1.select.expr |> elem(2) |> length()), :desc)

      assert %{select: %{expr: {:%{}, _meta, [_key, _first_tag, _first_tag_id]}}} = first_tags
      assert %{group_bys: [_id], select: %{expr: {:%{}, _count_meta, [_count_key, _count]}}} = count
      assert %{distinct: %{expr: [_id_expr]}, order_bys: [%{expr: [desc: _name]}]} = last_tags
    end

    test "selects the value of an aggregate of a filter or a metric in the join it shares with a computed value" do
      defmodule FilteredAggregatePostLive do
        @moduledoc false
        use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestPost

        def computed(_assigns), do: [first_tag: Expr.aggregate(:first, :tags, value: expr(name), sort: [name: :asc])]
      end

      first_tag_id = Expr.aggregate(:first, :tags, value: expr(id), sort: [name: :asc])
      query = Resource.items_query([], %{}, FilteredAggregatePostLive)

      filtered = query |> Query.filter(expr(^first_tag_id > 1)) |> ecto_query()

      # One join selects both values, and the filter reads the key of one of them.
      assert [%{as: :backpex_aggregates_1, source: %{query: %{select: %{expr: {:%{}, _meta, values}}}}}] =
               filtered.joins

      assert Keyword.keys(values) == [:key, :value_1, :value_2]
      assert [%{expr: where}] = filtered.wheres
      assert Macro.to_string(where) == "&1.value_1() > ^0"

      Process.put({FakeRepo, :one}, 3)

      assert {:ok, %{tag_ids: 3, tagged: 3}} =
               query
               |> Query.aggregate(:tag_ids, {:sum, first_tag_id})
               |> Query.aggregate(:tagged, :count, where: expr(^first_tag_id > 1))
               |> Resource.aggregate()

      # The query of each aggregate selects its value in the join of the computed value, too.
      for _aggregate <- 1..2 do
        assert_received {:repo, :one, aggregated}
        assert [%{source: %{query: %{select: %{expr: {:%{}, _meta, [_key, _value, _other_value]}}}}}] = aggregated.joins
      end
    end

    test "aggregates only the related items of the items of a page for a query with a limit" do
      defmodule PagedAggregatePostLive do
        @moduledoc false
        use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestPost

        def computed(_assigns) do
          [
            tag_count: Expr.aggregate(:count, :tags),
            first_tag: Expr.aggregate(:first, :tags, value: expr(name), sort: [name: :asc]),
            first_tag_id: Expr.aggregate(:first, :tags, value: expr(id), sort: [name: :asc])
          ]
        end
      end

      query =
        []
        |> Resource.items_query(%{}, PagedAggregatePostLive)
        |> Query.filter(expr(title == "Hello"))
        |> Query.sort(title: :asc)
        |> Query.offset(30)
        |> Query.limit(15)
        |> ecto_query()

      # The page finds its primary keys without any aggregate, as the filter and the sort read none.
      assert %{with_ctes: %{queries: [{"backpex_page", _opts, page}]}} = query
      assert %{joins: [], wheres: [_filter], order_bys: [_sort], limit: %{}, offset: %{}} = page
      assert Macro.to_string(page.select.expr) == "%{key: &0.id()}"

      # The query selects the items of these keys in the order of the sort, and one join for every group of aggregates
      # aggregates the related items of these keys.
      assert %{limit: nil, offset: nil, order_bys: [_sort], wheres: [%{subqueries: [%{query: keys}]}]} = query
      assert %{from: %{source: {"backpex_page", nil}}} = keys
      assert [_count, _first] = query.joins

      for %{qual: :left, source: %Ecto.SubQuery{query: aggregate}} <- query.joins do
        assert [%{expr: where, subqueries: [%{query: ^keys}]}] = aggregate.wheres
        assert Macro.to_string(where) == "&0.id() in {:subquery, 0}"
      end

      assert %{select: %{expr: {:merge, _meta, [_item, {:%{}, _map_meta, values}]}}} = query
      assert values |> Keyword.keys() |> Enum.sort() == [:first_tag, :first_tag_id, :tag_count]
    end

    test "aggregates the related items of all items for what decides the items of a page" do
      defmodule SortedAggregatePostLive do
        @moduledoc false
        use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestPost

        def computed(_assigns) do
          [
            tag_count: Expr.aggregate(:count, :tags),
            first_tag: Expr.aggregate(:first, :tags, value: expr(name), sort: [name: :asc])
          ]
        end
      end

      first_tag_id = Expr.aggregate(:first, :tags, value: expr(id), sort: [name: :asc])

      query =
        []
        |> Resource.items_query(%{}, SortedAggregatePostLive)
        |> Query.filter(expr(^first_tag_id > 1))
        |> Query.sort(tag_count: :desc)
        |> Query.limit(15)
        |> ecto_query()

      # The page joins the aggregates of the filter and of the sort over all items, but not the value it only selects.
      assert %{with_ctes: %{queries: [{"backpex_page", _opts, page}]}} = query
      assert [first, count] = Enum.sort_by(page.joins, &is_nil(&1.source.query.distinct))
      assert %{wheres: [], select: %{expr: {:%{}, _meta, [_key, _first_tag_id]}}} = first.source.query
      assert %{wheres: [], group_bys: [_id]} = count.source.query
      assert %{wheres: [_filter], order_bys: [_sort], limit: %{}} = page

      # The query sorts the items of the page by the aggregate of these items.
      assert [_count, _first] = query.joins
      assert Enum.all?(query.joins, &match?([_page], &1.source.query.wheres))
      assert %{order_bys: [_sort], limit: nil} = query
    end

    test "aggregates the related items of all items without a limit, without selected aggregates or with a join" do
      # All items, e.g. of an export.
      tag_count = Expr.aggregate(:count, :tags)
      query = PostLive |> Query.new() |> Query.compute(:tag_count, tag_count) |> Query.offset(15) |> ecto_query()

      assert %{with_ctes: nil, joins: [%{source: %{query: %{wheres: []}}}], offset: %{}} = query

      # An aggregate that is only filtered by.
      query = PostLive |> Query.new() |> Query.filter(expr(^tag_count > 1)) |> Query.limit(15) |> ecto_query()

      assert %{with_ctes: nil, joins: [%{source: %{query: %{wheres: []}}}], limit: %{}} = query

      # An options query with a join may return an item more than once, which the primary keys of a page would not.
      options_query = fn query, _assigns -> join(query, :inner, [post_tag], tag in assoc(post_tag, :tag)) end

      query =
        PostLive
        |> Query.new()
        |> Query.from([:post_tags])
        |> EctoAdapter.put_field_options({:post_tags, %{options_query: options_query}})
        |> Query.compute(:post_count, Expr.aggregate(:count, :post))
        |> Query.limit(15)
        |> ecto_query()

      assert %{with_ctes: nil, joins: [_tag, %{source: %{query: %{wheres: []}}}], limit: %{}} = query
    end

    test "aggregates the related items of all items for the aggregates of a metric" do
      Process.put({FakeRepo, :one}, 3)

      assert {:ok, %{tags: 3}} =
               PostLive
               |> Query.new()
               |> Query.compute(:first_tag, Expr.aggregate(:first, :tags, value: expr(name), sort: [name: :asc]))
               |> Query.limit(15)
               |> Query.aggregate(:tags, {:sum, Expr.aggregate(:count, :tags)})
               |> EctoAdapter.aggregate()

      assert_received {:repo, :one, %{with_ctes: nil, joins: [_count, _first]}}
    end

    test "joins the aggregates of an exists and of an aggregate in their subqueries" do
      tag_count = Expr.aggregate(:count, :tags)
      tagged_post_count = Expr.aggregate(:count, :post, where: expr(^tag_count > 1))

      query = PostLive |> Query.new() |> Query.filter(expr(exists(post_tags, ^tagged_post_count > 0))) |> ecto_query()

      # Every subquery has its own names, so the joins of both are the first of their query.
      assert [] = query.joins
      assert [%{subqueries: [%{query: post_tags}]}] = query.wheres
      assert [%{as: :backpex_post_tags}, %{as: :backpex_aggregates_1, source: %{query: posts}}] = post_tags.joins
      assert [%{as: :backpex_post}, %{as: :backpex_aggregates_1, source: %{query: tags}}] = posts.joins
      assert [%{as: :backpex_tags}] = tags.joins
    end

    test "raises for more joins of aggregates than there are names" do
      filter = Enum.map(1..101, &expr(^Expr.aggregate(:count, :tags, where: expr(id > ^&1)) > 0))

      assert_raise ArgumentError, ~r/expected at most 100 joins of aggregates in a query/, fn ->
        PostLive |> Query.new() |> Query.filter(Expr.all(filter)) |> ecto_query()
      end
    end

    test "computes arithmetic, datetime_diff and to_string" do
      defmodule ArithmeticPostLive do
        @moduledoc false
        use FakeLiveResource, schema: Backpex.Adapters.EctoTest.TestPost

        def computed(_assigns) do
          [
            next_id: expr(id * 2 + 1),
            age: expr(datetime_diff(^~U[2026-01-01 00:00:00Z], ^~U[2025-12-31 00:00:00Z], :hour)),
            label: expr(to_string(id))
          ]
        end
      end

      query = [] |> Resource.items_query(%{}, ArithmeticPostLive) |> ecto_query()

      assert %{select: %{expr: {:merge, _meta, [_item, {:%{}, _map_meta, values}]}}} = query
      assert Macro.to_string(values[:next_id]) == "&0.id() * ^0 + ^1"
      assert Macro.to_string(values[:age]) =~ "EXTRACT(EPOCH FROM"
      assert Macro.to_string(values[:label]) =~ "CAST("
    end

    test "compares the values of expressions in filters" do
      query = PostLive |> Query.new() |> Query.filter(expr(id * 2 > 10)) |> ecto_query()

      assert [%{expr: expr}] = query.wheres
      assert Macro.to_string(expr) == "&0.id() * ^0 > ^1"
    end

    test "preloads a related query with its computed values" do
      query = [] |> Resource.items_query(%{}, AuthorPostLive) |> ecto_query()

      assert [user: %Ecto.Query{select: %{expr: {:merge, _meta, [_item, {:%{}, _map_meta, [label: _label]}]}}}] =
               query.preloads
    end
  end

  describe "put_assoc/4" do
    test "puts the associated items into the changeset" do
      changeset = Ecto.Changeset.change(%TestPost{})

      assert %{changes: %{post_tags: [%Ecto.Changeset{action: :insert}]}} =
               EctoAdapter.put_assoc(changeset, :post_tags, [%TestPostTag{tag_id: 1}], PostLive)
    end
  end

  describe "delete_all/2" do
    test "returns a foreign key violation instead of raising it" do
      Process.put({FakeRepo, :delete_all}, fn _query -> raise Postgrex.Error, postgres: %{code: "23503"} end)

      assert EctoAdapter.delete_all([%TestPost{id: 1}], PostLive) == {:error, :foreign_key_violation}
    end

    test "returns a foreign key constraint Ecto turned into an error of its own" do
      Process.put({FakeRepo, :delete_all}, fn _query ->
        raise Ecto.ConstraintError,
          type: :foreign_key,
          constraint: "comments_post_id_fkey",
          changeset: Ecto.Changeset.change(%TestPost{}),
          action: :delete
      end)

      assert EctoAdapter.delete_all([%TestPost{id: 1}], PostLive) == {:error, :foreign_key_violation}
    end

    test "raises any other error" do
      Process.put({FakeRepo, :delete_all}, fn _query ->
        raise Postgrex.Error, postgres: %{code: "23505", severity: "ERROR", message: "duplicate key"}
      end)

      assert_raise Postgrex.Error, fn -> EctoAdapter.delete_all([%TestPost{id: 1}], PostLive) end
    end
  end

  describe "name_by_schema/1" do
    test "returns lowercase atom from module name" do
      assert EctoAdapter.name_by_schema(TestUser) == :testuser
    end

    test "returns last part of nested module name" do
      defmodule Nested.Deep.SomeSchema do
        use Ecto.Schema

        schema "some_schema" do
        end
      end

      assert EctoAdapter.name_by_schema(Nested.Deep.SomeSchema) == :someschema
    end
  end
end
