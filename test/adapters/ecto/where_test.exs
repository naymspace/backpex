defmodule Backpex.Adapters.Ecto.WhereTest do
  # Not async: the test counts the atoms of the VM, which tests that run at the same time create, too.
  use ExUnit.Case, async: false

  import Backpex.Expr, only: [expr: 1]
  import Ecto.Query, only: [from: 2, subquery: 1]

  alias Backpex.Adapters.Ecto.Where
  alias Backpex.Expr

  defmodule Comment do
    use Ecto.Schema

    schema "comments" do
      field :likes, :integer
      belongs_to :post, Backpex.Adapters.Ecto.WhereTest.Post
    end
  end

  defmodule Post do
    use Ecto.Schema

    schema "posts" do
      field :title, :string
      has_many :comments, Backpex.Adapters.Ecto.WhereTest.Comment
    end
  end

  test "names the joins and the values of aggregates without new atoms for their values" do
    build = fn likes ->
      liked = Expr.aggregate(:count, :comments, where: expr(likes > ^likes))
      most_likes = Expr.aggregate(:max, :comments, value: expr(likes + ^likes), where: expr(likes > ^likes))

      {query, joined} = Where.join_aggregates(Post, [liked, most_likes])
      query = Where.where_expr(query, expr(^liked > ^likes and ^most_likes > 0), joined)
      {query, _sum} = Where.value(query, expr(^liked + ^most_likes), joined)

      query
    end

    names = fn query -> Enum.map(query.joins, & &1.as) end

    # The first run creates the atoms the code itself needs.
    assert 0 |> build.() |> names.() == [:backpex_aggregates_1, :backpex_aggregates_2]

    atoms = :erlang.system_info(:atom_count)
    queries = Enum.map(1..500, build)

    assert :erlang.system_info(:atom_count) == atoms
    assert queries |> Enum.map(names) |> Enum.uniq() == [[:backpex_aggregates_1, :backpex_aggregates_2]]
  end

  describe "expressions the adapter can't turn into a query" do
    defmodule Keyless do
      use Ecto.Schema

      @primary_key false
      schema "keyless" do
        field :post_id, :integer
        has_many :comments, Backpex.Adapters.Ecto.WhereTest.Comment, foreign_key: :post_id, references: :post_id
      end
    end

    test "raises for a path through a relationship to many items" do
      assert_raise ArgumentError, ~r/expected :comments to be a relationship to one item .* use exists\(comments/, fn ->
        Where.field(Post, Expr.ref([:comments], :likes))
      end
    end

    test "raises for an unknown relationship" do
      assert_raise ArgumentError, ~r/expected .*Post to have an association :author/, fn ->
        Where.field(Post, Expr.ref([:author], :name))
      end
    end

    test "raises for related items of a schema without a single primary key" do
      assert_raise ArgumentError, ~r/expected .*Keyless to have one primary key, got: \[\]/, fn ->
        Where.where_expr(Keyless, expr(exists(comments, likes > 1)), %{})
      end
    end

    test "raises for a term that is no value" do
      assert_raise ArgumentError, ~r/expected an expression such as a field or concat/, fn ->
        Where.value(Post, "title", %{})
      end
    end

    test "raises for more aggregates that only differ in their value than there are keys" do
      aggregates = for likes <- 1..101, do: Expr.aggregate(:sum, :comments, value: expr(likes + ^likes))

      assert_raise ArgumentError, ~r/expected at most 100 aggregates that only differ in their :value, got: 101/, fn ->
        Where.join_aggregates(Post, aggregates)
      end
    end
  end

  # An `:options_query` may return a query of a subquery, which has no schema.
  describe "a query without a schema" do
    setup do
      %{query: from(post in subquery(Post), [])}
    end

    test "compares fields, also with an integer beyond the range of an integer", %{query: query} do
      assert %{wheres: [%{params: [{3_000_000_000, _type}]} = where]} =
               Where.where_expr(query, expr(id < 3_000_000_000), %{})

      assert Macro.to_string(where.expr) == "&0.id() < ^0"
    end

    test "raises for a relationship", %{query: query} do
      assert_raise ArgumentError, ~r/expected a query of an Ecto schema to join :comments/, fn ->
        Where.field(query, Expr.ref([:comments], :likes))
      end
    end
  end
end
