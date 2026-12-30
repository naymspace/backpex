defmodule Backpex.LiveResource.IndexTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias Backpex.LiveResource.Index
  alias Backpex.Metrics.Value
  alias Backpex.Test.StubAdapter
  alias Phoenix.LiveView.Socket

  defmodule FailingAdapter do
    @moduledoc false
    defdelegate supports?(live_resource, feature), to: StubAdapter
    defdelegate read(query), to: StubAdapter
    defdelegate describe(path, live_resource), to: StubAdapter

    def change(item, attrs, _fields, _assigns, _live_resource, _opts), do: {:changeset, item, attrs}

    def update({:changeset, item, attrs}, _live_resource) do
      send(self(), {:adapter, :update, item, attrs})
      {:error, :invalid}
    end
  end

  defmodule InlineEditLive do
    @moduledoc false
    def config(:adapter), do: StubAdapter
    def config(:primary_key), do: :id
    def pubsub, do: [server: Backpex.LiveResource.IndexTest.PubSub, topic: "index_test"]
    def broadcast_topics(_item), do: ["index_test"]
    def metrics, do: []

    def can?(assigns, action, _item) do
      send(self(), {:can?, action, assigns})
      true
    end

    # Refuses the title "Refused", like a hook that adds an error to the changeset.
    def on_item_updating(socket, {:changeset, item, attrs}) do
      send(self(), {:on_item_updating, socket, item})
      {:changeset, item, Map.merge(attrs, %{edited_inline: true, refused?: attrs[:title] == "Refused"})}
    end

    def on_item_updated(socket, item) do
      send(self(), {:on_item_updated, socket, item})
      socket
    end
  end

  defmodule FailingInlineEditLive do
    @moduledoc false
    def config(:adapter), do: Backpex.LiveResource.IndexTest.FailingAdapter
    def config(:primary_key), do: :id
    def can?(_assigns, _action, _item), do: true
    def on_item_updating(_socket, change), do: change
  end

  defmodule DenyEditLive do
    @moduledoc false
    def config(:adapter), do: StubAdapter
    def config(:primary_key), do: :id
    def can?(_assigns, :edit, _item), do: false
    def can?(_assigns, _action, _item), do: true
  end

  defmodule DataMetric do
    @moduledoc false
    def data(metric, query, assigns) do
      send(self(), {:metric_data, metric, query, assigns})
      {:balance, assigns.filter_values}
    end
  end

  defmodule MetricsLive do
    @moduledoc false
    def config(:adapter), do: StubAdapter
    def config(:persist), do: []
    def adapter_config(:schema), do: nil
    def filters(_assigns), do: []
    def metrics, do: [balance: %{module: Backpex.LiveResource.IndexTest.DataMetric, label: "Balance"}]
  end

  defmodule MetricWithoutLabelLive do
    @moduledoc false
    def config(:persist), do: []
    def adapter_config(:schema), do: nil
    def filters(_assigns), do: []
    def metrics, do: [total: %{module: Value, aggregate: :count}]
  end

  defmodule MetricWithoutAggregateLive do
    @moduledoc false
    def config(:persist), do: []
    def adapter_config(:schema), do: nil
    def filters(_assigns), do: []
    def metrics, do: [total: %{module: Value, label: "Total"}]
  end

  defmodule LegacyField do
    @moduledoc false
    def render_index_form(_assigns), do: nil
  end

  defmodule RefusingField do
    @moduledoc false
    def index_editable_change(_field, _value, _assigns), do: :error
  end

  @fields [
    title: %{module: Backpex.Fields.Text, label: "Title", index_editable: true},
    body: %{module: Backpex.Fields.Text, label: "Body"},
    legacy: %{module: LegacyField, label: "Legacy", index_editable: true},
    refusing: %{module: RefusingField, label: "Refusing", index_editable: true},
    flag: %{module: Backpex.Fields.Boolean, label: "Flag", index_editable: &__MODULE__.flaggable/1},
    code: %{module: Backpex.Fields.Text, label: "Code", index_editable: true, readonly: true},
    note: %{module: Backpex.Fields.Text, label: "Note", index_editable: true, readonly: &__MODULE__.locked/1}
  ]

  def flaggable(%{item: item}), do: if(Map.get(item, :flaggable), do: :yes)

  def locked(%{item: item}), do: Map.get(item, :locked)

  setup do
    start_supervised!({Phoenix.PubSub, name: __MODULE__.PubSub})
    :ok
  end

  describe "handle_event/3 with an inline edit" do
    test "saves the change to the current item with all assigns of the LiveView and shows the saved item" do
      listed_item = %{id: 1, title: "Listed"}
      item = %{id: 1, title: "Current"}
      other_edit = {{:title, 2}, %{value: "", valid: false}}

      socket =
        socket(InlineEditLive, listed_item, %{
          stub_records: %{1 => item},
          index_edits: Map.new([{{:title, 1}, %{value: "", valid: false}}, other_edit])
        })

      assert {:noreply, socket} = Index.handle_event("index-edit", params("title", "1", "After"), socket)

      assert_received {:can?, :edit, %{current_user: :user, name: :title, item: ^item}}
      assert_received {:on_item_updating, %Socket{}, ^item}
      assert_received {:adapter, :update, ^item, %{title: "After", edited_inline: true}}
      assert_received {:on_item_updated, %Socket{}, ^item}
      assert socket.assigns.items == [item]
      assert socket.assigns.index_edits == Map.new([other_edit])
    end

    test "keeps the value of an edit that is not saved as invalid until the item is saved" do
      item = %{id: 1, title: "Before"}
      socket = socket(FailingInlineEditLive, item)

      assert {:noreply, socket} = Index.handle_event("index-edit", params("title", "1", ""), socket)

      assert socket.assigns.items == [item]
      assert socket.assigns.index_edits == %{{:title, 1} => %{value: "", valid: false}}
    end

    test "keeps the value of an edit that on_item_updating/2 refuses as invalid" do
      item = %{id: 1, title: "Before"}
      socket = socket(InlineEditLive, item)

      assert {:noreply, socket} = Index.handle_event("index-edit", params("title", "1", "Refused"), socket)

      assert_received {:adapter, :update, ^item, %{title: "Refused", refused?: true}}
      refute_received {:on_item_updated, _socket, _item}
      assert socket.assigns.items == [item]
      assert socket.assigns.index_edits == %{{:title, 1} => %{value: "Refused", valid: false}}
    end

    test "saves nothing for an unknown field or an item that is not on the page" do
      socket = socket(InlineEditLive, %{id: 1, title: "Before"})

      assert {:noreply, ^socket} = Index.handle_event("index-edit", params("title", "2", "After"), socket)
      assert {:noreply, ^socket} = Index.handle_event("index-edit", params("unknown", "1", "After"), socket)

      refute_received {:adapter, :update, _item, _change}
    end

    test "marks the edit of a field that is not index editable as invalid" do
      socket = socket(InlineEditLive, %{id: 1, title: "Before"})

      assert_not_saved(socket, "body")
    end

    test "saves nil for a form without a value" do
      item = %{id: 1, title: "Before"}
      socket = socket(InlineEditLive, item, %{stub_records: %{1 => item}})
      params = "title" |> params("1", nil) |> Map.delete("index_form")

      assert {:noreply, _socket} = Index.handle_event("index-edit", params, socket)
      assert_received {:adapter, :update, ^item, %{title: nil}}
    end

    test "ignores an inline edit without a field or an item" do
      socket = socket(InlineEditLive, %{id: 1, title: "Before"})

      assert {:noreply, ^socket} = Index.handle_event("index-edit", %{"index_form" => %{"value" => "After"}}, socket)
      assert {:noreply, ^socket} = Index.handle_event("index-edit", %{"index_edit" => %{"field" => "title"}}, socket)

      refute_received {:adapter, :update, _item, _change}
    end

    test "marks the edit of a field that does not implement index_editable_change/3 as invalid and logs a warning" do
      socket = socket(InlineEditLive, %{id: 1, legacy: "Before"})

      assert capture_log(fn -> assert_not_saved(socket, "legacy") end) =~
               "LegacyField does not implement Backpex.Field.index_editable_change/3"
    end

    test "marks the edit of a field whose index_editable_change/3 refuses the value as invalid" do
      socket = socket(InlineEditLive, %{id: 1, refusing: "Before"})

      assert_not_saved(socket, "refusing")
    end

    test "marks the edit of a readonly field as invalid" do
      socket = socket(InlineEditLive, %{id: 1, title: "Before", locked: true})

      assert_not_saved(socket, "code")
      assert_not_saved(socket, "note")
    end

    test "evaluates readonly with the current item" do
      socket = socket(InlineEditLive, %{id: 1, note: "Before"}, %{stub_records: %{1 => %{id: 1, locked: true}}})

      assert_not_saved(socket, "note")
    end

    test "marks the edit of an item the user may not edit as invalid" do
      socket = socket(DenyEditLive, %{id: 1, title: "Before"})

      assert_not_saved(socket, "title")
    end

    test "marks the edit of an item that no longer exists as invalid" do
      socket = socket(InlineEditLive, %{id: 1, title: "Before"}, %{stub_records: %{}})

      assert_not_saved(socket, "title")
    end

    test "marks the edit as invalid while a resource action is open" do
      socket = socket(InlineEditLive, %{id: 1, title: "Before"}, %{live_action: :resource_action})

      assert_not_saved(socket, "title")
    end

    test "saves a field whose readonly function returns nil" do
      item = %{id: 1, note: "Before"}
      socket = socket(InlineEditLive, item)

      assert {:noreply, _socket} = Index.handle_event("index-edit", params("note", "1", "After"), socket)

      assert_received {:adapter, :update, ^item, %{note: "After"}}
    end

    test "saves a field whose index_editable function returns a truthy value" do
      item = %{id: 1, flag: false, flaggable: true}
      socket = socket(InlineEditLive, item)

      assert {:noreply, _socket} = Index.handle_event("index-edit", params("flag", "1", "true"), socket)
      assert_received {:adapter, :update, ^item, %{flag: "true"}}

      socket = socket(InlineEditLive, %{item | flaggable: false})

      assert_not_saved(socket, "flag", "true")
    end

    test "passes the field, its options and its value to the index_editable function like the field component" do
      item = %{id: 1, title: "Before"}
      index_editable = fn assigns -> send(self(), {:index_editable, assigns}) && true end
      fields = [title: %{module: Backpex.Fields.Text, label: "Title", index_editable: index_editable}]
      socket = socket(InlineEditLive, item, %{fields: fields})

      assert {:noreply, _socket} = Index.handle_event("index-edit", params("title", "1", "After"), socket)

      assert_received {:index_editable,
                       %{name: :title, item: ^item, value: "Before", field: {:title, %{label: "Title"}}} = assigns}

      assert %{label: "Title"} = assigns.field_options
    end
  end

  defmodule VisibleFilter do
    @moduledoc false
    def can?(assigns), do: Map.get(assigns, :show_filter, false)
  end

  defmodule UpdatedMetricsLive do
    @moduledoc false
    def config(:adapter), do: StubAdapter
    def config(:primary_key), do: :id
    def config(:persist), do: []
    def adapter_config(:schema), do: nil
    def filters(_assigns), do: []
    def metrics, do: [balance: %{module: Backpex.LiveResource.IndexTest.DataMetric, label: "Balance"}]
  end

  describe "handle_info/2 with an updated item" do
    test "shows the updated item on the page and gets the data of the metrics again" do
      item = %{id: 1, title: "Before"}
      updated_item = %{id: 1, title: "After"}

      socket =
        socket(UpdatedMetricsLive, item, %{
          stub_records: %{1 => updated_item},
          metric_visibility: %{},
          metrics: [],
          query_options: %{},
          filter_values: %{status: ["open"]}
        })

      assert {:noreply, %{assigns: assigns}} = Index.handle_info({"backpex:updated", updated_item}, socket)

      assert assigns.items == [updated_item]
      assert [balance: %{data: {:balance, %{status: ["open"]}}}] = assigns.metrics
      assert_received {:metric_data, %{label: "Balance"}, %Backpex.Query{}, _assigns}
    end
  end

  defmodule FilterLive do
    @moduledoc false
    def filters(_assigns), do: [published: %{module: VisibleFilter, label: "Published"}]
  end

  describe "assign_active_filters/1" do
    test "evaluates the filters with the assigns of the render" do
      assigns = %{__changed__: %{}, live_resource: FilterLive, filters: [], show_filter: true}

      assert %{filters: [published: %{module: VisibleFilter, label: "Published"}], __changed__: changed} =
               Index.assign_active_filters(assigns)

      assert Map.has_key?(changed, :filters)
    end

    test "keeps the filters unchanged when they are the same" do
      filters = [published: %{module: VisibleFilter, label: "Published"}]
      assigns = %{__changed__: %{}, live_resource: FilterLive, filters: filters, show_filter: true}

      assert %{filters: ^filters, __changed__: changed} = Index.assign_active_filters(assigns)
      refute Map.has_key?(changed, :filters)
    end
  end

  defmodule Tag do
    @moduledoc false
    use Ecto.Schema

    embedded_schema do
      field :post_id, :integer
    end
  end

  defmodule TaggedPost do
    @moduledoc false
    use Ecto.Schema

    embedded_schema do
      has_many :tags, Backpex.LiveResource.IndexTest.Tag, foreign_key: :post_id
    end
  end

  defmodule TaggedPostLive do
    @moduledoc false
    def config(:adapter), do: Backpex.Adapters.Ecto
  end

  describe "handle_info/2 with an association of a form in a modal" do
    test "puts it into the changeset and keeps it for the next changeset" do
      changeset = Ecto.Changeset.change(%TaggedPost{id: 1, tags: []})
      socket = socket(TaggedPostLive, %{id: 1}, %{changeset: changeset, assocs: [other: []]})

      assert {:noreply, %{assigns: assigns}} = Index.handle_info({:put_assoc, {:tags, [%{post_id: 1}]}}, socket)

      assert [%Ecto.Changeset{action: :insert}] = assigns.changeset.changes.tags
      assert Enum.sort(assigns.assocs) == [other: [], tags: [%{post_id: 1}]]
    end

    test "ignores it without an open modal" do
      socket = socket(TaggedPostLive, %{id: 1}, %{changeset: nil})

      assert Index.handle_info({:put_assoc, {:tags, []}}, socket) == {:noreply, socket}
    end
  end

  describe "handle_event/3 toggling metrics" do
    test "gets the data of a metric that implements data/3 from the query and the assigns" do
      socket =
        socket(MetricsLive, %{id: 1}, %{
          metric_visibility: %{to_string(MetricsLive) => false},
          query_options: %{},
          filter_values: %{status: ["open"]}
        })

      assert {:noreply, %{assigns: assigns}} = Index.handle_event("toggle_metrics", %{}, socket)

      assert [balance: %{data: {:balance, %{status: ["open"]}}}] = assigns.metrics
      assert_received {:metric_data, %{label: "Balance"}, %Backpex.Query{resource: MetricsLive}, %{current_user: :user}}
    end

    test "leaves out the data while the metrics are hidden" do
      socket =
        socket(MetricsLive, %{id: 1}, %{metric_visibility: %{}, query_options: %{}, filter_values: %{}})

      assert {:noreply, %{assigns: assigns}} = Index.handle_event("toggle_metrics", %{}, socket)

      assert [balance: metric] = assigns.metrics
      refute Map.has_key?(metric, :data)
      refute_received {:metric_data, _metric, _query, _assigns}
    end
  end

  describe "handle_event/3 toggling metrics with an invalid metric" do
    for {live_resource, key} <- [{MetricWithoutLabelLive, :label}, {MetricWithoutAggregateLive, :aggregate}] do
      test "raises a configuration error for a value metric without #{inspect(key)}" do
        live_resource = unquote(live_resource)

        # The metrics get hidden, so their data is not loaded: the configuration is validated either way.
        socket = socket(live_resource, %{id: 1}, %{metric_visibility: %{}, query_options: %{}, filter_values: %{}})

        message =
          Regex.escape("""
          Configuration error for metric "total" in "#{live_resource}".

          required #{inspect(unquote(key))} option not found\
          """)

        assert_raise ArgumentError, ~r/\A#{message}/, fn ->
          Index.handle_event("toggle_metrics", %{}, socket)
        end
      end
    end
  end

  defp assert_not_saved(socket, field, value \\ "After") do
    assert {:noreply, %{assigns: assigns}} = Index.handle_event("index-edit", params(field, "1", value), socket)

    assert assigns.index_edits == %{{String.to_existing_atom(field), 1} => %{value: value, valid: false}}
    refute_received {:adapter, :update, _item, _change}
  end

  defp params(field, item_id, value),
    do: %{"index_edit" => %{"field" => field, "item" => item_id}, "index_form" => %{"value" => value}}

  defp socket(live_resource, item, assigns \\ %{}) do
    %Socket{
      assigns:
        Map.merge(
          %{
            __changed__: %{},
            live_resource: live_resource,
            live_action: :index,
            fields: @fields,
            items: [item],
            selected_items: [],
            row_action_items: nil,
            index_edits: %{},
            current_user: :user,
            stub_records: %{item.id => item}
          },
          assigns
        )
    }
  end
end
