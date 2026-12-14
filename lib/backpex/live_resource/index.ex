defmodule Backpex.LiveResource.Index do
  @moduledoc false
  use BackpexWeb, :html

  import Phoenix.Component

  alias Backpex.Adapters.Ecto, as: EctoAdapter
  alias Backpex.Authorization
  alias Backpex.FilterValidation
  alias Backpex.ItemAction
  alias Backpex.LiveResource
  alias Backpex.PaginationValidation
  alias Backpex.Preferences
  alias Backpex.Preferences.Keys, as: PreferenceKeys
  alias Backpex.Preferences.LiveView, as: PreferenceLiveView
  alias Backpex.Resource
  alias Backpex.Router
  alias Phoenix.LiveView

  require Backpex
  require Logger

  def mount(params, session, socket, live_resource) do
    socket =
      socket
      |> assign(:live_resource, live_resource)
      |> LiveResource.maybe_subscribe_to_pubsub(live_resource)
      |> assign(:panels, LiveResource.Config.validate_panels!(live_resource.panels(), live_resource))
      |> assign(:fluid?, live_resource.config(:fluid?))
      |> assign(:fields, live_resource.fields(socket.assigns.live_action, socket.assigns))
      |> assign(:index_edits, %{})
      |> assign(
        :create_button_label,
        Backpex.__({"New %{resource}", %{resource: live_resource.singular_name()}}, live_resource)
      )

    # Build a Context once per mount so scope resolvers see the same
    # session + socket.assigns snapshot across every preference read (including
    # any auth-layer assigns like :current_scope or :current_user populated by
    # an earlier on_mount hook). It also carries the browser's connect-param
    # preferences, so a live_redirect re-mount renders the columns and metrics
    # the user actually chose rather than the stale connect-time session's.
    ctx = PreferenceLiveView.mount_context(socket, session)

    socket
    |> assign_persisted_index_state(ctx)
    |> assign_metrics_visibility(ctx)
    |> assign_filters_changed_status(params)
    |> assign_active_fields(ctx)
    |> ok()
  end

  def handle_params(params, _url, socket) do
    socket
    |> assign(:params, params)
    |> assign_item_actions()
    |> apply_action(socket.assigns.live_action)
    |> noreply()
  end

  def render(assigns) do
    assigns
    |> assign_active_filters()
    |> Backpex.HTML.Resource.resource_index()
  end

  # `c:Backpex.LiveResource.filters/1` and the `can?/1` of filters may read any assign, so the shown filters are
  # evaluated on every render. They are only marked as changed when they differ.
  @doc false
  def assign_active_filters(%{filters: _filters} = assigns),
    do: assign(assigns, :filters, LiveResource.active_filters(assigns))

  def assign_active_filters(assigns), do: assigns

  def handle_info({"backpex:created", _item}, socket) do
    socket
    |> refresh_items()
    |> noreply()
  end

  def handle_info({"backpex:updated", item}, socket) do
    socket
    |> update_item(item)
    |> noreply()
  end

  def handle_info({"backpex:deleted", item}, socket) do
    primary_value = LiveResource.primary_value(item, socket.assigns.live_resource)

    # Drop the row from the selection whether or not it was on this page: a deleted item left in
    # `selected_items` inflates the confirm dialog's count and then raises `Backpex.NoResultsError`
    # at the execution gate.
    socket
    |> refresh_items_after_removal(primary_value)
    |> drop_selected_item(primary_value)
    |> noreply()
  end

  # credo:disable-for-this-file Credo.Check.Design.DuplicatedCode
  def handle_info({:update_changeset, changeset}, socket) do
    socket
    |> assign(:changeset, changeset)
    |> noreply()
  end

  # credo:disable-for-this-file Credo.Check.Design.DuplicatedCode
  # Without a changeset (no modal is open) there is nothing to put the association into: the message falls through to
  # the catch-all clause.
  def handle_info({:put_assoc, {key, value} = _assoc}, %{assigns: %{changeset: %Ecto.Changeset{}}} = socket) do
    changeset = Ecto.Changeset.put_assoc(socket.assigns.changeset, key, value)
    assocs = Map.get(socket.assigns, :assocs, []) |> Keyword.put(key, value)

    socket
    |> assign(:assocs, assocs)
    |> assign(:changeset, changeset)
    |> noreply()
  end

  def handle_info(_event, socket) do
    noreply(socket)
  end

  # `filters` is client-controlled. A tampered value must be a no-op rather than crash the LiveView.
  def handle_event("change-filter", %{"filters" => filters}, socket) when not is_map(filters), do: noreply(socket)

  def handle_event("change-filter", params, socket) do
    # Merge new filter values with existing ones
    filters =
      socket.assigns
      |> current_filter_params()
      |> Map.merge(params["filters"] || %{})
      # Filter out empty values
      |> Enum.reject(fn
        {_filter, ""} -> true
        {_filter, nil} -> true
        {_filter, []} -> true
        {_filter, %{"start" => "", "end" => ""}} -> true
        {_filter, %{"start" => nil, "end" => nil}} -> true
        _filter_params -> false
      end)
      |> Map.new()

    apply_filter_change(socket, filters)
  end

  def handle_event("index-edit", %{"index_edit" => %{"field" => field, "item" => item_id}} = params, socket) do
    # A form without a value, e.g. a multiple select with no selected option, sends no `index_form` params.
    value =
      case params do
        %{"index_form" => %{"value" => value}} -> value
        _params -> nil
      end

    socket
    |> save_index_edit(field, item_id, value)
    |> noreply()
  end

  def handle_event("index-edit", _params, socket), do: noreply(socket)

  def handle_event("item-action", %{"action-key" => key, "item-id" => item_id}, socket) do
    %{items: items, live_resource: live_resource} = socket.assigns

    # A stale or forged id must never enter the selection: `nil` would reach the user's `can?/3`
    # during render. 404 also keeps the event from confirming whether an id exists.
    item = find_item_by_primary_value(items, item_id, live_resource) || raise(Backpex.NoResultsError)

    # The action runs on its row only. The row is kept apart from `selected_items`, so the table
    # behind the confirm modal keeps showing what the admin selected, and cancelling leaves it as is.
    socket
    |> assign(:row_action_items, [item])
    |> maybe_handle_item_action(key, [item])
  end

  def handle_event("item-action", %{"action-key" => key}, socket) do
    maybe_handle_item_action(socket, key, socket.assigns.selected_items)
  end

  # The value is client-controlled. It is patched into the URL as is and validated like any other URL param in
  # `handle_params/3` (`Backpex.PaginationValidation`), so a tampered value falls back to the default.
  def handle_event("select-page-size", %{"select_per_page" => %{"value" => per_page}}, socket) do
    %{query_options: query_options, params: params} = socket.assigns

    to =
      Router.get_path(
        socket,
        socket.assigns.live_resource,
        params,
        :index,
        Map.put(query_options, :per_page, per_page)
      )

    socket
    |> LiveView.push_patch(to: to, replace: true)
    |> noreply()
  end

  def handle_event("select-page-size", _params, socket), do: noreply(socket)

  # The search term is validated in `handle_params/3` like `select-page-size` above.
  def handle_event("index-search", %{"index_search" => %{"value" => search_input}}, socket) do
    %{query_options: query_options, params: params} = socket.assigns

    to =
      Router.get_path(
        socket,
        socket.assigns.live_resource,
        params,
        :index,
        Map.put(query_options, :search, search_input)
      )

    socket
    |> LiveView.push_patch(to: to, replace: true)
    |> noreply()
  end

  def handle_event("index-search", _params, socket), do: noreply(socket)

  def handle_event("filter-preset-selected", %{"field" => field, "preset-index" => preset_index} = _params, socket) do
    # `field` and `preset-index` are client-controlled: look the preset up instead of atomizing
    # the field, so a tampered payload is a no-op rather than a crash.
    case find_filter_preset(socket.assigns.filters, field, preset_index) do
      nil ->
        noreply(socket)

      preset ->
        filters =
          socket.assigns
          |> current_filter_params()
          |> Map.put(field, preset.values.())

        apply_filter_change(socket, filters)
    end
  end

  def handle_event("filter-preset-selected", _params, socket), do: noreply(socket)

  def handle_event("update-selected-items", %{"id" => id}, socket) do
    %{selected_items: selected_items, live_resource: live_resource, items: items} = socket.assigns

    # `id` is client-controlled. A tampered or stale id must be a no-op rather than putting `nil`
    # into the selection, where it would reach the user's `can?/3` on the next render.
    case find_item_by_primary_value(items, id, live_resource) do
      nil ->
        noreply(socket)

      item ->
        updated_selected_items =
          if Enum.member?(selected_items, item) do
            List.delete(selected_items, item)
          else
            [item | selected_items]
          end

        # Rows the user may not act on at all are not selectable, so "everything is selected" means
        # every *selectable* row — not every row on the page.
        select_all =
          updated_selected_items != [] and
            length(updated_selected_items) == length(selectable_items(socket.assigns))

        socket
        |> assign(:selected_items, updated_selected_items)
        |> assign(:select_all, select_all)
        |> noreply()
    end
  end

  def handle_event("toggle-item-selection", _params, socket) do
    # Selecting a row the user may not act on would only produce a selection whose every bulk
    # action is disabled, so select-all skips those rows.
    selected_items = if socket.assigns.select_all, do: [], else: selectable_items(socket.assigns)

    socket
    |> assign(:select_all, selected_items != [])
    |> assign(:selected_items, selected_items)
    |> noreply()
  end

  def handle_event("cancel-action-confirm", _params, socket) do
    socket
    |> assign(:item, nil)
    |> assign(:changeset, nil)
    |> assign(:action_to_confirm, nil)
    |> assign(:row_action_items, nil)
    |> noreply()
  end

  def handle_event("clear-filter", %{"field" => field}, socket) do
    filters =
      socket.assigns
      |> current_filter_params()
      |> Map.delete(field)

    apply_filter_change(socket, filters)
  end

  def handle_event("toggle_column", %{"field" => field}, socket) do
    active_fields = socket.assigns.active_fields

    # `field` is client-controlled: match it against the known fields instead
    # of atomizing it, so a tampered payload is a no-op rather than a crash.
    case Enum.find(active_fields, fn {name, _config} -> Atom.to_string(name) == field end) do
      nil ->
        noreply(socket)

      {field_atom, _config} ->
        updated_fields =
          Enum.map(active_fields, fn
            {^field_atom, config} -> {field_atom, %{config | active: !config.active}}
            other -> other
          end)

        columns =
          Map.new(updated_fields, fn {k, %{active: v}} ->
            {Atom.to_string(k), v}
          end)

        live_resource = socket.assigns.live_resource

        socket
        |> assign(:active_fields, updated_fields)
        |> maybe_push_columns(live_resource, columns)
        |> noreply()
    end
  end

  def handle_event("toggle_metrics", _params, socket) do
    %{live_resource: live_resource, metric_visibility: metric_visibility} = socket.assigns

    resource_key_str = to_string(live_resource)
    current_visible = Map.get(metric_visibility, resource_key_str, true)
    new_visible = !current_visible

    updated_visibility = Map.put(metric_visibility, resource_key_str, new_visible)

    socket
    |> assign(:metric_visibility, updated_visibility)
    |> maybe_push_metrics(live_resource, new_visible)
    |> maybe_assign_metrics()
    |> noreply()
  end

  # The params are client-controlled. An event without the params its handler needs is ignored instead of crashing the
  # LiveView, like in `Backpex.LiveResource.Show` and `Backpex.LiveResource.Form`.
  def handle_event(_event, _params, socket), do: noreply(socket)

  # The callbacks of an item action read its items from `selected_items`, e.g. `c:Backpex.ItemAction.base_schema/1`.
  # The items of a row action are not the selection of the table, so they take its place while the action is set up,
  # and the confirm modal gets them from `row_action_items`.
  defp maybe_handle_item_action(socket, key, items) do
    selection = socket.assigns.selected_items
    socket = assign(socket, :selected_items, items)

    case ItemAction.resolve_item_action!(socket, key, items) do
      {:confirm, key, action} -> open_action_confirm_modal(socket, action, key, selection)
      {:dispatch, key, action} -> handle_item_action(socket, action, key, items)
    end
  end

  defp open_action_confirm_modal(socket, action, key, selection) do
    socket
    |> ItemAction.assign_action_changeset(action)
    |> assign(:action_to_confirm, Map.put(action, :key, key))
    |> assign(:selected_items, selection)
    |> noreply()
  end

  defp handle_item_action(socket, action, key, items) do
    ItemAction.handle_item_action(socket, action, key, items, fn socket ->
      socket
      |> assign(action_to_confirm: nil)
      |> assign(selected_items: [])
      |> assign(select_all: false)
      |> assign(row_action_items: nil)
      |> noreply()
    end)
  end

  defp selectable_items(assigns) do
    Enum.filter(assigns.items, &Backpex.HTML.Resource.item_selectable?(assigns, &1))
  end

  defp find_item_by_primary_value(items, primary_value, live_resource) do
    Enum.find(items, fn item ->
      to_string(LiveResource.primary_value(item, live_resource)) == to_string(primary_value)
    end)
  end

  defp assign_active_fields(socket, ctx) do
    %{fields: fields, live_resource: live_resource} = socket.assigns

    # A non-map here would raise in `Map.get/3` below. The write path refuses
    # one, but a store can still hold it from an earlier version or a
    # third-party adapter — fall back to "everything visible" rather than
    # taking the page down.
    saved_columns =
      with true <- persist_enabled?(live_resource, :columns),
           saved when is_map(saved) <- Preferences.get(ctx, PreferenceKeys.columns(live_resource), default: %{}) do
        saved
      else
        _other -> %{}
      end

    active_fields =
      Enum.map(fields, fn {name, %{label: label}} ->
        active = Map.get(saved_columns, Atom.to_string(name), true)
        {name, %{active: active, label: label}}
      end)

    assign(socket, :active_fields, active_fields)
  end

  defp assign_persisted_index_state(socket, ctx) do
    %{live_resource: live_resource} = socket.assigns

    persisted = %{
      order: read_persisted(:order, live_resource, ctx),
      filters: read_persisted(:filters, live_resource, ctx)
    }

    assign(socket, :backpex_persisted_index_state, persisted)
  end

  defp read_persisted(:order, live_resource, ctx) do
    if persist_enabled?(live_resource, :order) do
      Preferences.get(ctx, PreferenceKeys.order(live_resource))
    end
  end

  defp read_persisted(:filters, live_resource, ctx) do
    if persist_enabled?(live_resource, :filters) do
      Preferences.get(ctx, PreferenceKeys.filters(live_resource))
    end
  end

  defp persist_enabled?(live_resource, what) do
    what in (live_resource.config(:persist) || [])
  end

  # The adapter routed to this key decides how the write lands: one that
  # persists server-side does so in place, and only one that cannot write
  # outside an HTTP request (the Session adapter, the zero-config default)
  # falls back to the browser round-trip. Preferences are best effort, so an
  # adapter that refuses the write leaves the socket — and the interaction that
  # triggered it — untouched.
  defp put_preference(socket, key, value, opts) do
    case Preferences.put(socket, key, value, opts) do
      {:ok, socket} -> socket
      {:error, _reason} -> socket
    end
  end

  defp maybe_push_columns(socket, live_resource, columns) do
    if persist_enabled?(live_resource, :columns) do
      put_preference(socket, PreferenceKeys.columns(live_resource), columns, mirror: :session)
    else
      socket
    end
  end

  defp maybe_push_metrics(socket, live_resource, visible) do
    if persist_enabled?(live_resource, :metrics) do
      put_preference(socket, PreferenceKeys.metrics_visible(live_resource), visible, mirror: :session)
    else
      socket
    end
  end

  defp find_filter_preset(filters, field, preset_index) when is_binary(preset_index) do
    with {index, ""} when index >= 0 <- Integer.parse(preset_index),
         {_name, filter} <- Enum.find(filters, fn {name, _filter} -> Atom.to_string(name) == field end) do
      filter |> Map.get(:presets, []) |> Enum.at(index)
    else
      _invalid -> nil
    end
  end

  defp find_filter_preset(_filters, _field, _preset_index), do: nil

  defp apply_filter_change(socket, new_filters) do
    %{live_resource: live_resource, query_options: query_options, params: params} = socket.assigns

    new_filters = drop_form_params(new_filters)

    to =
      Router.get_path(
        socket,
        live_resource,
        params,
        :index,
        Map.put(query_options, :filters, new_filters)
      )

    socket
    |> maybe_push_filters(live_resource, new_filters)
    |> assign(filters_changed: true)
    |> LiveView.push_patch(to: to)
    |> noreply()
  end

  # The filter form sends params of LiveView next to the filter values: `_unused_<name>` for every input the admin has
  # not used yet and the `_persistent_id` of `inputs_for`, for a range filter both inside its map. They describe the
  # form and are no filter values, so a filter change neither patches them into the URL nor persists them, and drops
  # the ones the current URL or the persisted filters carry.
  defp drop_form_params(%{} = params) when not is_struct(params) do
    for {key, value} <- params, not form_param?(key), into: %{}, do: {key, drop_form_params(value)}
  end

  defp drop_form_params(value), do: value

  defp form_param?("_unused_" <> _name), do: true
  defp form_param?("_persistent_id"), do: true
  defp form_param?(_key), do: false

  # The filter params of the current URL or persisted filters without values that failed to cast to their filter's
  # type, so a filter change neither carries nor persists them again.
  defp current_filter_params(assigns) do
    uncastable =
      case assigns do
        %{filter_form: %{source: %Ecto.Changeset{} = changeset}} ->
          changeset |> FilterValidation.cast_error_fields() |> Enum.map(&Atom.to_string/1)

        _assigns ->
          []
      end

    assigns.query_options
    |> Map.get(:filters, %{})
    |> Map.drop(uncastable)
  end

  defp maybe_push_filters(socket, live_resource, filters) do
    if persist_enabled?(live_resource, :filters) do
      persisted = socket.assigns.backpex_persisted_index_state

      socket
      |> put_preference(PreferenceKeys.filters(live_resource), filters, mirror: :session)
      |> assign(:backpex_persisted_index_state, %{persisted | filters: filters})
    else
      socket
    end
  end

  # Saves an inline edit of the index view with all assigns, like the edit form, and the field, its options, its value
  # and the name and item of the field, like the field component. The field and item come from the client, so only an
  # index editable field that is not readonly and implements `c:Backpex.Field.index_editable_change/3` of an item on
  # this page that the user may edit can be saved, and only while no resource action is open, as the adapter would use
  # its changeset. Other fields save their inline edits themselves, e.g. with `Backpex.Field.handle_index_editable/3`.
  # The item is read again, so the checks and the changeset see its current values. An edit that is not saved keeps its
  # value and is marked as invalid until the item is saved or reloaded.
  defp save_index_edit(socket, field_name, item_id, value) do
    %{live_resource: live_resource, fields: fields, items: items} = socket.assigns

    with {name, _field_options} = field <- Enum.find(fields, &(to_string(elem(&1, 0)) == field_name)),
         %{} = listed_item <- Enum.find(items, &(to_string(LiveResource.primary_value(&1, live_resource)) == item_id)) do
      primary_value = LiveResource.primary_value(listed_item, live_resource)

      case save_listed_index_edit(socket, field, primary_value, value) do
        {:ok, updated_item} ->
          update_item(socket, updated_item)

        :error ->
          index_edits = Map.put(socket.assigns.index_edits, {name, primary_value}, %{value: value, valid: false})
          assign(socket, :index_edits, index_edits)
      end
    else
      _not_listed -> socket
    end
  end

  defp save_listed_index_edit(socket, {name, field_options} = field, primary_value, value) do
    %{live_resource: live_resource, live_action: live_action, fields: fields} = socket.assigns

    with :index <- live_action,
         true <- saves_index_edits?(field_options.module, name),
         {:ok, %{} = item} <- Resource.get(primary_value, fields, socket.assigns, live_resource),
         field_assigns = %{
           field: field,
           field_options: field_options,
           name: name,
           item: item,
           value: Map.get(item, name)
         },
         assigns = Map.merge(socket.assigns, field_assigns),
         true <- Backpex.Field.index_editable_enabled?(field_options, assigns) not in [false, nil],
         true <- !Backpex.Field.readonly?(field_options, assigns),
         # `Backpex.Resource.update/6` enforces `:edit` as well, but would raise.
         true <- Authorization.can?(live_resource, assigns, :edit, item),
         %{} = change <- field_options.module.index_editable_change(field, value, assigns) do
      opts = [
        before_save_fun: &live_resource.on_item_updating(socket, &1),
        after_save_fun: fn item ->
          live_resource.on_item_updated(socket, item)

          {:ok, item}
        end
      ]

      case Resource.update(item, change, fields, assigns, live_resource, opts) do
        {:ok, updated_item} -> {:ok, updated_item}
        _error -> :error
      end
    else
      _not_saved -> :error
    end
  end

  defp saves_index_edits?(module, name) do
    saves? = Code.ensure_loaded?(module) and function_exported?(module, :index_editable_change, 3)

    if not saves? do
      Logger.warning(
        "The index view does not save the inline edit of #{inspect(name)}, as #{inspect(module)} does not implement " <>
          "Backpex.Field.index_editable_change/3. Implement it or send the edit to the field component instead."
      )
    end

    saves?
  end

  # An updated item that is neither on this page, selected nor in an open row action is not read, as nothing shown holds
  # its values. It may still have left or entered the scope of this view, so the items are counted as for a removed row.
  defp update_item(socket, item) do
    %{live_resource: live_resource, items: items, selected_items: selected_items} = socket.assigns
    row_action_items = socket.assigns.row_action_items || []

    primary_value = LiveResource.primary_value(item, live_resource)

    if find_item_by_primary_value(items, primary_value, live_resource) ||
         find_item_by_primary_value(selected_items, primary_value, live_resource) ||
         find_item_by_primary_value(row_action_items, primary_value, live_resource) do
      reload_item(socket, primary_value)
    else
      refresh_items_after_removal(socket, primary_value)
    end
  end

  # The selection and the items of an open row action cache whole records, so a row that changed
  # elsewhere has to be replaced there too — otherwise the confirm dialog and every preflight
  # `can?/3` keep describing the old values. This is a UI nicety only:
  # `Backpex.ItemAction.authorize_fresh!/3` re-reads the selection before the execution gate either
  # way.
  defp reload_item(socket, primary_value) do
    %{live_resource: live_resource, fields: fields} = socket.assigns

    case Resource.get(primary_value, fields, socket.assigns, live_resource) do
      {:ok, nil} ->
        # The row left the item query's scope between the broadcast and this read. Treat it like a
        # deletion rather than putting `nil` into `items` or `selected_items`, where it would reach
        # the user's `can?/3` on the next render.
        socket
        |> refresh_items_after_removal(primary_value)
        |> drop_selected_item(primary_value)

      {:ok, updated_item} ->
        replace = fn list -> replace_item(list, primary_value, updated_item, live_resource) end

        socket
        |> assign(:items, replace.(socket.assigns.items))
        |> drop_index_edits(primary_value)
        |> assign_field_index_assigns()
        |> assign(:selected_items, replace.(socket.assigns.selected_items))
        |> update(:row_action_items, &(&1 && replace.(&1)))
        |> refresh_metrics()
    end
  end

  # The update may have changed the values the metrics aggregate, though the rows and their count stayed.
  defp refresh_metrics(%{assigns: %{live_resource: live_resource}} = socket) do
    if live_resource.metrics() == [], do: socket, else: maybe_assign_metrics(socket)
  end

  defp drop_index_edits(socket, primary_value) do
    index_edits =
      Map.reject(socket.assigns.index_edits, fn {{_name, edit_primary_value}, _edit} ->
        edit_primary_value == primary_value
      end)

    assign(socket, :index_edits, index_edits)
  end

  # A row on this page always needs a refresh. For any other row, a broadcast cannot tell whether
  # the record was ever in this view's scope: with a scoped item query most of them never were, and
  # a full refresh for each would re-run the list and metrics queries for nothing. Recount instead,
  # and refresh only when the count moved — the row was on another page, so the total, the metrics
  # and possibly the rows on this page have shifted. An updated row that is not on this page is
  # handled the same way, as the update may have moved it out of or into the scope.
  defp refresh_items_after_removal(socket, primary_value) do
    %{items: items, live_resource: live_resource, item_count: item_count} = socket.assigns

    if find_item_by_primary_value(items, primary_value, live_resource) do
      refresh_items(socket)
    else
      case count_items(socket) do
        ^item_count -> socket
        new_count -> refresh_items(socket, new_count)
      end
    end
  end

  defp replace_item(list, primary_value, updated_item, live_resource) do
    primary_value_str = to_string(primary_value)

    Enum.map(list, fn current_item ->
      if to_string(LiveResource.primary_value(current_item, live_resource)) == primary_value_str do
        updated_item
      else
        current_item
      end
    end)
  end

  # Drops a vanished row from the selection and from the items of an open row action, and keeps
  # `select_all` in step with the selection, so the toolbar does not claim everything is selected
  # once the selection shrank.
  defp drop_selected_item(socket, primary_value) do
    %{selected_items: selected_items, live_resource: live_resource} = socket.assigns

    primary_value_str = to_string(primary_value)

    drop = fn items ->
      Enum.reject(items, &(to_string(LiveResource.primary_value(&1, live_resource)) == primary_value_str))
    end

    remaining = drop.(selected_items)

    socket
    |> assign(:selected_items, remaining)
    |> update(:row_action_items, &(&1 && drop.(&1)))
    |> assign(:select_all, remaining != [] and length(remaining) == length(selectable_items(socket.assigns)))
  end

  defp assign_metrics_visibility(socket, ctx) do
    %{live_resource: live_resource} = socket.assigns

    visible =
      if persist_enabled?(live_resource, :metrics) do
        Preferences.get(ctx, PreferenceKeys.metrics_visible(live_resource), default: true)
      else
        true
      end

    assign(socket, :metric_visibility, %{to_string(live_resource) => visible})
  end

  defp assign_filters_changed_status(socket, params) do
    %{assigns: %{live_action: live_action}} = socket

    socket
    |> assign(:filters_changed, live_action == :index and params["filters_changed"] == "true")
  end

  defp assign_item_actions(socket) do
    %{live_resource: live_resource} = socket.assigns

    item_actions =
      ItemAction.default_actions()
      |> live_resource.item_actions()
      |> ItemAction.validate_configs!(live_resource)

    assign(socket, :item_actions, item_actions)
  end

  defp apply_action(socket, :index) do
    socket
    |> apply_index()
    |> assign(:item, nil)
  end

  defp apply_action(socket, :resource_action) do
    %{live_resource: live_resource} = socket.assigns

    # The id comes from the URL: resolve it against the registered resource actions instead of
    # atomizing it, so an unknown action is a 404 rather than an ArgumentError.
    {id, action} =
      live_resource
      |> resource_actions()
      |> LiveResource.fetch_action!(socket.assigns.params["backpex_id"])

    Authorization.authorize!(live_resource, socket.assigns, id, nil)

    changeset_function = fn item, changes, metadata -> action.module.changeset(item, changes, metadata) end
    item = action.module.base_schema(socket.assigns)

    socket
    |> assign(:resource_action, action)
    |> assign(:resource_action_id, id)
    |> assign(:item, item)
    |> apply_index()
    |> assign(:changeset_function, changeset_function)
    |> assign_changeset(changeset_function, item, action.module.fields(), :resource_action)
  end

  defp resource_actions(live_resource) do
    Backpex.ResourceAction.validate_configs!(live_resource.resource_actions(), live_resource)
  end

  defp apply_index(socket) do
    %{live_resource: live_resource, params: params, fields: fields} = socket.assigns
    persisted = socket.assigns[:backpex_persisted_index_state] || %{order: nil, filters: nil}

    Authorization.authorize!(live_resource, socket.assigns, :index, nil)

    per_page_options = live_resource.config(:per_page_options)
    per_page_default = live_resource.config(:per_page_default)
    orderable_fields = LiveResource.orderable_fields(fields)

    # The resource's own default, before any stored order overrides it.
    # `maybe_persist_order/3` needs it to tell a user's choice apart from the
    # default they simply have not diverged from.
    resource_default_order =
      live_resource.config(:init_order) |> LiveResource.resolve_init_order(socket.assigns)

    init_order = maybe_override_init_order(resource_default_order, params, persisted.order, orderable_fields)

    filters = LiveResource.validated_active_filters(socket.assigns)
    schema = live_resource.adapter_config(:schema)

    # Build filter changeset from URL params and extract valid values
    raw_filter_params =
      case Map.get(params, "filters") do
        value when is_map(value) -> value
        _other -> fallback_filter_params(persisted.filters)
      end

    filter_changeset = FilterValidation.build_changeset(raw_filter_params, filters, socket.assigns)
    filter_values = FilterValidation.valid_values(filter_changeset)
    filter_form = to_form(filter_changeset, as: :filters)

    # Validate pagination, sorting and search params (page clamping happens after we know item_count)
    query_options =
      params
      |> PaginationValidation.build(
        per_page_default: per_page_default,
        per_page_options: per_page_options,
        orderable_fields: orderable_fields,
        init_order: init_order
      )
      |> maybe_put_search(PaginationValidation.validate_search(params))

    count_criteria = [
      search: LiveResource.search_options(query_options, fields, schema),
      filter_values: filter_values,
      filter_configs: filters
    ]

    {:ok, item_count} = Resource.count(count_criteria, fields, socket.assigns, live_resource)
    total_pages = LiveResource.calculate_total_pages(item_count, query_options.per_page)

    # Clamp page to valid range now that we know total_pages
    page = PaginationValidation.clamp_page(query_options.page, total_pages)
    query_options = %{query_options | page: page}

    query_options = Map.put(query_options, :filters, raw_filter_params)

    socket
    |> assign(:page_title, socket.assigns.live_resource.plural_name())
    |> assign(:item_count, item_count)
    |> assign(:query_options, query_options)
    |> assign(:init_order, init_order)
    |> assign(:total_pages, total_pages)
    |> assign(:per_page_options, per_page_options)
    |> assign(:filters, filters)
    |> assign(:filter_form, filter_form)
    |> assign(:filter_values, filter_values)
    |> assign(:orderable_fields, orderable_fields)
    |> assign(:searchable_fields, LiveResource.searchable_fields(fields))
    |> assign(:resource_actions, resource_actions(live_resource))
    |> assign(:action_to_confirm, nil)
    |> assign(:selected_items, [])
    |> assign(:select_all, false)
    |> assign(:row_action_items, nil)
    |> maybe_redirect_to_default_filters()
    |> assign_items()
    |> maybe_assign_metrics()
    |> maybe_persist_order(query_options, resource_default_order)
    |> apply_index_return_to()
  end

  defp maybe_override_init_order(init_order, _params, nil, _orderable_fields), do: init_order

  defp maybe_override_init_order(init_order, params, stored_order, orderable_fields) do
    cond do
      Map.has_key?(params, "order_by") or Map.has_key?(params, "order_direction") ->
        init_order

      match?(%{"by" => by, "direction" => dir} when is_binary(by) and is_binary(dir), stored_order) ->
        parse_stored_order(stored_order, orderable_fields) || init_order

      true ->
        init_order
    end
  end

  defp parse_stored_order(%{"by" => by, "direction" => direction}, orderable_fields) do
    field = Enum.find(orderable_fields, &(Atom.to_string(&1) == by))

    direction =
      case direction do
        "asc" -> :asc
        "desc" -> :desc
        _other -> nil
      end

    if field && direction, do: %{by: field, direction: direction}
  end

  defp parse_stored_order(_other, _orderable_fields), do: nil

  defp fallback_filter_params(stored) when is_map(stored), do: stored
  defp fallback_filter_params(_other), do: %{}

  defp maybe_persist_order(socket, query_options, resource_default_order) do
    %{live_resource: live_resource, backpex_persisted_index_state: persisted} = socket.assigns

    value = encode_order(query_options.order_by, query_options.order_direction)

    if persist_enabled?(live_resource, :order) and
         persist_order?(persisted.order, value, encode_order(resource_default_order)) do
      socket
      |> put_preference(PreferenceKeys.order(live_resource), value, mirror: :session)
      |> assign(:backpex_persisted_index_state, %{persisted | order: value})
    else
      socket
    end
  end

  # A preference records what the *user* chose. This runs from the render
  # pipeline rather than an event handler — the order can arrive in the URL, so
  # there is no single event to hang it on — which means it has to work out for
  # itself whether there is a choice here worth recording.
  #
  # `nil` means the user has never chosen an order, the same "never set"
  # distinction `read_persisted(:filters, ...)` relies on. While the effective
  # order still matches the resource's own default there is nothing to record:
  # reading `nil` back yields that same default, so storing it changes no
  # outcome — it only freezes it. A stored order wins over `init_order` from the
  # next mount on, so writing the default here would mean a later change to it
  # never reaches existing users, and a `fun/1` `init_order` would silently stop
  # recomputing after one render.
  #
  # Note the URL is not the signal: Backpex's own default-filter redirect
  # canonicalizes `order_by`/`order_direction` into it, so their presence says
  # nothing about who chose the order.
  defp persist_order?(nil, value, resource_default_order), do: value != resource_default_order

  # A stored order exists: keep it in sync. This is also the repair path — when
  # a stored order names a column that no longer exists, `init_order` takes over
  # and the corrected value is written back.
  defp persist_order?(stored, value, _resource_default_order), do: stored != value

  defp encode_order(%{by: by, direction: direction}), do: encode_order(by, direction)
  defp encode_order(_other), do: nil

  defp encode_order(by, direction) when is_atom(by) and is_atom(direction) do
    %{"by" => Atom.to_string(by), "direction" => Atom.to_string(direction)}
  end

  defp encode_order(_by, _direction), do: nil

  defp apply_index_return_to(socket) do
    %{live_resource: live_resource, params: params, query_options: query_options, filters_changed: filters_changed} =
      socket.assigns

    return_to_options =
      if filters_changed, do: Map.put(query_options, :filters_changed, "true"), else: query_options

    assign(socket, :return_to, Router.get_path(socket, live_resource, params, :index, return_to_options))
  end

  # TODO: move to common module
  defp assign_changeset(socket, changeset_function, item, fields, live_action) do
    metadata = Resource.build_changeset_metadata(socket.assigns)
    changeset = changeset_function.(item, LiveResource.default_attrs(live_action, fields, socket.assigns), metadata)

    assign(socket, :changeset, changeset)
  end

  defp maybe_put_search(query_options, ""), do: query_options
  defp maybe_put_search(query_options, search), do: Map.put(query_options, :search, search)

  defp maybe_redirect_to_default_filters(%{assigns: %{filters_changed: false}} = socket) do
    %{live_resource: live_resource, query_options: query_options, filters: filters} = socket.assigns
    persisted = socket.assigns[:backpex_persisted_index_state] || %{filters: nil}

    cond do
      # An explicit persisted filter state (including `%{}` from a deliberate
      # clear) must win over `:default` filters. `read_persisted/3` returns
      # `nil` when nothing is stored, so `is_nil/1` is the signal that the
      # user has no saved preference yet.
      persist_enabled?(live_resource, :filters) and not is_nil(persisted.filters) ->
        socket

      Map.get(query_options, :filters) == %{} and has_filter_defaults?(filters) ->
        redirect_to_default_filters(socket)

      true ->
        socket
    end
  end

  defp maybe_redirect_to_default_filters(socket), do: socket

  defp has_filter_defaults?(filters) do
    Enum.any?(filters, fn {_key, config} -> Map.has_key?(config, :default) end)
  end

  # Navigates to the current live action, so the URL of a resource action keeps its modal open.
  defp redirect_to_default_filters(socket) do
    %{
      live_resource: live_resource,
      live_action: live_action,
      query_options: query_options,
      params: params,
      filters: filters
    } = socket.assigns

    default_filter_options =
      filters
      |> Enum.filter(fn {_key, filter_config} -> Map.has_key?(filter_config, :default) end)
      |> Map.new(fn {key, filter_config} -> {Atom.to_string(key), filter_config.default} end)

    options = Map.put(query_options, :filters, default_filter_options)
    to = Router.get_path(socket, live_resource, params, live_action, options)
    LiveView.push_navigate(socket, to: to)
  end

  defp count_items(socket) do
    %{live_resource: live_resource, query_options: query_options, fields: fields} = socket.assigns

    schema = live_resource.adapter_config(:schema)
    filters = LiveResource.active_filters(socket.assigns)

    # Use the already-validated filter_values from assigns
    filter_values = Map.get(socket.assigns, :filter_values, %{})

    count_criteria = [
      search: LiveResource.search_options(query_options, fields, schema),
      filter_values: filter_values,
      filter_configs: filters
    ]

    {:ok, item_count} = Resource.count(count_criteria, fields, socket.assigns, live_resource)
    item_count
  end

  defp refresh_items(socket, item_count \\ nil) do
    item_count = item_count || count_items(socket)
    %{query_options: query_options} = socket.assigns
    %{page: page, per_page: per_page} = query_options
    total_pages = LiveResource.calculate_total_pages(item_count, per_page)
    new_query_options = Map.put(query_options, :page, PaginationValidation.clamp_page(page, total_pages))

    socket
    |> assign(:item_count, item_count)
    |> assign(:total_pages, total_pages)
    |> assign(:query_options, new_query_options)
    |> assign_items()
    |> maybe_assign_metrics()
  end

  defp maybe_assign_metrics(socket) do
    %{
      live_resource: live_resource,
      query_options: query_options,
      metric_visibility: metric_visibility,
      fields: fields
    } = socket.assigns

    schema = live_resource.adapter_config(:schema)
    filters = LiveResource.active_filters(socket.assigns)

    # Use the already-validated filter_values from assigns
    filter_values = Map.get(socket.assigns, :filter_values, %{})

    criteria = [
      search: LiveResource.search_options(query_options, fields, schema),
      filter_values: filter_values,
      filter_configs: filters
    ]

    metrics =
      live_resource.metrics()
      |> Backpex.Metric.validate_configs!(live_resource)
      |> Enum.map(fn {key, metric} ->
        case Backpex.Metric.metrics_visible?(metric_visibility, live_resource) do
          true ->
            {key, Map.put(metric, :data, metric_data(metric, criteria, socket.assigns))}

          _visible ->
            {key, metric}
        end
      end)

    socket
    |> assign(metrics: metrics)
  end

  defp metric_data(%{module: module} = metric, criteria, assigns) do
    if Code.ensure_loaded?(module) and function_exported?(module, :data, 2) do
      module.data(metric, assigns)
    else
      %{live_resource: live_resource, fields: fields} = assigns
      repo = live_resource.adapter_config(:repo)

      criteria
      |> EctoAdapter.list_query(fields, assigns, live_resource)
      |> Ecto.Query.exclude(:select)
      |> Ecto.Query.exclude(:preload)
      |> Ecto.Query.exclude(:group_by)
      |> module.query(metric.select, repo)
    end
  end

  defp assign_items(socket) do
    %{assigns: %{live_resource: live_resource, fields: fields} = assigns} = socket

    {:ok, items} =
      assigns
      |> LiveResource.build_criteria()
      |> Resource.list(fields, assigns, live_resource)

    socket
    |> assign(:items, items)
    |> assign(:index_edits, %{})
    |> assign_field_index_assigns()
  end

  defp assign_field_index_assigns(socket) do
    %{fields: fields, items: items} = socket.assigns

    field_index_assigns =
      for {name, %{module: module}} = field <- fields,
          Code.ensure_loaded?(module) and function_exported?(module, :index_assigns, 3),
          into: %{},
          do: {name, module.index_assigns(field, items, socket.assigns)}

    assign(socket, :field_index_assigns, field_index_assigns)
  end
end
