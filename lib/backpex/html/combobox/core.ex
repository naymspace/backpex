defmodule Backpex.HTML.Combobox.Core do
  @moduledoc false
  # What `select/1`, `combobox/1` and `tags_input/1` of `Backpex.HTML.Combobox` share: the preparation of their assigns
  # (form field, selection, options, accessible names), the normalization of the options, and the parts of their
  # markup. Each public component composes its own markup from these parts, with the roles and attributes of its
  # pattern, so a part takes what differs between them as attributes instead of asking for the component.
  #
  # The hook `BackpexCombobox` finds the parts by `data-part`; keep the names in sync with `assets/js/hooks/_combobox.js`.
  use Phoenix.Component

  import Backpex.HTML.CoreComponents, only: [icon: 1]
  import Backpex.HTML.Form, only: [error: 1, help_text: 1]

  alias Backpex.HTML.Form
  alias Phoenix.HTML.FormField
  alias Phoenix.LiveView.JS

  require Backpex

  @doc """
  Prepares the assigns that every component needs. `component` is the name of the public component, for the error
  message without an id; `multiple` whether it takes several values.
  """
  def prepare(%{field: %FormField{} = field} = assigns, component, multiple) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, Form.translate_form_errors(errors, assigns.translate_error_fun))
    |> assign_new(:name, fn -> field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> prepare(component, multiple)
  end

  def prepare(%{id: nil}, component, _multiple) do
    raise ArgumentError, "Backpex.HTML.Combobox.#{component}/1 requires an id when no field is given"
  end

  def prepare(assigns, component, multiple) do
    assigns =
      assigns
      |> assign_new(:name, fn -> nil end)
      |> assign_new(:value, fn -> nil end)

    selected_values = selected_values(assigns.value, multiple)
    normalized = normalize_options(assigns.options)

    # A tags input lists its values that are no option after the options, so its popup shows the whole selection, and
    # a value can be deselected there like a suggestion.
    normalized =
      if component == :tags_input,
        do: normalized ++ value_options(normalized, selected_values, assigns.selected_options),
        else: normalized

    entries = index_entries(normalized)
    options = flat_options(entries)
    lookup = option_lookup(options, assigns.selected_options)
    {aria, rest} = Map.split_with(assigns.rest, fn {key, _value} -> String.starts_with?("#{key}", "aria-") end)
    {form, rest} = Map.pop(rest, :form)
    {rate_limit, rest} = Map.split(rest, [:"phx-debounce", :"phx-throttle"])
    # `false` means not set, as in HEEx attributes.
    label_ids = (assigns.label && "#{assigns.id}-label") || aria[:"aria-labelledby"] || nil
    max_reached = multiple and is_integer(assigns.max) and length(selected_values) >= assigns.max

    assigns
    |> assign(:entries, entries)
    |> assign(:flat_options, options)
    |> assign(:selected_values, selected_values)
    |> assign(:selected, Enum.map(selected_values, &Map.get(lookup, &1, %{label: &1, value: &1, disabled: false})))
    |> assign(:max_reached, max_reached)
    |> assign_interactive()
    |> assign(:form, form)
    |> assign(:anchor_rest, rate_limit)
    |> assign(:root_rest, rest)
    |> assign(:control_rest, Map.drop(aria, [:"aria-labelledby", :"aria-label", :"aria-describedby"]))
    |> assign(:label_ids, label_ids)
    |> assign(:aria_label, aria[:"aria-label"] || nil)
    |> assign(:describedby, describedby(assigns, aria[:"aria-describedby"]))
  end

  # Until it is activated, an interactive component renders its control without the popup, see `on_activate`.
  defp assign_interactive(assigns) do
    interactive = not assigns.disabled and not assigns.readonly

    assigns
    |> assign(:interactive, interactive)
    |> assign(:deferred, interactive and Map.get(assigns, :on_activate) not in [nil, false])
  end

  @doc """
  The ids that name a control which shows the selection next to its label: the label followed by the value.
  """
  def value_labelledby(id, nil = _label_ids, nil = _aria_label), do: "#{id}-value"
  def value_labelledby(id, nil = _label_ids, _aria_label), do: "#{id}-trigger #{id}-value"
  def value_labelledby(id, label_ids, _aria_label), do: "#{label_ids} #{id}-value"

  @doc """
  The value of `data-default-value`, which a form reset brings back.
  """
  def default_value(selected_values), do: Phoenix.json_library().encode!(selected_values)

  @doc """
  The texts that `select/1` and `combobox/1` share, translated unless given.
  """
  def assign_select_texts(assigns) do
    live_resource = assigns.live_resource

    default_placeholder =
      if assigns.multiple,
        do: Backpex.__("Select options...", live_resource),
        else: Backpex.__("Select an option...", live_resource)

    assigns
    |> assign(:placeholder, assigns.placeholder || default_placeholder)
    |> assign(:no_results_text, assigns.no_results_text || Backpex.__("No options found", live_resource))
    |> assign(:loading_text, assigns.loading_text || Backpex.__("Loading...", live_resource))
    |> assign(:clear_label, assigns.clear_label || Backpex.__("Clear selection", live_resource))
    |> assign(:select_all_label, assigns.select_all_label || Backpex.__("Select all", live_resource))
    |> assign(:deselect_all_label, assigns.deselect_all_label || Backpex.__("Deselect all", live_resource))
    |> assign(:selected_count_label, assigns.selected_count_label || Backpex.__("selected", live_resource))
  end

  @doc """
  The translation of the text after a search keeps the placeholder, which the hook replaces with the number of options.
  It is not `count`, which translators take for the plural.
  """
  def results_text(nil, live_resource), do: Backpex.__({"Results: %{number}", %{number: "%{number}"}}, live_resource)
  def results_text(text, _live_resource), do: text

  @doc """
  Splits a text at a placeholder, e.g. `%{value}`, into the text before and after it. The hook or the template puts a
  value between them.
  """
  def split_at(text, placeholder) do
    case String.split(text, placeholder, parts: 2) do
      [prefix, suffix] -> {prefix, suffix}
      [prefix] -> {prefix, ""}
    end
  end

  @doc """
  Selecting all contradicts a maximum, and a single select has nothing to select all of.
  """
  def select_all?(%{select_all: true, multiple: true, max: nil, interactive: true}), do: true
  def select_all?(_assigns), do: false

  @doc """
  Whether the control shows the number of selected values instead of a badge for each. Not without a popup, where the
  count would be all that is left of the selection.
  """
  def count_display?(assigns), do: assigns.multiple and assigns.display == "count" and assigns.interactive

  @doc """
  The number of options, counting the options of groups.
  """
  def option_count(options), do: options |> normalize_options() |> index_entries() |> flat_options() |> length()

  # Parts

  attr :id, :string, required: true
  attr :label, :string, default: nil
  attr :label_for, :string, required: true
  attr :class, :any, default: nil
  attr :errors, :list, required: true
  attr :hide_errors, :boolean, required: true
  attr :help_text, :string, default: nil
  slot :inner_block, required: true

  @doc """
  The fieldset around a component: its label, the component, its errors and its help text.
  """
  def field_wrapper(assigns) do
    ~H"""
    <div class={["fieldset py-0", @class]}>
      <label :if={@label} id={"#{@id}-label"} for={@label_for} class="label mb-1">{@label}</label>
      {render_slot(@inner_block)}
      <div :if={@errors != [] and not @hide_errors} id={"#{@id}-errors"}>
        <.error :for={msg <- @errors}>{msg}</.error>
      </div>
      <.help_text :if={@help_text} id={"#{@id}-help"}>{@help_text}</.help_text>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :name, :any, required: true
  attr :multiple, :boolean, required: true
  attr :selected_values, :list, required: true
  attr :disabled, :boolean, required: true
  attr :form, :any, required: true
  attr :anchor_rest, :map, required: true

  @doc """
  The form controls: the anchor input with the plain name, and for several values one hidden input per value.
  """
  def form_inputs(assigns) do
    ~H"""
    <div data-part="inputs">
      <%!--
        Not type="hidden": LiveView treats a field whose inputs are all hidden as used from the start, so its errors
        would show before the user changed the component.
      --%>
      <input
        id={"#{@id}-anchor"}
        type="text"
        hidden
        data-part="anchor"
        name={@name}
        value={if @multiple, do: "", else: List.first(@selected_values, "")}
        tabindex="-1"
        aria-hidden="true"
        autocomplete="off"
        disabled={@disabled}
        form={@form}
        {@anchor_rest}
      />
      <input
        :for={value <- @selected_values}
        :if={@multiple}
        type="hidden"
        name={@name && @name <> "[]"}
        value={value}
        disabled={@disabled}
        form={@form}
      />
    </div>
    """
  end

  @doc """
  The classes of the control: the element that looks like an input.
  """
  def control_class(assigns) do
    [
      "relative flex items-center gap-1",
      assigns.input_class || ["input h-auto min-h-(--size) w-full", control_padding_class(assigns.size)],
      size_class(assigns.size),
      assigns.readonly && "cursor-default",
      assigns.disabled && "cursor-not-allowed",
      Form.readonly_input_class(not assigns.interactive),
      assigns.errors != [] && (assigns.error_class || "input-error border-error bg-error/10")
    ]
  end

  attr :id, :string, required: true
  attr :selected, :list, required: true
  attr :multiple, :boolean, required: true
  attr :count_display, :boolean, required: true
  attr :interactive, :boolean, required: true
  attr :placeholder, :string, required: true
  attr :selected_count_label, :string, required: true
  attr :size, :string, required: true

  @doc """
  What the control of `select/1` and `combobox/1` shows: the placeholder, the label of the value, the number of values
  or a badge per value.
  """
  def selection(assigns) do
    ~H"""
    <div id={"#{@id}-value"} data-part="value" class="flex min-w-0 flex-1 flex-wrap items-center gap-1">
      <span data-part="placeholder" class="text-base-content/50 truncate" hidden={@selected != []}>
        {@placeholder}
      </span>
      <span :if={not @multiple} data-part="value-label" class="truncate" hidden={@selected == []}>{selected_label(@selected)}</span>
      <%!--
        The badges are plain elements, not function components: LiveView marks the root of a function component
        with an id and, when it is unchanged, skips it in a patch, expecting to find it in the DOM. The hook adds and
        removes badges, so such an id could point to a badge the hook removed and leave an empty element. Keep this
        markup in sync with `badge_template/1`.
      --%>
      <span :if={@count_display} data-part="value-count" class="truncate" hidden={@selected == []} phx-no-format><span data-part="value-count-number">{length(@selected)}</span> {@selected_count_label}</span>
      <span
        :for={option <- @selected}
        :if={@multiple and not @count_display}
        data-part="badge"
        data-value={option.value}
        class={badge_class(@size, @interactive)}
      >
        <span data-part="badge-label" class="truncate">{option.label}</span>
        <span :if={@interactive} data-part="badge-remove" aria-hidden="true" class={badge_remove_class()}>
          <span class={badge_remove_icon_class()}></span>
        </span>
      </span>
    </div>
    """
  end

  attr :size, :string, required: true

  @doc """
  The template the hook clones for the badge of a new value, so the server renders the badges of the selection exactly
  as the hook does and the patch after a change does not alter them.
  """
  def badge_template(assigns) do
    ~H"""
    <template data-part="badge-template">
      <span data-part="badge" data-value="" class={badge_class(@size, true)}>
        <span data-part="badge-label" class="truncate"></span>
        <span data-part="badge-remove" aria-hidden="true" class={badge_remove_class()}>
          <span class={badge_remove_icon_class()}></span>
        </span>
      </span>
    </template>
    """
  end

  attr :selected, :list, required: true
  attr :label, :string, required: true
  attr :size, :string, required: true

  @doc """
  The clear button of the control.
  """
  def clear_button(assigns) do
    ~H"""
    <button
      type="button"
      data-part="clear"
      aria-label={@label}
      hidden={@selected == []}
      class={["btn btn-ghost btn-circle btn-xs relative z-1 shrink-0", clear_size_class(@size)]}
    >
      <.icon name="hero-x-mark" class={clear_icon_size_class(@size)} />
    </button>
    """
  end

  @doc """
  The chevron of a control that opens a popup.
  """
  def chevron(assigns) do
    ~H"""
    <.icon name="hero-chevron-up-down" class="pointer-events-none size-4 shrink-0 opacity-60" />
    """
  end

  attr :id, :string, required: true
  attr :class, :any, default: nil
  attr :rest, :global, doc: "e.g. the role and the accessible name of a dialog"
  slot :inner_block, required: true

  @doc """
  The popup, a manual popover in the top layer.
  """
  def popup(assigns) do
    ~H"""
    <%!--
      A manual popover sits in the top layer while open, so no overflow container, table or modal clips it. It is flex
      only while open (`open:`), as a display class would override the browser's style that hides a closed popover.

      It fades and scales in from the side of the control (`data-placement`, set by the hook), and out again: the
      discrete transition of `display` and `overlay` keeps a closing popup in the top layer until it has faded out. A
      closing popup takes no clicks.

      The hook sets the position (`style`) and `data-placement`. Patches leave both alone: removing them for a moment
      would resize the popup, which clamps the scroll position of the listbox, and let a closing popup jump.
    --%>
    <div
      id={"#{@id}-popup"}
      data-part="popup"
      popover="manual"
      phx-mounted={JS.ignore_attributes(["style", "data-placement"])}
      class={[
        "rounded-box border-base-300 bg-base-100 text-base-content fixed inset-auto m-0 flex-col overflow-hidden border p-0 shadow-lg open:flex",
        "origin-top-left scale-95 opacity-0 not-open:pointer-events-none open:scale-100 open:opacity-100 starting:open:scale-95 starting:open:opacity-0 data-[placement=top]:origin-bottom-left",
        "motion-safe:transition-[opacity,scale,display,overlay] motion-safe:transition-discrete motion-safe:duration-100 motion-safe:ease-in motion-safe:open:duration-150 motion-safe:open:ease-out",
        @class || "max-h-80 max-w-sm"
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </div>
    """
  end

  attr :selected_values, :list, required: true
  attr :options, :list, required: true
  attr :select_all_label, :string, required: true
  attr :deselect_all_label, :string, required: true
  attr :selected_count_label, :string, required: true

  @doc """
  The number of selected values and the buttons that select and deselect all options.
  """
  def select_all_bar(assigns) do
    assigns = assign(assigns, :state, select_all_state(assigns.options, assigns.selected_values))

    ~H"""
    <%!--
      The buttons are `aria-disabled` instead of `disabled` when they have nothing to do: a button that disables itself
      while it has focus would drop the focus to the body.
    --%>
    <div
      data-part="select-all"
      class="border-base-200 flex items-center justify-between gap-2 border-b px-3 py-1 text-xs"
    >
      <span class="text-base-content/70">
        <span data-part="selected-count">{length(@selected_values)}</span> {@selected_count_label}
      </span>
      <span class="flex items-center gap-1">
        <button
          type="button"
          data-part="select-all-button"
          aria-disabled={@state in [:all, :empty] && "true"}
          class="btn btn-ghost btn-xs aria-disabled:pointer-events-none aria-disabled:opacity-40"
        >
          {@select_all_label}
        </button>
        <button
          type="button"
          data-part="deselect-all-button"
          aria-disabled={@state in [:none, :empty] && "true"}
          class="btn btn-ghost btn-xs aria-disabled:pointer-events-none aria-disabled:opacity-40"
        >
          {@deselect_all_label}
        </button>
      </span>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :entries, :list, required: true
  attr :multiple, :boolean, required: true
  attr :selected_values, :list, required: true
  attr :max_reached, :boolean, required: true
  attr :content, :list, required: true, doc: "the `:option` slot"
  attr :label_ids, :string, default: nil
  attr :aria_label, :string, default: nil
  attr :size, :string, required: true
  slot :inner_block, doc: "rows before the options"

  @doc """
  The listbox with the options and their groups.
  """
  def listbox(assigns) do
    ~H"""
    <%!--
      Browsers make a scrollable element a tab stop. The options are reached with the arrow keys, and Tab has to leave
      the popup: with the list as a tab stop it would stop there, and the popup closing under it would drop the focus
      to the body. So the list is no tab stop.
    --%>
    <div
      id={"#{@id}-listbox"}
      data-part="listbox"
      role="listbox"
      tabindex="-1"
      aria-multiselectable={@multiple && "true"}
      aria-labelledby={@label_ids}
      aria-label={!@label_ids && @aria_label}
      class={["min-h-0 overflow-y-auto overscroll-contain p-1", option_text_class(@size)]}
    >
      {render_slot(@inner_block)}
      <%= for entry <- @entries do %>
        <%= case entry do %>
          <% {:group, group_index, group_label, group_options} -> %>
            <div
              role="group"
              data-part="group"
              aria-labelledby={"#{@id}-group-#{group_index}-label"}
              class="not-first:mt-1"
            >
              <div
                id={"#{@id}-group-#{group_index}-label"}
                role="presentation"
                data-part="group-label"
                class="text-base-content/60 px-2 pt-2 pb-1 text-xs font-semibold"
              >
                {group_label}
              </div>
              <.option
                :for={{index, option} <- group_options}
                id={"#{@id}-option-#{index}"}
                option={option}
                multiple={@multiple}
                selected={option.value in @selected_values}
                max_reached={@max_reached}
                content={@content}
              />
            </div>
          <% {:option, index, option} -> %>
            <.option
              id={"#{@id}-option-#{index}"}
              option={option}
              multiple={@multiple}
              selected={option.value in @selected_values}
              max_reached={@max_reached}
              content={@content}
            />
        <% end %>
      <% end %>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :option, :map, required: true
  attr :multiple, :boolean, required: true
  attr :selected, :boolean, required: true
  attr :max_reached, :boolean, required: true
  attr :content, :list, required: true

  defp option(assigns) do
    ~H"""
    <div
      id={@id}
      role="option"
      data-part="option"
      data-value={@option.value}
      data-label={@option.label}
      data-disabled={@option.disabled}
      aria-selected={to_string(@selected)}
      aria-disabled={(@option.disabled or (@max_reached and not @selected)) && "true"}
      class="rounded-field group/option data-active:bg-base-200 flex cursor-pointer select-none items-center gap-2 px-2 py-1.5 aria-disabled:cursor-not-allowed aria-disabled:opacity-50"
    >
      <span
        :if={@multiple}
        class="rounded-selector border-base-content/30 group-aria-selected/option:border-primary group-aria-selected/option:bg-primary group-aria-selected/option:text-primary-content flex size-4 shrink-0 items-center justify-center border"
      >
        <.icon name="hero-check" class="group-aria-selected/option:visible invisible size-3" />
      </span>
      <span class="min-w-0 flex-1 break-words">
        <%= if @content != [] do %>
          {render_slot(@content, @option)}
        <% else %>
          {@option.label}
        <% end %>
      </span>
      <.icon
        :if={not @multiple}
        name="hero-check"
        class="text-primary group-aria-selected/option:visible invisible size-4 shrink-0"
      />
    </div>
    """
  end

  attr :hidden, :boolean, required: true
  attr :text, :string, required: true
  attr :content, :list, required: true, doc: "the `:empty` slot"
  attr :size, :string, required: true

  @doc """
  The empty state of the popup: the `:empty` slot or the text.
  """
  def empty_state(assigns) do
    ~H"""
    <div data-part="empty" hidden={@hidden} class={["text-base-content/60 px-3 py-2", option_text_class(@size)]}>
      <%= if @content != [] do %>
        {render_slot(@content)}
      <% else %>
        {@text}
      <% end %>
    </div>
    """
  end

  attr :text, :string, required: true
  attr :size, :string, required: true

  @doc """
  The loading state of the popup, which the hook shows while the server loads the options and none is there yet.
  """
  def loading_state(assigns) do
    ~H"""
    <div
      data-part="loading"
      hidden
      class={["text-base-content/60 flex items-center gap-2 px-3 py-2", option_text_class(@size)]}
    >
      <span class="loading loading-spinner loading-xs shrink-0" aria-hidden="true"></span>
      {@text}
    </div>
    """
  end

  attr :id, :string, required: true
  attr :rest, :global, doc: "the texts the hook announces, as `data-*-text` attributes"

  @doc """
  The live region that tells screen readers what changed in the popup or the selection.
  """
  def status(assigns) do
    ~H"""
    <%!--
      Screen readers don't notice options appearing and disappearing. The hook writes one of the texts into it;
      `phx-update="ignore"` keeps a patch from removing the text, which would announce it again when the hook puts it
      back.
    --%>
    <div
      id={"#{@id}-status"}
      data-part="status"
      role="status"
      aria-live="polite"
      aria-atomic="true"
      phx-update="ignore"
      class="sr-only"
      {@rest}
    >
    </div>
    """
  end

  # Classes

  # A badge's remove control is a mouse shortcut, hidden from assistive technology: keyboard and screen reader users
  # deselect in the listbox or with Backspace on the trigger. It is not focusable, and the hook keeps a click on it from
  # moving focus.
  @doc false
  def badge_class(size, removable) do
    [
      "badge badge-soft h-auto min-h-(--size) max-w-full gap-0.5",
      badge_size_class(size),
      if(removable, do: "badge-primary pr-1", else: "badge-neutral")
    ]
  end

  defp badge_remove_class, do: "relative z-1 flex cursor-pointer items-center opacity-70 hover:opacity-100"

  @doc false
  def badge_remove_icon_class, do: "hero-x-mark size-3.5"

  # Full literal class names, so Tailwind finds them in the source.
  @doc false
  def size_class("xs"), do: "input-xs"
  def size_class("sm"), do: "input-sm"
  def size_class("md"), do: "input-md"
  def size_class("lg"), do: "input-lg"
  def size_class("xl"), do: "input-xl"

  # The padding and the clear button fit into the height of a daisyUI input of the same size, so the control is as high
  # as an input and keeps its height when the selection changes. Badges may wrap and make it higher.
  defp control_padding_class("xs"), do: "py-0.5"
  defp control_padding_class(_size), do: "py-1"

  defp clear_size_class("xs"), do: "size-4"
  defp clear_size_class("sm"), do: "size-5"
  defp clear_size_class("md"), do: "size-6"
  defp clear_size_class("lg"), do: "size-7"
  defp clear_size_class("xl"), do: "size-8"

  defp clear_icon_size_class(size) when size in ~w(xs sm), do: "size-3"
  defp clear_icon_size_class(size) when size in ~w(md lg), do: "size-4"
  defp clear_icon_size_class("xl"), do: "size-5"

  @doc false
  def search_size_class(size) when size in ~w(xs sm), do: "input-xs"
  def search_size_class(size) when size in ~w(md lg), do: "input-sm"
  def search_size_class("xl"), do: "input-md"

  @doc false
  def badge_size_class(size) when size in ~w(xs sm), do: "badge-xs"
  def badge_size_class("md"), do: "badge-sm"
  def badge_size_class("lg"), do: "badge-md"
  def badge_size_class("xl"), do: "badge-lg"

  @doc false
  def option_text_class(size) when size in ~w(xs sm), do: "text-xs"
  def option_text_class("md"), do: "text-sm"
  def option_text_class("lg"), do: "text-base"
  def option_text_class("xl"), do: "text-lg"

  # Selection and options

  # How many of the options that can be selected are selected. The hook computes the same for the options the search
  # shows.
  defp select_all_state(options, selected_values) do
    selectable = for %{disabled: false, value: value} <- options, do: value

    case Enum.count(selectable, &(&1 in selected_values)) do
      _count when selectable == [] -> :empty
      0 -> :none
      count when count == length(selectable) -> :all
      _count -> :some
    end
  end

  defp describedby(assigns, extra) do
    errors_shown? = assigns.errors != [] and not assigns.hide_errors

    ids = [
      errors_shown? && "#{assigns.id}-errors",
      assigns.help_text && "#{assigns.id}-help",
      extra
    ]

    case Enum.filter(ids, & &1) do
      [] -> nil
      ids -> Enum.join(ids, " ")
    end
  end

  @doc """
  Whether a submitted value can be the value of an option, i.e. whether it has a text form. The value of a form comes
  from its params, and a client can send any params, e.g. a nested map.
  """
  def option_value?(value), do: not is_list(value) and String.Chars.impl_for(value) != nil

  # The selected values that are no option, as options labelled by `selected_options` or by the value itself.
  defp value_options(normalized, selected_values, selected_options) do
    known = normalized |> index_entries() |> flat_options() |> MapSet.new(& &1.value)
    labelled = (selected_options || []) |> normalize_options() |> index_entries() |> flat_options()
    labels = Map.new(labelled, &{&1.value, &1})

    for value <- selected_values, not MapSet.member?(known, value) do
      {:option, Map.get(labels, value, %{label: value, value: value, disabled: false})}
    end
  end

  defp selected_label([option | _rest]), do: option.label
  defp selected_label([]), do: ""

  defp selected_values(value, true = _multiple) do
    value
    |> List.wrap()
    |> Enum.filter(&option_value?/1)
    |> Enum.map(&stringify/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end

  defp selected_values(value, false = _multiple) do
    value = value |> List.wrap() |> List.first()

    if option_value?(value), do: value |> stringify() |> List.wrap() |> Enum.reject(&(&1 == "")), else: []
  end

  defp option_lookup(options, selected_options) do
    selected =
      (selected_options || [])
      |> normalize_options()
      |> index_entries()
      |> flat_options()

    Map.new(options ++ selected, &{&1.value, &1})
  end

  defp flat_options(entries) do
    Enum.flat_map(entries, fn
      {:group, _index, _label, options} -> Enum.map(options, fn {_index, option} -> option end)
      {:option, _index, option} -> [option]
    end)
  end

  # Numbers the options across groups, as their DOM ids are index-based: values may contain characters that are not
  # valid in an id.
  defp index_entries(entries) do
    {indexed, _counts} =
      Enum.map_reduce(entries, {0, 0}, fn
        {:group, label, options}, {index, group_index} ->
          indexed = Enum.with_index(options, fn option, offset -> {index + offset, option} end)
          {{:group, group_index, label, indexed}, {index + length(options), group_index + 1}}

        {:option, option}, {index, group_index} ->
          {{:option, index, option}, {index + 1, group_index}}
      end)

    indexed
  end

  defp normalize_options(options) when is_map(options), do: options |> Enum.to_list() |> normalize_options()

  defp normalize_options(options) when is_list(options) do
    Enum.flat_map(options, fn
      :hr -> []
      {:hr, nil} -> []
      {label, group} when is_list(group) or (is_map(group) and not is_struct(group)) -> [group(label, group)]
      option -> [{:option, normalize_option(option)}]
    end)
  end

  defp group(label, options) do
    options =
      options
      |> normalize_options()
      |> Enum.flat_map(fn
        {:option, option} -> [option]
        {:group, _label, options} -> options
      end)

    {:group, to_string(label), options}
  end

  defp normalize_option(option) when is_list(option), do: option |> Map.new() |> normalize_option()

  defp normalize_option(%{value: value} = option) when not is_struct(option) do
    label = Map.get(option, :key, Map.get(option, :label))

    if is_nil(label) do
      raise ArgumentError, "expected a :key or :label in combobox option #{inspect(option)}"
    end

    option
    |> Map.delete(:key)
    |> Map.merge(%{label: stringify(label), value: stringify(value), disabled: Map.get(option, :disabled) == true})
    |> validate_value!(option)
  end

  defp normalize_option({label, value} = option) do
    validate_value!(%{label: stringify(label), value: stringify(value), disabled: false}, option)
  end

  defp normalize_option(option) when is_binary(option) or is_atom(option) or is_number(option) do
    validate_value!(%{label: stringify(option), value: stringify(option), disabled: false}, option)
  end

  defp normalize_option(option) do
    raise ArgumentError, "invalid combobox option #{inspect(option)}"
  end

  # The empty value is how the form submits that nothing is selected, so an option with it could never be selected:
  # the component would show the placeholder instead of its label.
  defp validate_value!(%{value: ""}, option) do
    raise ArgumentError,
          "combobox option #{inspect(option)} has an empty value, which means that nothing is selected. " <>
            "Remove the option and use `placeholder` with `clearable` for the empty state " <>
            "(the `prompt` of Backpex fields and filters)"
  end

  defp validate_value!(normalized, _option), do: normalized

  defp stringify(nil), do: ""
  defp stringify(value), do: to_string(value)
end
