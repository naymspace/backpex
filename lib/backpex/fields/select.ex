# quokka:skip-module-directive-reordering
defmodule Backpex.Fields.Select do
  @config_schema [
    options: [
      doc: "List of possibly grouped options or function that receives the assigns.",
      type: {:or, [{:list, :any}, {:map, :any, :any}, {:fun, 1}]},
      required: true
    ],
    prompt: [
      doc: "The text to be displayed when no option is selected or function that receives the assigns.",
      type: {:or, [:string, {:fun, 1}]}
    ],
    searchable_options: [
      doc: """
      Whether the field renders `Backpex.HTML.Combobox.combobox/1`, whose popup has a search input that filters the
      options, instead of `Backpex.HTML.Combobox.select/1`. It depends on the options this field can have, not on how
      many there are at the moment, so set it to `true` for options that grow with the data. Defaults to `false`.
      """,
      type: :boolean,
      default: false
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
  A field for handling a select value.

  The form and the index form render a `Backpex.HTML.Combobox.select/1`, or a `Backpex.HTML.Combobox.combobox/1` with
  a search input with `searchable_options: true`. The `prompt` is shown while no option is
  selected, and a field with a `prompt` has a button that clears the selection. Without a `prompt` the select has no
  empty state, like a native select: it selects its first option while the item has no value.

  On the index view, each row renders the select without its popup and options until the admin first opens it, so an
  index with many rows stays small, see `on_activate` in `Backpex.HTML.Combobox`. Set `lazy_index_form: false` to
  render it in full.

  An option with an empty value (`nil` or `""`) names the empty state: the index and the show view display its label
  for an item without a value, and the form uses it as the `prompt` unless one is set.

  ## Field-specific options

  See `Backpex.Field` for general field options.

  #{NimbleOptions.docs(@config_schema)}

  ## Example

      @impl Backpex.LiveResource
      def fields do
        [
          role: %{
            module: Backpex.Fields.Select,
            label: "Role",
            options: [Admin: admin, User: user]
          }
        ]
      end
  """
  use Backpex.Field, config_schema: @config_schema

  alias Backpex.HTML.Combobox

  @impl Backpex.Field
  def render_value(assigns) do
    options = get_options(assigns)
    label = get_label(assigns.value, options)

    assigns = assign(assigns, :label, label)

    ~H"""
    <p class={@live_action in [:index, :resource_action] && "truncate"}>
      {HTML.pretty_value(@label)}
    </p>
    """
  end

  @impl Backpex.Field
  def render_form(assigns) do
    {empty_label, options} = assigns |> get_options() |> split_empty_option()

    assigns =
      assigns
      |> assign(:options, options)
      |> assign(:label_id, "#{assigns.form[assigns.name].id}-label")
      |> assign_prompt(assigns.field_options, empty_label)

    ~H"""
    <div>
      <Layout.field_container>
        <:label :if={not @hide_label} align={Backpex.Field.align_label(@field_options, assigns)}>
          <Layout.input_label id={@label_id} for={"#{@form[@name].id}-trigger"} text={@field_options[:label]} />
        </:label>
        <Combobox.field_select
          field={@form[@name]}
          value={selected_value(@form[@name].value, @options, @prompt)}
          options={@options}
          placeholder={@prompt}
          clearable={@prompt != nil}
          search={@field_options[:searchable_options] == true}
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
  def render_index_form(assigns) do
    {empty_label, options} = assigns |> get_options() |> split_empty_option()

    assigns =
      assigns
      |> assign(:options, options)
      |> assign_activation()
      |> Backpex.Field.assign_index_form()
      |> assign_prompt(assigns.field_options, empty_label)

    ~H"""
    <div>
      <BackpexForm.index_form form={@form} name={@name} item={@item} live_resource={@live_resource} class="relative">
        <Combobox.field_select
          id={"index-form-input-#{@name}-#{LiveResource.primary_value(@item, @live_resource)}"}
          field={@form[:value]}
          value={selected_value(@form[:value].value, @options, @prompt)}
          options={@options}
          placeholder={@prompt}
          clearable={@prompt != nil}
          search={@field_options[:searchable_options] == true}
          on_activate={@on_activate}
          phx-target={@target}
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
  def index_editable_change({name, _field_options}, value, _assigns), do: %{name => value}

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

  @impl Phoenix.LiveComponent
  def handle_event("activate", _params, socket), do: {:noreply, assign(socket, :activated, true)}

  # Like a native select, a select without a prompt has no empty state: without a value it selects its first option.
  defp selected_value(value, options, nil = _prompt) when value in [nil, ""] do
    case flatten_options(options) do
      [{_label, first} | _options] -> first
      [] -> value
    end
  end

  defp selected_value(value, _options, _prompt), do: value

  defp get_label(value, options) do
    options
    |> flatten_options()
    |> Enum.find_value(value, fn {label, option_value} ->
      if to_string(option_value) == to_string(value), do: label
    end)
  end

  # Normalizes all option shapes supported by `Phoenix.HTML.Form.options_for_select/2`
  # into a flat list of `{label, value}` tuples.
  defp flatten_options(options) do
    Enum.flat_map(options, fn
      {:hr, nil} -> []
      {_group_label, group} when is_list(group) or (is_map(group) and not is_struct(group)) -> flatten_options(group)
      {label, value} -> [{label, value}]
      option when is_list(option) -> [{Keyword.fetch!(option, :key), Keyword.fetch!(option, :value)}]
      :hr -> []
      option -> [{option, option}]
    end)
  end

  defp assign_prompt(assigns, field_options, empty_label) do
    prompt =
      case Map.get(field_options, :prompt) do
        nil -> empty_label
        prompt when is_function(prompt) -> prompt.(assigns)
        prompt -> prompt
      end

    assign(assigns, :prompt, prompt)
  end

  # An option with an empty value was the empty choice of a native select, and `render_value/1` shows its label for an
  # item without a value. The combobox has no such option, as its empty state is the prompt: the option is taken out
  # of the options, and its label is the prompt of a field without one. Returns `{label | nil, options}`.
  defp split_empty_option(options) do
    {empty, options} = Enum.split_with(options, &empty_option?/1)

    label =
      case empty do
        [{label, _value} | _rest] -> label
        [option | _rest] -> Keyword.fetch!(option, :key)
        [] -> nil
      end

    {label, options}
  end

  defp empty_option?({:hr, nil}), do: false
  defp empty_option?({_label, value}), do: value in [nil, ""]
  defp empty_option?(option) when is_list(option), do: Keyword.get(option, :value) in [nil, ""]
  defp empty_option?(_option), do: false

  defp get_options(assigns) do
    case Map.get(assigns.field_options, :options) do
      options when is_function(options) -> options.(assigns)
      options -> options
    end
  end
end
