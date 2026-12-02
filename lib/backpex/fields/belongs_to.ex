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
    options_query: [
      doc: """
      Manipulates the list of available options in the select.

      The form and the index form of the field also check the submitted value against the options query: they save an
      option or no option, and the form also the value the item already has. The check only runs for a field that is
      part of the form and not readonly, so the options query is no replacement for a check in your changeset.

      Defaults to `fn (query, _field) -> query end` which returns all entries.
      """,
      type: {:fun, 2}
    ],
    prompt: [
      doc: "The text to be displayed when no option is selected or function that receives the assigns.",
      type: {:or, [:string, {:fun, 1}]}
    ],
    searchable_options: [
      doc: """
      Whether the popup has a search input that filters the options: `true`, `false`, or the number of options from
      which it has one. Defaults to 8, so a short list has no search input.
      """,
      type: {:or, [:boolean, :non_neg_integer]},
      default: 8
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

  The form and the index form render a `Backpex.HTML.Combobox.combobox/1` with all options of the `options_query`. The
  `prompt` is shown while no option is selected, and a field with a `prompt` has a button that clears the selection.
  Without a `prompt` the select has no empty state, like a native select: it selects its first option while the item
  has no value.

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
          options_query: &where(&1, [user], user.role == :admin),
          live_resource: DemoWeb.UserLive
        }
      ]
      end
  """
  use Backpex.Field, config_schema: @config_schema
  import Ecto.Query
  alias Backpex.Authorization
  alias Backpex.Fields.OptionsQuery
  alias Backpex.HTML.Combobox
  alias Backpex.Router

  @impl Phoenix.LiveComponent
  def update(assigns, socket) do
    %{name: name, field: field} = assigns
    schema = assigns.live_resource.adapter_config(:schema)
    %{queryable: queryable, owner_key: owner_key, related_key: related_key} = schema.__schema__(:association, name)

    display_field = display_field(field)
    display_field_form = display_field_form(field, display_field)

    socket
    |> assign(assigns)
    |> assign(queryable: queryable)
    |> assign(owner_key: owner_key)
    |> assign(related_key: related_key)
    |> assign(display_field: display_field)
    |> assign(display_field_form: display_field_form)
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
      |> assign(:options, assigns |> options_query() |> load_options(assigns.related_key))
      |> assign(:owner_key, owner_key)
      |> assign(:label_id, "#{assigns.form[owner_key].id}-label")
      |> assign_prompt(field_options)

    ~H"""
    <div>
      <Layout.field_container>
        <:label :if={not @hide_label} align={Backpex.Field.align_label(@field_options, assigns)}>
          <Layout.input_label id={@label_id} for={"#{@form[@owner_key].id}-trigger"} text={@field_options[:label]} />
        </:label>
        <Combobox.combobox
          field={@form[@owner_key]}
          value={selected_value(@form[@owner_key].value, @options, @prompt)}
          options={@options}
          selected_options={current_option(assigns)}
          placeholder={@prompt}
          clearable={@prompt != nil}
          {Combobox.search_attrs(@field_options[:searchable_options])}
          readonly={@readonly}
          translate_error_fun={Backpex.Field.translate_error_fun(@field_options, assigns)}
          help_text={Backpex.Field.help_text(@field_options, assigns)}
          live_resource={@live_resource}
          phx-debounce={Backpex.Field.debounce(@field_options, assigns)}
          phx-throttle={Backpex.Field.throttle(@field_options, assigns)}
          {Backpex.Field.label_attrs(assigns, @label_id)}
        />
      </Layout.field_container>
    </div>
    """
  end

  @impl Backpex.Field
  def index_assigns({name, field_options} = field, items, assigns) do
    if Backpex.Field.index_editable_enabled?(field_options, assigns) do
      %{live_resource: live_resource} = assigns
      association = live_resource.adapter_config(:schema).__schema__(:association, name)
      %{queryable: queryable, related_key: related_key} = association

      field_assigns =
        Map.merge(assigns, %{
          name: name,
          field: field,
          field_options: field_options,
          queryable: queryable,
          display_field_form: display_field_form(field, display_field(field))
        })

      options_queries =
        Map.new(items, fn item ->
          item_assigns = Map.merge(field_assigns, %{item: item, value: Map.get(item, name)})
          {LiveResource.primary_value(item, live_resource), options_query(item_assigns)}
        end)

      options_by_query = options_queries |> Map.values() |> Enum.uniq() |> Map.new(&{&1, load_options(&1, related_key)})

      %{index_form_options: Map.new(options_queries, fn {key, query} -> {key, Map.fetch!(options_by_query, query)} end)}
    else
      %{}
    end
  end

  @impl Backpex.Field
  def render_index_form(assigns) do
    primary_value = LiveResource.primary_value(assigns.item, assigns.live_resource)

    options =
      case assigns do
        %{index_form_options: %{^primary_value => options}} -> options
        _assigns -> assigns |> options_query() |> load_options(assigns.related_key)
      end

    assigns =
      assigns
      |> assign(:options, options)
      |> Backpex.Field.assign_index_form()
      |> assign_prompt(assigns.field_options)

    ~H"""
    <div>
      <BackpexForm.index_form form={@form} name={@name} item={@item} live_resource={@live_resource} class="relative">
        <Combobox.combobox
          id={"index-form-input-#{@name}-#{LiveResource.primary_value(@item, @live_resource)}"}
          field={@form[:value]}
          options={@options}
          selected_options={current_option(assigns)}
          placeholder={@prompt}
          clearable={@prompt != nil}
          {Combobox.search_attrs(@field_options[:searchable_options])}
          value={
            selected_value(
              if(@valid, do: @value && Map.get(@value, @related_key), else: @form[:value].value),
              @options,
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
          aria-label={@field_options[:label]}
        />
      </BackpexForm.index_form>
    </div>
    """
  end

  @impl Backpex.Field
  def index_editable_change({name, _field_options} = field, value, assigns) do
    association = assigns.live_resource.adapter_config(:schema).__schema__(:association, name)

    if option?(field, association, value, assigns), do: %{association.owner_key => value}, else: :error
  end

  # The value comes from the client, so the form saves only an option of the select, no option, or the value the item
  # already has. The item may keep a value that is no longer an option, e.g. an author who was deleted since.
  @impl Backpex.Field
  def before_changeset(changeset, attrs, _metadata, _repo, {name, _field_options} = field, assigns) do
    association = assigns.live_resource.adapter_config(:schema).__schema__(:association, name)
    %{owner_key: owner_key} = association

    with {:ok, value} <- Map.fetch(attrs, Atom.to_string(owner_key)),
         false <- current_value?(changeset.data, owner_key, value),
         false <- option?(field, association, value, OptionsQuery.put_submitted_form(assigns, changeset, attrs)) do
      # Ecto's message and metadata for a value outside the allowed ones, so the error translation of the app applies.
      Ecto.Changeset.add_error(changeset, owner_key, "is invalid", validation: :inclusion)
    else
      _valid -> changeset
    end
  end

  defp current_value?(%{__struct__: schema} = data, owner_key, value) do
    type = schema.__schema__(:type, owner_key)

    Ecto.Type.cast(type, value) == {:ok, Map.get(data, owner_key)}
  end

  # The item of a resource action is a map by default. It has no current value, so the value has to be an option.
  defp current_value?(_data, _owner_key, _value), do: false

  # The value comes from the client, so only an option of the select, or no option, is saved.
  defp option?(_field, _association, value, _assigns) when value in [nil, ""], do: true

  defp option?({_name, field_options} = field, association, value, assigns) do
    %{queryable: queryable, related_key: related_key} = association
    type = queryable.__schema__(:type, related_key)

    case Ecto.Type.cast(type, value) do
      {:ok, id} ->
        {repo, query, _display_field} =
          assigns
          |> Map.merge(%{
            queryable: queryable,
            field_options: field_options,
            display_field_form: display_field_form(field, display_field(field))
          })
          |> options_query()

        query
        |> OptionsQuery.with_ids(queryable, related_key, [id])
        |> repo.exists?()

      _error ->
        false
    end
  end

  @impl Backpex.Field
  def display_field({_name, field_options}) do
    Map.get(field_options, :display_field)
  end

  @impl Backpex.Field
  def schema({name, _field_options}, schema) do
    schema.__schema__(:association, name)
    |> Map.get(:queryable)
  end

  @impl Backpex.Field
  def association?(_field), do: true

  # The select submits the foreign key of the association.
  @impl Backpex.Field
  def param_keys({name, _field_options}, assigns) do
    %{owner_key: owner_key} = assigns.live_resource.adapter_config(:schema).__schema__(:association, name)

    [Atom.to_string(owner_key)]
  end

  # Like a native select, a select without a prompt has no empty state: without a value it selects its first option.
  defp selected_value(value, [{_label, first} | _options], nil = _prompt) when value in [nil, ""], do: first
  defp selected_value(value, _options, _prompt), do: value

  # The item may have a value that is no option, e.g. an author who was deleted since or one the options query leaves
  # out. The combobox then takes the label of that value from the related item that was loaded with the item, instead
  # of showing its key.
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

  defp options_query(assigns) do
    %{live_resource: live_resource, queryable: queryable, field_options: field_options} = assigns

    query =
      queryable
      |> from()
      |> maybe_options_query(field_options, assigns)

    {live_resource.adapter_config(:repo), query, assigns.display_field_form}
  end

  # The value of an option is the key of the related item that the foreign key references.
  defp load_options({repo, query, display_field}, related_key) do
    query
    |> repo.all()
    |> Enum.map(&{Map.get(&1, display_field), Map.get(&1, related_key)})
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

  defp maybe_options_query(query, %{options_query: options_query} = _field_options, assigns),
    do: options_query.(query, assigns)

  defp maybe_options_query(query, _field_options, _assigns), do: query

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
