# quokka:skip-module-directive-reordering
defmodule Backpex.Fields.HasManyThrough do
  @config_schema [
    display_field: [
      doc: "The field of the relation to be used for displaying options in the select.",
      type: :atom,
      required: true
    ],
    live_resource: [
      doc: """
      The corresponding live resource of the association. Used to display the title of the modal and generate defaults
      for `:child_fields` fields.
      """,
      type: :atom,
      required: true
    ],
    sort_by: [
      doc: """
      A list of columns by which the child element output will be sorted. The sorting takes place in ascending order.
      """,
      type: {:list, :atom}
    ],
    child_fields: [
      doc: "WIP",
      type: :keyword_list
    ],
    pivot_fields: [
      doc: "List to map additional data of the pivot table to Backpex fields.",
      type: :keyword_list
    ],
    options_filter: [
      doc: """
      An expression that the options match, see `Backpex.Expr`, or a function that receives the assigns and returns
      one. Its fields are fields of the related items. Works with every adapter, e.g.
      `fn assigns -> expr(team_id == ^assigns.current_user.team_id) end`.
      """,
      type: {:or, [{:fun, 1}, :any]}
    ],
    options_sort: [
      doc: """
      The order of the options, like `Backpex.Query.sort/2`, e.g. `[name: :asc]`, or a function that receives the assigns
      and returns it. Its fields are fields or computed values of the related items, see `c:Backpex.LiveResource.load/1`.
      Works with every adapter.
      """,
      type: {:or, [{:fun, 1}, {:list, :any}]}
    ],
    searchable_options: [
      doc: """
      Whether the select of the related record is `Backpex.HTML.Combobox.combobox/1`, whose popup has a search input,
      instead of `Backpex.HTML.Combobox.select/1`. Set it to `true` for a relation whose records grow with the data. With
      `server_search` the field always has a search input, so `false` raises a configuration error. Defaults to
      `true` with `server_search`, else `false`.
      """,
      type: :boolean
    ],
    server_search: [
      doc: """
      Whether the select of the related record loads `query_limit` options at a time, searches them on the server by
      the `display_field` and loads further options with "Show more", instead of loading every option of the
      field and filtering them in the browser. Set it for a relation with many records. The `display_field` may be a
      computed value of the relation, see `c:Backpex.LiveResource.load/1`, or a virtual field that the `options_query`
      fills with `select_merge`. The pages follow the order of the options, so set `options_sort` for pages that
      neither overlap nor skip options.
      """,
      type: :boolean,
      default: false
    ],
    query_limit: [
      doc: """
      The number of options the select loads at a time with `server_search`. Set it to `nil` to load every option.
      Only applies with `server_search: true`.

      The default value is `10`.
      """,
      type: {:or, [:pos_integer, nil]}
    ],
    options_query: [
      doc: """
      Only for `Backpex.Adapters.Ecto`: manipulates the list of available options in the select. Can be used to select
      additional data for the `display_field` option or to limit the available entries. Receives the `Ecto.Query` and
      the assigns, and returns a query.

      The form of the field also checks the submitted records against the options query: it links only options and
      keeps the records the item is already linked to. The check only runs for a field that is part of the form and not
      readonly, so the options query is no replacement for a check in your changeset.

      Defaults to `fn query, _assigns -> query end` which returns all entries.
      """,
      type: {:fun, 2}
    ]
  ]

  @moduledoc """
  A field for handling a `has_many` (`through`) relation.

  This field is not orderable or searchable.

  > #### Warning {: .warning}
  >
  > This field is in beta state. Use at your own risk.

  ## Field-specific options

  See `Backpex.Field` for general field options.

  #{NimbleOptions.docs(@config_schema)}

  ## Example

      @impl Backpex.LiveResource
      def fields do
      [
        addresses: %{
          module: Backpex.Fields.HasManyThrough,
          label: "Addresses",
          display_field: :street,
          live_resource: DemoWeb.AddressLive,
          sort_by: [:zip, :city],
          pivot_fields: [
            type: %{
              module: Backpex.Fields.Select,
              label: "Address Type",
              options: [Shipping: "shipping", Billing: "billing"]
            }
          ]
        }
      ]
      end

  The field requires a [`Ecto.Schema.has_many/3`](https://hexdocs.pm/ecto/Ecto.Schema.html#has_many/3) relation with a mandatory `through` option in the main schema. Any extra column in the pivot table besides the relational id's must be mapped in the `pivot_fields` option or given a default value.

  ## Readonly

  When the field is readonly, the Actions column (edit/remove) is hidden, the "new relational"
  button is disabled, and any pivot and select inputs inside the edit-relation modal are disabled.
  See the [readonly](/guides/fields/readonly.md) guide for details.
  """
  use Backpex.Field, config_schema: @config_schema
  import Backpex.HTML.Layout, except: [ok: 1, noreply: 1]
  alias Backpex.Fields.OptionsQuery
  alias Backpex.HTML.Combobox
  alias Backpex.LiveResource
  alias Backpex.Resource
  alias Ecto.Changeset
  require Backpex

  @impl Phoenix.LiveComponent
  def update(assigns, socket) do
    socket
    |> assign(assigns)
    |> apply_action(assigns.type)
    |> ok()
  end

  defp apply_action(socket, :form) do
    association = association(socket.assigns.live_resource, socket.assigns.name)

    socket
    |> assign_new(:association, fn -> association end)
    |> assign_options()
  end

  defp apply_action(socket, _type), do: socket

  # The options may depend on other assigns, e.g. a value of the form. They are loaded again whenever the key of the
  # options changes. Without server search, they are every option.
  defp assign_options(socket) do
    %{field_options: field_options} = socket.assigns
    options_key = OptionsQuery.key(socket.assigns)

    socket =
      if Map.get(socket.assigns, :options_key) == options_key do
        socket
      else
        socket
        |> assign(options_key: options_key, offset: 0)
        |> assign_new(:search_input, fn -> "" end)
        |> OptionsQuery.assign_page(&options_opts/1)
      end

    socket
    |> assign_linked_records()
    |> assign_new(:prompt, fn ->
      live_resource = field_options.live_resource
      Backpex.__({"Choose %{resource} ...", %{resource: live_resource.singular_name()}}, live_resource)
    end)
  end

  # The related records of the entries, which the table shows. With server search they may be on no loaded page, so
  # they are loaded on their own. They are loaded again only when the entries or the key of the options change.
  defp assign_linked_records(socket) do
    %{assigns: %{association: association, options_key: options_key} = assigns} = socket
    %{owner_key: owner_key, related_key: related_key} = association.child

    # The form of a field is built from a changeset.
    changeset = Map.get(assigns, :changeset) || assigns.form.source
    ids = changeset |> get_change_or_field(association.pivot.field) |> stored_ids(owner_key) |> Enum.uniq()

    loaded = Map.new(assigns.option_records, &{Map.get(&1, related_key), &1})

    case assigns do
      %{linked_records_of: {^options_key, ^ids}} ->
        socket

      _assigns ->
        missing_ids = Enum.reject(ids, &Map.has_key?(loaded, &1))

        fetched =
          if missing_ids == [], do: [], else: OptionsQuery.all(assigns, [ids: missing_ids], options_opts(assigns))

        linked_records = Enum.map(ids, &Map.get(loaded, &1)) |> Enum.reject(&is_nil/1) |> Enum.concat(fetched)

        assign(socket, linked_records: linked_records, linked_records_of: {options_key, ids})
    end
  end

  # How the field reads its options, see `Backpex.Fields.OptionsQuery.list/3`.
  defp options_opts(%{field_options: field_options, association: association}) do
    display_field = field_options.display_field

    [
      label: display_field,
      value: association.child.related_key,
      search_by: display_field
    ]
  end

  @impl Backpex.Field
  def render_value(assigns) do
    %{item: item, name: assoc_field_name} = assigns
    %{pivot: %{field: pivot_field}, child: %{field: child_field}} = association(assigns.live_resource, assoc_field_name)

    listables =
      Map.get(item, pivot_field, [])
      |> Enum.map(fn listable ->
        %{
          child: Map.get(listable, child_field),
          pivot: listable
        }
      end)
      |> maybe_sort_by(assigns)

    assigns =
      assigns
      |> assign(listables: listables)
      |> assign_fallback_child_fields()

    ~H"""
    <%!-- Focusable, so a keyboard can scroll the table sideways when it is wider than the page --%>
    <div
      role="region"
      tabindex="0"
      aria-label={@field_options[:label]}
      class="ring-base-content/10 rounded-box overflow-x-auto ring-1"
    >
      <table class="table">
        <thead class="bg-base-200/50 text-base-content uppercase">
          <tr>
            <th :for={{_name, %{label: label}} <- action_fields(@field_options.child_fields, :index)} class="font-medium">
              {label}
            </th>
            <th :for={{_name, %{label: label}} <- action_fields(@field_options.pivot_fields, :index)} class="font-medium">
              {label}
            </th>
            <th>
              <span class="sr-only">{Backpex.__("Actions", @live_resource)}</span>
            </th>
          </tr>
        </thead>
        <tbody class="text-base-content/75">
          <tr :for={{listable, index} <- Enum.with_index(@listables)}>
            <td :for={{name, field_options} = field <- action_fields(@field_options.child_fields, :index)}>
              {live_component(
                assign(assigns,
                  id: "child_table_#{name}_#{index}",
                  module: field_options.module,
                  name: name,
                  field_options: field_options,
                  field: field,
                  value: Map.get(listable.child, name),
                  type: :index
                )
              )}
            </td>
            <td :for={{name, field_options} = field <- action_fields(@field_options.pivot_fields, :index)}>
              {live_component(
                assign(assigns,
                  id: "pivot_table_#{name}_#{index}",
                  module: field_options.module,
                  name: name,
                  field_options: field_options,
                  field: field,
                  value: Map.get(listable.pivot, name),
                  type: :index
                )
              )}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  @impl Backpex.Field
  def render_form(assigns) do
    %{field: assoc_field} = assigns = assign_fallback_child_fields(assigns)
    %{form: form, changeset: changeset, association: association} = assigns

    all_items =
      Enum.uniq_by(assigns.option_records ++ assigns.linked_records, &Map.get(&1, association.child.related_key))

    {_assoc_field_name, assoc_field_options} = assoc_field
    editables = editables(form, changeset, association, pivot_primary_key(association, assoc_field_options))

    listables =
      editables
      |> Enum.map(fn editable ->
        edited = Changeset.apply_changes(editable.source)
        relational_id = Map.get(edited, association.child.owner_key)
        item = Enum.filter(all_items, &(Map.get(&1, association.child.related_key) == relational_id)) |> List.first()
        item = if is_nil(item), do: %{}, else: item

        %{
          index: editable.index,
          has_error: editable.errors != [],
          pivot: Map.take(edited, Enum.map(assoc_field_options.pivot_fields, fn {name, _field_options} -> name end)),
          child: Map.take(item, Enum.map(assoc_field_options.child_fields, fn {name, _field_options} -> name end))
        }
      end)
      |> maybe_sort_by(assigns)

    live_resource = assoc_field_options.live_resource
    singular_name = live_resource.singular_name()

    relational_title = Backpex.__({"Attach %{resource}", %{resource: singular_name}}, live_resource)

    assigns =
      assigns
      |> assign(editables: editables)
      |> assign(listables: listables)
      |> assign(owner_key: association.child.owner_key)
      |> assign(relational_title: relational_title)
      |> assign(association: association)
      |> assign(errors: field_errors(form[association.pivot.field], assoc_field_options, assigns))
      |> assign_new(:newest_relational, fn -> nil end)

    ~H"""
    <div>
      <Layout.field_container>
        <:label align={Backpex.Field.align_label(@field_options, assigns, :top)}>
          <Layout.input_label id={"has-many-through-label-#{@name}"} as="span" text={@field_options[:label]} />
        </:label>

        <%!-- A readonly table has no buttons to focus, so the wrapper takes focus to let a keyboard scroll it --%>
        <div
          :if={@listables != []}
          role={@readonly && "region"}
          tabindex={@readonly && "0"}
          aria-labelledby={@readonly && "has-many-through-label-#{@name}"}
          class="ring-base-content/10 rounded-box mb-4 overflow-x-auto ring-1"
        >
          <table class="table" aria-labelledby={"has-many-through-label-#{@name}"}>
            <thead class="bg-base-200/50 text-base-content uppercase">
              <tr>
                <th
                  :for={{_name, %{label: label}} <- action_fields(@field_options.child_fields, :index)}
                  class="font-medium"
                >
                  {label}
                </th>
                <th
                  :for={{_name, %{label: label}} <- action_fields(@field_options.pivot_fields, :index)}
                  class="font-medium"
                >
                  {label}
                </th>
                <th :if={not @readonly}>
                  <span class="sr-only">{Backpex.__("Actions", @live_resource)}</span>
                </th>
              </tr>
            </thead>
            <tbody class="text-base-content/90">
              <tr
                :for={{listable, index} <- Enum.with_index(@listables)}
                class="border-b-[1px] border-base-content/10 last:border-b-0"
              >
                <td :for={{name, field_options} <- action_fields(@field_options.child_fields, :index)}>
                  {live_component(
                    assign(assigns,
                      id: "child_table_#{name}_#{index}",
                      module: field_options.module,
                      field_options: field_options,
                      value: Map.get(listable.child, name),
                      type: :index
                    )
                  )}
                </td>
                <td :for={{name, field_options} <- action_fields(@field_options.pivot_fields, :index)}>
                  {live_component(
                    assign(assigns,
                      id: "pivot_table_#{name}_#{index}",
                      module: field_options.module,
                      field_options: field_options,
                      value: Map.get(listable.pivot, name),
                      type: :index
                    )
                  )}
                </td>
                <td :if={not @readonly}>
                  <div class="flex items-center space-x-2">
                    <button
                      class="cursor-pointer"
                      type="button"
                      phx-click={open_modal("edit-relational-modal-#{listable.index}")}
                      aria-label={
                        Backpex.__({"Edit relation with index %{index}", %{index: listable.index}}, @live_resource)
                      }
                    >
                      <Backpex.HTML.CoreComponents.icon name="hero-pencil-square" class="h-5 w-5" />
                    </button>
                    <button
                      class="cursor-pointer"
                      type="button"
                      phx-click="detach-relational"
                      phx-target={@myself}
                      phx-value-index={listable.index}
                      aria-label={
                        Backpex.__({"Detach relation with index %{index}", %{index: listable.index}}, @live_resource)
                      }
                    >
                      <Backpex.HTML.CoreComponents.icon name="hero-trash" class="h-5 w-5" />
                    </button>
                    <div
                      :if={listable.has_error}
                      aria-label={
                        Backpex.__({"Error in relation with index %{index}", %{index: listable.index}}, @live_resource)
                      }
                    >
                      <Backpex.HTML.CoreComponents.icon name="hero-exclamation-triangle" class="text-error h-5 w-5" />
                    </div>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>

        <.modal
          :for={e <- @editables}
          id={"edit-relational-modal-#{e.index}"}
          box_class="max-w-5xl"
          title={@relational_title}
          open={@newest_relational === e.index}
          close_label={Backpex.__("Close modal", @live_resource)}
        >
          <div class="py-3">
            <input
              :for={{key, value} <- e.hidden}
              id={Phoenix.HTML.Form.input_id(e, key)}
              name={Phoenix.HTML.Form.input_name(e, key)}
              type="hidden"
              value={value}
            />
            <.select_relational_field
              form={e}
              hide_label={@hide_label}
              label={@field_options.live_resource.singular_name()}
              owner_key={@owner_key}
              options={@options}
              selected_options={linked_options(@linked_records, assigns)}
              prompt={@prompt}
              search={OptionsQuery.search?(@field_options)}
              on_search={OptionsQuery.server_search?(@field_options) && "search"}
              show_more={@show_more}
              target={@myself}
              readonly={@readonly}
              live_resource={@live_resource}
            />
            <%= for {name, _field_options} <- @field_options.pivot_fields do %>
              {pivot_field(assign(assigns, name: name, form: e, readonly: @readonly))}
            <% end %>
          </div>
          <div class="bg-base-200 flex justify-end space-x-4 px-6 py-3">
            <button
              type="button"
              class="btn btn-primary"
              phx-click={close_modal("edit-relational-modal-#{e.index}")}
              phx-target={@myself}
            >
              {Backpex.__("Apply", @live_resource)}
            </button>
          </div>
        </.modal>

        <%!-- The errors of the rows are in their modals. These are the ones of the field, e.g. a record that is no option. --%>
        <Backpex.HTML.Form.error :for={msg <- @errors} class="mb-4">{msg}</Backpex.HTML.Form.error>

        <button
          disabled={@readonly}
          type="button"
          class="btn btn-sm btn-outline btn-primary"
          phx-click="new-relational"
          phx-target={@myself}
        >
          {@relational_title}
        </button>

        <%= if help_text = Backpex.Field.help_text(@field_options, assigns) do %>
          <Backpex.HTML.Form.help_text class="mt-1">{help_text}</Backpex.HTML.Form.help_text>
        <% end %>
      </Layout.field_container>
    </div>
    """
  end

  # A readonly field renders no buttons to add or detach entries, but a crafted client can still send their events.
  @impl Phoenix.LiveComponent
  def handle_event(event, _params, %{assigns: %{readonly: true}} = socket)
      when event in ["new-relational", "detach-relational"] do
    noreply(socket)
  end

  @impl Phoenix.LiveComponent
  def handle_event("search", params, socket) do
    socket
    |> OptionsQuery.handle_search(params, &options_opts/1)
    |> noreply()
  end

  @impl Phoenix.LiveComponent
  def handle_event("show-more", _params, socket) do
    socket
    |> OptionsQuery.handle_show_more(&options_opts/1)
    |> noreply()
  end

  @impl Phoenix.LiveComponent
  def handle_event("new-relational", _params, socket) do
    %{changeset: changeset, association: association} = socket.assigns

    existing = get_change_or_field(changeset, association.pivot.field)
    all_assocs = Enum.concat(existing, [%{}])

    put_assoc(association.pivot.field, all_assocs)

    socket
    |> assign(:newest_relational, Enum.count(existing))
    |> noreply()
  end

  @impl Phoenix.LiveComponent
  def handle_event("detach-relational", %{"index" => index}, socket) do
    %{changeset: changeset, association: association, field_options: field_options} = socket.assigns

    existing = get_change_or_field(changeset, association.pivot.field)

    # `index` is client-controlled. An index that is not a position in the list is ignored.
    with true <- is_binary(index),
         {index, ""} when index >= 0 <- Integer.parse(index),
         {to_delete, rest} when to_delete != nil <- List.pop_at(existing, index) do
      primary_key = pivot_primary_key(association, field_options)

      updated =
        if Changeset.change(to_delete).data |> Map.get(primary_key) == nil do
          rest
        else
          # mark item for deletion in changeset
          List.replace_at(
            existing,
            index,
            %{Changeset.change(to_delete) | action: :delete}
          )
        end

      put_assoc(association.pivot.field, updated)
    end

    {:noreply, socket}
  end

  defp field_errors(form_field, field_options, assigns) do
    translate_error_fun = Backpex.Field.translate_error_fun(field_options, assigns)

    Backpex.HTML.Form.translate_form_errors(form_field.errors, translate_error_fun)
  end

  defp action_fields(fields, action) do
    # Currently, the fields are only filtered by action, not by the fields `can?` option.
    # See https://github.com/naymspace/backpex/pull/1271
    LiveResource.fields_by_action(fields, action)
  end

  defp assign_fallback_child_fields(assigns) do
    case Map.has_key?(assigns.field_options, :child_fields) do
      true ->
        assigns

      false ->
        # It's currently not supported to add a `can?` options to the child fields. Therefore we
        # are passing an empty map as the assigns.
        # See https://github.com/naymspace/backpex/pull/1271
        fields = assigns.field_options.live_resource.fields(:index, %{})
        new_field_options = Map.put(assigns.field_options, :child_fields, fields)

        assigns
        |> assign(:field, {assigns.name, new_field_options})
        |> assign(:field_options, new_field_options)
    end
  end

  @impl Backpex.Field
  def association?(_field), do: true

  # The pivot entries come from the client, so the form links only options of the select, or the children the item is
  # already linked to. The item may stay linked to a child that is no longer an option. The entries reach the changeset
  # through the params or, when the params have no entries, through the assocs of the form, which the buttons of the
  # field build from earlier params. `cast_assoc` replaces the entries of the assocs with the ones of the params.
  @impl Backpex.Field
  def before_changeset(changeset, attrs, _metadata, {name, _field_options} = field, assigns) do
    %{pivot: pivot, child: child} = association(assigns.live_resource, name)
    linked_ids = changeset.data |> Map.get(pivot.field) |> linked_ids(child.owner_key)
    assigns = OptionsQuery.put_submitted_form(assigns, changeset, attrs)

    submitted_ids =
      case Map.fetch(attrs, Atom.to_string(pivot.field)) do
        {:ok, entries} -> submitted_ids(entries, child.owner_key)
        :error -> assigns |> Map.get(:assocs, []) |> Keyword.get(pivot.field, []) |> stored_ids(child.owner_key)
      end

    with {:ok, ids} <- to_strings(submitted_ids),
         true <- options?(Enum.uniq(ids) -- linked_strings(linked_ids), child, field, assigns) do
      changeset
    else
      # Ecto's message and metadata for a value outside the allowed ones, so the error translation of the app applies.
      _invalid -> Changeset.add_error(changeset, pivot.field, "is invalid", validation: :inclusion)
    end
  end

  defp linked_ids(entries, owner_key) when is_list(entries) do
    entries |> Enum.map(&Map.get(&1, owner_key)) |> Enum.reject(&is_nil/1)
  end

  defp linked_ids(_not_loaded, _owner_key), do: []

  # The form sends the pivot entries as a map of indexes to params, a client may send a list.
  defp submitted_ids(entries, owner_key) when is_map(entries), do: submitted_ids(Map.values(entries), owner_key)

  defp submitted_ids(entries, owner_key) when is_list(entries) do
    entries
    |> Enum.filter(&is_map/1)
    |> Enum.map(&Map.get(&1, Atom.to_string(owner_key)))
    |> Enum.reject(&(&1 in [nil, ""]))
  end

  defp submitted_ids(_entries, _owner_key), do: []

  # The entries the buttons put into the assocs: changesets, the linked structs and empty maps for new entries.
  defp stored_ids(entries, owner_key) do
    entries
    |> Enum.reject(&match?(%Changeset{action: action} when action in [:delete, :replace], &1))
    |> Enum.map(fn
      %Changeset{} = changeset -> Changeset.get_field(changeset, owner_key)
      entry -> Map.get(entry, owner_key)
    end)
    |> Enum.reject(&(&1 in [nil, ""]))
  end

  # The form renders the ids as strings, so the submitted ids are compared as strings. An id in another spelling, e.g.
  # with a leading zero, counts as another id and has to be an option. Anything else, e.g. a map, is no id.
  defp to_strings(ids) do
    Enum.reduce_while(ids, {:ok, []}, fn
      id, {:ok, acc} when is_binary(id) or is_integer(id) -> {:cont, {:ok, [to_string(id) | acc]}}
      _id, _acc -> {:halt, :error}
    end)
  end

  # The linked ids are stored values, e.g. a `Decimal` of a custom key type. One without a text form doesn't count as
  # linked, so a submitted id equal to it has to be an option.
  defp linked_strings(ids), do: for(id <- ids, String.Chars.impl_for(id), do: to_string(id))

  defp options?([], _child, _field, _assigns), do: true

  defp options?(ids, child, field, assigns) do
    %{related_key: related_key} = child
    criteria = [ids: ids, key: related_key]
    {:ok, options} = Resource.list_options(field, criteria, assigns, assigns.live_resource)
    option_ids = Enum.map(options, &to_string(Map.get(&1, related_key)))

    ids -- option_ids == []
  end

  # The form submits the entries of the pivot association. An entry keeps only the params of its inputs: the primary
  # key of the pivot, the select of the related item and the pivot fields.
  @impl Backpex.Field
  def param_keys({name, field_options}, assigns) do
    %{pivot: pivot} = association(assigns.live_resource, name)

    pivot_keys =
      field_options
      |> Map.get(:pivot_fields, [])
      |> Enum.flat_map(fn {_name, pivot_options} = pivot_field ->
        pivot_options.module.param_keys(pivot_field, assigns)
      end)

    entry_keys =
      [pivot.owner_key | pivot.primary_key]
      |> Enum.map(&Atom.to_string/1)
      |> Enum.concat(pivot_keys)

    [{Atom.to_string(pivot.field), entry_keys}]
  end

  attr :name, :atom, required: true
  attr :form, :any, required: true
  attr :readonly, :boolean, default: false

  defp pivot_field(assigns) do
    name = assigns.name

    field_options =
      assigns.field_options.pivot_fields
      |> Keyword.get(name)

    assigns
    |> assign(:name, name)
    |> assign(:field_options, field_options)
    |> assign(:id, "pivot_modal_#{name}_#{assigns.form.index}")
    |> assign(:module, field_options.module)
    |> assign(:lv_uploads, assigns[:uploads])
    |> assign(:type, :form)
    |> live_component()
  end

  defp put_assoc(key, value) do
    send(self(), {:put_assoc, {key, value}})
  end

  defp get_change_or_field(changeset, key) do
    with nil <- Changeset.get_change(changeset, key) do
      Changeset.get_field(changeset, key, [])
    end
  end

  defp linked_options(linked_records, assigns),
    do: Enum.map(linked_records, &OptionsQuery.to_option(&1, options_opts(assigns)))

  @doc false
  def validate_config!(field, live_resource) do
    field
    |> super(live_resource)
    |> OptionsQuery.validate_search!(field, live_resource)
  end

  defp association(live_resource, field_name) do
    %{through: through} = Resource.association(field_name, live_resource)
    pivot = List.first(through)
    child = List.last(through)

    %{
      pivot: %{
        field: pivot.field,
        owner_key: child.owner_key,
        primary_key: pivot.primary_key
      },
      child: %{
        field: child.field,
        owner_key: child.owner_key,
        related_key: child.related_key
      }
    }
  end

  # The key that tells whether a pivot item is saved. Pivot schemas with a composite primary key or without one are not
  # supported: for them the primary key of the child LiveResource is read from the pivot item, as it was for all pivots.
  defp pivot_primary_key(association, field_options) do
    case association.pivot.primary_key do
      [primary_key] -> primary_key
      _other -> field_options.live_resource.config(:primary_key)
    end
  end

  defp editables(form, changeset, association, primary_key) do
    deleted_ids =
      case Changeset.get_change(changeset, association.pivot.field) do
        nil ->
          []

        changes ->
          Enum.filter(changes, &(&1.action == :delete))
          |> Enum.map(&Map.get(&1.data, primary_key))
      end

    form.impl.to_form(form.source, form, association.pivot.field, [])
    |> Enum.filter(fn item ->
      !Enum.member?(deleted_ids, Map.get(item.data, primary_key))
    end)
  end

  defp maybe_sort_by([%{child: _child} | _tail] = items, %{field_options: %{sort_by: column_names}} = _assigns) do
    items
    |> Enum.sort_by(fn item ->
      column_names
      |> Enum.map(&{&1, Map.get(item.child, &1)})
      |> Keyword.values()
      |> Enum.map_join(&to_string/1)
      |> String.downcase()
    end)
  end

  defp maybe_sort_by(items, _assigns) do
    items
  end

  attr :form, :any, required: true
  attr :hide_label, :boolean, required: true
  attr :label, :string, required: true
  attr :owner_key, :atom, required: true
  attr :options, :list, required: true
  attr :selected_options, :list, required: true
  attr :prompt, :string, required: true
  attr :search, :any, required: true
  attr :on_search, :any, required: true
  attr :show_more, :boolean, required: true
  attr :target, :any, required: true
  attr :readonly, :boolean, default: false
  attr :live_resource, :atom, required: true

  defp select_relational_field(assigns) do
    assigns = assign(assigns, :label_id, "#{assigns.form[assigns.owner_key].id}-label")

    ~H"""
    <Layout.field_container>
      <:label :if={not @hide_label}>
        <Layout.input_label id={@label_id} for={"#{@form[@owner_key].id}-trigger"} text={@label} />
      </:label>
      <%!--
        With server search, the options are one page of all options. The related records of the entries are passed
        on their own, as they may be on no loaded page.
      --%>
      <Combobox.field_select
        field={@form[@owner_key]}
        options={@options}
        selected_options={@selected_options}
        placeholder={@prompt}
        search={@search}
        on_search={@on_search}
        readonly={@readonly}
        live_resource={@live_resource}
        phx-target={@on_search && @target}
        aria-labelledby={not @hide_label && @label_id}
        aria-label={@hide_label && @label}
      >
        <:footer :if={@show_more}>
          <button type="button" phx-click="show-more" phx-target={@target} class="link block text-sm">
            {Backpex.__("Show more", @live_resource)}
          </button>
        </:footer>
      </Combobox.field_select>
    </Layout.field_container>
    """
  end
end
