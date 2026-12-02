defmodule Backpex.HTML.Combobox do
  @moduledoc """
  A select with search, multiple selection, groups and custom option markup.

  `combobox/1` is a form control: it takes a `Phoenix.HTML.FormField` (or `name` and `value`), takes part in
  `phx-change` and submit like a native `<select>` and needs no event handlers on the server for local options. The
  behaviour in the browser comes from the `BackpexCombobox` hook, which ships with the Backpex hooks.

  ## Usage

  A single select with a label:

      <.combobox field={@form[:country]} label="Country" options={@countries} />

  A multiple select with at most three values and a clear button:

      <.combobox
        field={@form[:tags]}
        label="Tags"
        options={[{"Elixir", "elixir"}, {"Phoenix", "phoenix"}]}
        multiple
        max={3}
        clearable
      />

  Without a field, `id` is required and `name` and `value` are passed explicitly:

      <.combobox id="status" name="status" value={@status} label="Status" options={~w(draft published)} />

  Give every combobox a `label` or an `aria-label`: the listbox of the popup has no other accessible name.

  ## Options

  `options` accepts everything `Phoenix.HTML.Form.options_for_select/2` accepts, so a combobox is a drop-in for a
  select input:

    * `"Label"`, an atom or a number: the label is the value
    * `{label, value}`, which includes keyword lists like `[Admin: "admin"]` and maps like `%{"Admin" => "admin"}`
    * a keyword list or map with `:key` (or `:label`) and `:value`, an optional `:disabled` and any other keys
    * a group `{group_label, options}` with options in one of the formats above

  Each option is normalized to a map with `:label`, `:value` (both strings) and `:disabled`, merged with the extra keys
  of a keyword list or map option. Values are compared as strings, so `value={1}` selects the option with value `"1"`.

  An option needs a value that is not empty: the empty value is how the form submits that nothing is selected, so an
  option with the value `""` or `nil` raises. For an empty state, set `placeholder`, and `clearable` to get back to
  it. This is the one difference to a select input, where an option with an empty value is the empty choice.

  ## Slots

    * `:option` renders the content of an option. It receives the normalized option map, so extra keys are available:

          <.combobox field={@form[:user_id]} label="User" options={@users}>
            <:option :let={user}>
              <span class="font-medium">{user.label}</span>
              <span class="text-base-content/60 text-xs">{user.email}</span>
            </:option>
          </.combobox>

    * `:header` and `:footer` are pinned above and below the scrolling list of options inside the popup.
    * `:empty` replaces `no_results_text` when no option matches.

  The selected value and the badges always show the label, not the `:option` slot.

  ## Search input

  The popup has a search input when the combobox has at least eight options. A shorter list is quicker to scan than to
  search, and without a search input the combobox jumps to the option that starts with the typed characters, like a
  native select. `search_threshold` changes the number of options for one combobox, with `0` for a search input in
  any case, and `searchable={false}` leaves it out.

  ## Size of the popup

  The popup is as wide as its longest option, but at least as wide as the control and at most `max-w-sm`, so a long
  label wraps instead of stretching the popup across the page. It is at most `max-h-80` high and scrolls its options.
  `popup_class` replaces both limits, so give both:

      <.combobox field={@form[:process]} options={@processes} popup_class="max-h-80 max-w-xl" />

  In any case the popup stays inside the viewport, and a control wider than the maximum width keeps a popup of its own
  width. While it is open, the popup keeps the width it has reached, so it does not jump when a search leaves only
  short options.

  ## Server search

  By default the popup filters the rendered options in the browser (case and diacritics insensitive). With
  `on_search`, it pushes an event instead and the server renders the matching options:

      <.combobox
        id="user-select"
        name="user_id"
        value={@user_id}
        label="User"
        options={@user_options}
        selected_options={@selected_user_options}
        on_search="search_users"
        phx-target={@myself}
      />

      def handle_event("search_users", %{"query" => query, "id" => "user-select"}, socket) do
        {:noreply, assign(socket, :user_options, search_users(query))}
      end

  The event is pushed `search_debounce` milliseconds after the last keystroke, to `phx-target` when it is set. It is
  pushed with an empty query when the popup closes after a search. While it is pending, the root element has a
  `data-loading` attribute and the search input shows a spinner.

  Pass the options of the current value in `selected_options`, as they may not be in the search results. A selected
  value that is in neither list is shown as is.

  Screen readers don't notice options appearing and disappearing, so after a search, in the browser or on the server,
  the popup announces what it found in a live region: `results_text` with the number of options, `no_results_text`,
  or `loading_text` while the server is searching.

  ## Showing the number of selected values

  The control of a `multiple` combobox shows a badge for every selected value and grows with them. With
  `display="count"`, it shows how many values are selected instead, e.g. "3 selected", and keeps its height: for a
  combobox with little room, like a filter. The text after the number is `selected_count_label`. The popup still marks
  the selected options.

      <.combobox field={@form[:tags]} label="Tags" options={@tags} multiple display="count" />

  A disabled or readonly combobox shows the badges in any case, as its popup doesn't open.

  ## Select all

  With `select_all`, the popup of a `multiple` combobox without `max` shows the number of selected values and two
  buttons:

      <.combobox field={@form[:tags]} label="Tags" options={@tags} multiple select_all />

  "Select all" selects every enabled option that the search currently shows, "Deselect all" deselects them. Values
  that the search hides stay as they are, so searching for "el" and selecting all adds the matches to the selection.
  The buttons only know the options that are rendered: with `on_search`, they act on the options of the last search
  result.

  ## Creating values

  With `creatable`, the text in the search input can become a value that is not among the options, e.g. for tags:

      <.combobox field={@form[:tags]} label="Tags" options={@used_tags} multiple creatable separator="," />

  While the text matches no option, the first row of the popup offers to add it, and Enter adds it. A text that equals
  the label or the value of an option except for upper and lower case selects that option instead, so "elixir" does
  not become a second value next to "Elixir". Unlike the search, this comparison keeps accents apart: "Mull" is not
  "Müll". The arrow keys move on to the options that the search shows.

  With `separator`, typing or pasting that character adds the text before it, so a `multiple` combobox takes several
  values in one go. Closing the popup drops a text that was not added.

  A value that was added is submitted like any other value and shown as it is. It is no option, so the combobox lists
  the values of the selection that are no option after the options, where they can be deselected. `creatable` needs
  the search input and filters in the browser: it raises with `searchable={false}` and with `on_search`.

  ## Commands and events

  The hook listens on the root element (the element with the combobox's `id`) for these DOM events, so other elements
  can control the combobox with `Phoenix.LiveView.JS.dispatch/2`:

    * `combobox:open` and `combobox:close`
    * `combobox:clear` removes the selection
    * `combobox:select-all` selects every enabled option that the search currently shows, up to `max` (`multiple`
      only)

  A button in the `:header` or `:footer` slot dispatches to its own combobox without `:to`, as the event bubbles to the
  root:

      <:header>
        <button type="button" class="btn btn-ghost btn-xs" phx-click={JS.dispatch("combobox:select-all")}>
          Select all
        </button>
      </:header>

  After every change by the user the root dispatches a bubbling `combobox:change` event with the new value in
  `event.detail.value`: a string, or a list of strings for `multiple`. It dispatches `combobox:opened` when the popup
  has opened and `combobox:closed` when it has closed, whatever opened or closed it.

  ## Loading the options when the popup opens

  A page with many comboboxes, e.g. one in every row of a table, does not have to render the options of each of them.
  With `on_open`, the combobox pushes an event to the server every time its popup opens, to `phx-target` when it is
  set, and the server renders the options then:

      <.combobox
        id={"status-\#{@item.id}"}
        name="status"
        value={@item.status}
        label="Status"
        options={@status_options}
        selected_options={[{@item.status_label, @item.status}]}
        on_open="load_status_options"
      />

      def handle_event("load_status_options", %{"id" => _id}, socket) do
        {:noreply, assign(socket, :status_options, status_options())}
      end

  Pass the option of the current value in `selected_options`, so the combobox shows its label before the options are
  there. While the event is pending, the root element has the `data-loading` attribute, and a popup without options
  shows `loading_text` instead of `no_results_text`.

  ## Form integration

  The combobox renders these form controls:

    * an *anchor* input with the plain `name`. It is a hidden text input, not `type="hidden"`. For a single select it
      holds the value, for `multiple` it holds an empty string, so that the field is submitted when nothing is selected
    * for `multiple`, one `type="hidden"` input named `name[]` per selected value

  After every change the hook dispatches `input` and `change` events on the anchor input. LiveView then sends the
  form's `phx-change` event with `_target` set to the field name. LiveView marks fields whose inputs are all of type
  `hidden` as used from the start, so the anchor input is a text input: like other inputs, the field counts as unused,
  and `field` shows no errors, until the user changed the combobox (see `Phoenix.Component.used_input?/1`).

  The hook changes the selection in the browser right away and takes the value the server renders whenever a patch
  changes it. A form that tracks its params with `phx-change`, as usual, therefore keeps the selection across patches,
  and a `phx-change` handler that replaces the chosen value with another one shows that value. Like a native input, the
  combobox keeps the admin's choice when the server renders the same value as before, since such a patch does not
  touch the field.

  A form `reset` brings back the selection the server rendered last, as it does for a native `<select>`, and LiveView
  then sends the form's `phx-change` with the reset values. This also works for a combobox that belongs to the form
  through a `form` attribute.

  `phx-debounce` and `phx-throttle` are passed on to the anchor input, so they delay or limit the `phx-change` event of
  the combobox like they do for an input. With `phx-debounce="blur"` the event is sent when focus leaves the combobox.

  A `disabled` combobox puts `disabled` on its inputs, so the value is not submitted. A `readonly` combobox still
  submits its value. Neither renders the popup or the hook. A `form` attribute is passed on to the inputs.
  """
  use BackpexWeb, :html

  import Backpex.HTML.CoreComponents, only: [icon: 1]
  import Backpex.HTML.Form, only: [error: 1, help_text: 1]

  alias Backpex.HTML.Form
  alias Phoenix.HTML.FormField
  alias Phoenix.LiveView.JS

  require Backpex

  # A search input pays off when the list is too long to scan.
  @default_search_threshold 8

  @doc """
  Renders a combobox.

  See the module documentation for the options formats, slots, server search and the events.
  """
  @doc type: :component

  attr :id, :any, default: nil, doc: "DOM id of the combobox, defaults to the id of `field`; required without `field`"
  attr :name, :any, doc: "name of the form field; `multiple` submits the values as `name[]`"
  attr :value, :any, doc: "the selected value, or a list of values for `multiple`"
  attr :field, FormField, doc: "a form field struct retrieved from the form, for example: @form[:country]"

  attr :label, :string, default: nil
  attr :help_text, :string, default: nil
  attr :errors, :list, default: []

  attr :options, :list, required: true, doc: "the options, see the module documentation"

  attr :selected_options, :list,
    default: nil,
    doc: "options for the current value that may be missing from `options`, e.g. with server search"

  attr :multiple, :boolean, default: false
  attr :max, :integer, default: nil, doc: "maximum number of selected values (`multiple` only)"

  attr :searchable, :boolean, default: true, doc: "whether the popup has a search input"

  attr :search_threshold, :integer,
    default: @default_search_threshold,
    doc:
      "the number of options from which the popup has a search input, `0` for one in any case; ignored with `on_search`"

  attr :on_search, :string, default: nil, doc: "event pushed with the query instead of filtering in the browser"

  attr :on_open, :string,
    default: nil,
    doc: "event pushed when the popup opens, e.g. to load the options only then, see the module documentation"

  attr :search_debounce, :integer, default: 300, doc: "milliseconds before `on_search` is pushed"

  attr :clearable, :boolean, default: false, doc: "whether a button clears the selection"

  attr :creatable, :boolean,
    default: false,
    doc: "whether a text that matches no option can be added as a value, see the module documentation"

  attr :separator, :string,
    default: nil,
    doc: "a character that adds the text typed or pasted before it, e.g. `\",\"` (`creatable` and `multiple` only)"

  attr :select_all, :boolean,
    default: false,
    doc:
      "whether the popup shows the number of selected values and buttons to select and deselect all (`multiple` without `max` only)"

  attr :placeholder, :string, default: nil, doc: "shown when nothing is selected"
  attr :search_placeholder, :string, default: nil, doc: "placeholder and accessible name of the search input"
  attr :no_results_text, :string, default: nil, doc: "shown when no option matches, unless the `:empty` slot is given"

  attr :loading_text, :string,
    default: nil,
    doc: "shown and announced while the options of `on_search` or `on_open` are loading"

  attr :results_text, :string,
    default: nil,
    doc:
      "announced to screen readers after a search; `%{number}` stands for the number of options, e.g. `Results: %{number}`"

  attr :clear_label, :string, default: nil, doc: "accessible name of the clear button"

  attr :create_label, :string,
    default: nil,
    doc: "text of the row that adds the typed text; `%{value}` stands for the text, e.g. `Add \"%{value}\"`"

  attr :select_all_label, :string, default: nil, doc: "text of the button that selects all options"
  attr :deselect_all_label, :string, default: nil, doc: "text of the button that deselects all options"
  attr :selected_count_label, :string, default: nil, doc: "text after the number of selected values, e.g. `selected`"

  attr :display, :string,
    default: "badges",
    values: ~w(badges count),
    doc: """
    how the control of a `multiple` combobox shows the selection: a badge per value, or with `count` the number of
    selected values followed by `selected_count_label`
    """

  attr :disabled, :boolean, default: false, doc: "not interactive, and the value is not submitted"
  attr :readonly, :boolean, default: false, doc: "not interactive, but the value is submitted"

  attr :size, :string, default: "md", values: ~w(xs sm md lg xl)

  attr :class, :any, default: nil, doc: "additional classes for the container element"
  attr :input_class, :any, default: nil, doc: "the classes of the control to use over defaults"
  attr :error_class, :any, default: nil, doc: "the error classes of the control to use over defaults"

  attr :popup_class, :any,
    default: nil,
    doc: "additional classes for the popup; they replace its default maximum size `max-h-80 max-w-sm`"

  attr :translate_error_fun, :any, default: &Function.identity/1, doc: "a custom function to map form errors"
  attr :hide_errors, :boolean, default: false, doc: "if errors should be hidden"
  attr :live_resource, :atom, default: nil, doc: "the LiveResource used to translate the default texts"

  attr :rest, :global,
    include: ~w(form),
    doc: """
    attributes for the root element; `aria-*` go to the trigger button, `form` to the inputs and `phx-debounce` and
    `phx-throttle` to the anchor input
    """

  slot :option, doc: "custom content of an option, receives the normalized option map"
  slot :header, doc: "content pinned above the options in the popup"
  slot :footer, doc: "content pinned below the options in the popup"
  slot :empty, doc: "shown when no option matches"

  def combobox(%{field: %FormField{} = field} = assigns) do
    errors = if Phoenix.Component.used_input?(field), do: field.errors, else: []

    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, Form.translate_form_errors(errors, assigns.translate_error_fun))
    |> assign_new(:name, fn -> field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> combobox()
  end

  def combobox(%{id: nil}) do
    raise ArgumentError, "Backpex.HTML.Combobox.combobox/1 requires an id when no field is given"
  end

  def combobox(%{creatable: true, searchable: false}) do
    raise ArgumentError, "a creatable combobox needs its search input, so it can't have searchable={false}"
  end

  def combobox(%{creatable: true, on_search: on_search}) when is_binary(on_search) do
    raise ArgumentError, "a creatable combobox filters its options in the browser, so it can't have on_search"
  end

  def combobox(assigns) do
    assigns =
      assigns
      |> assign_new(:name, fn -> nil end)
      |> assign_new(:value, fn -> nil end)

    selected_values = selected_values(assigns.value, assigns.multiple)
    normalized = normalize_options(assigns.options)

    normalized =
      if assigns.creatable,
        do: normalized ++ created_options(normalized, selected_values, assigns.selected_options),
        else: normalized

    entries = index_entries(normalized)
    options = flat_options(entries)
    lookup = option_lookup(options, assigns.selected_options)
    {aria, rest} = Map.split_with(assigns.rest, fn {key, _value} -> String.starts_with?("#{key}", "aria-") end)
    {form, rest} = Map.pop(rest, :form)
    {rate_limit, rest} = Map.split(rest, [:"phx-debounce", :"phx-throttle"])
    # `false` means not set, as in HEEx attributes.
    label_ids = (assigns.label && "#{assigns.id}-label") || aria[:"aria-labelledby"] || nil
    aria_label = aria[:"aria-label"] || nil

    assigns
    |> assign(:entries, entries)
    |> assign(:selected_values, selected_values)
    |> assign(:selected, Enum.map(selected_values, &Map.get(lookup, &1, %{label: &1, value: &1, disabled: false})))
    |> assign(:max_reached, assigns.multiple and is_integer(assigns.max) and length(selected_values) >= assigns.max)
    |> assign(:interactive, not assigns.disabled and not assigns.readonly)
    |> assign(:select_all, select_all?(assigns))
    |> assign(:select_all_state, select_all_state(options, selected_values))
    |> assign_count_display()
    |> assign(:show_search, show_search?(assigns, length(options)))
    |> assign_announces()
    |> assign(:form, form)
    |> assign(:anchor_rest, rate_limit)
    |> assign(:root_rest, rest)
    |> assign(:trigger_rest, Map.drop(aria, [:"aria-labelledby", :"aria-label", :"aria-describedby"]))
    |> assign(:label_ids, label_ids)
    |> assign(:aria_label, aria_label)
    |> assign(:trigger_labelledby, trigger_labelledby(assigns.id, label_ids, aria_label))
    |> assign(:describedby, describedby(assigns, aria[:"aria-describedby"]))
    |> assign_texts()
    |> render_combobox()
  end

  @doc false
  # Backpex fields and filters take one setting for the search input: `true`, `false`, or the number of options from
  # which the popup has one. Returns the matching attributes of the combobox.
  def search_attrs(nil), do: search_attrs(default_search_threshold())
  def search_attrs(true), do: %{searchable: true, search_threshold: 0}
  def search_attrs(false), do: %{searchable: false}
  def search_attrs(threshold) when is_integer(threshold), do: %{searchable: true, search_threshold: threshold}

  @doc false
  # The `search_threshold` of a combobox that sets none. Backpex's select fields and filters default to it as well.
  def default_search_threshold, do: @default_search_threshold

  defp render_combobox(assigns) do
    ~H"""
    <div class={["fieldset py-0", @class]}>
      <label :if={@label} id={"#{@id}-label"} for={"#{@id}-trigger"} class="label mb-1">{@label}</label>
      <%!--
        `isolate` keeps the z-index of the clear button and the badges' remove controls inside the combobox, so they
        don't show through a dropdown or sticky element that covers it.
      --%>
      <div
        id={@id}
        data-part="root"
        phx-hook={@interactive && "BackpexCombobox"}
        data-multiple={@multiple}
        data-max={@multiple && @max}
        data-on-search={@on_search}
        data-search-debounce={@on_search && @search_debounce}
        data-on-open={@on_open}
        data-creatable={@creatable}
        data-separator={@creatable && @multiple && @separator}
        data-default-value={@interactive && Phoenix.json_library().encode!(@selected_values)}
        class="group/combobox relative isolate min-w-0"
        {@root_rest}
      >
        <div data-part="inputs">
          <%!--
            Not type="hidden": LiveView treats a field whose inputs are all hidden as used from the start, so its errors
            would show before the user changed the combobox.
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

        <div
          data-part="control"
          class={[
            "relative flex items-center gap-1",
            @input_class || ["input h-auto min-h-(--size) w-full", control_padding_class(@size)],
            size_class(@size),
            @interactive && "cursor-pointer",
            @readonly && "cursor-default",
            @disabled && "cursor-not-allowed",
            Form.readonly_input_class(not @interactive),
            @errors != [] && (@error_class || "input-error border-error bg-error/10")
          ]}
        >
          <div id={"#{@id}-value"} data-part="value" class="flex min-w-0 flex-1 flex-wrap items-center gap-1">
            <span data-part="placeholder" class="text-base-content/50 truncate" hidden={@selected != []}>
              {@placeholder}
            </span>
            <span :if={not @multiple} data-part="value-label" class="truncate" hidden={@selected == []}>{selected_label(
              @selected
            )}</span>
            <%!--
              The badges are plain elements, not function components: LiveView marks the root of a function component
              with an id and, when it is unchanged, skips it in a patch, expecting to find it in the DOM. The hook adds
              and removes badges, so such an id could point to a badge the hook removed and leave an empty element.
              Keep this markup in sync with the badge template below.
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
          <%!--
            The trigger covers the whole control, so a click anywhere on it opens the popup. It stays empty, because the
            badges and the clear button are interactive and must not be nested in a button; its accessible name is the
            label followed by the value.
          --%>
          <button
            id={"#{@id}-trigger"}
            type="button"
            role="combobox"
            data-part="trigger"
            aria-haspopup="listbox"
            aria-expanded="false"
            aria-controls={@interactive && "#{@id}-listbox"}
            aria-labelledby={@trigger_labelledby}
            aria-label={@aria_label}
            aria-describedby={@describedby}
            aria-invalid={@errors != [] && "true"}
            aria-readonly={@readonly && "true"}
            disabled={@disabled}
            class="rounded-field absolute inset-0 cursor-[inherit] outline-none"
            {@trigger_rest}
          ></button>
          <button
            :if={@clearable and @interactive}
            type="button"
            data-part="clear"
            aria-label={@clear_label}
            hidden={@selected == []}
            class={["btn btn-ghost btn-circle btn-xs relative z-1 shrink-0", clear_size_class(@size)]}
          >
            <.icon name="hero-x-mark" class={clear_icon_size_class(@size)} />
          </button>
          <.icon
            :if={@interactive}
            name="hero-chevron-up-down"
            class="pointer-events-none size-4 shrink-0 opacity-60"
          />
        </div>

        <%!--
          A manual popover sits in the top layer while open, so no overflow container, table or modal clips it. It is
          flex only while open (`open:`), as a display class would override the browser's style that hides a closed
          popover.

          It fades and scales in from the side of the control (`data-placement`, set by the hook), and out again: the
          discrete transition of `display` and `overlay` keeps a closing popup in the top layer until it has faded out.
          A closing popup takes no clicks.

          The hook sets the position (`style`) and `data-placement`. Patches leave both alone: removing them for a moment
          would resize the popup, which clamps the scroll position of the listbox, and let a closing popup jump.
        --%>
        <div
          :if={@interactive}
          id={"#{@id}-popup"}
          data-part="popup"
          popover="manual"
          phx-mounted={JS.ignore_attributes(["style", "data-placement"])}
          class={[
            "rounded-box border-base-300 bg-base-100 text-base-content fixed inset-auto m-0 flex-col overflow-hidden border p-0 shadow-lg open:flex",
            "origin-top-left scale-95 opacity-0 not-open:pointer-events-none open:scale-100 open:opacity-100 starting:open:scale-95 starting:open:opacity-0 data-[placement=top]:origin-bottom-left",
            "motion-safe:transition-[opacity,scale,display,overlay] motion-safe:transition-discrete motion-safe:duration-100 motion-safe:ease-in motion-safe:open:duration-150 motion-safe:open:ease-out",
            @popup_class || "max-h-80 max-w-sm"
          ]}
        >
          <div :for={header <- @header} class="border-base-200 border-b p-2">{render_slot(header)}</div>
          <div :if={@show_search} class="p-2 pb-1">
            <label class={["input w-full", search_size_class(@size)]}>
              <.icon name="hero-magnifying-glass" class="size-4 shrink-0 opacity-60" />
              <input
                id={"#{@id}-search"}
                type="text"
                data-part="search"
                role="combobox"
                aria-autocomplete="list"
                aria-expanded="false"
                aria-controls={"#{@id}-listbox"}
                aria-label={@search_placeholder}
                placeholder={@search_placeholder}
                autocomplete="off"
                spellcheck="false"
              />
              <%!-- Invisible instead of hidden: its room is taken in any case, so that the popup keeps its width. --%>
              <span
                :if={@on_search || @on_open}
                data-part="search-loading"
                class="loading loading-spinner loading-xs group-data-loading/combobox:visible invisible shrink-0"
                aria-hidden="true"
              ></span>
            </label>
          </div>
          <%!--
            The buttons are `aria-disabled` instead of `disabled` when they have nothing to do: a button that disables
            itself while it has focus would drop the focus to the body.
          --%>
          <div
            :if={@select_all}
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
                aria-disabled={@select_all_state in [:all, :empty] && "true"}
                class="btn btn-ghost btn-xs aria-disabled:pointer-events-none aria-disabled:opacity-40"
              >
                {@select_all_label}
              </button>
              <button
                type="button"
                data-part="deselect-all-button"
                aria-disabled={@select_all_state in [:none, :empty] && "true"}
                class="btn btn-ghost btn-xs aria-disabled:pointer-events-none aria-disabled:opacity-40"
              >
                {@deselect_all_label}
              </button>
            </span>
          </div>
          <%!--
            Browsers make a scrollable element a tab stop. The options are reached with the arrow keys, and Tab has to
            leave the popup: with the list as a tab stop it would stop there, and the popup closing under it would
            drop the focus to the body. So the list is no tab stop.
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
            <%!--
              The row that adds the typed text. The hook shows it and fills in the text while the search matches no
              option exactly; it comes first, so Enter adds what was typed and the arrow keys move on to the options.
            --%>
            <div
              :if={@creatable}
              id={"#{@id}-create"}
              role="option"
              data-part="create"
              aria-selected="false"
              hidden
              class="rounded-field data-active:bg-base-200 flex cursor-pointer select-none items-center gap-2 px-2 py-1.5"
            >
              <.icon name="hero-plus" class="size-4 shrink-0" />
              <span class="min-w-0 flex-1 break-words" phx-no-format>{@create_prefix}<span data-part="create-value"></span>{@create_suffix}</span>
            </div>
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
                    <.combobox_option
                      :for={{index, option} <- group_options}
                      id={"#{@id}-option-#{index}"}
                      option={option}
                      multiple={@multiple}
                      selected={option.value in @selected_values}
                      max_reached={@max_reached}
                      content={@option}
                    />
                  </div>
                <% {:option, index, option} -> %>
                  <.combobox_option
                    id={"#{@id}-option-#{index}"}
                    option={option}
                    multiple={@multiple}
                    selected={option.value in @selected_values}
                    max_reached={@max_reached}
                    content={@option}
                  />
              <% end %>
            <% end %>
          </div>
          <div
            :if={@announces or @entries == []}
            data-part="empty"
            hidden={@entries != []}
            class={["text-base-content/60 px-3 py-2", option_text_class(@size)]}
          >
            <%= if @empty != [] do %>
              {render_slot(@empty)}
            <% else %>
              {@no_results_text}
            <% end %>
          </div>
          <%!-- The hook shows it while the server loads the options and none is there yet. --%>
          <div
            :if={@on_search || @on_open}
            data-part="loading"
            hidden
            class={["text-base-content/60 flex items-center gap-2 px-3 py-2", option_text_class(@size)]}
          >
            <span class="loading loading-spinner loading-xs shrink-0" aria-hidden="true"></span>
            {@loading_text}
          </div>
          <%!--
            Tells screen readers what a search found, as they don't notice options appearing and disappearing. The
            hook writes one of the texts into it; `phx-update="ignore"` keeps a patch from removing the text, which
            would announce it again when the hook puts it back.
          --%>
          <div
            :if={@announces}
            id={"#{@id}-status"}
            data-part="status"
            role="status"
            aria-live="polite"
            aria-atomic="true"
            phx-update="ignore"
            data-results-text={@results_text}
            data-empty-text={@no_results_text}
            data-loading-text={(@on_search || @on_open) && @loading_text}
            class="sr-only"
          >
          </div>
          <div :for={footer <- @footer} class="border-base-200 border-t p-2">{render_slot(footer)}</div>
        </div>

        <%!--
          The hook clones this badge for a new value, so the server renders the badges of the selection exactly as the
          hook does and the patch after a change does not alter them.
        --%>
        <template :if={@multiple and @interactive and not @count_display} data-part="badge-template">
          <span data-part="badge" data-value="" class={badge_class(@size, true)}>
            <span data-part="badge-label" class="truncate"></span>
            <span data-part="badge-remove" aria-hidden="true" class={badge_remove_class()}>
              <span class={badge_remove_icon_class()}></span>
            </span>
          </span>
        </template>
      </div>
      <div :if={@errors != [] and not @hide_errors} id={"#{@id}-errors"}>
        <.error :for={msg <- @errors}>{msg}</.error>
      </div>
      <.help_text :if={@help_text} id={"#{@id}-help"}>{@help_text}</.help_text>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :option, :map, required: true
  attr :multiple, :boolean, required: true
  attr :selected, :boolean, required: true
  attr :max_reached, :boolean, required: true
  attr :content, :list, required: true

  defp combobox_option(assigns) do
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

  # A badge's remove control is a mouse shortcut, hidden from assistive technology: keyboard and screen reader users
  # deselect in the listbox or with Backspace on the trigger. It is not focusable, and the hook keeps a click on it from
  # moving focus.
  defp badge_class(size, removable) do
    [
      "badge badge-soft h-auto min-h-(--size) max-w-full gap-0.5",
      badge_size_class(size),
      if(removable, do: "badge-primary pr-1", else: "badge-neutral")
    ]
  end

  defp badge_remove_class, do: "relative z-1 flex cursor-pointer items-center opacity-70 hover:opacity-100"

  defp badge_remove_icon_class, do: "hero-x-mark size-3.5"

  defp assign_texts(assigns) do
    live_resource = assigns.live_resource

    default_placeholder =
      if assigns.multiple,
        do: Backpex.__("Select options...", live_resource),
        else: Backpex.__("Select an option...", live_resource)

    assigns
    |> assign_create_text()
    |> assign(:placeholder, assigns.placeholder || default_placeholder)
    |> assign(:search_placeholder, assigns.search_placeholder || Backpex.__("Search", live_resource))
    |> assign(:no_results_text, assigns.no_results_text || Backpex.__("No options found", live_resource))
    |> assign_status_texts()
    |> assign(:clear_label, assigns.clear_label || Backpex.__("Clear selection", live_resource))
    |> assign(:select_all_label, assigns.select_all_label || Backpex.__("Select all", live_resource))
    |> assign(:deselect_all_label, assigns.deselect_all_label || Backpex.__("Deselect all", live_resource))
    |> assign(:selected_count_label, assigns.selected_count_label || Backpex.__("selected", live_resource))
  end

  # The texts of the loading state and of the live region. The translation of the results keeps the placeholder, which
  # the hook replaces with the number of options. It is not `count`, which translators take for the plural.
  defp assign_status_texts(assigns) do
    live_resource = assigns.live_resource
    results_text = assigns.results_text || Backpex.__({"Results: %{number}", %{number: "%{number}"}}, live_resource)

    assigns
    |> assign(:loading_text, assigns.loading_text || Backpex.__("Loading...", live_resource))
    |> assign(:results_text, results_text)
  end

  # The text of the row that adds the typed text, split at the placeholder, which is where the hook puts that text.
  # The translation keeps the placeholder.
  defp assign_create_text(assigns) do
    label = assigns.create_label || Backpex.__({"Add \"%{value}\"", %{value: "%{value}"}}, assigns.live_resource)

    {prefix, suffix} =
      case String.split(label, "%{value}", parts: 2) do
        [prefix, suffix] -> {prefix, suffix}
        [prefix] -> {prefix, ""}
      end

    assigns
    |> assign(:create_prefix, prefix)
    |> assign(:create_suffix, suffix)
  end

  # Selecting all contradicts a maximum, and a single select has nothing to select all of.
  defp select_all?(%{select_all: true, multiple: true, max: nil, disabled: false, readonly: false}), do: true
  defp select_all?(_assigns), do: false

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

  # Whether the control shows the number of selected values instead of a badge for each. Not without a popup, where
  # the count would be all that is left of the selection.
  defp assign_count_display(assigns) do
    assign(assigns, :count_display, assigns.multiple and assigns.display == "count" and assigns.interactive)
  end

  # Whether the popup has something to tell about its options: what a search found, or that the server loads them.
  # Only then it has the live region, and the empty state while it has options: without a search and without the
  # server loading them, only a combobox without options is empty.
  defp assign_announces(assigns) do
    assign(assigns, :announces, assigns.show_search or assigns.on_open != nil)
  end

  # The values of the selection that are no option, as options after the given ones: a creatable combobox lists
  # them, so they can be deselected like any other value. `selected_options` may give them a label.
  defp created_options(normalized, selected_values, selected_options) do
    known =
      Enum.flat_map(normalized, fn
        {:option, option} -> [option.value]
        {:group, _label, options} -> Enum.map(options, & &1.value)
      end)

    labelled =
      (selected_options || [])
      |> normalize_options()
      |> Enum.flat_map(fn
        {:option, option} -> [option]
        {:group, _label, options} -> options
      end)
      |> Map.new(&{&1.value, &1})

    for value <- selected_values, value not in known do
      {:option, Map.get(labelled, value, %{label: value, value: value, disabled: false})}
    end
  end

  defp show_search?(%{searchable: false}, _count), do: false
  defp show_search?(%{creatable: true}, _count), do: true
  defp show_search?(%{on_search: event}, _count) when is_binary(event), do: true
  defp show_search?(%{search_threshold: nil}, count), do: count >= @default_search_threshold
  defp show_search?(%{search_threshold: threshold}, count), do: count >= threshold

  defp trigger_labelledby(id, nil, nil), do: "#{id}-value"
  defp trigger_labelledby(id, nil, _aria_label), do: "#{id}-trigger #{id}-value"
  defp trigger_labelledby(id, label_ids, _aria_label), do: "#{label_ids} #{id}-value"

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

  defp selected_label([option | _rest]), do: option.label
  defp selected_label([]), do: ""

  # Full literal class names, so Tailwind finds them in the source.
  defp size_class("xs"), do: "input-xs"
  defp size_class("sm"), do: "input-sm"
  defp size_class("md"), do: "input-md"
  defp size_class("lg"), do: "input-lg"
  defp size_class("xl"), do: "input-xl"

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

  defp search_size_class(size) when size in ~w(xs sm), do: "input-xs"
  defp search_size_class(size) when size in ~w(md lg), do: "input-sm"
  defp search_size_class("xl"), do: "input-md"

  defp badge_size_class(size) when size in ~w(xs sm), do: "badge-xs"
  defp badge_size_class("md"), do: "badge-sm"
  defp badge_size_class("lg"), do: "badge-md"
  defp badge_size_class("xl"), do: "badge-lg"

  defp option_text_class(size) when size in ~w(xs sm), do: "text-xs"
  defp option_text_class("md"), do: "text-sm"
  defp option_text_class("lg"), do: "text-base"
  defp option_text_class("xl"), do: "text-lg"

  defp selected_values(value, true = _multiple) do
    value
    |> List.wrap()
    |> Enum.map(&stringify/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end

  defp selected_values(value, false = _multiple) do
    value |> List.wrap() |> List.first() |> stringify() |> List.wrap() |> Enum.reject(&(&1 == ""))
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
  # the combobox would show the placeholder instead of its label.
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
