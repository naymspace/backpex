defmodule Backpex.HTML.Form do
  @moduledoc """
  Contains all Backpex form components.
  """
  use BackpexWeb, :html

  import Backpex.HTML.CoreComponents

  alias Backpex.LiveResource
  alias Phoenix.HTML.Form
  alias Phoenix.HTML.FormField

  require Backpex

  @doc """
  Renders an input.
  """
  @doc type: :component

  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :help_text, :string, default: nil
  attr :value, :any

  attr :type, :string,
    default: "text",
    values: ~w(checkbox checkgroup color date datetime-local email file hidden month number password
               range radio search select tel text textarea time toggle url week)

  attr :field, FormField, doc: "a form field struct retrieved from the form, for example: @form[:email]"

  attr :errors, :list, default: []
  attr :checked, :boolean, doc: "the checked flag for checkbox inputs"
  attr :prompt, :string, default: nil, doc: "the prompt for select inputs"
  attr :options, :list, doc: "the options to pass to Phoenix.HTML.Form.options_for_select/2"
  attr :multiple, :boolean, default: false, doc: "the multiple flag for select inputs"

  attr :rest, :global, include: ~w(accept autocomplete capture cols disabled form list max maxlength min minlength
                multiple pattern placeholder readonly required rows size step aria-*)

  attr :class, :any, default: nil, doc: "additional classes for the container element"
  attr :input_class, :any, default: nil, doc: "the input class to use over defaults"
  attr :error_class, :any, default: nil, doc: "the input error class to use over defaults"

  attr :translate_error_fun, :any, default: &Function.identity/1, doc: "a custom function to map form errors"
  attr :hide_errors, :boolean, default: false, doc: "if errors should be hidden"

  slot :inner_block

  def input(%{field: %FormField{} = field} = assigns) do
    assigns
    |> prepare_field_assigns(field, assigns.translate_error_fun)
    |> assign_new(:name, fn -> if assigns.multiple, do: field.name <> "[]", else: field.name end)
    |> input()
  end

  def input(%{type: "checkbox"} = assigns) do
    assigns = assign_new(assigns, :checked, fn -> Form.normalize_value("checkbox", assigns.value) end)

    ~H"""
    <div class={["fieldset py-0", @class]}>
      <label class="label cursor-pointer">
        <input
          type="hidden"
          name={@name}
          value="false"
          tabindex="-1"
          aria-hidden="true"
          disabled={@rest[:disabled]}
        />
        <input
          type="checkbox"
          id={@id}
          name={@name}
          value="true"
          checked={@checked}
          class={[
            @input_class || "checkbox checkbox-primary",
            @rest[:disabled] && "opacity-100 text-base-content",
            @errors != [] && (@error_class || "!checkbox-error")
          ]}
          {@rest}
        />{@label}
      </label>
      <.error :for={msg <- @errors} :if={not @hide_errors}>{msg}</.error>
      <.help_text :if={@help_text}>{@help_text}</.help_text>
    </div>
    """
  end

  def input(%{type: "toggle"} = assigns) do
    assigns = assign_new(assigns, :checked, fn -> Form.normalize_value("checkbox", assigns.value) end)

    ~H"""
    <div class={["fieldset py-0", @class]}>
      <label class="label cursor-pointer">
        <input
          type="hidden"
          name={@name}
          value="false"
          tabindex="-1"
          aria-hidden="true"
          disabled={@rest[:disabled]}
        />
        <input
          type="checkbox"
          id={@id}
          name={@name}
          value="true"
          checked={@checked}
          class={[
            @input_class || "toggle toggle-primary",
            @rest[:disabled] && "opacity-100 text-base-content",
            @errors != [] && (@error_class || "!toggle-error")
          ]}
          {@rest}
        />{@label}
      </label>
      <.error :for={msg <- @errors} :if={not @hide_errors}>{msg}</.error>
      <.help_text :if={@help_text}>{@help_text}</.help_text>
    </div>
    """
  end

  def input(%{type: "select"} = assigns) do
    ~H"""
    <div class={["fieldset py-0", @class]}>
      <label>
        <span :if={@label} class="label mb-1">{@label}</span>
        <select
          id={@id}
          name={@name}
          class={[
            @input_class || "select w-full",
            readonly_input_class(@rest[:disabled]),
            @errors != [] &&
              (@error_class ||
                 "select-error border-error text-error-content bg-error/10 [&.select::picker(select)]:bg-base-100 [&.select::picker(select)]:text-base-content")
          ]}
          multiple={@multiple}
          {@rest}
        >
          <button>
            <selectedcontent></selectedcontent>
          </button>
          <option :if={@prompt} value="">{@prompt}</option>
          {Phoenix.HTML.Form.options_for_select(@options, @value)}
        </select>
      </label>
      <.error :for={msg <- @errors} :if={not @hide_errors}>{msg}</.error>
      <.help_text :if={@help_text}>{@help_text}</.help_text>
    </div>
    """
  end

  def input(%{type: "textarea"} = assigns) do
    ~H"""
    <div class={["fieldset py-0", @class]}>
      <label>
        <span :if={@label} class="label mb-1">{@label}</span>
        <textarea
          id={@id}
          name={@name}
          class={[
            @input_class || "textarea w-full",
            readonly_input_class(@rest[:readonly] || @rest[:disabled]),
            @errors != [] && (@error_class || "textarea-error border-error bg-error/10")
          ]}
          {@rest}
        >{Phoenix.HTML.Form.normalize_value("textarea", @value)}</textarea>
      </label>
      <.error :for={msg <- @errors} :if={not @hide_errors}>{msg}</.error>
      <.help_text :if={@help_text}>{@help_text}</.help_text>
    </div>
    """
  end

  def input(%{type: "checkgroup"} = assigns) do
    assigns = assign_new(assigns, :readonly, fn -> Map.get(assigns.rest, :readonly, false) end)

    ~H"""
    <fieldset class={["fieldset py-0", @class]}>
      <legend :if={@label} class="label mb-1">{@label}</legend>
      <input type="hidden" name={@name <> "[]"} value="" tabindex="-1" aria-hidden="true" />
      <div>
        <label :for={{label, value} <- @options} class="flex min-h-11 cursor-pointer items-center space-x-2 md:min-h-8">
          <input
            type="checkbox"
            id={"#{@id}-#{value}"}
            name={@name <> "[]"}
            value={value}
            checked={to_string(value) in Enum.map(List.wrap(@value), &to_string/1)}
            disabled={@readonly}
            class={["checkbox checkbox-sm checkbox-primary", @errors != [] && "checkbox-error"]}
            aria-invalid={@errors != [] && "true"}
            aria-describedby={@help_text && "#{@id}-help"}
          />
          <span class="text-sm">{label}</span>
        </label>
      </div>
      <.error :for={msg <- @errors} :if={not @hide_errors}>{msg}</.error>
      <.help_text :if={@help_text} id={"#{@id}-help"}>{@help_text}</.help_text>
    </fieldset>
    """
  end

  def input(assigns) do
    ~H"""
    <div class={["fieldset py-0", @class]}>
      <label>
        <span :if={@label} class="label mb-1">{@label}</span>
        <input
          type={@type}
          name={@name}
          id={@id}
          value={Phoenix.HTML.Form.normalize_value(@type, @value)}
          class={[
            @input_class || "input w-full",
            readonly_input_class(@rest[:readonly] || @rest[:disabled]),
            @errors != [] && (@error_class || "input-error border-error bg-error/10")
          ]}
          {@rest}
        />
      </label>
      <.error :for={msg <- @errors} :if={not @hide_errors}>{msg}</.error>
      <.help_text :if={@help_text}>{@help_text}</.help_text>
    </div>
    """
  end

  @doc """
  Renders a masked input for currencies.

  A `Phoenix.HTML.FormField` may be passed as argument, which is used to retrieve the input name, id, and values.
  Otherwise all attributes may be passed explicitly.

  ## Examples

    <.currency_input field={@form[:amount]} unit="€" unit_position={:after} />
    <.currency_input id="amount-input" name="amount" value="20" unit="$" unit_position={:before} readonly />
  """
  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :help_text, :string, default: nil
  attr :value, :any

  attr :field, FormField, doc: "a form field struct retrieved from the form, for example: @form[:email]"

  attr :errors, :list, default: []

  attr :class, :any, default: nil, doc: "additional classes for the container element"

  attr :input_class, :any,
    default: nil,
    doc: "the input class to use over defaults, note that this is applied to a wrapper span element
          to allow for proper styling of the masked input"

  attr :error_class, :any, default: nil, doc: "the input error class to use over defaults"

  attr :translate_error_fun, :any, default: &Function.identity/1, doc: "a custom function to map form errors"
  attr :hide_errors, :boolean, default: false, doc: "if errors should be hidden"

  attr :unit, :string, required: true
  attr :unit_position, :atom, required: true, values: ~w(before after)a
  attr :symbol_space, :atom, default: false
  attr :radix, :string, default: "."
  attr :thousands_separator, :string, default: ","

  attr :rest, :global, include: ~w(accept autocomplete capture cols disabled form list max maxlength min minlength
              multiple pattern placeholder readonly required rows size step)

  def currency_input(%{field: %FormField{} = field} = assigns) do
    assigns
    |> prepare_field_assigns(field, assigns.translate_error_fun)
    |> assign_new(:name, fn -> field.name end)
    |> currency_input()
  end

  def currency_input(assigns) do
    assigns =
      assign(assigns, :mask_pattern, build_mask_pattern(assigns.unit_position, assigns.symbol_space, assigns.unit))

    ~H"""
    <div class={["fieldset py-0", @class]}>
      <span :if={@label} class="label mb-1">{@label}</span>
      <div
        id={"#{@id}-wrapper"}
        phx-hook="BackpexCurrencyInput"
        data-radix={@radix}
        data-thousands-separator={@thousands_separator}
        data-unit={@unit}
        data-mask-pattern={@mask_pattern}
      >
        <%!-- As the input ignores updates, we need to wrap it in a span to apply the styles correctly --%>
        <span class={[
          @input_class || "[&_>_input]:input [&_>_input]:w-full",
          readonly_input_class(@rest[:readonly] || @rest[:disabled], :currency),
          @errors != [] && (@error_class || "[&_>_input]:input-error [&_>_input]:border-error [&_>_input]:bg-error/10")
        ]}>
          <input id={@id} data-masked-input phx-update="ignore" {@rest} />
          <input type="hidden" value={@value} name={@name} data-hidden-input tabindex="-1" aria-hidden="true" />
        </span>
      </div>
      <.error :for={msg <- @errors} :if={not @hide_errors}>{msg}</.error>
      <.help_text :if={@help_text}>{@help_text}</.help_text>
    </div>
    """
  end

  @doc false
  def readonly_input_class(readonly, target \\ :input)

  def readonly_input_class(readonly, _target) when readonly in [false, nil], do: nil

  def readonly_input_class(_readonly, :input) do
    "border-base-300 bg-base-200 text-base-content shadow-none placeholder:text-base-content"
  end

  # Currency styles live on the wrapper because LiveView ignores the masked input.
  def readonly_input_class(_readonly, :currency) do
    "[&_>_input]:border-base-300 [&_>_input]:bg-base-200 [&_>_input]:text-base-content [&_>_input]:shadow-none"
  end

  defp build_mask_pattern(:before, true, unit), do: "#{unit} num"
  defp build_mask_pattern(:before, false, unit), do: "#{unit}num"
  defp build_mask_pattern(:after, true, unit), do: "num #{unit}"
  defp build_mask_pattern(:after, false, unit), do: "num#{unit}"

  @doc """
  Generates a generic error message.
  """
  @doc type: :component

  attr :class, :string, default: nil

  slot :inner_block, required: true

  def error(assigns) do
    ~H"""
    <p class={["text-error text-xs italic", @class]}>
      {render_slot(@inner_block)}
    </p>
    """
  end

  @doc """
  Displays a help text.
  """
  @doc type: :component

  attr :id, :string, default: nil
  attr :class, :string, default: nil

  slot :inner_block, required: true

  def help_text(assigns) do
    ~H"""
    <p id={@id} class={["text-base-content/60", @class]}>
      {render_slot(@inner_block)}
    </p>
    """
  end

  @doc """
  Renders the form of an inline edit on the index view.

  The index view saves the value of the form with all of its assigns if the field implements
  `c:Backpex.Field.index_editable_change/3`. Assign the form with `Backpex.Field.assign_index_form/1` and render its
  input for `@form[:value]` inside.

  The form sends an `"index-edit"` event to the LiveView. LiveView does not recover it after a reconnect, as that
  would save the value of every index form again.
  """
  @doc type: :component

  attr :form, :any, required: true, doc: "form assigned by `Backpex.Field.assign_index_form/1`"
  attr :name, :atom, required: true, doc: "name / key of the item field"
  attr :item, :map, required: true, doc: "the item that is edited"
  attr :live_resource, :atom, required: true, doc: "module of the live resource"
  attr :rest, :global

  slot :inner_block, required: true

  def index_form(assigns) do
    assigns = assign(assigns, :primary_value, LiveResource.primary_value(assigns.item, assigns.live_resource))

    ~H"""
    <.form
      for={@form}
      id={"index-form-#{@name}-#{@primary_value}"}
      phx-change="index-edit"
      phx-submit="index-edit"
      phx-auto-recover="ignore"
      {@rest}
    >
      <input type="hidden" name="index_edit[field]" value={@name} />
      <input type="hidden" name="index_edit[item]" value={@primary_value} />
      {render_slot(@inner_block)}
    </.form>
    """
  end

  @doc """
  Renders a searchable multi select.

  Selected values whose options are not in `options` (e.g. because they are hidden by the search) are rendered as
  hidden inputs, so they are still submitted with the form. Callers must not render their own inputs for them.
  """
  @doc type: :component

  attr :prompt, :string, required: true, doc: "string that will be shown when no option is selected"
  attr :readonly, :boolean, default: false, doc: "whether the dropdown is readonly"
  attr :help_text, :string, default: nil, doc: "help text to be displayed below input"
  attr :not_found_text, :string, required: true, doc: "string that will be shown when there are no options"
  attr :options, :list, required: true, doc: "a list of options for the select"
  attr :search_input, :string, required: true, doc: "to prefill and or persist the search term for rerendering"
  attr :event_target, :any, required: true, doc: "the target that handles the events of this component"
  attr :field_options, :map, required: true, doc: "field options for the corresponding field"
  attr :field, :any, required: true, doc: "form field the select should be for"
  attr :selected, :list, required: true, doc: "the selected values"
  attr :show_select_all, :boolean, required: true, doc: "whether to display the select all button"
  attr :show_more, :boolean, required: true, doc: "whether there are more options to show"
  attr :search_event, :string, default: "search", doc: "the event that will be sent when the search input changes"
  attr :hide_search, :boolean, default: false, doc: "if search should be hidden"
  attr :hide_errors, :boolean, default: false, doc: "if errors should be hidden"
  attr :live_resource, :atom, default: nil, doc: "the live resource module"

  attr :aria_labelledby, :string,
    default: nil,
    doc: "accessible labelledby for screen readers added to the trigger element"

  def multi_select(assigns) do
    errors = if Phoenix.Component.used_input?(assigns.field), do: assigns.field.errors, else: []
    translate_error_fun = Map.get(assigns.field_options, :translate_error, &Function.identity/1)
    rendered_values = option_values(assigns.options)

    hidden_values =
      for {_label, value} <- assigns.selected, value not in rendered_values, uniq: true, do: value

    assigns =
      assigns
      |> assign(:errors, translate_form_errors(errors, translate_error_fun))
      |> assign(:hidden_values, hidden_values)

    ~H"""
    <div>
      <.dropdown id={"multi-select-#{@field.id}"} class="w-full" readonly={@readonly}>
        <:trigger
          aria_labelledby={Enum.join(List.wrap(@aria_labelledby) ++ ["#{@field.id}-selection"], " ")}
          class={[
            "block h-fit w-full p-2",
            not @readonly && "input",
            not @readonly && @errors == [] && "bg-transparent",
            not @readonly && @errors != [] && "input-error border-error bg-error/10",
            @readonly && "rounded-field border-(length:--border) border min-h-10",
            readonly_input_class(@readonly),
            @readonly && @errors != [] && "border-error bg-error/10"
          ]}
        >
          <div id={"#{@field.id}-selection"} class="flex h-full w-full flex-wrap items-center gap-1 px-2">
            <p :if={@selected == []} class="p-0.5 text-sm">{@prompt}</p>
            <.multi_select_badge
              :for={{label, value} <- @selected}
              live_resource={@live_resource}
              label={label}
              value={value}
              event_target={@event_target}
              readonly={@readonly}
            />
          </div>
        </:trigger>
        <:menu class="w-full overflow-y-auto">
          <div class="max-h-72 p-2">
            <%!-- Search Input --%>
            <input
              :if={not @hide_search}
              type="search"
              name={@field.name <> "_search"}
              class="input input-sm mb-2 w-full"
              placeholder={Backpex.__("Search", @live_resource)}
              value={@search_input}
              phx-change={@search_event}
              phx-target={@event_target}
            />

            <%!-- Empty State --%>
            <p :if={@options == []} class="mt-2 w-full">{@not_found_text}</p>

            <%!-- Toggle all button --%>
            <.multi_select_toggle_all
              :if={Enum.any?(@options)}
              show_select_all={@show_select_all}
              live_resource={@live_resource}
              field={@field}
              event_target={@event_target}
            />

            <%!-- Hidden input to make sure the change is always present, even if no options are selected --%>
            <input type="hidden" name={@field.name} value="" tabindex="-1" aria-hidden="true" />

            <%!-- Hidden inputs to keep selected values that are not rendered as options (e.g. hidden by the search) --%>
            <input
              :for={value <- @hidden_values}
              type="hidden"
              name={@field.name <> "[]"}
              value={value}
              tabindex="-1"
              aria-hidden="true"
            />

            <%!-- Options --%>
            <div class="mt-2 w-full">
              <.multi_select_option
                :for={{label, value} <- @options}
                class="mt-2"
                label={label}
                value={value}
                field={@field}
                selected={@selected}
                event_target={@event_target}
              />
            </div>

            <.multi_select_show_more :if={@show_more} live_resource={@live_resource} event_target={@event_target} />
          </div>
        </:menu>
      </.dropdown>

      <.error :for={msg <- @errors} :if={not @hide_errors} class="mt-1">{msg}</.error>
      <.help_text :if={@help_text} class="mt-1">{@help_text}</.help_text>
    </div>
    """
  end

  defp option_values(options) do
    Enum.flat_map(options, fn
      {_label, value} when is_list(value) or is_map(value) -> Enum.map(value, fn {_label, val} -> val end)
      {_label, value} -> [value]
    end)
  end

  attr :live_resource, :atom, required: true
  attr :readonly, :boolean, default: false
  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :event_target, :any, required: true

  defp multi_select_badge(%{readonly: true} = assigns) do
    ~H"""
    <span class="badge badge-sm badge-soft">{@label}</span>
    """
  end

  defp multi_select_badge(assigns) do
    ~H"""
    <div class="badge badge-sm badge-soft badge-primary pointer-events-auto pr-2">
      {@label}
      <%!--
        aria-hidden on purpose: this is a mouse-only shortcut inside the trigger, which is already a button. Keyboard and
        screen reader users deselect via the option checkboxes in the menu, so those must stay keyboard-reachable.
      --%>
      <div
        class="flex cursor-pointer items-center"
        phx-click="toggle-option"
        phx-value-id={@value}
        phx-target={@event_target}
        aria-hidden="true"
        data-no-dropdown-toggle
      >
        <.icon name="hero-x-mark" class="size-4 scale-105 hover:scale-110" />
      </div>
    </div>
    """
  end

  attr :class, :any, default: nil
  attr :show_select_all, :boolean, required: true
  attr :live_resource, :atom, required: true
  attr :field, :any, required: true
  attr :event_target, :any, required: true

  defp multi_select_toggle_all(assigns) do
    ~H"""
    <button
      type="button"
      class={["link text-sm", @class]}
      phx-click="toggle-select-all"
      phx-value-field-name={@field.name}
      phx-target={@event_target}
    >
      <%= if @show_select_all do %>
        {Backpex.__("Select all", @live_resource)}
      <% else %>
        {Backpex.__("Deselect all", @live_resource)}
      <% end %>
    </button>
    """
  end

  attr :class, :any, default: nil
  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :field, :any, required: true
  attr :selected, :list, required: true
  attr :event_target, :any, required: true

  defp multi_select_option(%{value: value} = assigns) when is_list(value) or is_map(value) do
    ~H"""
    <div class="not-first:mt-2">
      <span class="font-medium">{@label}</span>
      <div class="ml-4">
        <.multi_select_option
          :for={{lab, val} <- @value}
          class="mt-2"
          label={lab}
          value={val}
          event_target={@event_target}
          field={@field}
          selected={@selected}
        />
      </div>
    </div>
    """
  end

  defp multi_select_option(assigns) do
    ~H"""
    <label
      class={["flex space-x-2", @class]}
      phx-click="toggle-option"
      phx-value-id={@value}
      phx-target={@event_target}
    >
      <input
        type="checkbox"
        name={@field.name <> "[]"}
        class="checkbox checkbox-sm checkbox-primary"
        checked={selected?(@value, @selected)}
        checked_value={@value}
        value={@value}
      />
      <span class="text-md cursor-pointer">
        {@label}
      </span>
    </label>
    """
  end

  attr :live_resource, :atom, required: true
  attr :event_target, :any, required: true

  defp multi_select_show_more(assigns) do
    ~H"""
    <button
      type="button"
      class="link mb-2 text-sm"
      phx-click="show-more"
      phx-target={@event_target}
    >
      {Backpex.__("Show more", @live_resource)}
    </button>
    """
  end

  def form_errors?(false, _form), do: false
  def form_errors?(true = _show_errors, form), do: form.errors != []

  def translate_form_errors(errors, translate_error_fun) when is_function(translate_error_fun, 1) do
    errors
    |> Enum.map(fn error ->
      error
      |> translate_error_fun.()
      |> Backpex.translate_error()
    end)
  end

  defp prepare_field_assigns(assigns, field, translate_error_fun) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, translate_form_errors(errors, translate_error_fun))
    |> assign_new(:value, fn -> field.value end)
  end

  defp selected?(id, selected), do: Enum.any?(selected, fn {_label, value} -> id == value end)
end
