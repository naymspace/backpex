defmodule Backpex.QueryTest do
  use ExUnit.Case, async: true

  import Backpex.Expr, only: [expr: 1]

  alias Backpex.Expr
  alias Backpex.Query

  doctest Backpex.Query

  defmodule Author do
    use Ecto.Schema

    schema "authors" do
      field :name, :string
    end
  end

  defmodule Article do
    use Ecto.Schema

    @primary_key {:id, :binary_id, autogenerate: true}
    schema "articles" do
      field :title, :string
      field :likes, :integer
      belongs_to :author, Backpex.QueryTest.Author
    end
  end

  defmodule ArticleLive do
    @moduledoc false
    def config(:adapter), do: Backpex.Adapters.Ecto
    def config(:primary_key), do: :id
    def adapter_config(:schema), do: Backpex.QueryTest.Article
  end

  defmodule Review do
    use Ecto.Schema

    @primary_key false
    schema "reviews" do
      field :article_id, :binary_id, primary_key: true
      field :author_id, :integer, primary_key: true
    end
  end

  # Casts a blank string to `nil`.
  defmodule Code do
    use Ecto.Type

    def type, do: :string
    def cast(""), do: {:ok, nil}
    def cast(code), do: {:ok, String.upcase(code)}
    def load(code), do: {:ok, code}
    def dump(code), do: {:ok, code}
  end

  defmodule ReviewedArticle do
    use Ecto.Schema

    schema "articles" do
      field :code, Backpex.QueryTest.Code
      has_many :reviews, Backpex.QueryTest.Review, foreign_key: :article_id
    end
  end

  defmodule ReviewedArticleLive do
    @moduledoc false
    def config(:adapter), do: Backpex.Adapters.Ecto
    def config(:primary_key), do: :id
    def adapter_config(:schema), do: Backpex.QueryTest.ReviewedArticle
  end

  describe "filter/2" do
    test "casts the values and adds the expressions with and" do
      query =
        ArticleLive
        |> Query.new()
        |> Query.filter(expr(likes >= "10"))
        |> Query.filter(nil)
        |> Query.filter(title: "Elixir")

      assert query.filter == Expr.all([expr(likes >= 10), expr(title == "Elixir")])
    end

    test "casts the fields of the related items of from/2" do
      query = ArticleLive |> Query.new() |> Query.from([:author]) |> Query.filter(expr(id == "1"))

      assert query.filter == expr(id == 1)
    end

    test "raises for an unknown field" do
      assert_raise ArgumentError, ~r/unknown field :unknown/, fn ->
        ArticleLive |> Query.new() |> Query.filter(expr(unknown == 1))
      end
    end
  end

  describe "primary/2 and primary_in/2" do
    test "keep the items with the primary values" do
      uuid = Ecto.UUID.generate()

      assert ArticleLive |> Query.new() |> Query.primary(uuid) |> Map.fetch!(:filter) == expr(id == ^uuid)

      assert ArticleLive
             |> Query.new()
             |> Query.from([:author])
             |> Query.primary_in(["1", "two", nil, 3])
             |> Map.fetch!(:filter) == expr(id in [1, 3])
    end

    test "make the query invalid for a primary value that can't be cast" do
      query = ArticleLive |> Query.new() |> Query.primary("not a uuid")

      refute query.valid?
      assert query.errors == [{:invalid_primary_value, "not a uuid"}]
      assert query.filter == nil
    end
  end

  describe "primary_in/2 and key_in/3" do
    test "ignore values that are nil or become nil when they are cast" do
      query = ArticleLive |> Query.new() |> Query.key_in(:likes, ["1", nil, "", 2, "x"])

      assert query.filter == expr(likes in [1, 2])

      query = ReviewedArticleLive |> Query.new() |> Query.key_in(:code, ["a1", ""])
      assert query.filter == expr(code in ["A1"])
    end

    test "raise for related items without a single primary key" do
      assert_raise ArgumentError, ~r/expected one primary key in/, fn ->
        ReviewedArticleLive |> Query.new() |> Query.from([:reviews]) |> Query.primary_in([1])
      end
    end
  end

  describe "computed_expr/2" do
    test "finds the computed values of nested related items" do
      author = Query.related(computed: [label: expr(concat([name, "!"]))])
      label = expr(concat([comments.author.name, "!"]))

      for load <- [[comments: [author: author]], [comments: Query.related(load: [author: author])]] do
        query = ArticleLive |> Query.new() |> Query.load(load)

        assert Query.computed_expr(query, Query.to_ref(:"comments.author.label")) == label
        assert Query.computed_expr(query, Query.to_ref(:"comments.author.name")) == nil
      end

      query = ArticleLive |> Query.new() |> Query.load([:comments])
      assert Query.computed_expr(query, Query.to_ref(:"comments.author.label")) == nil
    end
  end

  describe "related/1" do
    test "returns a query of all related items without options" do
      assert Query.related() == %Query{}
    end

    test "takes computed values after it was built, without checking their fields" do
      assert Query.compute(Query.related(), :label, expr(unknown)).computed == %{label: Expr.ref(:unknown)}
    end
  end

  describe "search/3" do
    test "takes names, paths and refs as targets" do
      query = ArticleLive |> Query.new() |> Query.search("eli", [:title, "author.name", Expr.ref(:likes)])

      assert query.search == %{
               term: "eli",
               targets: [Expr.ref(:title), Expr.ref([:author], :name), Expr.ref(:likes)]
             }
    end

    test "removes the search for a blank term" do
      query = ArticleLive |> Query.new() |> Query.search("eli", [:title])

      assert query |> Query.search("  ", [:title]) |> Map.fetch!(:search) == nil
      assert query |> Query.search(nil, [:title]) |> Map.fetch!(:search) == nil
    end
  end

  describe "sort/2 and default_sort/2" do
    test "apply the default sort only without a sort" do
      query = ArticleLive |> Query.new() |> Query.default_sort(likes: :desc_nulls_last)

      assert Query.sorts(query) == [{Expr.ref(:likes), :desc_nulls_last}]

      query = Query.sort(query, [{"author.name", :asc}])
      assert Query.sorts(query) == [{Expr.ref([:author], :name), :asc}]
    end

    test "raise for an unknown direction" do
      assert_raise ArgumentError, ~r/expected a field and a direction/, fn ->
        ArticleLive |> Query.new() |> Query.sort(title: :up)
      end
    end
  end

  describe "aggregate/4" do
    test "adds named aggregates with a cast where expression" do
      query =
        ArticleLive
        |> Query.new()
        |> Query.aggregate(:total, :count)
        |> Query.aggregate(:liked, {:sum, :likes}, where: expr(likes > "5"))

      assert query.aggregates == [
               %{name: :total, aggregate: :count, where: nil},
               %{name: :liked, aggregate: {:sum, :likes}, where: expr(likes > 5)}
             ]
    end

    test "raises for an unknown aggregate" do
      assert_raise ArgumentError, ~r/expected an aggregate/, fn ->
        ArticleLive |> Query.new() |> Query.aggregate(:median, {:median, :likes})
      end
    end
  end

  describe "compute/3" do
    test "checks the fields of a value that is a field or a path" do
      assert ArticleLive |> Query.new() |> Query.compute(:author_name, expr(author.name)) |> Map.fetch!(:computed) ==
               %{author_name: Expr.ref([:author], :name)}

      assert_raise ArgumentError, ~r/unknown field :unknown/, fn ->
        ArticleLive |> Query.new() |> Query.compute(:unknown, expr(unknown))
      end
    end
  end

  describe "unset/2" do
    test "removes the given parts and keeps the others" do
      query =
        ArticleLive
        |> Query.new()
        |> Query.filter(title: "Elixir")
        |> Query.sort(title: :asc)
        |> Query.limit(10)
        |> Query.offset(20)
        |> Query.unset([:sort, :limit, :offset])

      assert %{sort: [], limit: nil, offset: nil, filter: %Expr.Call{}} = query
    end

    test "raises for a part that can't be unset" do
      assert_raise ArgumentError, ~r/can't unset :resource/, fn ->
        ArticleLive |> Query.new() |> Query.unset([:resource])
      end
    end
  end

  describe "key/1" do
    test "is equal for queries that only differ in their context" do
      query = ArticleLive |> Query.new(%{assigns: %{a: 1}}) |> Query.limit(1)

      assert Query.key(query) == Query.key(%{query | context: %{assigns: %{a: 2}}})
      refute Query.key(query) == query |> Query.limit(2) |> Query.key()
    end
  end

  describe "apply_to/2" do
    @items [
      %{id: 1, title: "Elixir", likes: 3, published: ~D[2026-01-02], author: %{name: "Ann"}, tags: [%{name: "fp"}]},
      %{id: 2, title: "erlang", likes: nil, published: ~D[2025-12-31], author: nil, tags: []},
      %{id: 3, title: "Gleam", likes: 5, published: nil, author: %{name: "Bob"}, tags: [%{name: "fp"}, %{name: "new"}]}
    ]

    defp ids(query), do: query |> Query.apply_to(@items) |> Enum.map(& &1.id)

    defp filtered(expression), do: ids(%{Query.new(ArticleLive) | filter: expression})

    test "keeps the items whose expression is true, with the nil rules of SQL" do
      assert filtered(expr(likes > 2)) == [1, 3]
      assert filtered(expr(not (likes > 4))) == [1]
      assert filtered(expr(is_nil(likes) or likes == 5)) == [2, 3]
      assert filtered(expr(likes in [3, 5])) == [1, 3]
      # As in SQL, a value not in a list with nil is unknown, so the negation keeps it neither.
      assert filtered(expr(likes in [5, nil])) == [3]
      assert filtered(expr(likes not in [5, nil])) == []
      assert filtered(expr(published < ^~D[2026-01-01])) == [2]
    end

    test "compares parts of strings, with or without the case" do
      assert filtered(expr(starts_with(title, "E"))) == [1]
      assert filtered(expr(starts_with(title, "E", ignore_case: true))) == [1, 2]
      assert filtered(expr(contains(title, "LEA", ignore_case: true))) == [3]
      assert filtered(expr(ends_with(title, "ang"))) == [2]
    end

    test "reads paths and exists from the loaded relationships" do
      assert filtered(expr(author.name == "Bob")) == [3]
      assert filtered(expr(exists(tags, name == "new"))) == [3]
      assert filtered(expr(not exists(tags, name == "fp"))) == [2]
    end

    test "keeps the items for which a condition among the targets is true" do
      query = ArticleLive |> Query.new() |> Query.search("zz", [:title, expr(likes > "4")])

      assert query.search.targets == [Expr.ref(:title), expr(likes > 4)]
      assert ids(query) == [3]
    end

    test "searches every target for the term, ignoring the case and casting values to text" do
      query = ArticleLive |> Query.new() |> Query.search("e", [:title])
      assert ids(query) == [1, 2, 3]

      assert ArticleLive |> Query.new() |> Query.search("BO", ["author.name"]) |> ids() == [3]
      assert ArticleLive |> Query.new() |> Query.search("5", [:likes, :title]) |> ids() == [3]
      assert ArticleLive |> Query.new() |> Query.search("fp", [:tags]) |> ids() == [1, 3]
    end

    test "sorts with the nil rules of PostgreSQL, then skips and limits" do
      sorted = fn sorts -> ArticleLive |> Query.new() |> Query.sort(sorts) |> ids() end

      assert sorted.(likes: :asc) == [1, 3, 2]
      assert sorted.(likes: :desc) == [2, 3, 1]
      assert sorted.(likes: :asc_nulls_first) == [2, 1, 3]
      assert sorted.(likes: :desc_nulls_last) == [3, 1, 2]
      assert sorted.(published: :desc_nulls_last) == [1, 2, 3]

      assert ArticleLive |> Query.new() |> Query.sort(id: :desc) |> Query.offset(1) |> Query.limit(1) |> ids() == [2]
    end

    test "keeps the order of items that no sort tells apart" do
      items = [%{id: 2, likes: 1}, %{id: 1, likes: 1}, %{id: 3, likes: 0}]
      query = ArticleLive |> Query.new() |> Query.sort(likes: :asc)

      assert query |> Query.apply_to(items) |> Enum.map(& &1.id) == [3, 2, 1]
    end

    test "searches a struct without a text form in its inspected form" do
      items = [%{id: 1, tags: MapSet.new(["fp"])}, %{id: 2, tags: MapSet.new(["oop"])}]
      query = ArticleLive |> Query.new() |> Query.search("fp", [:tags])

      assert query |> Query.apply_to(items) |> Enum.map(& &1.id) == [1]
    end

    test "computes values before it filters, searches and sorts by them" do
      query =
        ArticleLive
        |> Query.new()
        |> Query.compute(:label, expr(concat([title, author.name], " by ")))
        |> Query.compute(:liked, expr(likes > 2))
        |> Query.search("ann", [:label])
        |> Query.sort(label: :desc)

      assert [%{id: 1, label: "Elixir by Ann", liked: true}] = Query.apply_to(query, @items)

      assert %{id: 2, label: "erlang", liked: nil} =
               query |> Query.unset([:search]) |> Query.apply_to(@items) |> List.first()
    end

    test "computes aggregates of the loaded related items" do
      # The schema of `ArticleLive` has no tags, so the values are not cast.
      computed = %{
        tag_count: Expr.aggregate(:count, :tags),
        fp_count: Expr.aggregate(:count, :tags, where: expr(name == "fp")),
        last_tag: Expr.aggregate(:first, :tags, value: expr(name), sort: [name: :desc])
      }

      query = ArticleLive |> Query.new() |> Map.put(:computed, computed) |> Query.sort(id: :asc)

      assert [
               %{tag_count: 1, fp_count: 1, last_tag: "fp"},
               %{tag_count: 0, fp_count: 0, last_tag: nil},
               %{tag_count: 2, fp_count: 1, last_tag: "new"}
             ] = Query.apply_to(query, @items)
    end

    test "computes with numbers, datetimes and strings, with the nil rules of SQL" do
      computed = %{
        double: expr(likes * 2),
        half: expr(likes / 2),
        sum: expr(likes - 1 + 10),
        ratio: expr(likes / ^2.0),
        minutes: expr(datetime_diff(^~U[2026-01-01 10:30:59Z], ^~U[2026-01-01 08:00:00Z], :minute)),
        text: expr(to_string(likes))
      }

      query = ArticleLive |> Query.new() |> Map.put(:computed, computed) |> Query.sort(id: :asc)

      assert [
               %{double: 6, half: 1, sum: 12, ratio: 1.5, minutes: 150, text: "3"},
               %{double: nil, half: nil, sum: nil, ratio: nil, minutes: 150, text: nil},
               %{double: 10, half: 2, sum: 14, text: "5"}
             ] = Query.apply_to(query, @items)
    end

    test "computes with decimals" do
      computed = %{
        sum: expr(price + 1),
        difference: expr(10 - price),
        product: expr(price * ^Decimal.new("2")),
        quotient: expr(price / 2)
      }

      query = ArticleLive |> Query.new() |> Map.put(:computed, computed)
      [item] = Query.apply_to(query, [%{id: 1, price: Decimal.new("2.5")}])

      for {name, expected} <- [sum: "3.5", difference: "7.5", product: "5", quotient: "1.25"] do
        assert Decimal.equal?(item[name], expected)
      end
    end

    test "computes nil with a nil on either side" do
      computed = %{
        left: expr(likes + 1),
        right: expr(1 + likes),
        minutes: expr(datetime_diff(published_at, ^~U[2026-01-01 08:00:00Z], :minute))
      }

      query = ArticleLive |> Query.new() |> Map.put(:computed, computed)

      assert [%{left: nil, right: nil, minutes: nil}] = Query.apply_to(query, [%{id: 1, likes: nil, published_at: nil}])
    end

    test "compares the values of expressions" do
      assert filtered(expr(likes * 2 > 7)) == [3]
      assert filtered(expr(to_string(likes) == "3")) == [1]
      assert filtered(expr(likes - 3 == id - 1)) == [1, 3]
    end

    defmodule NotLoaded do
      @moduledoc false
      # Stands for the placeholder a data source puts into an item for a relationship that is not loaded.
      defstruct [:name]
    end

    defp filter(expression), do: %{Query.new(ArticleLive) | filter: expression}

    defp filtered(expression, items), do: expression |> filter() |> Query.apply_to(items) |> Enum.map(& &1.id)

    # The function that applies the query, for `assert_raise/3`.
    defp applying(query, items), do: fn -> Query.apply_to(query, items) end

    test "raises for a relationship that is not loaded instead of taking it as empty" do
      # Two items each, as one item is not sorted.
      missing = [%{id: 1, title: "Elixir"}, %{id: 2, title: "Gleam"}]
      placeholder = List.duplicate(%{id: 1, author: %NotLoaded{name: :author}, tags: %NotLoaded{name: :tags}}, 2)
      nested = [%{id: 1, author: %{name: "Ann", team: %NotLoaded{name: :team}}, tags: [%{name: "fp"}]}]

      expressions = [
        expr(author.first_name == "Ann"),
        expr(not (author.first_name == "Ann")),
        expr(not exists(tags, label == "fp")),
        expr(exists(tags.category, label == "fp"))
      ]

      sort = %{Query.new(ArticleLive) | sort: [{Expr.ref([:author], :first_name), :asc}]}
      search = %{Query.new(ArticleLive) | search: %{term: "ann", targets: [Expr.ref([:author], :first_name)]}}

      for query <- Enum.map(expressions, &filter/1) ++ [sort, search] do
        assert_raise ArgumentError,
                     ~r/can't read the relationship :(author|tags) of .* as it is not loaded.*Backpex.Adapter.read/s,
                     applying(query, missing)

        assert_raise ArgumentError,
                     ~r/can't read .* of %[\w.]+NotLoaded{name: :(author|tags)}.*not loaded.*Backpex.Adapter.read/s,
                     applying(query, placeholder)
      end

      assert_raise ArgumentError,
                   ~r/can't read :label of %[\w.]+NotLoaded{name: :team}/,
                   expr(author.team.label == "a") |> filter() |> applying(nested)
    end

    test "takes a field that is missing in a map as nil" do
      assert filtered(expr(is_nil(subtitle))) == [1, 2, 3]
      assert filtered(expr(is_nil(author.email))) == [1, 2, 3]
    end

    test "raises for a path through a relationship to many items" do
      assert_raise ArgumentError,
                   ~r/expected the relationship :tags to be one item or nil.*exists\/2/s,
                   expr(tags.name == "fp") |> filter() |> applying(@items)
    end

    test "compares numbers and decimals by their value" do
      items = [
        %{id: 1, price: Decimal.new("2.5")},
        %{id: 2, price: Decimal.new("100")},
        %{id: 3, price: 7},
        %{id: 4, price: 7.5},
        %{id: 5, price: nil}
      ]

      assert filtered(expr(price > 5), items) == [2, 3, 4]
      assert filtered(expr(price < 7.2), items) == [1, 3]
      assert filtered(expr(price == ^Decimal.new("7.50")), items) == [4]
      assert filtered(expr(price in [7, 100]), items) == [2, 3]

      sorted = %{Query.new(ArticleLive) | sort: [{Expr.ref(:price), :asc}]}
      assert sorted |> Query.apply_to(items) |> Enum.map(& &1.id) == [1, 3, 4, 2, 5]

      # The result of arithmetic with a decimal is a decimal.
      assert filtered(expr(price * 2 > 100), items) == [2]
      assert filtered(expr(price * 2 < 100), items) == [1, 3, 4]
    end

    test "raises for values of different types instead of comparing them by the term order" do
      for expression <- [
            expr(published < "2026-01-01"),
            expr(published == ^~N[2026-01-02 00:00:00]),
            expr(likes > "2"),
            expr(title != :elixir),
            expr(likes in ["3"])
          ] do
        assert_raise ArgumentError,
                     ~r/can't compare .* with .*, as they are values of different types/,
                     expression |> filter() |> applying(@items)
      end

      items = [%{id: 1, at: ~U[2026-01-02 00:00:00Z]}, %{id: 2, at: ~N[2026-01-01 00:00:00]}]
      sort = %{Query.new(ArticleLive) | sort: [{Expr.ref(:at), :asc}]}

      assert_raise ArgumentError, ~r/can't compare ~[UN]\[.* with ~[UN]\[/, applying(sort, items)
    end

    test "compares values of one type by the term order, structs with their compare/2" do
      items = [
        %{id: 1, state: :draft, public: false, on: ~D[2026-01-31]},
        %{id: 2, state: :published, public: true, on: ~D[2026-02-01]}
      ]

      assert filtered(expr(state == :draft), items) == [1]
      assert filtered(expr(public != false), items) == [2]
      # The term order of dates compares the day before the month.
      assert filtered(expr(on > ^~D[2026-01-31]), items) == [2]
    end

    test "compares lists, maps, tuples and structs without compare/2 of one type by the term order" do
      for {value, other} <- [{[1], [2]}, {%{a: 1}, %{a: 2}}, {{1}, {2}}, {MapSet.new([1]), MapSet.new([2])}] do
        assert filtered(expr(value == ^value), [%{id: 1, value: value}, %{id: 2, value: other}]) == [1]
        assert filtered(expr(value > ^value), [%{id: 1, value: value}, %{id: 2, value: other}]) == [2]
      end
    end

    test "raises for an unsupported expression" do
      expression = %Expr.Call{name: :lower, args: [Expr.ref(:title)]}

      assert_raise ArgumentError, ~r/unsupported expression: .*:lower/, expression |> filter() |> applying(@items)
    end

    test "raises for a native expression" do
      query = %{Query.new(ArticleLive) | filter: Expr.native(Backpex.Adapters.Ecto, :fragment)}

      assert_raise ArgumentError, ~r/can't apply the native expression/, fn -> Query.apply_to(query, @items) end
    end
  end

  describe "aggregate_items/2" do
    test "computes the aggregates with the nil rules of SQL" do
      query =
        ArticleLive
        |> Query.new()
        |> Query.aggregate(:total, :count)
        |> Query.aggregate(:with_likes, {:count, :likes})
        |> Query.aggregate(:sum, {:sum, :likes})
        |> Query.aggregate(:avg, {:avg, :likes})
        |> Query.aggregate(:min, {:min, :likes})
        |> Query.aggregate(:max, {:max, :likes}, where: expr(likes < 5))
        |> Query.aggregate(:none, {:sum, :likes}, where: expr(likes > 100))

      items = [%{likes: 3}, %{likes: nil}, %{likes: 5}]

      assert Query.aggregate_items(query, items) == %{
               total: 3,
               with_likes: 2,
               sum: 8,
               avg: 4.0,
               min: 3,
               max: 3,
               none: nil
             }
    end

    test "aggregates the values of expressions" do
      query =
        ArticleLive
        |> Query.new()
        |> Query.aggregate(:double, {:sum, expr(likes * 2)})
        |> Query.aggregate(:with_likes, {:count, expr(likes + 1)})
        |> Query.aggregate(:min, {:min, expr(likes - 1)})

      assert Query.aggregate_items(query, [%{likes: 3}, %{likes: nil}, %{likes: 5}]) ==
               %{double: 16, with_likes: 2, min: 2}
    end

    test "raises for a native aggregate" do
      query =
        ArticleLive |> Query.new() |> Query.aggregate(:native, Expr.native(Backpex.Adapters.Ecto, :fragment))

      assert_raise ArgumentError, ~r/can't compute the aggregate .* of items in memory/, fn ->
        Query.aggregate_items(query, [])
      end
    end

    test "adds decimals with Decimal" do
      query =
        ArticleLive
        |> Query.new()
        |> Query.aggregate(:sum, {:sum, :price})
        |> Query.aggregate(:max, {:max, :price})
        |> Query.aggregate(:avg, {:avg, :price})

      items = [%{price: Decimal.new("1.50")}, %{price: Decimal.new("2.25")}]

      assert %{sum: sum, max: max, avg: avg} = Query.aggregate_items(query, items)
      assert Decimal.equal?(avg, "1.875")
      assert Decimal.equal?(sum, "3.75")
      assert Decimal.equal?(max, "2.25")
    end

    test "finds the minimum and maximum of numbers and decimals by their value" do
      query =
        ArticleLive |> Query.new() |> Query.aggregate(:min, {:min, :price}) |> Query.aggregate(:max, {:max, :price})

      assert Query.aggregate_items(query, [%{price: Decimal.new("2.5")}, %{price: 7}, %{price: 1.5}]) ==
               %{min: 1.5, max: 7}
    end
  end
end
