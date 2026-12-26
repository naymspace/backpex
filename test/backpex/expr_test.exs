defmodule Backpex.ExprTest do
  use ExUnit.Case, async: true

  import Backpex.Expr

  alias Backpex.Adapter.Description
  alias Backpex.Expr
  alias Backpex.Expr.Aggregate
  alias Backpex.Expr.Call
  alias Backpex.Expr.Exists
  alias Backpex.Expr.Ref

  doctest Backpex.Expr

  describe "expr/1" do
    test "turns names into refs and literals and pinned values into values" do
      min = 10

      assert expr(likes >= ^min) == %Call{name: :>=, args: [%Ref{name: :likes}, 10]}
      assert expr(status == :draft) == %Call{name: :==, args: [%Ref{name: :status}, :draft]}
      assert expr(published == true) == %Call{name: :==, args: [%Ref{name: :published}, true]}
      assert expr(title != nil) == %Call{name: :!=, args: [%Ref{name: :title}, nil]}
      assert expr(id in [1, ^min]) == %Call{name: :in, args: [%Ref{name: :id}, [1, 10]]}
      assert expr(first_name == last_name) == %Call{name: :==, args: [%Ref{name: :first_name}, %Ref{name: :last_name}]}
    end

    test "turns dotted names into refs with a path" do
      assert expr(author.company.name == "Acme") ==
               %Call{name: :==, args: [%Ref{path: [:author, :company], name: :name}, "Acme"]}
    end

    test "refers to fields whose names are in variables" do
      field = :likes
      path = [:author]

      assert expr(ref(^field) > 1) == %Call{name: :>, args: [%Ref{name: :likes}, 1]}
      assert expr(ref(^path, ^field) > 1) == %Call{name: :>, args: [%Ref{path: [:author], name: :likes}, 1]}
      assert expr(ref(:likes) > 1) == %Call{name: :>, args: [%Ref{name: :likes}, 1]}
    end

    test "flattens and and or" do
      assert %Call{name: :and, args: [_a, _b, _c]} = expr(a == 1 and b == 2 and c == 3)
      assert %Call{name: :or, args: [_a, %Call{name: :and}]} = expr(a == 1 or (b == 2 and c == 3))
    end

    test "builds not, is_nil and the string functions" do
      assert expr(not is_nil(title)) == %Call{name: :not, args: [%Call{name: :is_nil, args: [%Ref{name: :title}]}]}

      assert %Call{name: :not, args: [%Call{name: :not, args: [%Call{name: :==}]}]} = expr(not (not (likes == 1)))

      assert expr(contains(title, "x", ignore_case: true)) ==
               %Call{name: :contains, args: [%Ref{name: :title}, "x"], opts: [ignore_case: true]}

      assert %Call{name: :starts_with, opts: []} = expr(starts_with(title, "x"))
      assert %Call{name: :ends_with, opts: []} = expr(ends_with(title, "x"))
    end

    test "builds exists with fields of the related items" do
      assert expr(exists(comments.author, active == true)) == %Exists{
               path: [:comments, :author],
               where: %Call{name: :==, args: [%Ref{name: :active}, true]}
             }
    end

    test "builds concat with and without a separator" do
      names = [%Ref{name: :first_name}, %Ref{name: :last_name}]

      assert expr(concat([first_name, last_name])) == %Call{name: :concat, args: names, opts: [separator: ""]}
      assert expr(concat([first_name, last_name], " ")) == %Call{name: :concat, args: names, opts: [separator: " "]}
    end

    test "builds arithmetic, datetime_diff and to_string, with values on both sides of comparisons" do
      assert expr(likes + 1 > -2) ==
               %Call{name: :>, args: [%Call{name: :+, args: [%Ref{name: :likes}, 1]}, -2]}

      assert %Call{name: :/, args: [%Call{name: :*, args: [_likes, 2]}, %Ref{name: :views}]} =
               expr(likes * 2 / views)

      assert expr(datetime_diff(ends_at, starts_at, :minute)) ==
               %Call{name: :datetime_diff, args: [%Ref{name: :ends_at}, %Ref{name: :starts_at}], opts: [unit: :minute]}

      assert expr(to_string(likes) == "1") ==
               %Call{name: :==, args: [%Call{name: :to_string, args: [%Ref{name: :likes}]}, "1"]}
    end

    test "refuses unsupported expressions at compile time" do
      for {code, message} <- [
            {"expr(datetime_diff(a, b, :week) > 2)", ~r/expected the unit of datetime_diff\/3 to be one of/},
            {"expr(lower(title) == \"a\")", ~r/unsupported expression: lower\(title\)/},
            {"expr(exists(^path, a == 1))", ~r/expected a relationship such as tags/},
            {"expr(concat(title) == \"a\")", ~r/expected a list of fields and strings in concat, got: title/},
            {"expr(lower(title).name == 1)", ~r/expected a field such as author\.name, got: lower\(title\)\.name/},
            {"expr(ref(1) == 1)", ~r/expected \^name or an atom in ref, got: 1/},
            {"expr(ref([\"author\"], :name) == 1)", ~r/expected atoms, got: \["author"\]/},
            {"expr({title, 1})", ~r/unsupported expression: \{title, 1\}/},
            {"expr(contains(title, \"a\", ^opts))", ~r/expected the options of contains\/3 to be a keyword list/}
          ] do
        assert_raise CompileError, message, fn ->
          Code.eval_string("import Backpex.Expr; " <> code)
        end
      end
    end

    test "refuses a variable without ^ at compile time, unless the expression pins it" do
      for code <- [
            "user = %{id: 1}; expr(user_id == user.id)",
            "org_id = 1; expr(org_id == org_id)",
            "tags = []; expr(exists(tags, tags == 1))",
            "fn likes -> expr(likes > 1) end"
          ] do
        assert_raise CompileError, ~r/is a variable, but a name without \^ is a field in expr\/1/, fn ->
          Code.eval_string("import Backpex.Expr; " <> code)
        end
      end

      user_id = 1
      assert expr(user_id == ^user_id) == %Call{name: :==, args: [%Ref{name: :user_id}, 1]}

      user = %{id: 2}
      assert expr(ref(:user) == ^user.id) == %Call{name: :==, args: [%Ref{name: :user}, 2]}

      tags = []
      assert %Exists{path: [:tags]} = expr(exists(tags, name == "a"))
    end
  end

  describe "aggregate/3" do
    test "takes names and refs to sort by" do
      sort = [likes: :desc] ++ [{Expr.ref([:author], :name), :asc}]

      assert Expr.aggregate(:first, :posts, value: expr(title), sort: sort) == %Aggregate{
               kind: :first,
               path: [:posts],
               value: %Ref{name: :title},
               sort: [{%Ref{name: :likes}, :desc}, {%Ref{path: [:author], name: :name}, :asc}]
             }
    end

    test "requires a value for every kind except count" do
      assert_raise ArgumentError, ~r/expected a :value for the aggregate :sum of :posts/, fn ->
        Expr.aggregate(:sum, :posts)
      end
    end
  end

  describe "prefix/2" do
    test "puts the path in front of refs, exists and aggregates and keeps values" do
      expression = expr(likes > 1 and exists(tags, name == "fp"))

      assert Expr.prefix(expression, []) == expression
      assert Expr.prefix(expression, [:post]) == expr(post.likes > 1 and exists(post.tags, name == "fp"))
      assert :count |> Expr.aggregate(:tags) |> Expr.prefix([:post]) == Expr.aggregate(:count, [:post, :tags])
    end

    test "raises for a native expression, which names its bindings itself" do
      assert_raise ArgumentError, ~r/can't use the native expression .* for the items of \[:author\]/, fn ->
        Backpex.Adapters.Ecto |> Expr.native(:fragment) |> Expr.prefix([:author])
      end
    end
  end

  describe "all/1 and any/1" do
    test "ignore nil and take keyword lists" do
      assert Expr.all([]) == nil
      assert Expr.any([nil, nil]) == nil
      assert Expr.all([nil, [likes: 1]]) == %Call{name: :==, args: [%Ref{name: :likes}, 1]}

      assert Expr.all([expr(a == 1), expr(b == 2)]) == %Call{name: :and, args: [expr(a == 1), expr(b == 2)]}
    end
  end

  describe "cast/2" do
    @descriptions %{
      [] => %Description{
        fields: %{
          likes: %{type: :integer, primitive: :integer},
          title: %{type: :string, primitive: :string},
          role: %{type: Ecto.ParameterizedType.init(Ecto.Enum, values: [:user, :admin]), primitive: :string}
        },
        relationships: %{
          author: %{field: :author, cardinality: :one, owner_key: :author_id, through: []},
          tags: %{field: :tags, cardinality: :many, owner_key: :id, through: []}
        }
      },
      [:author] => %Description{fields: %{age: %{type: :integer, primitive: :integer}}},
      [:tags] => %Description{
        fields: %{name: %{type: :string, primitive: :string}, uses: %{type: :integer, primitive: :integer}}
      }
    }

    defp cast(expression), do: Expr.cast(expression, &Map.get(@descriptions, &1))

    test "casts the values compared to a field to the type of the field" do
      assert cast(expr(likes >= "10")) == expr(likes >= 10)
      assert cast(expr("10" < likes)) == expr(10 < likes)
      assert cast(expr(role == "admin")) == expr(role == :admin)
      assert cast(expr(likes in ["1", "2"])) == expr(likes in [1, 2])
      assert cast(expr(author.age == "30")) == expr(author.age == 30)
      assert cast(expr(exists(tags, uses > "1"))) == expr(exists(tags, uses > 1))
      assert cast(likes: "5") == expr(likes == 5)
    end

    test "keeps values that can't be cast, nil, empty strings and parts of strings" do
      assert cast(expr(likes >= 2.5)) == expr(likes >= 2.5)
      assert cast(expr(likes == nil)) == expr(likes == nil)
      assert cast(expr(title == "")) == expr(title == "")
      assert cast(expr(contains(title, 1))) == expr(contains(title, 1))
    end

    test "checks the fields of comparisons, is_nil and the string functions and keeps native expressions" do
      native = Expr.native(SomeAdapter, :anything)

      assert cast(expr((is_nil(title) and contains(title, "a")) or title != role)) ==
               expr((is_nil(title) and contains(title, "a")) or title != role)

      assert cast(Expr.any([native, expr(likes > 1)])) == Expr.any([native, expr(likes > 1)])
      assert cast(nil) == nil
    end

    test "raises for unknown fields and relationships and for paths through relationships to many items" do
      assert_raise ArgumentError, ~r/unknown field :unknown in \[\]/, fn -> cast(expr(unknown == 1)) end
      assert_raise ArgumentError, ~r/unknown field :name in \[:author\]/, fn -> cast(expr(author.name == 1)) end
      assert_raise ArgumentError, ~r/unknown relationship :editor/, fn -> cast(expr(editor.age == 1)) end

      assert_raise ArgumentError, ~r/unknown relationship path \[:editor\]/, fn ->
        cast(expr(exists(editor, a == 1)))
      end

      assert_raise ArgumentError, ~r/unknown field :age in \[:tags\]/, fn -> cast(expr(exists(tags, age == 1))) end

      assert_raise ArgumentError, ~r/:tags to be a relationship to one item.*exists\(tags, \.\.\.\)/, fn ->
        cast(expr(tags.name == "elixir"))
      end
    end
  end

  describe "normalize/1" do
    test "keeps expressions and nil, and turns keyword lists into comparisons" do
      assert Expr.normalize(nil) == nil
      expression = expr(a == 1)

      assert Expr.normalize(expression) == expression
      assert Expr.normalize(a: 1, b: 2) == expr(a == 1 and b == 2)
    end

    test "refuses the condition tuples of earlier versions and other terms" do
      assert_raise ArgumentError,
                   ~r/expected an expression such as expr\(published == true\).*upgrading to v0\.26/s,
                   fn ->
                     Expr.normalize({:==, :published, true})
                   end

      assert_raise ArgumentError, ~r/keyword list of fields and values/, fn -> Expr.normalize([1, 2]) end
    end
  end
end
