defmodule Backpex.HTML.Combobox do
  @moduledoc """
  Form controls that take values from a list: `select/1`, `combobox/1` and `tags_input/1`.

  ## Which component to use

    * `select/1` picks one or several options from a list that is short enough to scan. It has no text input: the admin
      opens the popup and picks an option, or types the first letters of an option to jump to it, like a native select.
    * `combobox/1` is a select whose popup has a search input that filters the options, in the browser or on the
      server. Use it for long lists. The value is still one of the options.
    * `tags_input/1` takes values the admin types, e.g. tags or e-mail addresses. Its options are only suggestions.

  Each of them follows its own WAI-ARIA pattern, so screen readers announce what the control does: `select/1` is a
  [select-only combobox](https://www.w3.org/WAI/ARIA/apg/patterns/combobox/examples/combobox-select-only/),
  `combobox/1` a button that opens a dialog with a search input and a listbox, and `tags_input/1` an
  [editable combobox with list autocomplete](https://www.w3.org/WAI/ARIA/apg/patterns/combobox/examples/combobox-autocomplete-list/).
  They share their markup, their behaviour in the browser, the formats of `options` and the form integration.

  The components are form controls: they take a `Phoenix.HTML.FormField` (or `name` and `value`), take part in
  `phx-change` and submit like a native `<select>` and need no event handlers on the server for local options. The
  behaviour in the browser comes from the `BackpexCombobox` hook, which ships with the Backpex hooks.

  Give every component a `label` or an `aria-label`: its listbox has no other accessible name.

  ## Options

  `options` accepts everything `Phoenix.HTML.Form.options_for_select/2` accepts, so `select/1` is a drop-in for a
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

  `selected_options` labels values that are not among the `options`, e.g. because a server search left them out. A
  selected value that is in neither list is shown as is.

  ## Slots

    * `:option` renders the content of an option. It receives the normalized option map, so extra keys are available:

          <.select field={@form[:user_id]} label="User" options={@users}>
            <:option :let={user}>
              <span class="font-medium">{user.label}</span>
              <span class="text-base-content/60 text-xs">{user.email}</span>
            </:option>
          </.select>

    * `:header` and `:footer` (`select/1` and `combobox/1`) are pinned above and below the scrolling list of options
      inside the popup.
    * `:empty` (`select/1` and `combobox/1`) replaces `no_results_text` when there is no option to show.

  The selected value, the badges and the values of `tags_input/1` always show the label, not the `:option` slot.

  ## Multiple values

  With `multiple`, `select/1` and `combobox/1` take several values, at most `max`. The control shows a badge for every
  selected value and grows with them. With `display="count"`, it shows how many values are selected instead, e.g.
  "3 selected", and keeps its height: for a control with little room, like a filter. The text after the number is
  `selected_count_label`. The popup still marks the selected options. A disabled or readonly component shows the
  badges in any case, as its popup doesn't open.

  With `select_all` and without `max`, the popup shows the number of selected values and two buttons: "Select all"
  selects every enabled option that the popup currently shows, "Deselect all" deselects them. In `combobox/1`, values
  that the search hides stay as they are, so searching for "el" and selecting all adds the matches to the selection.
  The buttons only know the options that are rendered: with `on_search`, they act on the options of the last search
  result.

  `tags_input/1` always takes several values.

  ## Loading the options when the popup opens

  A page with many components, e.g. one in every row of a table, does not have to render the options of each of them.
  With `on_open`, `select/1` and `combobox/1` push an event to the server every time their popup opens, to
  `phx-target` when it is set, and the server renders the options then:

      <.select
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

  Pass the option of the current value in `selected_options`, so the component shows its label before the options are
  there. While the event is pending, the root element has the `data-loading` attribute, and a popup without options
  shows `loading_text` instead of `no_results_text`.

  ## Rendering the popup when the component is first opened

  With `on_open` the page leaves out the options, but each component still renders its popup. A page with hundreds of
  components, e.g. an index with an editable select in every row, renders less with `on_activate`: `select/1` and
  `combobox/1` then render their control with the selected value, but no popup and no options. The first click on it,
  or Enter, Space, an arrow key or a typed character, pushes the event to the server, to `phx-target` when it is set.
  Render the component without `on_activate` in reply, and it opens. Characters typed until then jump to an option of
  a select and go into the search input of a combobox.

      <.select
        id={"status-\#{@item.id}"}
        name="status"
        value={@item.status}
        label="Status"
        options={@status_options}
        on_activate={!@activated && "activate"}
        phx-target={@myself}
      />

      def handle_event("activate", %{"id" => _id}, socket) do
        {:noreply, assign(socket, :activated, true)}
      end

  Until it is activated, the component looks the same and keeps its value in the form, and its clear button and the
  remove controls of its badges work. `Backpex.Fields.Select` and `Backpex.Fields.BelongsTo` render their index forms
  this way.

  ## Size of the popup

  The popup is as wide as its longest option, but at least as wide as the control and at most `max-w-sm`, so a long
  label wraps instead of stretching the popup across the page. It is at most `max-h-80` high and scrolls its options.
  `popup_class` replaces both limits, so give both:

      <.combobox field={@form[:process]} options={@processes} popup_class="max-h-80 max-w-xl" />

  In any case the popup stays inside the viewport, and a control wider than the maximum width keeps a popup of its own
  width. While it is open, the popup keeps the width it has reached, so it does not jump when a search leaves only
  short options.

  ## Commands and events

  The hook listens on the root element (the element with the component's `id`) for these DOM events, so other elements
  can control the component with `Phoenix.LiveView.JS.dispatch/2`:

    * `combobox:open` and `combobox:close`
    * `combobox:clear` removes the selection
    * `combobox:select-all` selects every enabled option that the popup currently shows, up to `max` (`multiple` only)

  A button in the `:header` or `:footer` slot dispatches to its own component without `:to`, as the event bubbles to the
  root:

      <:header>
        <button type="button" class="btn btn-ghost btn-xs" phx-click={JS.dispatch("combobox:select-all")}>
          Select all
        </button>
      </:header>

  After every change by the user the root dispatches a bubbling `combobox:change` event with the new value in
  `event.detail.value`: a string, or a list of strings for several values. It dispatches `combobox:opened` when the
  popup has opened and `combobox:closed` when it has closed, whatever opened or closed it.

  ## Form integration

  The components render these form controls:

    * an *anchor* input with the plain `name`. It is a hidden text input, not `type="hidden"`. For a single value it
      holds the value, for several values it holds an empty string, so that the field is submitted when nothing is
      selected
    * for several values, one `type="hidden"` input named `name[]` per selected value

  After every change the hook dispatches `input` and `change` events on the anchor input. LiveView then sends the
  form's `phx-change` event with `_target` set to the field name. LiveView marks fields whose inputs are all of type
  `hidden` as used from the start, so the anchor input is a text input: like other inputs, the field counts as unused,
  and `field` shows no errors, until the user changed the component (see `Phoenix.Component.used_input?/1`). The
  search input of `combobox/1` and the text input of `tags_input/1` have no name and are never submitted.

  The hook changes the selection in the browser right away and takes the value the server renders whenever a patch
  changes it. A form that tracks its params with `phx-change`, as usual, therefore keeps the selection across patches,
  and a `phx-change` handler that replaces the chosen value with another one shows that value. Like a native input, a
  component keeps the admin's choice when the server renders the same value as before, since such a patch does not
  touch the field.

  A form `reset` brings back the selection the server rendered last, as it does for a native `<select>`, and LiveView
  then sends the form's `phx-change` with the reset values. This also works for a component that belongs to the form
  through a `form` attribute.

  `phx-debounce` and `phx-throttle` are passed on to the anchor input, so they delay or limit the `phx-change` event of
  the component like they do for an input. With `phx-debounce="blur"` the event is sent when focus leaves the
  component.

  A `disabled` component puts `disabled` on its inputs, so the value is not submitted. A `readonly` component still
  submits its value. Neither renders the popup or the hook. A `form` attribute is passed on to the inputs.
  """
  use Phoenix.Component

  import Backpex.HTML.CoreComponents, only: [icon: 1]

  alias Backpex.HTML.Combobox.Core
  alias Phoenix.HTML.FormField

  require Backpex

  # The attributes only `combobox/1` has, which `field_select/1` leaves out for `select/1`.
  @search_attrs [:on_search, :search_debounce, :search_placeholder, :results_text]

  @doc """
  Renders a select: a button that opens a listbox, without a text input.

  It follows the [select-only combobox](https://www.w3.org/WAI/ARIA/apg/patterns/combobox/examples/combobox-select-only/)
  pattern: the focus stays on the button, which marks the active option with `aria-activedescendant`. The arrow keys,
  Home and End move through the options, Enter and Space select, and typing the first letters of an option jumps to
  it, like a native select. Backspace removes the last value, or clears the selection when the select is `clearable`.

  A single select with a label:

      <.select field={@form[:country]} label="Country" options={@countries} />

  A multiple select with at most three values and a clear button:

      <.select
        field={@form[:tags]}
        label="Tags"
        options={[{"Elixir", "elixir"}, {"Phoenix", "phoenix"}]}
        multiple
        max={3}
        clearable
      />

  Without a field, `id` is required and `name` and `value` are passed explicitly:

      <.select id="status" name="status" value={@status} label="Status" options={~w(draft published)} />

  For a long list, use `combobox/1`, which filters the options. See the module documentation for the options formats,
  slots, multiple values, the events and the form integration.
  """
  @doc type: :component

  attr :id, :any, default: nil, doc: "DOM id of the select, defaults to the id of `field`; required without `field`"
  attr :name, :any, doc: "name of the form field; `multiple` submits the values as `name[]`"
  attr :value, :any, doc: "the selected value, or a list of values for `multiple`"
  attr :field, FormField, doc: "a form field struct retrieved from the form, for example: @form[:country]"

  attr :label, :string, default: nil
  attr :help_text, :string, default: nil
  attr :errors, :list, default: []

  attr :options, :list, required: true, doc: "the options, see the module documentation"

  attr :selected_options, :list,
    default: nil,
    doc: "options for the current value that may be missing from `options`, e.g. with `on_open`"

  attr :multiple, :boolean, default: false
  attr :max, :integer, default: nil, doc: "maximum number of selected values (`multiple` only)"

  attr :on_open, :string,
    default: nil,
    doc: "event pushed when the popup opens, e.g. to load the options only then, see the module documentation"

  attr :on_activate, :string,
    default: nil,
    doc: """
    event pushed when the admin first opens the component; until then it renders without its popup and options. Render
    it without `on_activate` in reply, see the module documentation
    """

  attr :clearable, :boolean, default: false, doc: "whether a button clears the selection"

  attr :select_all, :boolean,
    default: false,
    doc:
      "whether the popup shows the number of selected values and buttons to select and deselect all (`multiple` without `max` only)"

  attr :display, :string,
    default: "badges",
    values: ~w(badges count),
    doc: """
    how the control of a `multiple` select shows the selection: a badge per value, or with `count` the number of
    selected values followed by `selected_count_label`
    """

  attr :placeholder, :string, default: nil, doc: "shown when nothing is selected"
  attr :no_results_text, :string, default: nil, doc: "shown when there is no option, unless the `:empty` slot is given"
  attr :loading_text, :string, default: nil, doc: "shown and announced while the options of `on_open` are loading"
  attr :clear_label, :string, default: nil, doc: "accessible name of the clear button"
  attr :select_all_label, :string, default: nil, doc: "text of the button that selects all options"
  attr :deselect_all_label, :string, default: nil, doc: "text of the button that deselects all options"
  attr :selected_count_label, :string, default: nil, doc: "text after the number of selected values, e.g. `selected`"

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
    attributes for the root element; `aria-*` go to the button, `form` to the inputs and `phx-debounce` and
    `phx-throttle` to the anchor input
    """

  slot :option, doc: "custom content of an option, receives the normalized option map"
  slot :header, doc: "content pinned above the options in the popup"
  slot :footer, doc: "content pinned below the options in the popup"
  slot :empty, doc: "shown when there is no option"

  def select(assigns) do
    assigns =
      assigns
      |> Core.prepare(:select, assigns.multiple)
      |> Core.assign_select_texts()

    assigns =
      assigns
      |> assign(:count_display, Core.count_display?(assigns))
      |> assign(:select_all, Core.select_all?(assigns))

    ~H"""
    <Core.field_wrapper
      id={@id}
      label={@label}
      label_for={"#{@id}-trigger"}
      class={@class}
      errors={@errors}
      hide_errors={@hide_errors}
      help_text={@help_text}
    >
      <%!--
        `isolate` keeps the z-index of the clear button and the badges' remove controls inside the select, so they
        don't show through a dropdown or sticky element that covers it.
      --%>
      <div
        id={@id}
        data-part="root"
        phx-hook={@interactive && "BackpexCombobox"}
        data-mode="select"
        data-multiple={@multiple}
        data-max={@multiple && @max}
        data-on-open={@on_open}
        data-on-activate={@deferred && @on_activate}
        data-default-value={@interactive && Core.default_value(@selected_values)}
        class="group/combobox relative isolate min-w-0"
        {@root_rest}
      >
        <Core.form_inputs
          id={@id}
          name={@name}
          multiple={@multiple}
          selected_values={@selected_values}
          disabled={@disabled}
          form={@form}
          anchor_rest={@anchor_rest}
        />
        <div data-part="control" class={[Core.control_class(assigns), @interactive && "cursor-pointer"]}>
          <Core.selection
            id={@id}
            selected={@selected}
            multiple={@multiple}
            count_display={@count_display}
            interactive={@interactive}
            placeholder={@placeholder}
            selected_count_label={@selected_count_label}
            size={@size}
          />
          <%!--
            The trigger covers the whole control, so a click anywhere on it opens the popup. It stays empty, because
            the badges and the clear button are interactive and must not be nested in a button; its accessible name is
            the label followed by the value. The focus stays on it while the popup is open.
          --%>
          <button
            id={"#{@id}-trigger"}
            type="button"
            role="combobox"
            data-part="trigger"
            aria-haspopup="listbox"
            aria-expanded="false"
            aria-controls={@interactive and not @deferred and "#{@id}-listbox"}
            aria-labelledby={Core.value_labelledby(@id, @label_ids, @aria_label)}
            aria-label={@aria_label}
            aria-describedby={@describedby}
            aria-invalid={@errors != [] && "true"}
            aria-readonly={@readonly && "true"}
            disabled={@disabled}
            class="rounded-field absolute inset-0 cursor-[inherit] outline-none"
            {@control_rest}
          ></button>
          <Core.clear_button :if={@clearable and @interactive} selected={@selected} label={@clear_label} size={@size} />
          <Core.chevron :if={@interactive} />
        </div>

        <Core.popup :if={@interactive and not @deferred} id={@id} class={@popup_class}>
          <div :for={header <- @header} class="border-base-200 border-b p-2">{render_slot(header)}</div>
          <Core.select_all_bar
            :if={@select_all}
            selected_values={@selected_values}
            options={@flat_options}
            select_all_label={@select_all_label}
            deselect_all_label={@deselect_all_label}
            selected_count_label={@selected_count_label}
          />
          <Core.listbox
            id={@id}
            entries={@entries}
            multiple={@multiple}
            selected_values={@selected_values}
            max_reached={@max_reached}
            content={@option}
            label_ids={@label_ids}
            aria_label={@aria_label}
            size={@size}
          />
          <%!-- Without options that the server loads, only a select without options is empty. --%>
          <Core.empty_state
            :if={@on_open || @entries == []}
            hidden={@entries != []}
            text={@no_results_text}
            content={@empty}
            size={@size}
          />
          <Core.loading_state :if={@on_open} text={@loading_text} size={@size} />
          <%!-- Tells screen readers that the server loads the options, or that there are none. --%>
          <Core.status
            :if={@on_open}
            id={@id}
            data-empty-text={@no_results_text}
            data-loading-text={@loading_text}
          />
          <div :for={footer <- @footer} class="border-base-200 border-t p-2">{render_slot(footer)}</div>
        </Core.popup>

        <Core.badge_template :if={@multiple and @interactive and not @deferred and not @count_display} size={@size} />
      </div>
    </Core.field_wrapper>
    """
  end

  @doc """
  Renders a combobox: a select whose popup has a search input that filters the options.

  The button opens a dialog with the search input and the listbox, and the focus moves into the search input. The
  search input controls the listbox: the arrow keys move through the options, Enter selects, Escape closes the popup
  and brings the focus back to the button. Typing on the button opens the popup and types into the search input.

      <.combobox field={@form[:country]} label="Country" options={@countries} />

  The value is one of the options. For values the admin types, use `tags_input/1`. For a list that is short enough to
  scan, `select/1` is quicker. See the module documentation for the options formats, slots, multiple values, the events
  and the form integration.

  ## Search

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

  Pass the options of the current value in `selected_options`, as they may not be in the search results.

  Screen readers don't notice options appearing and disappearing, so after a search, in the browser or on the server,
  the popup announces what it found in a live region: `results_text` with the number of options, `no_results_text`,
  or `loading_text` while the server is searching.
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

  attr :on_search, :string, default: nil, doc: "event pushed with the query instead of filtering in the browser"
  attr :search_debounce, :integer, default: 300, doc: "milliseconds before `on_search` is pushed"

  attr :on_open, :string,
    default: nil,
    doc: "event pushed when the popup opens, e.g. to load the options only then, see the module documentation"

  attr :on_activate, :string,
    default: nil,
    doc: """
    event pushed when the admin first opens the component; until then it renders without its popup and options. Render
    it without `on_activate` in reply, see the module documentation
    """

  attr :clearable, :boolean, default: false, doc: "whether a button clears the selection"

  attr :select_all, :boolean,
    default: false,
    doc:
      "whether the popup shows the number of selected values and buttons to select and deselect all (`multiple` without `max` only)"

  attr :display, :string,
    default: "badges",
    values: ~w(badges count),
    doc: """
    how the control of a `multiple` combobox shows the selection: a badge per value, or with `count` the number of
    selected values followed by `selected_count_label`
    """

  attr :placeholder, :string, default: nil, doc: "shown when nothing is selected"

  attr :search_placeholder, :string,
    default: nil,
    doc: "placeholder and accessible name of the search input"

  attr :no_results_text, :string, default: nil, doc: "shown when no option matches, unless the `:empty` slot is given"

  attr :loading_text, :string,
    default: nil,
    doc: "shown and announced while the options of `on_search` or `on_open` are loading"

  attr :results_text, :string,
    default: nil,
    doc:
      "announced to screen readers after a search; `%{number}` stands for the number of options, e.g. `Results: %{number}`"

  attr :clear_label, :string, default: nil, doc: "accessible name of the clear button"
  attr :select_all_label, :string, default: nil, doc: "text of the button that selects all options"
  attr :deselect_all_label, :string, default: nil, doc: "text of the button that deselects all options"
  attr :selected_count_label, :string, default: nil, doc: "text after the number of selected values, e.g. `selected`"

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
    attributes for the root element; `aria-*` go to the button, `form` to the inputs and `phx-debounce` and
    `phx-throttle` to the anchor input
    """

  slot :option, doc: "custom content of an option, receives the normalized option map"
  slot :header, doc: "content pinned above the search input in the popup"
  slot :footer, doc: "content pinned below the options in the popup"
  slot :empty, doc: "shown when no option matches"

  def combobox(assigns) do
    assigns =
      assigns
      |> Core.prepare(:combobox, assigns.multiple)
      |> Core.assign_select_texts()

    assigns =
      assigns
      |> assign(:count_display, Core.count_display?(assigns))
      |> assign(:select_all, Core.select_all?(assigns))
      |> assign(:search_placeholder, assigns.search_placeholder || Backpex.__("Search", assigns.live_resource))
      |> assign(:results_text, Core.results_text(assigns.results_text, assigns.live_resource))

    ~H"""
    <Core.field_wrapper
      id={@id}
      label={@label}
      label_for={"#{@id}-trigger"}
      class={@class}
      errors={@errors}
      hide_errors={@hide_errors}
      help_text={@help_text}
    >
      <%!--
        `isolate` keeps the z-index of the clear button and the badges' remove controls inside the combobox, so they
        don't show through a dropdown or sticky element that covers it.
      --%>
      <div
        id={@id}
        data-part="root"
        phx-hook={@interactive && "BackpexCombobox"}
        data-mode="combobox"
        data-multiple={@multiple}
        data-max={@multiple && @max}
        data-on-search={@on_search}
        data-search-debounce={@on_search && @search_debounce}
        data-on-open={@on_open}
        data-on-activate={@deferred && @on_activate}
        data-default-value={@interactive && Core.default_value(@selected_values)}
        class="group/combobox relative isolate min-w-0"
        {@root_rest}
      >
        <Core.form_inputs
          id={@id}
          name={@name}
          multiple={@multiple}
          selected_values={@selected_values}
          disabled={@disabled}
          form={@form}
          anchor_rest={@anchor_rest}
        />
        <div data-part="control" class={[Core.control_class(assigns), @interactive && "cursor-pointer"]}>
          <Core.selection
            id={@id}
            selected={@selected}
            multiple={@multiple}
            count_display={@count_display}
            interactive={@interactive}
            placeholder={@placeholder}
            selected_count_label={@selected_count_label}
            size={@size}
          />
          <%!--
            The trigger covers the whole control, so a click anywhere on it opens the popup. It stays empty, because
            the badges and the clear button are interactive and must not be nested in a button; its accessible name is
            the label followed by the value. It opens a dialog, which takes the focus.
          --%>
          <button
            id={"#{@id}-trigger"}
            type="button"
            role="combobox"
            data-part="trigger"
            aria-haspopup="dialog"
            aria-expanded="false"
            aria-controls={@interactive and not @deferred and "#{@id}-popup"}
            aria-labelledby={Core.value_labelledby(@id, @label_ids, @aria_label)}
            aria-label={@aria_label}
            aria-describedby={@describedby}
            aria-invalid={@errors != [] && "true"}
            aria-readonly={@readonly && "true"}
            disabled={@disabled}
            class="rounded-field absolute inset-0 cursor-[inherit] outline-none"
            {@control_rest}
          ></button>
          <Core.clear_button :if={@clearable and @interactive} selected={@selected} label={@clear_label} size={@size} />
          <Core.chevron :if={@interactive} />
        </div>

        <Core.popup
          :if={@interactive and not @deferred}
          id={@id}
          class={@popup_class}
          role="dialog"
          aria-labelledby={@label_ids}
          aria-label={!@label_ids && (@aria_label || @search_placeholder)}
        >
          <div :for={header <- @header} class="border-base-200 border-b p-2">{render_slot(header)}</div>
          <div class="p-2 pb-1">
            <label class={["input w-full", Core.search_size_class(@size)]}>
              <.icon name="hero-magnifying-glass" class="size-4 shrink-0 opacity-60" />
              <%!--
                The editable combobox of the dialog: it controls the listbox and marks its active option, while the
                button controls the dialog. Each combobox has one popup.
              --%>
              <input
                id={"#{@id}-search"}
                type="text"
                data-part="search"
                role="combobox"
                aria-expanded="false"
                aria-autocomplete="list"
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
          <Core.select_all_bar
            :if={@select_all}
            selected_values={@selected_values}
            options={@flat_options}
            select_all_label={@select_all_label}
            deselect_all_label={@deselect_all_label}
            selected_count_label={@selected_count_label}
          />
          <Core.listbox
            id={@id}
            entries={@entries}
            multiple={@multiple}
            selected_values={@selected_values}
            max_reached={@max_reached}
            content={@option}
            label_ids={@label_ids}
            aria_label={@aria_label}
            size={@size}
          />
          <Core.empty_state hidden={@entries != []} text={@no_results_text} content={@empty} size={@size} />
          <Core.loading_state :if={@on_search || @on_open} text={@loading_text} size={@size} />
          <Core.status
            id={@id}
            data-results-text={@results_text}
            data-empty-text={@no_results_text}
            data-loading-text={(@on_search || @on_open) && @loading_text}
          />
          <div :for={footer <- @footer} class="border-base-200 border-t p-2">{render_slot(footer)}</div>
        </Core.popup>

        <Core.badge_template :if={@multiple and @interactive and not @deferred and not @count_display} size={@size} />
      </div>
    </Core.field_wrapper>
    """
  end

  @doc """
  Renders a tags input: a text input that takes the values the admin types.

  Enter adds the typed text as a value, and with `separator`, typing or pasting that character adds the text before it,
  so a list like "a, b, c" becomes three values. Focus leaving the input adds the text as well, so nothing typed is
  lost. A text that equals the label or the value of an option except for upper and lower case selects that option
  instead, so "elixir" does not become a second value next to "Elixir". Unlike a search, this comparison keeps accents
  apart: "Mull" is not "Müll". A value that is selected already is not added again, and `max` limits the number of
  values.

      <.tags_input field={@form[:tags]} label="Tags" options={@used_tags} separator="," />

  The selected values are buttons above the input: activating one removes its value, and Backspace in the empty input
  removes the last one. A live region announces every value that is added or removed.

  ## Suggestions

  With `options`, the input is an
  [editable combobox with list autocomplete](https://www.w3.org/WAI/ARIA/apg/patterns/combobox/examples/combobox-autocomplete-list/):
  typing opens a popup with the options that contain the text (case and diacritics insensitive), and the first row
  offers to add the text while it matches no option. The focus stays in the input. Down Arrow moves into the options,
  Enter adds the active option or the text, and Escape closes the popup, or clears the text when it is closed. Choosing
  an option that is selected removes it. Without `options` there is no popup, and the input is a plain text input.

  A value that was added is submitted like any other value, and the popup lists the values that are no option after
  the options, where they can be deselected like a suggestion. Pass labels for values that are no option in
  `selected_options`; other values show as they are. See the module documentation for the options formats, the events
  and the form integration.
  """
  @doc type: :component

  attr :id, :any, default: nil, doc: "DOM id of the tags input, defaults to the id of `field`; required without `field`"
  attr :name, :any, doc: "name of the form field; the values are submitted as `name[]`"
  attr :value, :any, doc: "the list of values"
  attr :field, FormField, doc: "a form field struct retrieved from the form, for example: @form[:tags]"

  attr :label, :string, default: nil
  attr :help_text, :string, default: nil
  attr :errors, :list, default: []

  attr :options, :list, default: [], doc: "suggestions in the formats of the module documentation"

  attr :selected_options, :list, default: nil, doc: "labels for values that are no option, in the options formats"

  attr :max, :integer, default: nil, doc: "maximum number of values"

  attr :separator, :string,
    default: nil,
    doc: "a character that adds the text typed or pasted before it, e.g. `\",\"`"

  attr :placeholder, :string, default: nil, doc: "placeholder of the input"

  attr :create_label, :string,
    default: nil,
    doc: "text of the row that adds the typed text; `%{value}` stands for the text, e.g. `Add \"%{value}\"`"

  attr :remove_label, :string,
    default: nil,
    doc: "accessible name of the button of a value; `%{value}` stands for its label, e.g. `Remove %{value}`"

  attr :added_text, :string,
    default: nil,
    doc: "announced when a value was added; `%{value}` stands for its label, e.g. `%{value} added`"

  attr :removed_text, :string,
    default: nil,
    doc: "announced when a value was removed; `%{value}` stands for its label, e.g. `%{value} removed`"

  attr :results_text, :string,
    default: nil,
    doc:
      "announced to screen readers after typing; `%{number}` stands for the number of options, e.g. `Results: %{number}`"

  attr :disabled, :boolean, default: false, doc: "not interactive, and the values are not submitted"
  attr :readonly, :boolean, default: false, doc: "not interactive, but the values are submitted"

  attr :size, :string, default: "md", values: ~w(xs sm md lg xl)

  attr :class, :any, default: nil, doc: "additional classes for the container element"
  attr :input_class, :any, default: nil, doc: "the classes of the control around the input to use over defaults"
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
    attributes for the root element; `aria-*` go to the input, `form` to the inputs that are submitted and
    `phx-debounce` and `phx-throttle` to the anchor input
    """

  slot :option, doc: "custom content of an option, receives the normalized option map"

  def tags_input(assigns) do
    assigns = Core.prepare(assigns, :tags_input, true)
    live_resource = assigns.live_resource

    create_label = assigns.create_label || Backpex.__({"Add \"%{value}\"", %{value: "%{value}"}}, live_resource)
    {create_prefix, create_suffix} = Core.split_at(create_label, "%{value}")
    remove_label = assigns.remove_label || Backpex.__({"Remove %{value}", %{value: "%{value}"}}, live_resource)

    assigns =
      assigns
      # Only suggestions make a popup; the values alone are the buttons above the input.
      |> assign(:popup, assigns.interactive and Core.option_count(assigns.options) > 0)
      |> assign(:create_prefix, create_prefix)
      |> assign(:create_suffix, create_suffix)
      |> assign(:remove_label, remove_label)
      |> assign(:added_text, assigns.added_text || Backpex.__({"%{value} added", %{value: "%{value}"}}, live_resource))
      |> assign(
        :removed_text,
        assigns.removed_text || Backpex.__({"%{value} removed", %{value: "%{value}"}}, live_resource)
      )
      |> assign(:results_text, Core.results_text(assigns.results_text, live_resource))

    ~H"""
    <Core.field_wrapper
      id={@id}
      label={@label}
      label_for={"#{@id}-input"}
      class={@class}
      errors={@errors}
      hide_errors={@hide_errors}
      help_text={@help_text}
    >
      <div
        id={@id}
        data-part="root"
        phx-hook={@interactive && "BackpexCombobox"}
        data-mode="tags"
        data-multiple
        data-max={@max}
        data-separator={@separator}
        data-remove-label={@interactive && @remove_label}
        data-default-value={@interactive && Core.default_value(@selected_values)}
        class="group/combobox relative isolate min-w-0"
        {@root_rest}
      >
        <Core.form_inputs
          id={@id}
          name={@name}
          multiple
          selected_values={@selected_values}
          disabled={@disabled}
          form={@form}
          anchor_rest={@anchor_rest}
        />
        <%!--
          The values are a list of buttons above the input, not tags inside it, which screen readers in browse mode would
          skip. The list items are plain elements, not function components, as the hook adds and removes them; keep this
          markup in sync with the template below.
        --%>
        <ul
          id={"#{@id}-value"}
          data-part="value"
          aria-labelledby={@label_ids}
          aria-label={!@label_ids && @aria_label}
          hidden={@selected == []}
          class="mb-1 flex flex-wrap gap-1"
        >
          <li
            :for={option <- @selected}
            data-part="badge"
            data-value={option.value}
            class="flex max-w-full"
          >
            <button
              :if={@interactive}
              type="button"
              data-part="badge-remove"
              aria-label={String.replace(@remove_label, "%{value}", option.label)}
              class={tag_class(@size, true)}
            >
              <span data-part="badge-label" class="truncate">{option.label}</span>
              <span class={Core.badge_remove_icon_class()} aria-hidden="true"></span>
            </button>
            <span :if={not @interactive} class={tag_class(@size, false)}>
              <span data-part="badge-label" class="truncate">{option.label}</span>
            </span>
          </li>
        </ul>
        <div data-part="control" class={[Core.control_class(assigns), @interactive && "cursor-text"]}>
          <input
            id={"#{@id}-input"}
            type="text"
            data-part="input"
            role={@popup && "combobox"}
            aria-autocomplete={@popup && "list"}
            aria-expanded={@popup && "false"}
            aria-controls={@popup && "#{@id}-listbox"}
            aria-labelledby={@label_ids}
            aria-label={@aria_label}
            aria-describedby={@describedby}
            aria-invalid={@errors != [] && "true"}
            placeholder={@placeholder}
            disabled={@disabled}
            readonly={@readonly}
            autocomplete="off"
            spellcheck="false"
            class="min-w-0 flex-1"
            {@control_rest}
          />
        </div>

        <Core.popup :if={@popup} id={@id} class={@popup_class}>
          <Core.listbox
            id={@id}
            entries={@entries}
            multiple
            selected_values={@selected_values}
            max_reached={@max_reached}
            content={@option}
            label_ids={@label_ids}
            aria_label={@aria_label}
            size={@size}
          >
            <%!--
              The row that adds the typed text. The hook shows it and fills in the text while the text matches no option
              exactly; it comes first, so Down Arrow and Enter reach it first.
            --%>
            <div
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
          </Core.listbox>
        </Core.popup>

        <%!-- Outside the popup: values are added and removed while it is closed, too. --%>
        <Core.status
          :if={@interactive}
          id={@id}
          data-results-text={@popup && @results_text}
          data-added-text={@added_text}
          data-removed-text={@removed_text}
        />

        <template :if={@interactive} data-part="badge-template">
          <li data-part="badge" data-value="" class="flex max-w-full">
            <button type="button" data-part="badge-remove" class={tag_class(@size, true)}>
              <span data-part="badge-label" class="truncate"></span>
              <span class={Core.badge_remove_icon_class()} aria-hidden="true"></span>
            </button>
          </li>
        </template>
      </div>
    </Core.field_wrapper>
    """
  end

  defp tag_class(size, removable) do
    [
      "badge h-auto min-h-(--size) max-w-full gap-0.5",
      Core.badge_size_class(size),
      if(removable, do: "hover:bg-base-200 cursor-pointer pr-1", else: "badge-neutral badge-soft")
    ]
  end

  @doc false
  # Backpex's fields and filters render `combobox/1` when `search` is `true`, else `select/1` without the attributes of
  # the search. The field or filter decides it from its configuration, never from the number of options, so that the
  # same field renders the same component for every item. It has no attribute declarations, so it receives the
  # attributes as given and the component it renders sorts them.
  def field_select(%{search: true} = assigns), do: assigns |> Map.delete(:search) |> combobox()

  def field_select(%{search: false} = assigns),
    do: assigns |> Map.delete(:search) |> Map.drop(@search_attrs) |> select()
end
