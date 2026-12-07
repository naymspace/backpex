# quokka:skip-module-directive-reordering
defmodule Backpex.Fields.HasMany do
  @config_schema [
    display_field: [
      doc: "The field of the relation to be used for searching, ordering and displaying values.",
      type: :atom,
      required: true
    ],
    display_field_form: [
      doc: "The field to be used to display form values.",
      type: :atom
    ],
    live_resource: [
      doc: """
      The live resource of the association. The field links the items to their show view with it (see `:link_assocs`)
      and takes the primary key of the items from its config. Without it, the items are not linked and the primary key
      comes from the schema of the association.
      """,
      type: :atom
    ],
    link_assocs: [
      doc: "Whether to automatically generate links to the association items.",
      type: :boolean,
      default: true
    ],
    options_query: [
      doc: """
      Manipulates the list of available options in the multi select.

      The form of the field also checks the submitted records against the options query: it links only options. A
      linked record that is no longer an option is unlinked when the form is saved. The check only runs for a field
      that is part of the form and not readonly, so the options query is no replacement for a check in your changeset.

      Defaults to `fn (query, _field) -> query end` which returns all entries.
      """,
      type: {:fun, 2}
    ],
    prompt: [
      doc: """
      The text to be displayed when no options are selected or function that receives the assigns.

      The default value is `"Select options..."`.
      """,
      type: {:or, [:string, {:fun, 1}]}
    ],
    not_found_text: [
      doc: """
      The text to be displayed when no options are found.

      The default value is `"No options found"`.
      """,
      type: :string
    ],
    query_limit: [
      doc: "Limit passed to the query to fetch new items. Set to `nil` to have no limit.",
      type: {:or, [:non_neg_integer, nil]},
      default: 10
    ]
  ]

  @moduledoc """
  A field for handling a `has_many` or `many_to_many` relation.

  This field can not be orderable or searchable.

  ## Field-specific options

  See `Backpex.Field` for general field options.

  #{NimbleOptions.docs(@config_schema)}

  ## Example

      @impl Backpex.LiveResource
      def fields do
      [
        posts: %{
          module: Backpex.Fields.HasMany,
          label: "Posts",
          display_field: :title,
          options_query: &where(&1, [user], user.role == :admin),
          live_resource: DemoWeb.PostLive
        }
      ]
      end
  """
  use Backpex.Field, config_schema: @config_schema

  import Ecto.Query

  alias Backpex.Adapters.Ecto, as: EctoAdapter
  alias Backpex.Authorization
  alias Backpex.HTML.Form
  alias Backpex.Router

  require Backpex

  @impl Phoenix.LiveComponent
  def update(assigns, socket) do
    socket
    |> assign(assigns)
    |> apply_action(assigns.type)
    |> ok()
  end

  defp apply_action(socket, :index) do
    assign_new(socket, :link_assocs, fn -> socket.assigns.field_options[:link_assocs] end)
  end

  defp apply_action(socket, :form) do
    %{assigns: %{field_options: field_options} = assigns} = socket

    socket
    |> assign_new(:prompt, fn -> prompt(assigns, field_options) end)
    |> assign_new(:not_found_text, fn ->
      field_options[:not_found_text] || Backpex.__("No options found", socket.assigns.live_resource)
    end)
    |> assign_new(:search_input, fn -> "" end)
    |> maybe_assign_options()
    |> assign_selected()
    |> assign_form_errors()
  end

  defp apply_action(socket, _type), do: socket

  @impl Backpex.Field
  def render_value(assigns) do
    ~H"""
    <div class={[@live_action in [:index, :resource_action] && "truncate"]}>
      {if @value == [], do: raw("&mdash;")}

      <div class={["flex", @live_action == :show && "flex-wrap"]}>
        <.intersperse :let={item} enum={@value |> Enum.sort_by(&Map.get(&1, display_field(@field)), :asc)}>
          <:separator>
            ,&nbsp;
          </:separator>
          {item(assign(assigns, item: item))}
        </.intersperse>
      </div>
    </div>
    """
  end

  @impl Backpex.Field
  def render_form(assigns) do
    field_id = assigns.form[assigns.name].id
    label_id = Map.get(assigns, :aria_labelledby) || "#{field_id}-label"

    assigns =
      assigns
      |> assign(:labelledby, "#{label_id} #{field_id}-selection")
      |> assign(:help_text, Backpex.Field.help_text(assigns.field_options, assigns))

    ~H"""
    <div id={"has-many-#{@name}"}>
      <Layout.field_container>
        <:label :if={not @hide_label} align={Backpex.Field.align_label(@field_options, assigns)}>
          <Layout.input_label id={"#{@form[@name].id}-label"} as="span" text={@field_options[:label]} />
        </:label>

        <Backpex.HTML.CoreComponents.dropdown id={"has-many-dropdown-#{@name}"} class="w-full" readonly={@readonly}>
          <:trigger
            class={[
              "block h-fit w-full p-2",
              not @readonly && "input",
              not @readonly && @errors == [] && "bg-transparent",
              not @readonly && @errors != [] && "input-error bg-error/10",
              @readonly && "rounded-field border-(length:--border) border min-h-10",
              Backpex.HTML.Form.readonly_input_class(@readonly),
              @readonly && @errors != [] && "border-error bg-error/10"
            ]}
            aria_labelledby={@labelledby}
          >
            <div id={"#{@form[@name].id}-selection"} class="flex h-full w-full flex-wrap items-center gap-1 px-2">
              <p :if={@selected == []} class="p-0.5 text-sm">{@prompt}</p>
              <.badge
                :for={{label, value} <- @selected}
                label={label}
                value={value}
                readonly={@readonly}
                name={@name}
              />
            </div>
          </:trigger>
          <:menu class="w-full overflow-y-auto">
            <div class="max-h-72 p-2">
              <%!-- Search Input --%>
              <input
                type="search"
                name={"#{@name}_search"}
                class="input input-sm mb-2 w-full"
                placeholder={Backpex.__("Search", @live_resource)}
                value={@search_input}
                phx-change="search"
                phx-target={@myself}
              />

              <%!-- Empty State --%>
              <p :if={@options == []} class="mt-2 w-full">{@not_found_text}</p>

              <%!-- Toggle all button --%>
              <.toggle_all
                :if={Enum.any?(@options)}
                live_resource={@live_resource}
                name={@name}
                form={@form}
                all_selected={@all_selected}
              />

              <%!-- Hidden input to make sure the change is always present, even if no options are selected --%>
              <input class="hidden" name={"#{@form[@name].name}[]"} value="" tabindex="-1" aria-hidden="true" />

              <%!-- Hidden Options --%>
              <.hidden_option
                :for={value <- @selected_ids}
                :if={value not in @options_ids}
                form={@form}
                value={value}
                name={@name}
              />

              <%!-- Options --%>
              <div class="my-2 w-full">
                <.option
                  :for={{label, value} <- @options}
                  class="mt-2"
                  form={@form}
                  name={@name}
                  label={label}
                  value={value}
                  selected={value in @selected_ids}
                />
              </div>

              <.show_more_button :if={@show_more} live_resource={@live_resource} event_target={@myself} />
            </div>
          </:menu>
        </Backpex.HTML.CoreComponents.dropdown>

        <Form.error :for={msg <- @errors} class="mt-1">{msg}</Form.error>

        <Backpex.HTML.Form.help_text :if={@help_text} class="mt-1">
          {@help_text}
        </Backpex.HTML.Form.help_text>
      </Layout.field_container>
    </div>
    """
  end

  attr :class, :any, default: nil
  attr :label, :string, required: true
  attr :value, :string, required: true
  attr :name, :string, required: true
  attr :selected, :boolean, required: true
  attr :form, Phoenix.HTML.Form, required: true

  defp option(assigns) do
    ~H"""
    <label class={["flex cursor-pointer items-center gap-x-2", @class]}>
      <input
        id={"has-many-#{@name}-checkbox-value-#{@value}"}
        type="checkbox"
        name={"#{@form[@name].name}[]"}
        value={@value}
        checked={@selected}
        class="checkbox checkbox-sm checkbox-primary"
      />
      <span class="label-text">
        {@label}
      </span>
    </label>
    """
  end

  attr :value, :string, required: true
  attr :name, :string, required: true
  attr :form, Phoenix.HTML.Form, required: true

  defp hidden_option(assigns) do
    ~H"""
    <input
      id={"has-many-#{@name}-checkbox-value-#{@value}"}
      type="checkbox"
      value={@value}
      name={"#{@form[@name].name}[]"}
      class="hidden"
      checked
      tabindex="-1"
      aria-hidden="true"
    />
    """
  end

  attr :class, :any, default: nil
  attr :live_resource, :atom, required: true
  attr :all_selected, :boolean, required: true
  attr :name, :string, required: true
  attr :form, Phoenix.HTML.Form, required: true

  defp toggle_all(assigns) do
    {param, button_text} =
      if assigns.all_selected,
        do: {"#{assigns.name}_deselect_all", Backpex.__("Deselect all", assigns.live_resource)},
        else: {"#{assigns.name}_select_all", Backpex.__("Select all", assigns.live_resource)}

    assigns =
      assigns
      |> assign(:button_name, PhoenixForm.input_name(assigns.form, param))
      |> assign(:button_text, button_text)

    # LiveView sends the button's name with the change event it dispatches, as for any other form input.
    ~H"""
    <button
      type="button"
      name={@button_name}
      value=""
      phx-click={JS.dispatch("change")}
      class={["link block text-sm", @class]}
    >
      {@button_text}
    </button>
    """
  end

  attr :readonly, :boolean, default: false
  attr :name, :string, required: true
  attr :label, :string, required: true
  attr :value, :string, required: true

  defp badge(%{readonly: true} = assigns) do
    ~H"""
    <span class="badge badge-sm badge-soft">{@label}</span>
    """
  end

  defp badge(assigns) do
    ~H"""
    <div class="badge badge-sm badge-soft badge-primary pointer-events-auto pr-2">
      <span>{@label}</span>
      <label
        class="flex cursor-pointer items-center"
        for={"has-many-#{@name}-checkbox-value-#{@value}"}
        aria-hidden="true"
        data-no-dropdown-toggle
      >
        <Backpex.HTML.CoreComponents.icon name="hero-x-mark" class="size-4 scale-105 hover:scale-110" />
      </label>
    </div>
    """
  end

  attr :live_resource, :atom, required: true
  attr :event_target, :any, required: true

  defp show_more_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="show-more"
      phx-target={@event_target}
      class="link mb-2 text-sm"
    >
      {Backpex.__("Show more", @live_resource)}
    </button>
    """
  end

  @impl Phoenix.LiveComponent
  def handle_event("search", params, socket) do
    search_input = Map.get(params, to_string(socket.assigns.name) <> "_search", "")

    socket
    |> assign(:offset, 0)
    |> assign(:search_input, search_input)
    |> assign_options()
    |> noreply()
  end

  @impl Phoenix.LiveComponent
  def handle_event("show-more", _params, socket) do
    %{assigns: %{field_options: field_options, offset: offset, options: options}} = socket

    socket
    |> assign(:offset, field_options[:query_limit] + offset)
    |> assign_options(options)
    |> noreply()
  end

  @impl Backpex.Field
  def display_field({_name, field_options}), do: Map.get(field_options, :display_field)

  @impl Backpex.Field
  def association?(_field), do: true

  # The "Select all" and "Deselect all" buttons submit their own params.
  @impl Backpex.Field
  def param_keys({name, _field_options}, _assigns) do
    name = Atom.to_string(name)

    [name, name <> "_select_all", name <> "_deselect_all"]
  end

  @impl Backpex.Field
  def schema({name, _field_options}, schema) do
    schema.__schema__(:association, name)
    |> Map.get(:queryable)
  end

  @impl Backpex.Field
  def before_changeset(changeset, attrs, _metadata, repo, field, assigns) do
    {field_name, _field_options} = field
    schema = schema(field, changeset.data.__struct__)
    field_name_string = to_string(field_name)

    new_assocs = get_new_assocs(attrs, field_name_string, schema, repo, field, assigns)

    if is_nil(new_assocs) do
      changeset
    else
      Ecto.Changeset.put_assoc(changeset, field_name, new_assocs)
    end
  end

  defp get_new_assocs(attrs, field_name_string, schema, repo, {_name, field_options} = field, assigns) do
    cond do
      # It is important add empty maps when selecting or deselecting all items to force the list to be always present
      # in the changes. Otherwise it would not work if the item already contains all items ("select all") or
      # none items ("deselect all"). "Select all" selects the options, so the options query applies, as for the ids.
      Map.has_key?(attrs, field_name_string <> "_select_all") ->
        [%{} | schema |> maybe_options_query(field_options, assigns) |> repo.all()]

      Map.has_key?(attrs, field_name_string <> "_deselect_all") ->
        [%{}]

      assoc_ids = Map.get(attrs, field_name_string) ->
        get_assocs_by_ids(assoc_ids, schema, repo, field, assigns)

      true ->
        nil
    end
  end

  defp get_assocs_by_ids(assoc_ids, schema, repo, {_name, field_options} = field, assigns) do
    case assoc_ids do
      ids when is_list(ids) and ids != [] ->
        filtered_ids = Enum.reject(ids, &(&1 == ""))
        primary_key = primary_key(field, schema)

        schema
        |> where([x], field(x, ^primary_key) in ^filtered_ids)
        |> maybe_options_query(field_options, assigns)
        |> repo.all()

      "" ->
        []

      _other ->
        nil
    end
  end

  defp item(assigns) do
    %{field: field, item: item} = assigns

    assigns =
      assigns
      |> assign(:display_text, Map.get(item, display_field(field)))
      |> assign_link()

    ~H"""
    <%= if is_nil(@link) do %>
      <span>
        {HTML.pretty_value(@display_text)}
      </span>
    <% else %>
      <.link navigate={@link} class="hover:underline">
        {@display_text}
      </.link>
    <% end %>
    """
  end

  defp assign_link(assigns) do
    %{
      socket: socket,
      field_options: field_options,
      item: item,
      params: params,
      link_assocs: link_assocs
    } = assigns

    live_resource = Map.get(field_options, :live_resource)

    link =
      if link_assocs and not is_nil(live_resource) and Authorization.can?(live_resource, assigns, :show, item) do
        Router.get_path(socket, live_resource, params, :show, item)
      end

    assign(assigns, :link, link)
  end

  # The options query may depend on other assigns, e.g. a value of the form. The options are loaded again whenever the
  # resulting query changes.
  defp maybe_assign_options(socket) do
    query = options_base_query(socket.assigns)

    if Map.get(socket.assigns, :options_base_query) == query do
      socket
    else
      socket = assign(socket, options_base_query: query, offset: 0)

      socket
      |> assign(:options_count, count_options(socket.assigns))
      |> assign_options()
    end
  end

  defp options_base_query(assigns) do
    %{field_options: field_options} = assigns
    queryable = queryable(assigns)

    from(queryable, as: ^EctoAdapter.name_by_schema(queryable))
    |> maybe_options_query(field_options, assigns)
  end

  defp assign_options(socket, other_options \\ []) do
    %{assigns: %{field_options: field_options, search_input: search_input, offset: offset} = assigns} = socket
    limit = field_options[:query_limit]

    options = other_options ++ options(assigns, offset: offset, limit: limit, search: search_input)

    show_more = count_options(assigns, search: search_input) > length(options)

    socket
    |> assign(:options, options)
    |> assign(:options_ids, Enum.map(options, fn {_label, value} -> value end))
    |> assign(:show_more, show_more)
  end

  defp options(assigns, opts) do
    %{field: field, field_options: field_options, options_base_query: query} = assigns
    repo = assigns.live_resource.adapter_config(:repo)
    primary_key = primary_key(field, queryable(assigns))

    query
    |> maybe_search_query(query.from.as, field_options, display_field(field), Keyword.get(opts, :search))
    |> maybe_offset_query(Keyword.get(opts, :offset))
    |> maybe_limit_query(Keyword.get(opts, :limit))
    |> repo.all()
    |> Enum.map(fn item ->
      {Map.get(item, display_field_form(field)), Map.fetch!(item, primary_key)}
    end)
  end

  defp maybe_limit_query(query, nil), do: query
  defp maybe_limit_query(query, limit), do: query |> limit(^limit)

  defp maybe_offset_query(query, nil), do: query
  defp maybe_offset_query(query, offset), do: query |> offset(^offset)

  defp maybe_options_query(query, %{options_query: options_query}, assigns), do: options_query.(query, assigns)
  defp maybe_options_query(query, _field_options, _assigns), do: query

  defp maybe_search_query(query, _schema_name, _field_options, _display_field, nil), do: query

  defp maybe_search_query(query, schema_name, field_options, display_field, search_input) do
    if String.trim(search_input) == "" do
      query
    else
      search_input = Backpex.Adapters.Ecto.search_pattern(search_input)
      select = Map.get(field_options, :select)

      if select do
        where(query, ^dynamic(ilike(^select, ^search_input)))
      else
        where(query, [{^schema_name, schema_name}], ilike(field(schema_name, ^display_field), ^search_input))
      end
    end
  end

  defp count_options(assigns, opts \\ []) do
    %{field: field, field_options: field_options, options_base_query: query} = assigns
    repo = assigns.live_resource.adapter_config(:repo)

    query
    |> maybe_search_query(query.from.as, field_options, display_field(field), Keyword.get(opts, :search))
    |> subquery()
    |> repo.aggregate(:count)
  end

  def assign_selected(socket) do
    primary_key = primary_key(socket.assigns.field, queryable(socket.assigns))

    selected_ids = extract_selected_ids(socket.assigns.form[socket.assigns.name].value, primary_key)
    selected_items = fetch_selected_items(socket, selected_ids)

    # Items that are no longer options, e.g. because a value the options query depends on changed, are deselected.
    socket
    |> assign(:selected, selected_items)
    |> assign(:selected_ids, Enum.map(selected_items, fn {_label, id} -> id end))
    |> assign(:all_selected, length(selected_items) == socket.assigns.options_count)
  end

  defp fetch_selected_items(socket, selected_ids) do
    {from_options, to_fetch} = separate_selected_items(selected_ids, socket.assigns.options)
    from_db = fetch_from_db(to_fetch, socket)

    from_options ++ from_db
  end

  defp separate_selected_items(selected_ids, options) do
    options_map = Map.new(options, fn {label, id} -> {id, {label, id}} end)

    Enum.reduce(selected_ids, {[], []}, fn id, {from_options, to_fetch} ->
      case Map.get(options_map, id) do
        nil -> {from_options, [id | to_fetch]}
        item -> {[item | from_options], to_fetch}
      end
    end)
  end

  defp fetch_from_db([], _socket), do: []

  defp fetch_from_db(ids_to_fetch, socket) do
    repo = socket.assigns.live_resource.adapter_config(:repo)
    primary_key = primary_key(socket.assigns.field, queryable(socket.assigns))

    socket.assigns.options_base_query
    |> where([x], field(x, ^primary_key) in ^ids_to_fetch)
    |> repo.all()
    |> Enum.map(fn item ->
      {Map.get(item, display_field_form(socket.assigns.field)), Map.fetch!(item, primary_key)}
    end)
  end

  defp queryable(%{live_resource: live_resource, field: field}) do
    schema(field, live_resource.adapter_config(:schema))
  end

  # The primary key of the related items: as configured in their LiveResource, else the one of their schema.
  defp primary_key({name, field_options}, queryable) do
    case Map.get(field_options, :live_resource) do
      nil -> schema_primary_key(name, queryable)
      live_resource -> live_resource.config(:primary_key)
    end
  end

  defp schema_primary_key(name, {_source, schema}), do: schema_primary_key(name, schema)

  defp schema_primary_key(name, schema) do
    case schema.__schema__(:primary_key) do
      [primary_key] ->
        primary_key

      _other ->
        raise ArgumentError,
              "The schema of the field #{name} has no single primary key. Set the :live_resource option of the field."
    end
  end

  defp extract_selected_ids(value, primary_key) when is_list(value) and is_atom(primary_key) do
    Enum.reduce(value, [], fn
      %Ecto.Changeset{data: data, action: :update}, acc ->
        [Map.fetch!(data, primary_key) | acc]

      %Ecto.Changeset{}, acc ->
        acc

      struct, acc when is_struct(struct) ->
        [Map.fetch!(struct, primary_key) | acc]

      entry, acc when is_binary(entry) and entry != "" ->
        [entry | acc]

      _entry, acc ->
        acc
    end)
  end

  defp extract_selected_ids(_value, _primary_key), do: []

  defp assign_form_errors(socket) do
    %{assigns: %{form: form, name: name, field_options: field_options}} = socket

    errors = if Phoenix.Component.used_input?(form[name]), do: form[name].errors, else: []
    translate_error_fun = Map.get(field_options, :translate_error, &Function.identity/1)

    assign(socket, :errors, Form.translate_form_errors(errors, translate_error_fun))
  end

  defp display_field_form({_name, field_options} = field),
    do: Map.get(field_options, :display_field_form, display_field(field))

  defp prompt(assigns, field_options) do
    case Map.get(field_options, :prompt) do
      nil -> Backpex.__("Select options...", assigns.live_resource)
      prompt when is_function(prompt) -> prompt.(assigns)
      prompt -> prompt
    end
  end
end
