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
    server_search: [
      doc: """
      Whether the multi select loads `query_limit` options at a time, searches them on the server by the
      `display_field`, or the `select` expression of the field if it has one, and loads further options with "Show
      more". The `display_field` may be a virtual field that the `options_query` fills with `select_merge`. Without
      it, the multi select loads every option of the `options_query` and filters them in the browser. The pages follow the order of the `options_query`, so give it an `order_by` for pages that neither overlap nor
      skip options.
      """,
      type: :boolean,
      default: true
    ],
    query_limit: [
      doc: """
      The number of options the multi select loads at a time with `server_search`. Set it to `nil` to load every
      option. Only applies with `server_search: true`.

      The default value is `10`.
      """,
      type: {:or, [:pos_integer, nil]}
    ],
    searchable_options: [
      doc: """
      Whether the field renders `Backpex.HTML.Combobox.combobox/1`, whose popup has a search input, instead of
      `Backpex.HTML.Combobox.select/1`. Set it to `true` for a relation whose records grow with the data. With
      `server_search` the field always has a search input, so `false` raises a configuration error. Defaults to
      `true`.
      """,
      type: :boolean
    ]
  ]

  @moduledoc """
  A field for handling a `has_many` or `many_to_many` relation.

  The form renders a `Backpex.HTML.Combobox.combobox/1` with multiple values, or a `Backpex.HTML.Combobox.select/1`
  without a search input with `searchable_options: false` and `server_search: false`. By default it loads `query_limit`
  options at a time, searches them on the server by the `display_field` and loads further options with "Show more", see
  `server_search`. The
  admin selects and deselects options in the browser, and the selection reaches the server with the `phx-change` event
  of the form.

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
  alias Backpex.Fields.OptionsQuery
  alias Backpex.HTML.Combobox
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
    assigns = assign(assigns, :label_id, "#{assigns.form[assigns.name].id}-label")

    ~H"""
    <div id={"has-many-#{@name}"}>
      <Layout.field_container>
        <:label :if={not @hide_label} align={Backpex.Field.align_label(@field_options, assigns)}>
          <Layout.input_label id={@label_id} for={"#{@form[@name].id}-trigger"} text={@field_options[:label]} />
        </:label>

        <%!--
          With server search, the options are one page of the options query, so the server searches them and "Show
          more" loads the next page. The selected items are passed on their own, as they may be on no loaded page.
        --%>
        <Combobox.field_select
          field={@form[@name]}
          value={@selected_ids}
          options={@options}
          selected_options={@selected}
          multiple
          on_search={OptionsQuery.server_search?(@field_options) && "search"}
          search={OptionsQuery.search?(@field_options, true)}
          phx-target={@myself}
          readonly={@readonly}
          placeholder={@prompt}
          no_results_text={@not_found_text}
          translate_error_fun={Backpex.Field.translate_error_fun(@field_options, assigns)}
          help_text={Backpex.Field.help_text(@field_options, assigns)}
          live_resource={@live_resource}
          {Backpex.Field.label_attrs(assigns, @label_id)}
        >
          <:header :if={@options != []}>
            <.toggle_all live_resource={@live_resource} name={@name} form={@form} all_selected={@all_selected} />
          </:header>
          <:footer :if={@show_more}>
            <button type="button" phx-click="show-more" phx-target={@myself} class="link block text-sm">
              {Backpex.__("Show more", @live_resource)}
            </button>
          </:footer>
        </Combobox.field_select>
      </Layout.field_container>
    </div>
    """
  end

  attr :live_resource, :atom, required: true
  attr :all_selected, :boolean, required: true
  attr :name, :string, required: true
  attr :form, Phoenix.HTML.Form, required: true

  # "Select all" selects every option of the options query, also the ones on pages that are not loaded. The browser
  # only knows the loaded options, so the server selects them: the button submits a param of its own.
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
    <button type="button" name={@button_name} value="" phx-click={JS.dispatch("change")} class="link block text-sm">
      {@button_text}
    </button>
    """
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

  @doc false
  def validate_config!(field, live_resource) do
    field
    |> super(live_resource)
    |> OptionsQuery.validate_search!(field, live_resource)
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
        primary_key = primary_key(field, schema)
        ids = OptionsQuery.cast_ids(schema, primary_key, ids)

        schema
        |> where([x], field(x, ^primary_key) in ^ids)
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

  defp assign_options(socket), do: OptionsQuery.assign_page(socket, &options_opts/1)

  defp count_options(assigns) do
    OptionsQuery.count(assigns.options_base_query, [], options_opts(assigns))
  end

  # How the field reads its options, see `Backpex.Fields.OptionsQuery.list/3`.
  defp options_opts(%{field: {_name, field_options} = field} = assigns) do
    queryable = queryable(assigns)

    [
      repo: assigns.live_resource.adapter_config(:repo),
      queryable: queryable,
      label: display_field_form(field),
      value: primary_key(field, queryable),
      search_by: Map.get(field_options, :select) || display_field(field)
    ]
  end

  defp maybe_options_query(query, %{options_query: options_query}, assigns), do: options_query.(query, assigns)
  defp maybe_options_query(query, _field_options, _assigns), do: query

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
    %{assigns: assigns} = socket

    opts = options_opts(assigns)
    ids = OptionsQuery.cast_ids(opts[:queryable], opts[:value], ids_to_fetch)

    OptionsQuery.list(assigns.options_base_query, [ids: ids], opts)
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
