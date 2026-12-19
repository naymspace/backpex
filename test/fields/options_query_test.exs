defmodule Backpex.Fields.OptionsQueryTest do
  use ExUnit.Case, async: true

  import Ecto.Query

  alias Backpex.Fields.OptionsQuery

  defmodule User do
    @moduledoc false
    use Ecto.Schema

    schema "users" do
      field :name, :string
      field :label, :string, virtual: true
    end
  end

  defmodule Post do
    @moduledoc false
    use Ecto.Schema

    schema "posts" do
      belongs_to :user, Backpex.Fields.OptionsQueryTest.User

      belongs_to :archived_user, {"archived_users", Backpex.Fields.OptionsQueryTest.User},
        foreign_key: :user_id,
        define_field: false
    end
  end

  # Returns the users it is configured with and sends the query to the test process.
  defmodule UsersRepo do
    @moduledoc false
    def all(query) do
      send(self(), {:all, query})

      Process.get(:users, [])
    end

    def aggregate(query, :count) do
      send(self(), {:aggregate, query})

      0
    end
  end

  defmodule PostLive do
    @moduledoc false
    def config(:adapter), do: Backpex.Adapters.Ecto
    def adapter_config(:schema), do: Post
    def adapter_config(:repo), do: UsersRepo
  end

  @opts [label: :name, value: :id, search_by: :name]

  describe "list/3" do
    test "returns the options as label and value" do
      Process.put(:users, [%User{id: 1, name: "Anna"}, %User{id: 2, name: "Bert"}])

      assert OptionsQuery.list(assigns(), [], @opts) == [{"Anna", 1}, {"Bert", 2}]
      assert_received {:all, %Ecto.Query{order_bys: [], limit: nil, offset: nil}}
    end

    test "keeps the order of the options for a page" do
      options_query = fn query, _assigns -> order_by(query, [user], user.name) end

      for field_options <- [%{options_query: options_query}, %{options_sort: [name: :asc]}] do
        field_options |> assigns() |> OptionsQuery.list([offset: 2, limit: 2], @opts)

        assert_received {:all, %Ecto.Query{order_bys: [order], limit: limit, offset: offset}}
        assert Macro.to_string(order.expr) == "[asc: &0.name()]"
        assert %{params: [{2, :integer}]} = limit
        assert %{params: [{2, :integer}]} = offset
      end
    end

    test "searches the field, ignoring case" do
      OptionsQuery.list(assigns(), [search: "ann"], @opts)

      assert_received {:all, %Ecto.Query{wheres: [where]}}
      assert Macro.to_string(where.expr) == "ilike(&0.name(), ^0)"
      assert [{"%ann%", _type}] = where.params
    end

    test "searches a virtual field in the result of the options query" do
      options_query = fn query, _assigns -> select_merge(query, [user], %{label: user.name}) end
      opts = Keyword.put(@opts, :search_by, :label)

      %{options_query: options_query} |> assigns() |> OptionsQuery.list([search: "ann"], opts)

      assert_received {:all, %Ecto.Query{wheres: [where]}}
      assert Macro.to_string(where.expr) == "&0.id() in {:subquery, 0}"
      assert [%Ecto.SubQuery{query: matching}] = where.subqueries
      assert [%{params: [{"%ann%", _type}]} = matching_where] = matching.wheres
      assert Macro.to_string(matching_where.expr) =~ ".label()"
    end

    test "searches a field of a source as a column" do
      %{} |> assigns(:archived_user) |> OptionsQuery.list([search: "ann"], @opts)

      assert_received {:all, %Ecto.Query{from: %{source: {"archived_users", User}}, wheres: [where]}}
      assert Macro.to_string(where.expr) == "ilike(&0.name(), ^0)"
    end

    test "ignores a blank search" do
      OptionsQuery.list(assigns(), [search: " "], @opts)

      assert_received {:all, %Ecto.Query{wheres: []}}
    end

    test "limits the options to the ids" do
      OptionsQuery.list(assigns(), [ids: [1, "2", "invalid"]], @opts)

      assert_received {:all, %Ecto.Query{wheres: [where]}}
      assert Macro.to_string(where.expr) == "&0.id() in ^0"
      assert [{[1, 2], _type}] = where.params
    end
  end

  describe "list_by_key/2" do
    test "loads equal options only once" do
      Process.put(:users, [%User{id: 1, name: "Anna"}])
      options_query = fn query, assigns -> where(query, [user], user.id > ^assigns.min_id) end
      row = fn min_id -> %{options_query: options_query} |> assigns() |> Map.put(:min_id, min_id) end

      assert OptionsQuery.list_by_key(%{a: row.(1), b: row.(1), c: row.(2)}, @opts) ==
               %{a: [{"Anna", 1}], b: [{"Anna", 1}], c: [{"Anna", 1}]}

      assert_received {:all, %Ecto.Query{wheres: [%{params: [{1, _type}]}]}}
      assert_received {:all, %Ecto.Query{wheres: [%{params: [{2, _type}]}]}}
      refute_received {:all, _query}
    end

    test "loads nothing without rows" do
      assert OptionsQuery.list_by_key(%{}, @opts) == %{}
      refute_received {:all, _query}
    end
  end

  describe "page/3" do
    test "loads one option more than the page to tell whether more follow" do
      Process.put(:users, for(id <- 1..3, do: %User{id: id, name: "User #{id}"}))

      assert OptionsQuery.page(assigns(), [limit: 2], @opts) == {[{"User 1", 1}, {"User 2", 2}], true}
      assert_received {:all, %Ecto.Query{limit: %{params: [{3, :integer}]}}}

      Process.put(:users, [%User{id: 1, name: "User 1"}])

      assert OptionsQuery.page(assigns(), [limit: 2], @opts) == {[{"User 1", 1}], false}
    end

    test "loads every option without a limit" do
      Process.put(:users, [%User{id: 1, name: "User 1"}])

      assert OptionsQuery.page(assigns(), [], @opts) == {[{"User 1", 1}], false}
      assert_received {:all, %Ecto.Query{limit: nil}}
    end
  end

  describe "handle_search/3 and handle_show_more/2" do
    test "load the matching page and the next page with server search" do
      Process.put(:users, for(id <- 1..3, do: %User{id: id, name: "User #{id}"}))
      socket = socket(%{server_search: true, query_limit: 2})

      socket = OptionsQuery.handle_search(socket, %{"query" => "user"}, fn _assigns -> @opts end)

      assert socket.assigns.options == [{"User 1", 1}, {"User 2", 2}]
      assert socket.assigns.show_more
      assert_received {:all, %Ecto.Query{wheres: [_search], offset: %{params: [{0, :integer}]}}}

      socket = OptionsQuery.handle_show_more(socket, fn _assigns -> @opts end)

      assert socket.assigns.offset == 2
      assert_received {:all, %Ecto.Query{offset: %{params: [{2, :integer}]}}}
    end

    # A crafted client can send the events to any field.
    test "ignore the events without server search, a query or a limit" do
      for field_options <- [%{server_search: false}, %{searchable_options: true}, %{}] do
        socket = socket(field_options)

        assert OptionsQuery.handle_search(socket, %{"query" => "user"}, &flunk/1) == socket
        assert OptionsQuery.handle_show_more(socket, &flunk/1) == socket
      end

      socket = socket(%{server_search: true, query_limit: nil})

      assert OptionsQuery.handle_search(socket, %{"query" => 1}, &flunk/1) == socket
      assert OptionsQuery.handle_show_more(socket, &flunk/1) == socket

      socket = %{socket | assigns: Map.delete(socket.assigns, :options_key)}
      socket = put_in(socket.assigns.field_options.query_limit, 2)

      assert OptionsQuery.handle_search(socket, %{"query" => "user"}, &flunk/1) == socket
      assert OptionsQuery.handle_show_more(socket, &flunk/1) == socket
    end

    defp socket(field_options) do
      assigns =
        field_options
        |> assigns()
        |> Map.merge(%{__changed__: %{}, options_key: :key, option_records: [], search_input: "", offset: 0})

      %Phoenix.LiveView.Socket{assigns: assigns}
    end
  end

  describe "search?/2" do
    test "is true with server search or searchable_options, never depending on the number of options" do
      assert OptionsQuery.search?(%{server_search: true})
      assert OptionsQuery.search?(%{server_search: true, searchable_options: true})
      assert OptionsQuery.search?(%{searchable_options: true})
      refute OptionsQuery.search?(%{searchable_options: false})
      refute OptionsQuery.search?(%{})
      # The default of the field when searchable_options is not set.
      assert OptionsQuery.search?(%{}, true)
      refute OptionsQuery.search?(%{searchable_options: false}, true)
    end
  end

  describe "validate_search!/3" do
    test "refuses a query_limit without server search" do
      field = {:user, []}

      assert OptionsQuery.validate_search!([server_search: true, query_limit: 5], field, Live) ==
               [server_search: true, query_limit: 5]

      assert OptionsQuery.validate_search!([server_search: false], field, Live) == [server_search: false]

      assert_raise RuntimeError, ~r/field "user" in "Elixir.Live".*`query_limit` only applies/s, fn ->
        OptionsQuery.validate_search!([server_search: false, query_limit: 5], field, Live)
      end
    end
  end

  describe "count/1" do
    test "counts all options" do
      %{options_query: fn query, _assigns -> where(query, [user], user.id > 1) end} |> assigns() |> OptionsQuery.count()

      assert_received {:aggregate, %Ecto.SubQuery{query: %Ecto.Query{wheres: [_where], limit: nil}}}
    end
  end

  describe "same_value?/2" do
    test "compares the submitted value with the stored one in its string form" do
      assert OptionsQuery.same_value?(1, "1")
      assert OptionsQuery.same_value?(1, 1)
      refute OptionsQuery.same_value?(1, "01")
      refute OptionsQuery.same_value?(nil, "")
      # A crafted client can submit any params.
      refute OptionsQuery.same_value?(1, %{"id" => "1"})
      refute OptionsQuery.same_value?(1, ["1"])
    end
  end

  describe "key/1" do
    test "changes only with the options" do
      options_query = fn query, assigns -> where(query, [user], user.id > ^assigns.min_id) end
      assigns = %{options_query: options_query} |> assigns() |> Map.put(:min_id, 1)

      assert OptionsQuery.key(assigns) == assigns |> Map.put(:search_input, "ann") |> OptionsQuery.key()
      refute OptionsQuery.key(assigns) == assigns |> Map.put(:min_id, 2) |> OptionsQuery.key()
    end
  end

  # The assigns of the component of a field with the given options.
  defp assigns(field_options \\ %{}, name \\ :user) do
    field_options = Map.merge(%{module: Backpex.Fields.BelongsTo, display_field: :name}, field_options)

    %{field: {name, field_options}, field_options: field_options, live_resource: PostLive}
  end
end
