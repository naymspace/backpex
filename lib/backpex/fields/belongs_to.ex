# quokka:skip-module-directive-reordering
defmodule Backpex.Fields.BelongsTo do
  @config_schema [
    display_field: [
      doc: "The field of the relation to be used for searching, ordering and displaying values.",
      type: :atom,
      required: true
    ],
    display_field_form: [
      doc: "Field to be used to display form values.",
      type: :atom
    ],
    live_resource: [
      doc: "The live resource of the association. Used to generate links navigating to the association.",
      type: :atom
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
    options_query: [
      doc: """
      Only for `Backpex.Adapters.Ecto`: manipulates the list of available options in the select. Receives the
      `Ecto.Query` and the assigns, and returns a query.

      The form and the index form of the field also check the submitted value against the options query: they save an
      option or no option, and the form also the value the item already has. The check only runs for a field that is
      part of the form and not readonly, so the options query is no replacement for a check in your changeset.

      Defaults to `fn query, _assigns -> query end` which returns all entries.
      """,
      type: {:fun, 2}
    ],
    prompt: [
      doc: "The text to be displayed when no option is selected or function that receives the assigns.",
      type: {:or, [:string, {:fun, 1}]}
    ],
    searchable_options: [
      doc: """
      Whether the field renders `Backpex.HTML.Combobox.combobox/1`, whose popup has a search input, instead of
      `Backpex.HTML.Combobox.select/1`. Set it to `true` for a relation whose records grow with the data. With
      `server_search` the field always has a search input, so `false` raises a configuration error. Defaults to
      `true` with `server_search`, else `false`.
      """,
      type: :boolean
    ],
    server_search: [
      doc: """
      Whether the select loads `query_limit` options at a time, searches them on the server and loads further options
      with "Show more", instead of loading every option and filtering them in the browser. Set it for a relation with
      many records, e.g. users. The search matches the `display_field_form`, which defaults to the `display_field`. It
      may be a computed value of the relation, see `c:Backpex.LiveResource.load/1`, or a virtual field that the
      `options_query` fills with `select_merge`. The pages follow the order of the options, so set `options_sort` for
      pages that neither overlap nor skip options.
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
    lazy_index_form: [
      doc: """
      Whether each row of the index view renders the select of its index form without the popup and the options until
      the admin first opens it, which keeps an index with many rows small. The first opening of a row then waits for the
      server. Set it to `false` to render the select of every row in full. Only applies with `index_editable`.
      """,
      type: :boolean,
      default: true
    ],
    debounce: [
      doc: "Timeout value (in milliseconds), \"blur\" or function that receives the assigns.",
      type: {:or, [:pos_integer, :string, {:fun, 1}]}
    ],
    throttle: [
      doc: "Timeout value (in milliseconds) or function that receives the assigns.",
      type: {:or, [:pos_integer, {:fun, 1}]}
    ]
  ]

  @moduledoc """
  A field for handling a `belongs_to` relation.

  The form and the index form render a `Backpex.HTML.Combobox.select/1` with all options, or a
  `Backpex.HTML.Combobox.combobox/1` with a search input with `searchable_options: true` or `server_search: true`. The
  `prompt` is shown while no option is selected, and a field with a `prompt` has a button that clears the selection.
  Without a `prompt` the select has no empty state, like a native select: it selects its first option while the item
  has no value.

  For a relation with many records, set `server_search: true`: the select then loads `query_limit` options at a time,
  searches them on the server and loads further options with "Show more". The current value is shown even if it is on
  no loaded page.

  On the index view, each row renders the select without its popup and options until the admin first opens it, so an
  index with many rows stays small, see `on_activate` in `Backpex.HTML.Combobox`. Set `lazy_index_form: false` to
  render it in full.

  ## Field-specific options

  See `Backpex.Field` for general field options.

  #{NimbleOptions.docs(@config_schema)}

  ## Example

      @impl Backpex.LiveResource
      def fields do
      [
        user: %{
          module: Backpex.Fields.BelongsTo,
          label: "Username",
          display_field: :username,
          options_filter: expr(role == :admin),
          options_sort: [username: :asc],
          server_search: true,
          query_limit: 20,
          live_resource: DemoWeb.UserLive
        }
      ]
      end
  """
  use Backpex.Field, config_schema: @config_schema
  alias Backpex.Authorization
  alias Backpex.Fields.OptionsQuery
  alias Backpex.HTML.Combobox
  alias Backpex.HTML.Combobox.Core
  alias Backpex.Resource
  alias Backpex.Router

  require Backpex

  @impl Phoenix.LiveComponent
  def update(assigns, socket) do
    %{name: name, field: field, live_resource: live_resource} = assigns
    %{owner_key: owner_key, related_key: related_key} = Resource.association(name, live_resource)

    display_field = display_field(field)
    display_field_form = display_field_form(field, display_field)

    socket
    |> assign(assigns)
    |> assign(owner_key: owner_key)
    |> assign(related_key: related_key)
    |> assign(display_field: display_field)
    |> assign(display_field_form: display_field_form)
    |> assign_server_options()
    |> ok()
  end

  @impl Backpex.Field
  def render_value(%{value: value} = assigns) when is_nil(value) do
    ~H"""
    <p class={@live_action in [:index, :resource_action] && "truncate"}>
      {HTML.pretty_value(nil)}
    </p>
    """
  end

  @impl Backpex.Field
  def render_value(assigns) do
    %{value: value, display_field: display_field} = assigns

    assigns =
      assigns
      |> assign(:display_text, Map.get(value, display_field))
      |> assign_link()

    ~H"""
    <div class={[@live_action in [:index, :resource_action] && "truncate"]}>
      <%= if @link do %>
        <.link navigate={@link} class={[@live_action in [:index, :resource_action] && "truncate", "hover:underline"]}>
          {@display_text}
        </.link>
      <% else %>
        <p class={@live_action in [:index, :resource_action] && "truncate"}>
          {HTML.pretty_value(@display_text)}
        </p>
      <% end %>
    </div>
    """
  end

  @impl Backpex.Field
  def render_form(assigns) do
    %{field_options: field_options, owner_key: owner_key} = assigns

    assigns =
      assigns
      |> assign_form_select()
      |> assign(:owner_key, owner_key)
      |> assign(:label_id, "#{assigns.form[owner_key].id}-label")
      |> assign_prompt(field_options)

    ~H"""
    <div>
      <Layout.field_container>
        <:label :if={not @hide_label} align={Backpex.Field.align_label(@field_options, assigns)}>
          <Layout.input_label id={@label_id} for={"#{@form[@owner_key].id}-trigger"} text={@field_options[:label]} />
        </:label>
        <Combobox.field_select
          field={@form[@owner_key]}
          value={selected_value(@form[@owner_key].value, @default_option, @prompt)}
          options={@options}
          selected_options={current_option(assigns) ++ @selected_options}
          on_search={@on_search}
          placeholder={@prompt}
          clearable={@prompt != nil}
          search={@search}
          readonly={@readonly}
          translate_error_fun={Backpex.Field.translate_error_fun(@field_options, assigns)}
          help_text={Backpex.Field.help_text(@field_options, assigns)}
          live_resource={@live_resource}
          phx-target={@search_target}
          phx-debounce={Backpex.Field.debounce(@field_options, assigns)}
          phx-throttle={Backpex.Field.throttle(@field_options, assigns)}
          {Backpex.Field.label_attrs(assigns, @label_id)}
        >
          <:footer :if={@show_more}>
            <.show_more live_resource={@live_resource} target={@search_target} />
          </:footer>
        </Combobox.field_select>
      </Layout.field_container>
    </div>
    """
  end

  @impl Backpex.Field
  def index_assigns({name, field_options} = field, items, assigns) do
    if Backpex.Field.index_editable_enabled?(field_options, assigns) do
      %{live_resource: live_resource} = assigns
      %{owner_key: owner_key, related_key: related_key} = Resource.association(name, live_resource)

      field_assigns =
        Map.merge(assigns, %{
          name: name,
          field: field,
          field_options: field_options,
          related_key: related_key,
          display_field_form: display_field_form(field, display_field(field))
        })

      rows =
        Map.new(items, fn item ->
          item_assigns = Map.merge(field_assigns, %{item: item, value: Map.get(item, name)})

          {LiveResource.primary_value(item, live_resource), {item_assigns, Map.get(item, owner_key)}}
        end)

      index_form_options(rows, field_options, options_opts(field_assigns))
    else
      %{}
    end
  end

  # Loads the options of rows with the same options once. With server search, the first page of the options and the
  # options of the values of the rows, as these may be on no loaded page.
  defp index_form_options(rows, %{server_search: true} = field_options, opts) do
    limit = OptionsQuery.query_limit(field_options)
    keys = Map.new(rows, fn {primary_value, {assigns, _value}} -> {primary_value, OptionsQuery.key(assigns)} end)

    pages =
      rows
      |> Enum.group_by(fn {primary_value, _row} -> keys[primary_value] end, fn {_primary_value, row} -> row end)
      |> Map.new(fn {key, [{assigns, _value} | _rest] = rows} ->
        {records, show_more} = OptionsQuery.page_records(assigns, [limit: limit], opts)
        options = Enum.map(records, &OptionsQuery.to_option(&1, opts))

        values = for {_assigns, value} <- rows, not is_nil(value), uniq: true, do: value
        value_options = if values == [], do: [], else: OptionsQuery.list(assigns, [ids: values], opts)

        page = %{option_records: records, options: options, show_more: show_more}

        {key, {page, options ++ value_options}}
      end)

    index_form_pages =
      Map.new(rows, fn {primary_value, {_assigns, value}} ->
        {page, value_options} = Map.fetch!(pages, keys[primary_value])

        {primary_value, Map.put(page, :selected_option, find_option(value_options, value))}
      end)

    %{index_form_pages: index_form_pages}
  end

  defp index_form_options(rows, _field_options, opts) do
    assigns_by_row = Map.new(rows, fn {primary_value, {assigns, _value}} -> {primary_value, assigns} end)

    %{index_form_options: OptionsQuery.list_by_key(assigns_by_row, opts)}
  end

  @impl Backpex.Field
  def render_index_form(assigns) do
    assigns =
      assigns
      |> assign_index_form_select()
      |> assign_activation()
      |> Backpex.Field.assign_index_form()
      |> assign_prompt(assigns.field_options)

    ~H"""
    <div>
      <BackpexForm.index_form form={@form} name={@name} item={@item} live_resource={@live_resource} class="relative">
        <Combobox.field_select
          id={"index-form-input-#{@name}-#{LiveResource.primary_value(@item, @live_resource)}"}
          field={@form[:value]}
          options={@options}
          selected_options={current_option(assigns) ++ @selected_options}
          on_search={@on_search}
          placeholder={@prompt}
          clearable={@prompt != nil}
          search={@search}
          on_activate={@on_activate}
          value={
            selected_value(
              if(@valid, do: @value && Map.get(@value, @related_key), else: @form[:value].value),
              @default_option,
              @prompt
            )
          }
          size="sm"
          class="min-w-max"
          input_class={[
            "input min-w-32 max-w-80 h-auto min-h-(--size) w-max py-1",
            @valid && "not-hover:input-ghost",
            !@valid && "input-error bg-error/10"
          ]}
          disabled={@readonly}
          hide_errors
          live_resource={@live_resource}
          phx-target={@target}
          aria-label={@field_options[:label]}
        >
          <:footer :if={@show_more}>
            <.show_more live_resource={@live_resource} target={@search_target} />
          </:footer>
        </Combobox.field_select>
      </BackpexForm.index_form>
    </div>
    """
  end

  attr :live_resource, :atom, required: true
  attr :target, :any, required: true

  defp show_more(assigns) do
    ~H"""
    <button type="button" phx-click="show-more" phx-target={@target} class="link block text-sm">
      {Backpex.__("Show more", @live_resource)}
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
  def handle_event("activate", _params, socket), do: {:noreply, assign(socket, :activated, true)}

  @impl Phoenix.LiveComponent
  def handle_event("show-more", _params, socket) do
    socket
    |> OptionsQuery.handle_show_more(&options_opts/1)
    |> noreply()
  end

  @impl Backpex.Field
  def index_editable_change({name, _field_options} = field, value, assigns) do
    %{owner_key: owner_key} = Resource.association(name, assigns.live_resource)

    if option?(field, value, assigns), do: %{owner_key => value}, else: :error
  end

  # The value comes from the client, so the form saves only an option of the select, no option, or the value the item
  # already has. The item may keep a value that is no longer an option, e.g. an author who was deleted since.
  @impl Backpex.Field
  def before_changeset(changeset, attrs, _metadata, {name, _field_options} = field, assigns) do
    %{owner_key: owner_key} = Resource.association(name, assigns.live_resource)

    with {:ok, value} <- Map.fetch(attrs, Atom.to_string(owner_key)),
         false <- current_value?(changeset.data, owner_key, value),
         false <- option?(field, value, OptionsQuery.put_submitted_form(assigns, changeset, attrs)) do
      # Ecto's message and metadata for a value outside the allowed ones, so the error translation of the app applies.
      Ecto.Changeset.add_error(changeset, owner_key, "is invalid", validation: :inclusion)
    else
      _valid -> changeset
    end
  end

  # The item of a resource action is a map by default. It has no current value, so the value has to be an option.
  defp current_value?(data, owner_key, value) do
    data
    |> Map.get(owner_key)
    |> OptionsQuery.same_value?(value)
  end

  # The value comes from the client, so only an option of the select, or no option, is saved.
  defp option?(_field, value, _assigns) when value in [nil, ""], do: true

  defp option?({name, _field_options} = field, value, assigns) do
    %{related_key: related_key} = Resource.association(name, assigns.live_resource)
    assigns = Map.put(assigns, :display_field_form, display_field_form(field, display_field(field)))
    criteria = [ids: [value], key: related_key, limit: 1]

    match?({:ok, [_option]}, Resource.list_options(field, criteria, assigns, assigns.live_resource))
  end

  @doc false
  def validate_config!(field, live_resource) do
    field
    |> super(live_resource)
    |> OptionsQuery.validate_search!(field, live_resource)
  end

  @impl Backpex.Field
  def display_field({_name, field_options}) do
    Map.get(field_options, :display_field)
  end

  @impl Backpex.Field
  def association?(_field), do: true

  # The select submits the foreign key of the association.
  @impl Backpex.Field
  def param_keys({name, _field_options}, assigns) do
    %{owner_key: owner_key} = Resource.association(name, assigns.live_resource)

    [Atom.to_string(owner_key)]
  end

  # Like a native select, a select without a prompt has no empty state: without a value it selects its first option.
  defp selected_value(value, {_label, first} = _default_option, nil = _prompt) when value in [nil, ""], do: first
  defp selected_value(value, _default_option, _prompt), do: value

  # The item may have a value that is no option, e.g. an author who was deleted since or one its options leave
  # out. The combobox then takes the label of that value from the related item that was loaded with the item, instead
  # of showing its key. The options of `@selected_options` come after it, so the label of an option wins.
  defp current_option(assigns) do
    %{related_key: related_key, display_field_form: display_field_form} = assigns
    # The related item has the display field of the views; the one of the form may be computed by the options query.
    display_field = Map.get(assigns, :display_field, display_field_form)

    related =
      case assigns do
        %{value: %{^related_key => _key} = related} -> related
        %{item: %{} = item, name: name} -> Map.get(item, name)
        _assigns -> nil
      end

    case related do
      %{^related_key => key} ->
        current_option(key, Map.get(related, display_field_form) || Map.get(related, display_field))

      _not_loaded ->
        []
    end
  end

  defp current_option(key, label) when is_nil(key) or is_nil(label), do: []
  defp current_option(key, label), do: [{label, key}]

  defp display_field_form({_name, field_options} = _field, display_field) do
    Map.get(field_options, :display_field_form, display_field)
  end

  # How the field reads its options, see `Backpex.Fields.OptionsQuery.list/3`. The value of an option is the key of the
  # related item that the foreign key references.
  defp options_opts(%{display_field_form: display_field_form, related_key: related_key}),
    do: [label: display_field_form, value: related_key, search_by: display_field_form]

  # With server search, the form and the index form keep a page of options, the search and the offset of the next page
  # in the assigns of the component. Without it, they load every option when they render.
  defp assign_server_options(%{assigns: %{field_options: %{server_search: true}}} = socket) do
    case socket.assigns do
      %{type: :form} = assigns ->
        assign_form_options(socket, assigns.form[assigns.owner_key].value)

      %{type: :index} = assigns ->
        if Backpex.Field.index_editable_enabled?(assigns.field_options, assigns),
          do: assign_index_form_options(socket),
          else: socket
    end
  end

  defp assign_server_options(socket), do: socket

  # The options may depend on other assigns, e.g. a value of the form. They are loaded again whenever the key of the
  # options changes.
  defp assign_form_options(socket, value) do
    options_key = OptionsQuery.key(socket.assigns)

    socket =
      if Map.get(socket.assigns, :options_key) == options_key do
        socket
      else
        socket
        |> assign(options_key: options_key, offset: 0)
        |> assign_new(:search_input, fn -> "" end)
        |> assign_options()
        |> assign_default_option()
      end

    assign_selected_option(socket, value)
  end

  # Rows share their options while no search or "Show more" changed them. The row keeps its own options otherwise, also
  # when the index view renders again.
  defp assign_index_form_options(socket) do
    %{assigns: assigns} = socket
    primary_value = LiveResource.primary_value(assigns.item, assigns.live_resource)
    socket = assign(socket, :options_key, OptionsQuery.key(assigns))

    page =
      case assigns do
        %{index_form_pages: %{^primary_value => page}} -> page
        _assigns -> load_index_form_page(socket.assigns)
      end

    socket =
      socket
      |> assign_new(:search_input, fn -> "" end)
      |> assign_new(:offset, fn -> 0 end)
      |> assign(:selected_option, page.selected_option)
      |> assign(:default_option, List.first(page.options))

    if socket.assigns.search_input == "" and socket.assigns.offset == 0,
      do: assign(socket, Map.take(page, [:option_records, :options, :show_more])),
      else: socket
  end

  defp load_index_form_page(assigns) do
    %{field_options: field_options, item: item, owner_key: owner_key} = assigns
    opts = options_opts(assigns)

    {records, show_more} = OptionsQuery.page_records(assigns, [limit: OptionsQuery.query_limit(field_options)], opts)
    options = Enum.map(records, &OptionsQuery.to_option(&1, opts))

    selected_option =
      find_option(options, Map.get(item, owner_key)) || fetch_option(assigns, Map.get(item, owner_key), opts)

    %{
      option_records: records,
      options: options,
      show_more: show_more,
      selected_option: selected_option
    }
  end

  defp assign_options(socket), do: OptionsQuery.assign_page(socket, &options_opts/1)

  # The first option, which a select without a prompt selects while the item has no value.
  defp assign_default_option(%{assigns: %{search_input: ""}} = socket) do
    assign(socket, :default_option, List.first(socket.assigns.options))
  end

  defp assign_default_option(socket) do
    %{assigns: assigns} = socket

    assign(socket, :default_option, assigns |> OptionsQuery.list([limit: 1], options_opts(assigns)) |> List.first())
  end

  # The option of the current value, which may be on no loaded page. It is loaded again only when the value or the
  # key of the options changes.
  defp assign_selected_option(socket, value) do
    %{assigns: %{options_key: options_key} = assigns} = socket

    case assigns do
      %{selected_option_of: {^options_key, ^value}} ->
        socket

      _assigns ->
        option = find_option(assigns.options, value) || fetch_option(assigns, value, options_opts(assigns))

        assign(socket, selected_option: option, selected_option_of: {options_key, value})
    end
  end

  defp find_option(_options, value) when value in [nil, ""], do: nil

  defp find_option(options, value) do
    if Core.option_value?(value),
      do: Enum.find(options, fn {_label, key} -> to_string(key) == to_string(value) end)
  end

  defp fetch_option(_assigns, value, _opts) when value in [nil, ""], do: nil

  defp fetch_option(assigns, value, opts),
    do: assigns |> OptionsQuery.list([ids: [value], limit: 1], opts) |> List.first()

  # The assigns of the select in the form: the options the component loaded with server search, else every option.
  defp assign_form_select(%{field_options: %{server_search: true}} = assigns) do
    assign_search_select(assigns)
  end

  defp assign_form_select(assigns) do
    options = OptionsQuery.list(assigns, [], options_opts(assigns))

    assign_local_select(assigns, options)
  end

  defp assign_index_form_select(%{field_options: %{server_search: true}} = assigns) do
    assign_search_select(assigns)
  end

  defp assign_index_form_select(assigns) do
    primary_value = LiveResource.primary_value(assigns.item, assigns.live_resource)

    options =
      case assigns do
        %{index_form_options: %{^primary_value => options}} -> options
        _assigns -> OptionsQuery.list(assigns, [], options_opts(assigns))
      end

    assign_local_select(assigns, options)
  end

  # The index form of a row renders the select without its popup until the admin opens it. With
  # `lazy_index_form: false`, or rendered outside of the field component, e.g. by a test, where there is no component
  # to activate, it renders the select in full.
  defp assign_activation(assigns) do
    target = Map.get(assigns, :myself)
    activated = Map.get(assigns, :activated, false) or Map.get(assigns.field_options, :lazy_index_form) == false

    assigns
    |> assign(:target, target)
    |> assign(:on_activate, if(target && not activated, do: "activate"))
  end

  defp assign_search_select(assigns) do
    assigns
    |> assign(:selected_options, Enum.reject([assigns.selected_option, assigns.default_option], &is_nil/1))
    |> assign(:on_search, "search")
    |> assign(:search_target, assigns.myself)
    |> assign(:search, OptionsQuery.search?(assigns.field_options))
  end

  defp assign_local_select(assigns, options) do
    assigns
    |> assign(:options, options)
    |> assign(:default_option, List.first(options))
    |> assign(:selected_options, [])
    |> assign(:show_more, false)
    |> assign(:on_search, nil)
    |> assign(:search_target, nil)
    |> assign(:search, OptionsQuery.search?(assigns.field_options))
  end

  defp assign_link(assigns) do
    %{socket: socket, field_options: field_options, value: value, params: params} = assigns

    live_resource = Map.get(field_options, :live_resource)

    link =
      if live_resource && Authorization.can?(live_resource, assigns, :show, value) do
        Router.get_path(socket, live_resource, params, :show, value)
      end

    assign(assigns, :link, link)
  end

  defp assign_prompt(assigns, field_options) do
    prompt =
      case Map.get(field_options, :prompt) do
        nil -> nil
        prompt when is_function(prompt) -> prompt.(assigns)
        prompt -> prompt
      end

    assign(assigns, :prompt, prompt)
  end
end
