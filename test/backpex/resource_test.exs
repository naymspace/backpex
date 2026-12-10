defmodule Backpex.ResourceTest do
  use ExUnit.Case, async: true

  alias Backpex.Resource
  alias Backpex.Test.LiveResources
  alias Backpex.Test.LiveResources.AllowAll
  alias Backpex.Test.LiveResources.DenyAll
  alias Backpex.Test.LiveResources.NoAdmins
  alias Backpex.Test.LiveResources.OnlyCustomKey
  alias Backpex.Test.LiveResources.Recording
  alias Backpex.Test.LiveResources.TenantScoped
  alias Phoenix.LiveView.Socket

  setup do
    start_supervised!({Phoenix.PubSub, name: LiveResources.pubsub_server()})
    :ok = Phoenix.PubSub.subscribe(LiveResources.pubsub_server(), LiveResources.pubsub_topic())

    %{assigns: %{some: :assign}, item: %{id: 1}, fields: []}
  end

  describe "insert/6" do
    test "authorizes :new with a nil item before building the changeset", %{assigns: assigns, item: item, fields: f} do
      assert {:ok, ^item} = Resource.insert(item, %{}, f, assigns, Recording)

      assert_received {:can?, :new, nil}
    end

    test "raises before change/6 when not authorized", %{assigns: assigns, item: item, fields: f} do
      assert_raise Backpex.ForbiddenError, fn ->
        Resource.insert(item, %{}, f, assigns, DenyAll)
      end

      refute_received {:adapter, :change, _opts}
      refute_received {:adapter, :insert, _item, _attrs}
    end

    test "broadcasts on success", %{assigns: assigns, item: item, fields: f} do
      assert {:ok, ^item} = Resource.insert(item, %{}, f, assigns, AllowAll)

      assert_received {"created", ^item}
      assert_received {"backpex:created", ^item}
    end

    test "honors :authorization_action", %{assigns: assigns, item: item, fields: f} do
      assert_raise Backpex.ForbiddenError, fn ->
        Resource.insert(item, %{}, f, assigns, OnlyCustomKey)
      end

      assert {:ok, ^item} =
               Resource.insert(item, %{}, f, assigns, OnlyCustomKey, authorization_action: :custom_key)
    end

    test "honors authorize?: false", %{assigns: assigns, item: item, fields: f} do
      assert {:ok, ^item} = Resource.insert(item, %{}, f, assigns, DenyAll, authorize?: false)

      assert_received {:adapter, :insert, ^item, _attrs}
    end

    test "does not leak authorization options into change/6", %{assigns: assigns, item: item, fields: f} do
      opts = [authorization_action: :custom_key, authorize?: true, assocs: [tags: []]]

      assert {:ok, ^item} = Resource.insert(item, %{}, f, assigns, OnlyCustomKey, opts)

      assert_received {:adapter, :change, change_opts}
      refute Keyword.has_key?(change_opts, :authorization_action)
      refute Keyword.has_key?(change_opts, :authorize?)
      assert Keyword.get(change_opts, :assocs) == [tags: []]
      assert Keyword.get(change_opts, :action) == :insert
    end

    test "raises when :authorize? is not a boolean", %{assigns: assigns, item: item, fields: f} do
      assert_raise ArgumentError, fn ->
        Resource.insert(item, %{}, f, assigns, AllowAll, authorize?: :nope)
      end
    end

    test "raises when :authorization_action is nil and never reaches the adapter", %{
      assigns: assigns,
      item: item,
      fields: f
    } do
      # `Keyword.pop/3` hands back an explicitly passed `nil` instead of the default, and `nil` is
      # an atom — so without validation this would check `can?(assigns, nil, item)`, which a
      # permissive catch-all clause happily authorizes.
      assert_raise ArgumentError, ~r/:authorization_action/, fn ->
        Resource.insert(item, %{}, f, assigns, DenyAll, authorization_action: nil)
      end

      refute_received {:adapter, :change, _opts}
      refute_received {:adapter, :insert, _item, _attrs}
    end

    test "raises when :authorization_action is not an atom", %{assigns: assigns, item: item, fields: f} do
      assert_raise ArgumentError, ~r/:authorization_action/, fn ->
        Resource.insert(item, %{}, f, assigns, AllowAll, authorization_action: "custom_key")
      end
    end

    test "inserts the change :before_save_fun returns", %{assigns: assigns, item: item, fields: f} do
      opts = [before_save_fun: &put_attr(&1, :extra, true), assocs: [tags: []]]

      assert {:ok, ^item} = Resource.insert(item, %{title: "Title"}, f, assigns, AllowAll, opts)

      assert_received {:before_save, {:changeset, ^item, %{title: "Title"}}}
      assert_received {:adapter, :insert, ^item, %{title: "Title", extra: true}}
      assert_received {:adapter, :change, change_opts}
      refute Keyword.has_key?(change_opts, :before_save_fun)
    end

    test "does not call :before_save_fun when not authorized", %{assigns: assigns, item: item, fields: f} do
      assert_raise Backpex.ForbiddenError, fn ->
        Resource.insert(item, %{}, f, assigns, DenyAll, before_save_fun: &put_attr(&1, :extra, true))
      end

      refute_received {:before_save, _change}
    end
  end

  describe "update/6" do
    test "authorizes :edit with the item", %{assigns: assigns, item: item, fields: f} do
      assert {:ok, ^item} = Resource.update(item, %{}, f, assigns, Recording)

      assert_received {:can?, :edit, ^item}
    end

    test "raises before change/6 when not authorized", %{assigns: assigns, item: item, fields: f} do
      assert_raise Backpex.ForbiddenError, fn ->
        Resource.update(item, %{}, f, assigns, DenyAll)
      end

      refute_received {:adapter, :change, _opts}
      refute_received {:adapter, :update, _item, _attrs}
    end

    test "broadcasts on success", %{assigns: assigns, item: item, fields: f} do
      assert {:ok, ^item} = Resource.update(item, %{}, f, assigns, AllowAll)

      assert_received {"updated", ^item}
      assert_received {"backpex:updated", ^item}
    end

    test "honors :authorization_action and authorize?: false", %{assigns: assigns, item: item, fields: f} do
      assert {:ok, ^item} =
               Resource.update(item, %{}, f, assigns, OnlyCustomKey, authorization_action: :custom_key)

      assert {:ok, ^item} = Resource.update(item, %{}, f, assigns, DenyAll, authorize?: false)
    end

    test "updates the change :before_save_fun returns", %{assigns: assigns, item: item, fields: f} do
      opts = [before_save_fun: &put_attr(&1, :extra, true)]

      assert {:ok, ^item} = Resource.update(item, %{title: "Title"}, f, assigns, AllowAll, opts)

      assert_received {:before_save, {:changeset, ^item, %{title: "Title"}}}
      assert_received {:adapter, :update, ^item, %{title: "Title", extra: true}}
    end

    test "does not call :before_save_fun when not authorized", %{assigns: assigns, item: item, fields: f} do
      assert_raise Backpex.ForbiddenError, fn ->
        Resource.update(item, %{}, f, assigns, DenyAll, before_save_fun: &put_attr(&1, :extra, true))
      end

      refute_received {:before_save, _change}
    end
  end

  describe "broadcast topics" do
    setup do
      :ok = Phoenix.PubSub.unsubscribe(LiveResources.pubsub_server(), LiveResources.pubsub_topic())

      %{listeners: listen([LiveResources.pubsub_topic(), "tenant:a", "tenant:b", "tenant:c"])}
    end

    test "insert/6 broadcasts on the topics of the created item only", %{assigns: assigns, fields: f} = context do
      item = %{id: 1, tenant: "a"}

      assert {:ok, ^item} = Resource.insert(item, %{}, f, assigns, TenantScoped)

      sync(context.listeners)
      assert_received {"tenant:a", {"created", ^item}}
      assert_received {"tenant:a", {"backpex:created", ^item}}
      refute_received {_topic, {_event, _item}}
    end

    test "insert/6 broadcasts on every topic of an item with several", %{assigns: assigns, fields: f} = context do
      item = %{id: 1, tenants: ["a", "c"]}

      assert {:ok, ^item} = Resource.insert(item, %{}, f, assigns, TenantScoped)

      sync(context.listeners)

      for topic <- ["tenant:a", "tenant:c"] do
        assert_received {^topic, {"created", ^item}}
        assert_received {^topic, {"backpex:created", ^item}}
      end

      refute_received {_topic, {_event, _item}}
    end

    test "update/6 broadcasts once on the topics of an item that keeps them",
         %{assigns: assigns, fields: f} = context do
      item = %{id: 1, tenant: "a"}

      assert {:ok, updated} = Resource.update(item, %{title: "New"}, f, assigns, TenantScoped)

      sync(context.listeners)
      assert_received {"tenant:a", {"updated", ^updated}}
      assert_received {"tenant:a", {"backpex:updated", ^updated}}
      refute_received {_topic, {_event, _item}}
    end

    test "update/6 broadcasts once on the topics of the item before and after the update",
         %{assigns: assigns, fields: f} = context do
      item = %{id: 1, tenant: "a"}

      assert {:ok, %{tenant: "b"} = updated} = Resource.update(item, %{tenant: "b"}, f, assigns, TenantScoped)

      sync(context.listeners)

      for topic <- ["tenant:a", "tenant:b"] do
        assert_received {^topic, {"updated", ^updated}}
        assert_received {^topic, {"backpex:updated", ^updated}}
      end

      refute_received {_topic, {_event, _item}}
    end

    test "delete_all/4 broadcasts on the topics of each deleted item", %{assigns: assigns} = context do
      item_a = %{id: 1, tenant: "a"}
      item_b = %{id: 2, tenant: "b"}

      assert {:ok, _items} = Resource.delete_all([item_a, item_b], assigns, TenantScoped)

      sync(context.listeners)

      for {topic, item} <- [{"tenant:a", item_a}, {"tenant:b", item_b}] do
        assert_received {^topic, {"deleted", ^item}}
        assert_received {^topic, {"backpex:deleted", ^item}}
      end

      refute_received {_topic, {_event, _item}}
    end

    # The adapter's `update_all` returns no rows, so the items keep their topics from before the update.
    test "update_all/5 broadcasts on the topics of the items as passed in", %{assigns: assigns} = context do
      item = %{id: 1, tenant: "a"}

      assert {:ok, [^item]} = Resource.update_all([item], [set: [tenant: "b"]], assigns, TenantScoped)

      sync(context.listeners)
      assert_received {"tenant:a", {"updated", ^item}}
      assert_received {"tenant:a", {"backpex:updated", ^item}}
      refute_received {_topic, {_event, _item}}
    end
  end

  describe "reload/4" do
    test "returns the current records, in the order they were given", %{fields: f} do
      fresh = [%{id: 1, role: :admin}, %{id: 2, role: :user}]
      assigns = %{stub_records: Map.new(fresh, &{&1.id, &1})}

      stale = [%{id: 1, role: :user}, %{id: 2, role: :user}]

      assert Resource.reload(stale, f, assigns, AllowAll) == fresh
    end

    test "keeps a vanished record as nil in its position", %{fields: f} do
      assigns = %{stub_records: %{2 => %{id: 2, role: :user}}}

      items = [%{id: 1, role: :user}, %{id: 2, role: :user}, %{id: 3, role: :user}]

      assert Resource.reload(items, f, assigns, AllowAll) == [nil, %{id: 2, role: :user}, nil]
    end

    test "a nil entry stays nil and is not looked up", %{fields: f} do
      assigns = %{stub_records: %{}}

      assert Resource.reload([nil], f, assigns, AllowAll) == [nil]

      refute_received {:adapter, :get, _primary_value}
    end

    test "reads by primary value, not by identity", %{fields: f} do
      assigns = %{stub_records: %{7 => %{id: 7}}}

      assert Resource.reload([%{id: 7, stale: true}], f, assigns, AllowAll) == [%{id: 7}]

      assert_received {:adapter, :get, 7}
    end

    test "is a read and never authorizes", %{fields: f} do
      assigns = %{stub_records: %{1 => %{id: 1}}}

      assert Resource.reload([%{id: 1}], f, assigns, DenyAll) == [%{id: 1}]
    end

    test "does not touch the adapter for an empty list", %{fields: f} do
      assert Resource.reload([], f, %{}, AllowAll) == []

      refute_received {:adapter, :get, _primary_value}
    end
  end

  describe "delete_all/4" do
    test "authorizes :delete per item", %{assigns: assigns} do
      items = [%{id: 1}, %{id: 2}]

      assert {:ok, ^items} = Resource.delete_all(items, assigns, Recording)

      assert_received {:can?, :delete, %{id: 1}}
      assert_received {:can?, :delete, %{id: 2}}
    end

    test "raises for the whole call when a single item is unauthorized", %{assigns: assigns} do
      items = [%{id: 1, role: :user}, %{id: 2, role: :admin}]

      assert_raise Backpex.ForbiddenError, fn ->
        Resource.delete_all(items, assigns, NoAdmins)
      end

      refute_received {:adapter, :delete_all, _items}
    end

    test "raises NoResultsError when the list contains nil", %{assigns: assigns} do
      assert_raise Backpex.NoResultsError, fn ->
        Resource.delete_all([%{id: 1}, nil], assigns, AllowAll)
      end

      refute_received {:adapter, :delete_all, _items}
    end

    test "raises when :authorization_action is nil and never reaches the adapter", %{assigns: assigns} do
      assert_raise ArgumentError, ~r/:authorization_action/, fn ->
        Resource.delete_all([%{id: 1}], assigns, DenyAll, authorization_action: nil)
      end

      refute_received {:adapter, :delete_all, _items}
    end

    test "passes an empty list vacuously", %{assigns: assigns} do
      assert {:ok, []} = Resource.delete_all([], assigns, DenyAll)

      assert_received {:adapter, :delete_all, []}
    end

    test "honors :authorization_action and authorize?: false", %{assigns: assigns} do
      items = [%{id: 1}]

      assert {:ok, ^items} = Resource.delete_all(items, assigns, OnlyCustomKey, authorization_action: :custom_key)
      assert {:ok, ^items} = Resource.delete_all(items, assigns, DenyAll, authorize?: false)
    end

    test "broadcasts a deleted event per item", %{assigns: assigns} do
      item = %{id: 1}

      assert {:ok, _items} = Resource.delete_all([item], assigns, AllowAll)

      assert_received {"deleted", ^item}
      assert_received {"backpex:deleted", ^item}
    end

    test "does not answer the pre-0.21 delete_all/2 signature" do
      # The arguments go through a variable so the compiler's type checker does not flag the
      # intentionally wrong call — what is under test is the runtime behavior.
      args = [[%{id: 1}], AllowAll]

      assert_raise UndefinedFunctionError, fn ->
        apply(Resource, :delete_all, args)
      end
    end

    test "refuses a socket where assigns are expected" do
      # Passing the socket instead of its assigns would authorize against the wrong context. The
      # `is_map/1` + `not is_struct/1` guard makes that a hard error rather than a silent mismatch.
      args = [[%{id: 1}], %Socket{}, DenyAll]

      assert_raise FunctionClauseError, fn ->
        apply(Resource, :delete_all, args)
      end

      refute_received {:adapter, :delete_all, _items}
    end
  end

  describe "update_all/5" do
    test "authorizes :edit per item", %{assigns: assigns} do
      items = [%{id: 1}, %{id: 2}]

      assert {:ok, ^items} = Resource.update_all(items, [set: [x: 1]], assigns, Recording)

      assert_received {:can?, :edit, %{id: 1}}
      assert_received {:can?, :edit, %{id: 2}}
    end

    test "raises for the whole call when a single item is unauthorized", %{assigns: assigns} do
      items = [%{id: 1, role: :user}, %{id: 2, role: :admin}]

      assert_raise Backpex.ForbiddenError, fn ->
        Resource.update_all(items, [set: [x: 1]], assigns, NoAdmins)
      end

      refute_received {:adapter, :update_all, _items, _updates}
    end

    test "raises NoResultsError when the list contains nil", %{assigns: assigns} do
      assert_raise Backpex.NoResultsError, fn ->
        Resource.update_all([%{id: 1}, nil], [set: [x: 1]], assigns, AllowAll)
      end

      refute_received {:adapter, :update_all, _items, _updates}
    end

    test "passes an empty list vacuously", %{assigns: assigns} do
      assert {:ok, []} = Resource.update_all([], [set: [x: 1]], assigns, DenyAll)
    end

    test "broadcasts the default event", %{assigns: assigns} do
      item = %{id: 1}

      assert {:ok, _items} = Resource.update_all([item], [set: [x: 1]], assigns, AllowAll)

      assert_received {"updated", ^item}
      assert_received {"backpex:updated", ^item}
    end

    test "honors :event_name", %{assigns: assigns} do
      item = %{id: 1}

      assert {:ok, _items} = Resource.update_all([item], [set: [x: 1]], assigns, AllowAll, event_name: "deleted")

      assert_received {"deleted", ^item}
      assert_received {"backpex:deleted", ^item}
    end

    test "honors :authorization_action and authorize?: false", %{assigns: assigns} do
      items = [%{id: 1}]

      assert {:ok, ^items} =
               Resource.update_all(items, [set: [x: 1]], assigns, OnlyCustomKey, authorization_action: :custom_key)

      assert {:ok, ^items} = Resource.update_all(items, [set: [x: 1]], assigns, DenyAll, authorize?: false)
    end

    test "does not answer the pre-0.21 update_all/3 signature" do
      # The old head had `event_name \\ "updated"`, so it defined an arity-3 function too.
      args = [[%{id: 1}], [set: [x: 1]], AllowAll]

      assert_raise UndefinedFunctionError, fn ->
        apply(Resource, :update_all, args)
      end
    end

    test "raises FunctionClauseError for the pre-0.21 update_all/4 signature", %{assigns: _assigns} do
      # `update_all(items, updates, "deleted", MyLive)` has the same arity as the new
      # `update_all(items, updates, assigns, live_resource)`. The `is_map(assigns)` guard makes the
      # old call fail loudly instead of silently authorizing against a string.
      args = [[%{id: 1}], [set: [x: 1]], "deleted", AllowAll]

      assert_raise FunctionClauseError, fn ->
        apply(Resource, :update_all, args)
      end
    end
  end

  # Starts a process per topic that subscribes to it and forwards each message to the test as `{topic, message}`, so a
  # test can tell which topics a broadcast reached.
  defp listen(topics) do
    test_pid = self()

    for topic <- topics do
      {:ok, pid} =
        Task.start_link(fn ->
          :ok = Phoenix.PubSub.subscribe(LiveResources.pubsub_server(), topic)
          send(test_pid, {:listening, topic})
          forward(test_pid, topic)
        end)

      assert_receive {:listening, ^topic}
      pid
    end
  end

  defp forward(test_pid, topic) do
    receive do
      {:sync, ref} -> send(test_pid, {:synced, ref})
      message -> send(test_pid, {topic, message})
    end

    forward(test_pid, topic)
  end

  # A broadcast from the test process reaches each listener before a later message of the test process does, so once
  # every listener answered, all forwarded messages are in the mailbox and `refute_received/1` needs no timeout.
  defp sync(listeners) do
    for pid <- listeners do
      ref = make_ref()
      send(pid, {:sync, ref})
      assert_receive {:synced, ^ref}
    end
  end

  # Puts an attribute into a change of `Backpex.Test.StubAdapter`.
  defp put_attr({:changeset, item, attrs} = change, key, value) do
    send(self(), {:before_save, change})

    {:changeset, item, Map.put(attrs, key, value)}
  end
end
