defmodule Backpex.E2E.ComboboxTest do
  use Backpex.E2ECase, async: true

  # The fixture's own option/2 takes the id of the combobox.
  import Backpex.E2ECase, except: [option: 2]
  import Fluffy.Playwright, only: [dispatch_event: 3, evaluate: 2, press_sequentially: 3, select_text: 2]

  # The fixture is `Backpex.Test.ComboboxLive`. Field comboboxes have the id `combobox_<field>`. These tests cover the
  # parts of the combobox (`data-part`), its ARIA state and what it submits, so they find the parts by their ids.

  defp trigger(id), do: by_css("##{id}-trigger")
  defp search(id), do: by_css("##{id}-popup [data-part=search]")
  defp option(id, value), do: by_css("##{id}-listbox [data-part=option][data-value='#{value}']")
  defp badge(id, value), do: by_css("##{id}-value [data-part=badge][data-value='#{value}']")
  defp input(id), do: by_css("##{id}-input")
  # The options the popup shows: a search hides the others.
  defp shown_options(id), do: by_css("##{id}-listbox [data-part=option]") |> filter(visible: true)

  defp visit_fixture(session), do: visit(session, ~p"/admin/combobox")

  # Runs JavaScript in the page and returns the session. `check_js/3` passes the result to an assertion.
  defp run_js(session, expression), do: tap(session, &evaluate(&1, expression))
  defp check_js(session, expression, fun), do: tap(session, &(&1 |> evaluate(expression) |> fun.()))

  defp open(session, id) do
    session
    |> click(trigger(id))
    |> assert_open(id)
  end

  # Waits for the popup to finish its opening transition, which scales it, so measurements see its final size.
  defp assert_open(session, id) do
    session
    |> assert(attribute(trigger(id), "aria-expanded", "true"))
    |> assert_has(by_css("##{id}[data-open] ##{id}-listbox"))
    |> run_js(popup_settled_js(id))
  end

  defp popup_settled_js(id) do
    """
    Promise.all(
      document.getElementById('#{id}-popup').getAnimations().map((animation) => animation.finished.catch(() => null))
    )
    """
  end

  defp assert_closed(session, id) do
    session
    |> assert(attribute(trigger(id), "aria-expanded", "false"))
    |> refute_has(by_css("##{id}-listbox"))
  end

  # Polls the result of `expression` until `check` passes: the hook and LiveView update the DOM asynchronously, and
  # `assert_has` cannot see hidden inputs.
  defp poll_js(session, expression, check), do: assert(session, poll(&evaluate(&1, expression), check))

  # The form state of a combobox: the submitted values and what it shows.
  defp state_js(id) do
    """
    ((root) => ({
      anchor: root.querySelector('[data-part=anchor]').value,
      values: Array.from(root.querySelectorAll('[data-part=inputs] input[type=hidden]'), (input) => input.value),
      badges: Array.from(root.querySelectorAll('[data-part=value] [data-part=badge]'), (badge) =>
        [badge.dataset.value, badge.querySelector('[data-part=badge-label]').textContent.trim(),
         badge.querySelectorAll('[data-part=badge-remove] svg, [data-part=badge-remove] [class*=hero-]').length > 0]),
      label: root.querySelector('[data-part=value-label]:not([hidden])')?.textContent.trim() ?? null,
      placeholder: root.querySelector('[data-part=placeholder]') ? !root.querySelector('[data-part=placeholder]').hidden : null,
      selected: Array.from(root.querySelectorAll('[data-part=option][aria-selected=true]'), (option) => option.dataset.value)
    }))(document.getElementById('#{id}'))
    """
  end

  # Waits until the combobox shows the expected state; `expected` is a subset of the keys of `state_js/1`.
  defp assert_state(session, id, expected) do
    # Playwright returns JavaScript's `null` as `:null`.
    expected = Map.new(expected, fn {key, value} -> {to_string(key), if(is_nil(value), do: :null, else: value)} end)
    poll_js(session, state_js(id), &assert(Map.take(&1, Map.keys(expected)) == expected))
  end

  # Waits until the last change the server received passes `fun`.
  defp last_change(session, fun) do
    poll_js(session, "document.getElementById('last-change').textContent", fn
      "" -> fun.(nil)
      json -> json |> Phoenix.json_library().decode!() |> fun.()
    end)
  end

  defp assert_focus(session, locator), do: assert(session, focused(locator))

  # Waits until the live region of the combobox, which is visually hidden, has the given text.
  defp assert_status(session, id, text),
    do: poll_js(session, "document.getElementById('#{id}-status').textContent.trim()", &assert(&1 == text))

  # Records what the popup shows from now on, as `[status, loading state shown, empty state shown]` whenever one of
  # them changes. The loading state lasts as long as the server takes, so a test that polls for it depends on timing.
  defp record_popup_states(session, id) do
    run_js(session, """
    ((root) => {
      window.popupStates = []
      const shown = (part) => root.querySelector(`[data-part=${part}]`)?.hidden === false
      const record = () => {
        const state = [document.getElementById('#{id}-status').textContent.trim(), shown('loading'), shown('empty')]
        if (JSON.stringify(window.popupStates.at(-1)) !== JSON.stringify(state)) window.popupStates.push(state)
      }
      new MutationObserver(record).observe(root, { subtree: true, childList: true, attributes: true, characterData: true })
    })(document.getElementById('#{id}'))
    """)
  end

  describe "single selection" do
    test "selects with the mouse, sends phx-change for the field and shows errors only after the field was used",
         %{session: session} do
      session
      |> visit_fixture()
      |> refute_has(by_css("#combobox_country-errors"))
      |> open("combobox_fruit")
      |> click(option("combobox_fruit", "lemon"))
      |> assert_closed("combobox_fruit")
      |> assert_focus(trigger("combobox_fruit"))
      |> assert_state("combobox_fruit", anchor: "lemon", label: "Lemon", placeholder: false, selected: ["lemon"])
      |> assert(contain_text(by_css("#changes"), "Changes: 1"))
      |> last_change(fn params ->
        assert params["_target"] == ["combobox", "fruit"]
        assert params["combobox"]["fruit"] == "lemon"
        assert Map.has_key?(params["combobox"], "_unused_country")
        refute Map.has_key?(params["combobox"], "_unused_fruit")
      end)
      # The required country was not used, so its error stays hidden.
      |> refute_has(by_css("#combobox_country-errors"))
      |> refute(attribute(trigger("combobox_country"), "aria-invalid", ~r/.*/))
      |> open("combobox_country")
      |> click(option("combobox_country", "at"))
      |> assert_state("combobox_country", anchor: "at", label: "Austria")
      |> assert(contain_text(by_css("#changes"), "Changes: 2"))
      |> refute_has(by_css("#combobox_country-errors"))
      |> click(by_css("#combobox_country [data-part=clear]"))
      |> assert_state("combobox_country", anchor: "", label: nil, placeholder: true, selected: [])
      |> assert_focus(trigger("combobox_country"))
      |> assert(contain_text(by_css("#combobox_country-errors"), "can't be blank"))
      |> assert(attribute(trigger("combobox_country"), "aria-invalid", "true"))
      |> last_change(fn params ->
        assert params["_target"] == ["combobox", "country"]
        assert params["combobox"]["country"] == ""
      end)
      # Selecting the selected option again keeps it.
      |> open("combobox_fruit")
      |> click(option("combobox_fruit", "lemon"))
      |> assert_closed("combobox_fruit")
      |> assert_state("combobox_fruit", anchor: "lemon", label: "Lemon")
      # Disabled options can't be selected.
      |> open("combobox_fruit")
      |> assert(attribute(option("combobox_fruit", "blueberry"), "aria-disabled", "true"))
      |> dispatch_event(option("combobox_fruit", "blueberry"), "click")
      |> assert_open("combobox_fruit")
      |> assert_state("combobox_fruit", anchor: "lemon")
      # Submitting sends the values; the disabled combobox is not submitted, the readonly ones are.
      |> click(by_css("h1"))
      |> assert_closed("combobox_fruit")
      |> click(by_css("#submit-button"))
      |> assert(contain_text(by_css("#last-submit"), "lemon"))
      |> check_js("document.getElementById('last-submit').textContent", fn json ->
        params = Phoenix.json_library().decode!(json)["combobox"]
        assert params["fruit"] == "lemon"
        assert params["readonly_choice"] == "b"
        assert params["readonly_tags"] == ["a", "c"]
        assert params["tags"] == ""
        refute Map.has_key?(params, "disabled_choice")
      end)
    end

    test "filters locally without sending phx-change and resets the query on close", %{session: session} do
      session
      |> visit_fixture()
      |> open("combobox_country")
      |> assert_focus(search("combobox_country"))
      # Opening announces nothing; a search announces what it found.
      |> assert_status("combobox_country", "")
      |> press_sequentially(search("combobox_country"), "TURK")
      |> assert(count(shown_options("combobox_country"), 1))
      |> assert_status("combobox_country", "Results: 1")
      |> assert(contain_text(option("combobox_country", "tr"), "Türkiye"))
      |> assert(attribute(option("combobox_country", "tr"), "data-active", ""))
      |> press_sequentially(search("combobox_country"), "xyz")
      |> refute_has(by_css("#combobox_country-listbox [data-part=option]"))
      |> assert(contain_text(by_css("#combobox_country-popup [data-part=empty]"), "No options found"))
      |> assert_status("combobox_country", "No options found")
      |> assert(contain_text(by_css("#changes"), "Changes: 0"))
      |> last_change(&assert(&1 == nil))
      |> press(search("combobox_country"), "Escape")
      |> assert_closed("combobox_country")
      |> assert_status("combobox_country", "")
      |> assert_focus(trigger("combobox_country"))
      |> open("combobox_country")
      |> assert(value(search("combobox_country"), ""))
      |> assert(count(shown_options("combobox_country"), 21))
      |> refute_has(by_css("#combobox_country-popup [data-part=empty]"))
      # Groups without a matching option are hidden, and the custom empty slot replaces the default text.
      |> click(by_css("h1"))
      |> open("combobox_fruit")
      |> press_sequentially(search("combobox_fruit"), "berry")
      |> refute_has(by_css("#combobox_fruit-listbox [data-part=group-label]") |> filter(has_text: "Citrus"))
      |> assert_has(by_css("#combobox_fruit-listbox [data-part=group-label]") |> filter(has_text: "Berries"))
      |> assert(count(shown_options("combobox_fruit"), 3))
      # The disabled Blueberry is skipped for the active option.
      |> assert(attribute(option("combobox_fruit", "strawberry"), "data-active", ""))
      |> click(by_css("h1"))
      |> open("combobox_user")
      |> assert(option("combobox_user", "ada") |> by_css("[data-email]") |> contain_text("ada@example.com"))
      |> press_sequentially(search("combobox_user"), "nobody")
      |> assert(contain_text(by_css("#combobox_user-popup [data-part=empty]"), "No user matches"))
      |> assert(contain_text(by_css("#changes"), "Changes: 0"))
    end
  end

  describe "phx-debounce" do
    test "with blur, sends phx-change when focus leaves the combobox", %{session: session} do
      id = "combobox_blur_choice"

      session
      |> visit_fixture()
      |> open(id)
      |> click(option(id, "b"))
      |> assert_closed(id)
      |> assert_focus(trigger(id))
      |> assert_state(id, anchor: "b", label: "Option B")
      # Long enough for an event to arrive, if one had been sent.
      |> run_js("new Promise((resolve) => setTimeout(resolve, 300))")
      |> assert(contain_text(by_css("#changes"), "Changes: 0"))
      |> press(trigger(id), tab_key())
      |> assert(contain_text(by_css("#changes"), "Changes: 1"))
      |> last_change(fn params ->
        assert params["_target"] == ["combobox", "blur_choice"]
        assert params["combobox"]["blur_choice"] == "b"
      end)
    end
  end

  describe "keyboard" do
    test "operates a searchable combobox with the keyboard only", %{session: session} do
      session
      |> visit_fixture()
      |> press(trigger("combobox_country"), "ArrowDown")
      |> assert_open("combobox_country")
      |> assert_focus(search("combobox_country"))
      |> assert(attribute(option("combobox_country", "de"), "data-active", ""))
      |> assert(attribute(search("combobox_country"), "aria-activedescendant", "combobox_country-option-0"))
      |> press(search("combobox_country"), "ArrowDown")
      |> press(search("combobox_country"), "ArrowDown")
      |> assert(attribute(option("combobox_country", "ch"), "data-active", ""))
      |> assert(attribute(search("combobox_country"), "aria-activedescendant", "combobox_country-option-2"))
      |> press(search("combobox_country"), "ArrowUp")
      |> assert(attribute(option("combobox_country", "at"), "data-active", ""))
      |> press(search("combobox_country"), "Enter")
      |> assert_closed("combobox_country")
      |> assert_focus(trigger("combobox_country"))
      |> assert_state("combobox_country", anchor: "at", label: "Austria")
      # Enter on the closed trigger opens instead of submitting; the selected option is active.
      |> press(trigger("combobox_country"), "Enter")
      |> assert_open("combobox_country")
      |> assert(attribute(option("combobox_country", "at"), "data-active", ""))
      |> press_sequentially(search("combobox_country"), "fr")
      |> press(search("combobox_country"), "Enter")
      |> assert_state("combobox_country", anchor: "fr", label: "France")
      |> check_js("document.getElementById('last-submit').textContent", &assert(&1 == ""))
      # Tab closes the popup and moves on to the next field, not to the scrollable list of options inside the popup.
      |> press(trigger("combobox_country"), "ArrowUp")
      |> assert_open("combobox_country")
      |> press(search("combobox_country"), tab_key())
      |> assert_closed("combobox_country")
      |> assert_focus(trigger("combobox_fruit"))
      # Shift+Tab goes back to the last control of the combobox, its clear button.
      |> press(trigger("combobox_fruit"), "Shift+" <> tab_key())
      |> assert_focus(by_css("#combobox_country [data-part=clear]"))
      # Backspace clears a clearable combobox.
      |> press(trigger("combobox_country"), "Backspace")
      |> assert_state("combobox_country", anchor: "", placeholder: true)
      |> assert(contain_text(by_css("#combobox_country-errors"), "can't be blank"))
      # A printable key on the trigger opens the popup and starts the search.
      |> press(trigger("combobox_country"), "g")
      |> assert_open("combobox_country")
      |> assert(value(search("combobox_country"), "g"))
    end

    test "operates a combobox without search with the keyboard, including typeahead", %{session: session} do
      session
      |> visit_fixture()
      |> press(trigger("combobox_size"), "Space")
      |> assert_open("combobox_size")
      |> assert_focus(trigger("combobox_size"))
      |> assert(attribute(option("combobox_size", "s"), "data-active", ""))
      |> assert(attribute(trigger("combobox_size"), "aria-activedescendant", "combobox_size-option-0"))
      |> press(trigger("combobox_size"), "End")
      |> assert(attribute(option("combobox_size", "l"), "data-active", ""))
      |> press(trigger("combobox_size"), "ArrowDown")
      |> assert(attribute(option("combobox_size", "l"), "data-active", ""))
      |> press(trigger("combobox_size"), "Home")
      |> assert(attribute(option("combobox_size", "s"), "data-active", ""))
      |> press(trigger("combobox_size"), "ArrowDown")
      |> press(trigger("combobox_size"), "Space")
      |> assert_closed("combobox_size")
      |> assert_focus(trigger("combobox_size"))
      |> assert_state("combobox_size", anchor: "m", label: "Medium")
      # Typeahead opens the popup and activates the first match, a repeated character cycles through the matches.
      |> press(trigger("combobox_priority"), "h")
      |> assert_open("combobox_priority")
      |> assert(attribute(option("combobox_priority", "high"), "data-active", ""))
      |> press(trigger("combobox_priority"), "h")
      |> assert(attribute(option("combobox_priority", "highest"), "data-active", ""))
      |> press(trigger("combobox_priority"), "Enter")
      |> assert_closed("combobox_priority")
      |> assert_state("combobox_priority", anchor: "highest", label: "Highest")
      |> press(trigger("combobox_priority"), "Escape")
      |> assert_closed("combobox_priority")
    end
  end

  describe "multiple selection" do
    test "shows the number of selected values instead of badges with display=count", %{session: session} do
      id = "counted"
      # `[text the control shows, number of badges, whether the placeholder is shown]`
      control = """
      ((root) => [
        root.querySelector('[data-part=value]').innerText.trim(),
        root.querySelectorAll('[data-part=badge]').length,
        !root.querySelector('[data-part=placeholder]').hidden
      ])(document.getElementById('#{id}'))
      """

      session
      |> visit_fixture()
      |> check_js(control, &assert(&1 == ["1 selected", 0, false]))
      |> open(id)
      |> click(option(id, "b"))
      |> assert_state(id, values: ["a", "b"], selected: ["a", "b"])
      |> check_js(control, &assert(&1 == ["2 selected", 0, false]))
      # The value is part of the name of the trigger.
      |> assert(attribute(trigger(id), "aria-labelledby", "#{id}-trigger #{id}-value"))
      |> click(option(id, "a"))
      |> assert_state(id, values: ["b"])
      |> check_js(control, &assert(&1 == ["1 selected", 0, false]))
      # Without badges there is no last value to remove, so Backspace clears the selection like the clear button.
      |> click(option(id, "c"))
      |> assert_state(id, values: ["b", "c"])
      |> press(trigger(id), "Backspace")
      |> assert_state(id, values: [], selected: [])
      |> check_js(control, &assert(&1 == ["Select options...", 0, true]))
    end

    test "toggles values, respects max and removes them by badge, Backspace and clear", %{session: session} do
      id = "combobox_tags"

      session
      |> visit_fixture()
      |> open(id)
      |> click(option(id, "Elixir"))
      |> click(option(id, "Phoenix"))
      |> click(option(id, "Ecto"))
      |> assert_open(id)
      |> assert_state(id,
        anchor: "",
        values: ["Elixir", "Phoenix", "Ecto"],
        badges: [["Elixir", "Elixir", true], ["Phoenix", "Phoenix", true], ["Ecto", "Ecto", true]],
        selected: ["Elixir", "Phoenix", "Ecto"]
      )
      |> assert(contain_text(by_css("#changes"), "Changes: 3"))
      |> last_change(fn params ->
        assert params["_target"] == ["combobox", "tags"]
        assert params["combobox"]["tags"] == ["Elixir", "Phoenix", "Ecto"]
      end)
      # With max reached, the other options are disabled.
      |> assert(attribute(option(id, "Erlang"), "aria-disabled", "true"))
      |> refute(attribute(option(id, "Elixir"), "aria-disabled", ~r/.*/))
      |> dispatch_event(option(id, "Erlang"), "click")
      |> assert_state(id, values: ["Elixir", "Phoenix", "Ecto"])
      # Clicking a selected option deselects it, which enables the others again.
      |> click(option(id, "Phoenix"))
      |> assert_state(id, values: ["Elixir", "Ecto"])
      |> refute(attribute(option(id, "Erlang"), "aria-disabled", ~r/.*/))
      |> click(option(id, "Erlang"))
      |> click(badge(id, "Elixir") |> by_css("[data-part=badge-remove]"))
      |> assert_open(id)
      |> assert_focus(trigger(id))
      |> assert_state(id, values: ["Ecto", "Erlang"], badges: [["Ecto", "Ecto", true], ["Erlang", "Erlang", true]])
      |> press(trigger(id), "Escape")
      |> assert_closed(id)
      |> press(trigger(id), "Backspace")
      |> assert_state(id, values: ["Ecto"], badges: [["Ecto", "Ecto", true]])
      |> click(by_css("##{id} [data-part=clear]"))
      |> assert_state(id, anchor: "", values: [], badges: [], placeholder: true)
      |> assert(contain_text(by_css("#changes"), "Changes: 8"))
      |> last_change(fn params ->
        assert params["_target"] == ["combobox", "tags"]
        assert params["combobox"]["tags"] == ""
      end)
    end

    test "selects and deselects all options the search shows and counts the selection", %{session: session} do
      id = "combobox_all_tags"
      count = by_css("##{id} [data-part=selected-count]")
      select_all = by_css("##{id}-popup") |> button("Select all", exact: true)
      deselect_all = by_css("##{id}-popup") |> button("Deselect all", exact: true)

      session
      |> visit_fixture()
      |> open(id)
      |> assert(text(count, "0"))
      |> refute(attribute(select_all, "aria-disabled", "true"))
      |> assert(attribute(deselect_all, "aria-disabled", "true"))
      # "Select all" only selects what the search shows, and a click on it leaves the focus in the search input.
      |> press_sequentially(search(id), "al")
      |> assert(count(shown_options(id), 2))
      |> click(select_all)
      |> assert_state(id, values: ~w(alpha alabama), selected: ~w(alpha alabama))
      |> assert(text(count, "2"))
      |> assert(attribute(select_all, "aria-disabled", "true"))
      |> assert_focus(search(id))
      |> assert_open(id)
      |> assert(contain_text(by_css("#changes"), "Changes: 1"))
      |> last_change(fn change ->
        assert change["combobox"]["all_tags"] == ~w(alpha alabama)
        assert change["_target"] == ~w(combobox all_tags)
      end)
      # Without the search, the disabled option is left out.
      |> press(search(id), "Backspace")
      |> press(search(id), "Backspace")
      |> assert(count(shown_options(id), 5))
      |> refute(attribute(select_all, "aria-disabled", "true"))
      |> click(select_all)
      |> assert_state(id, values: ~w(alpha alabama beta gamma))
      |> assert(text(count, "4"))
      # "Deselect all" also only acts on what the search shows.
      |> press_sequentially(search(id), "al")
      |> click(deselect_all)
      |> assert_state(id, values: ~w(beta gamma))
      |> assert(text(count, "2"))
      |> assert(attribute(deselect_all, "aria-disabled", "true"))
      |> assert(contain_text(by_css("#changes"), "Changes: 3"))
      |> last_change(&assert(&1["combobox"]["all_tags"] == ~w(beta gamma)))
      # With the keyboard: Tab moves from the search input to the buttons, which keep the focus and the popup open.
      |> press(search(id), "Backspace")
      |> press(search(id), "Backspace")
      |> press(search(id), tab_key())
      |> assert_focus(select_all)
      |> press(select_all, "Enter")
      |> assert_state(id, values: ~w(beta gamma alpha alabama))
      |> assert_focus(select_all)
      |> assert_open(id)
      |> press(select_all, tab_key())
      |> assert_focus(deselect_all)
      |> press(deselect_all, "Enter")
      |> assert_state(id, values: [], placeholder: true)
      |> assert(text(count, "0"))
      |> assert_focus(deselect_all)
      |> assert(contain_text(by_css("#changes"), "Changes: 5"))
      |> last_change(&assert(&1["combobox"]["all_tags"] == ""))
    end

    test "tells the page and the server when the popup opens and closes", %{session: session} do
      id = "combobox_lazy_choice"

      session
      |> visit_fixture()
      |> run_js("""
      window.comboboxEvents = []
      for (const type of ['combobox:opened', 'combobox:closed']) {
        document.addEventListener(type, (event) => window.comboboxEvents.push([event.type, event.target.id]))
      }
      """)
      # The popup opens without options. `on_open` asks the server for them, which answers after a moment. Until
      # then the popup says that it is loading, and at no time that there are no options.
      |> record_popup_states(id)
      |> open(id)
      |> assert(count(shown_options(id), 3))
      |> refute_has(by_css("##{id}[data-loading]"))
      # A select announces no number of results: the active option tells what the popup shows.
      |> assert_status(id, "")
      |> check_js("window.popupStates", fn states ->
        assert ["Loading...", true, false] in states
        assert List.last(states) == ["", false, false]
        refute Enum.any?(states, fn [_status, _loading, empty] -> empty end)
      end)
      |> assert(text(by_css("#lazy-loads"), "1"))
      |> assert_open(id)
      |> click(option(id, "b"))
      |> assert_closed(id)
      |> assert_state(id, anchor: "b", label: "Option B")
      # Every way of opening and closing counts: here the keyboard and Escape, then the commands.
      |> press(trigger(id), "Enter")
      |> assert_open(id)
      |> assert(text(by_css("#lazy-loads"), "2"))
      |> press(trigger(id), "Escape")
      |> assert_closed(id)
      |> click(by_css("#open-tags"))
      |> assert_open("combobox_tags")
      |> click(by_css("#close-tags"))
      |> assert_closed("combobox_tags")
      |> check_js("window.comboboxEvents", fn events ->
        assert events == [
                 ["combobox:opened", id],
                 ["combobox:closed", id],
                 ["combobox:opened", id],
                 ["combobox:closed", id],
                 ["combobox:opened", "combobox_tags"],
                 ["combobox:closed", "combobox_tags"]
               ]
      end)
    end

    test "is controlled by commands and announces changes", %{session: session} do
      session
      |> visit_fixture()
      |> run_js("""
      window.comboboxChanges = []
      document.addEventListener('combobox:change', (event) => window.comboboxChanges.push([event.target.id, event.detail.value]))
      """)
      |> click(by_css("#open-tags"))
      |> assert_open("combobox_tags")
      |> click(by_css("#close-tags"))
      |> assert_closed("combobox_tags")
      |> open("combobox_languages")
      |> press_sequentially(search("combobox_languages"), "an")
      |> click(by_css("#languages-select-all"))
      # Selects the visible options only: German, Spanish, Italian.
      |> assert_state("combobox_languages", values: ["de", "es", "it"])
      |> click(by_css("#languages-clear"))
      |> assert_state("combobox_languages", values: [], badges: [])
      |> click(by_css("h1"))
      |> open("combobox_tags")
      |> click(option("combobox_tags", "Ecto"))
      |> click(by_css("#clear-tags"))
      |> assert_state("combobox_tags", values: [])
      |> click(trigger("combobox_country"))
      |> click(option("combobox_country", "de"))
      |> check_js("window.comboboxChanges", fn changes ->
        assert changes == [
                 ["combobox_languages", ["de", "es", "it"]],
                 ["combobox_languages", []],
                 ["combobox_tags", ["Ecto"]],
                 ["combobox_tags", []],
                 ["combobox_country", "de"]
               ]
      end)
    end
  end

  describe "tags input" do
    test "adds the typed text as a value, or selects the option it stands for", %{session: session} do
      id = "combobox_labels"
      create = by_css("##{id}-create")

      session
      |> visit_fixture()
      |> assert(attribute(input(id), "role", "combobox"))
      |> assert(attribute(input(id), "aria-expanded", "false"))
      |> refute_has(by_css("##{id}-value"))
      # Typing opens the suggestions with the row that adds the text. No row is active, so screen readers keep reading
      # the text, and Enter adds it.
      |> press_sequentially(input(id), "Wasser")
      |> assert(attribute(input(id), "aria-expanded", "true"))
      |> assert(contain_text(create, "Wasser"))
      # The text matcher of the browser tests can't take quotes, so the whole text is read here.
      |> check_js("document.getElementById('#{id}-create').textContent.trim()", &assert(&1 == ~s|Add "Wasser"|))
      |> refute_has(by_css("##{id}-listbox [data-active]"))
      |> press(input(id), "Enter")
      |> assert_state(id, values: ["Wasser"], badges: [["Wasser", "Wasser", true]])
      |> assert(value(input(id), ""))
      |> assert(attribute(input(id), "aria-expanded", "false"))
      |> assert_focus(input(id))
      |> assert_status(id, "Wasser added")
      |> assert_has(button(badge(id, "Wasser"), "Remove Wasser"))
      |> assert(contain_text(by_css("#changes"), "Changes: 1"))
      |> last_change(fn change ->
        assert change["combobox"]["labels"] == ["Wasser"]
        assert change["_target"] == ~w(combobox labels)
      end)
      # A text that equals an option except for its case selects that option.
      |> press_sequentially(input(id), "datenschutz")
      |> refute_has(create)
      |> press(input(id), "Enter")
      |> assert_state(id, values: ~w(Wasser Datenschutz))
      |> assert_status(id, "Datenschutz added")
      # Down Arrow moves into the suggestions: the row that adds the text first, then the options. An accent makes a
      # different text, so "Mull" is added, although the search also shows "Müll".
      |> press_sequentially(input(id), "Mull")
      |> assert(contain_text(create, "Mull"))
      |> press(input(id), "ArrowDown")
      |> assert(attribute(create, "data-active", ""))
      |> assert(attribute(input(id), "aria-activedescendant", "#{id}-create"))
      |> press(input(id), "ArrowDown")
      |> assert(attribute(option(id, "Müll"), "data-active", ""))
      |> press(input(id), "ArrowUp")
      |> press(input(id), "Enter")
      |> assert_state(id, values: ~w(Wasser Datenschutz Mull))
      # A text that equals the value of an option selects it, although the search does not find its label.
      |> press_sequentially(input(id), "POWER")
      |> refute_has(create)
      |> press(input(id), "Enter")
      |> assert_state(id,
        values: ~w(Wasser Datenschutz Mull power),
        badges: [
          ["Wasser", "Wasser", true],
          ["Datenschutz", "Datenschutz", true],
          ["Mull", "Mull", true],
          ["power", "Strom", true]
        ]
      )
      # A text that equals a disabled option is not added and stays in the input; Escape on the closed popup clears it.
      |> press_sequentially(input(id), "gesperrt")
      |> press(input(id), "Enter")
      |> assert(value(input(id), "gesperrt"))
      |> assert_state(id, values: ~w(Wasser Datenschutz Mull power))
      |> press(input(id), "Escape")
      |> assert(value(input(id), ""))
      |> assert(contain_text(by_css("#changes"), "Changes: 4"))
      # A click on the input opens all suggestions, followed by the values that are no option; choosing one toggles it
      # and keeps the popup open for the next.
      |> click(input(id))
      |> assert(attribute(input(id), "aria-expanded", "true"))
      |> assert(attribute(option(id, "Wasser"), "aria-selected", "true"))
      |> assert(attribute(option(id, "Mull"), "aria-selected", "true"))
      |> click(option(id, "Müll"))
      |> assert_state(id, values: ~w(Wasser Datenschutz Mull power Müll))
      |> assert(attribute(input(id), "aria-expanded", "true"))
      |> assert(attribute(option(id, "Datenschutz"), "aria-selected", "true"))
      |> click(option(id, "Müll"))
      |> assert_state(id, values: ~w(Wasser Datenschutz Mull power))
      |> assert_status(id, "Müll removed")
      # A value that is no option is deselected in the list as well.
      |> click(option(id, "Wasser"))
      |> assert_state(id, values: ~w(Datenschutz Mull power))
      |> assert_status(id, "Wasser removed")
    end

    test "adds the texts before a separator, stops at max and removes values with their buttons", %{session: session} do
      id = "combobox_labels"
      create = by_css("##{id}-create")
      remove = &button(badge(id, &1), "Remove #{&1}")

      paste = fn session, text ->
        run_js(session, """
        ((input) => {
          input.value = #{Phoenix.json_library().encode!(text)}
          input.dispatchEvent(new Event('input', { bubbles: true }))
        })(document.getElementById('#{id}-input'))
        """)
      end

      session
      |> visit_fixture()
      |> press_sequentially(input(id), "rot, grün,")
      |> assert_state(id, values: ~w(rot grün))
      |> assert(value(input(id), ""))
      # Every separator adds the text before it.
      |> assert_status(id, "grün added")
      # Pasted texts are added at once, and the text after the last separator stays in the input.
      |> paste.("blau,MÜLL, gelb")
      |> assert_state(id, values: ~w(rot grün blau Müll))
      |> assert(value(input(id), "gelb"))
      |> assert(contain_text(create, "gelb"))
      |> last_change(&assert(&1["combobox"]["labels"] == ~w(rot grün blau Müll)))
      # A click on the row adds the text as well. That is the fifth value, so there is no room for another.
      |> click(create)
      |> assert_state(id, values: ~w(rot grün blau Müll gelb))
      |> assert_focus(input(id))
      # A text without room stays in the input, so the admin sees that it was not taken.
      |> paste.("mehr,")
      |> assert_state(id, values: ~w(rot grün blau Müll gelb))
      |> assert(value(input(id), "mehr, "))
      |> refute_has(create)
      |> press(input(id), "Enter")
      |> assert_state(id, values: ~w(rot grün blau Müll gelb))
      |> assert(value(input(id), "mehr"))
      |> press(input(id), "Escape")
      # A button removes its value and passes the focus on to the button that takes its place.
      |> click(remove.("grün"))
      |> assert_state(id, values: ~w(rot blau Müll gelb))
      |> assert_status(id, "grün removed")
      |> assert_focus(remove.("blau"))
      |> press(remove.("blau"), "Enter")
      |> assert_state(id, values: ~w(rot Müll gelb))
      |> assert_focus(remove.("Müll"))
      # Backspace in the empty input removes the last value.
      |> press(input(id), "Backspace")
      |> assert_state(id, values: ~w(rot Müll))
      |> assert_status(id, "gelb removed")
      # Leaving the input adds the typed text, so nothing typed is lost.
      |> press_sequentially(input(id), "lila")
      |> click(by_css("h1"))
      |> assert_state(id, values: ~w(rot Müll lila))
      |> assert(value(input(id), ""))
      |> assert(contain_text(by_css("#last-change"), "lila"))
      |> last_change(&assert(&1["combobox"]["labels"] == ~w(rot Müll lila)))
    end

    test "is a plain text input without suggestions", %{session: session} do
      id = "combobox_keywords"

      session
      |> visit_fixture()
      |> refute(attribute(input(id), "role", ~r/.*/))
      |> refute_has(by_css("##{id}-popup"))
      |> press_sequentially(input(id), "alpha")
      |> press(input(id), "Enter")
      |> assert_state(id, values: ["alpha"], badges: [["alpha", "alpha", true]])
      |> assert(value(input(id), ""))
      |> check_js("document.getElementById('last-submit').textContent", &assert(&1 == ""))
      # A value that is there already is not added again.
      |> press_sequentially(input(id), "ALPHA")
      |> press(input(id), "Enter")
      |> assert(value(input(id), ""))
      |> assert_state(id, values: ["alpha"])
      # Enter in the empty input submits the form, like in a text input.
      |> press(input(id), "Enter")
      |> assert(contain_text(by_css("#last-submit"), "alpha"))
      |> check_js("document.getElementById('last-submit').textContent", fn json ->
        assert Phoenix.json_library().decode!(json)["combobox"]["keywords"] == ["alpha"]
      end)
    end
  end

  describe "server patches" do
    test "keep an open popup, its query, focus and active option", %{session: session} do
      id = "combobox_country"

      session
      |> visit_fixture()
      |> open(id)
      |> press_sequentially(search(id), "land")
      |> press(search(id), "ArrowDown")
      |> assert(attribute(option(id, "nl"), "data-active", ""))
      |> run_js("document.getElementById('server-patch-button').click()")
      |> assert(contain_text(by_css("#patches"), "Patches: 1"))
      |> assert_open(id)
      |> assert_focus(search(id))
      |> assert(value(search(id), "land"))
      |> assert(attribute(option(id, "nl"), "data-active", ""))
      |> refute_has(option(id, "at"))
      |> assert(attribute(search(id), "aria-activedescendant", "#{id}-option-5"))
      # The patch after a selection in a multiple combobox leaves one badge and input per value.
      |> click(by_css("h1"))
      |> open("combobox_tags")
      |> click(option("combobox_tags", "Ecto"))
      |> click(option("combobox_tags", "Elixir"))
      |> run_js("document.getElementById('server-patch-button').click()")
      |> click(option("combobox_tags", "Ecto"))
      |> assert(contain_text(by_css("#patches"), "Patches: 2"))
      |> assert_open("combobox_tags")
      |> assert_state("combobox_tags", values: ["Elixir"], badges: [["Elixir", "Elixir", true]], selected: ["Elixir"])
      |> click(option("combobox_tags", "Tailwind"))
      |> assert(contain_text(by_css("#changes"), "Changes: 4"))
      |> assert_state("combobox_tags",
        values: ["Elixir", "Tailwind"],
        badges: [["Elixir", "Elixir", true], ["Tailwind", "Tailwind", true]]
      )
    end

    test "show the value the server rendered when it overrules the selection", %{session: session} do
      id = "combobox_restricted"

      session
      |> visit_fixture()
      # The server renders a value different from the chosen one and from the one it had.
      |> open(id)
      |> click(option(id, "other"))
      |> assert(contain_text(by_css("#changes"), "Changes: 1"))
      |> assert_state(id, anchor: "allowed", label: "Allowed", selected: ["allowed"])
      |> open("combobox_restricted_tags")
      |> click(option("combobox_restricted_tags", "other"))
      |> assert(contain_text(by_css("#changes"), "Changes: 2"))
      |> assert_state("combobox_restricted_tags",
        values: ["allowed"],
        badges: [["allowed", "Allowed", true]],
        selected: ["allowed"]
      )
    end

    # When the server keeps the value it had, its patch does not touch the field, so the admin's choice stays in the
    # browser, as it does in a native select. The moduledoc says so.
    test "keep the chosen value when the server renders the value it had, like a native select", %{session: session} do
      session
      |> visit_fixture()
      |> select_option(by_label("Native restricted"), "Allowed")
      |> assert(contain_text(by_css("#changes"), "Changes: 1"))
      |> select_option(by_label("Native restricted"), "Rejected")
      |> assert(contain_text(by_css("#changes"), "Changes: 2"))
      |> last_change(&assert(&1["combobox"]["native_restricted"] == "rejected"))
      |> check_js("document.getElementById('native-restricted').value", &assert(&1 == "rejected"))
      |> open("combobox_restricted")
      |> click(option("combobox_restricted", "allowed"))
      |> assert(contain_text(by_css("#changes"), "Changes: 3"))
      |> open("combobox_restricted")
      |> click(option("combobox_restricted", "rejected"))
      |> assert(contain_text(by_css("#changes"), "Changes: 4"))
      |> assert_state("combobox_restricted", anchor: "rejected", label: "Rejected")
    end

    @tag Playwright.Test.use(viewport: %{width: 1280, height: 520})
    test "keep the scroll position of the listbox", %{session: session} do
      id = "combobox_long_tags"
      listbox = "document.getElementById('#{id}-listbox')"

      session
      |> visit_fixture()
      |> open(id)
      # The viewport is so short that the room next to the control limits the popup, not its class.
      |> check_js("parseFloat(document.getElementById('#{id}-popup').style.maxHeight)", &assert(&1 < 320))
      # Scrolled to the end, where measuring a taller popup would clamp the scroll position.
      |> check_js("#{listbox}.scrollTop = #{listbox}.scrollHeight; #{listbox}.scrollTop", fn bottom ->
        assert bottom > 0
        Process.put(:bottom, bottom)
      end)
      |> click(option(id, "item-30"))
      |> assert_state(id, values: ["item-30"])
      |> assert(contain_text(by_css("#changes"), "Changes: 1"))
      |> check_js("#{listbox}.scrollTop", &assert(&1 == Process.get(:bottom)))
      |> run_js("document.getElementById('server-patch-button').click()")
      |> assert(contain_text(by_css("#patches"), "Patches: 1"))
      |> check_js("#{listbox}.scrollTop", &assert(&1 == Process.get(:bottom)))
      # Scrolling the page moves the popup, not the options.
      |> run_js("#{listbox}.scrollTop = 150")
      |> run_js("window.scrollBy(0, 10)")
      |> run_js("new Promise((resolve) => requestAnimationFrame(() => resolve()))")
      |> check_js("#{listbox}.scrollTop", &assert(&1 == 150))
    end
  end

  # The comboboxes of `#reset-form` have values the server renders the same whatever the form sends.
  describe "form reset" do
    test "restores the selection the server rendered and sends it with phx-change", %{session: session} do
      session
      |> visit_fixture()
      |> open("reset-choice")
      |> click(option("reset-choice", "c"))
      |> assert_state("reset-choice", anchor: "c", label: "Option C", selected: ["c"])
      |> open("reset-tags")
      |> click(option("reset-tags", "a"))
      |> click(option("reset-tags", "b"))
      |> click(by_css("h1"))
      |> assert_state("reset-tags", values: ["c", "b"], selected: ["b", "c"])
      # A combobox outside the form that belongs to it through the `form` attribute.
      |> open("reset-outside")
      |> click(option("reset-outside", "b"))
      |> click(by_css("h1"))
      |> assert_state("reset-outside", values: [], placeholder: true)
      |> press_sequentially(input("reset-keywords"), "beta")
      |> press(input("reset-keywords"), "Enter")
      |> assert_state("reset-keywords", values: ~w(alpha beta))
      |> assert(contain_text(by_css("#changes"), "Changes: 5"))
      |> click(by_css("#reset-button"))
      |> assert_state("reset-choice", anchor: "b", label: "Option B", placeholder: false, selected: ["b"])
      |> assert_has(by_css("#reset-choice [data-part=clear]:not([hidden])"))
      |> assert_state("reset-tags",
        anchor: "",
        values: ["a", "c"],
        badges: [["a", "Option A", true], ["c", "Option C", true]],
        placeholder: false,
        selected: ["a", "c"]
      )
      |> assert_state("reset-outside", values: ["b"], badges: [["b", "Option B", true]], selected: ["b"])
      |> assert_state("reset-keywords", values: ["alpha"], badges: [["alpha", "alpha", true]])
      |> assert(value(input("reset-keywords"), ""))
      # LiveView sends the form's phx-change with the reset values one frame after the reset, and the reset fields
      # count as unused again, like native inputs.
      |> assert(contain_text(by_css("#changes"), "Changes: 6"))
      |> last_change(fn params ->
        assert params["reset"] == %{
                 "choice" => "b",
                 "tags" => ["a", "c"],
                 "outside" => ["b"],
                 "keywords" => ["alpha"],
                 "_unused_choice" => "",
                 "_unused_tags" => "",
                 "_unused_outside" => "",
                 "_unused_keywords" => ""
               }
      end)
    end

    test "closes an open popup and clears its query", %{session: session} do
      session
      |> visit_fixture()
      |> open("reset-choice")
      |> click(option("reset-choice", "a"))
      |> assert_state("reset-choice", anchor: "a", label: "Option A")
      |> open("reset-choice")
      |> press_sequentially(search("reset-choice"), "C")
      |> assert(count(shown_options("reset-choice"), 1))
      |> run_js("document.getElementById('reset-form').reset()")
      |> assert_closed("reset-choice")
      |> assert_state("reset-choice", anchor: "b", label: "Option B", selected: ["b"])
      |> assert(contain_text(by_css("#changes"), "Changes: 2"))
      |> last_change(&assert(&1["reset"]["choice"] == "b"))
      |> open("reset-choice")
      |> assert(value(search("reset-choice"), ""))
      |> assert(count(shown_options("reset-choice"), 3))
      # A tags input closes its popup and empties its input.
      |> press_sequentially(input("reset-keywords"), "Op")
      |> assert(attribute(input("reset-keywords"), "aria-expanded", "true"))
      |> run_js("document.getElementById('reset-form').reset()")
      |> assert(attribute(input("reset-keywords"), "aria-expanded", "false"))
      |> assert(value(input("reset-keywords"), ""))
      |> assert_state("reset-keywords", values: ["alpha"])
    end
  end

  describe "server search" do
    test "shows a spinner in the search input without resizing it", %{session: session} do
      id = "combobox_person"

      session
      |> visit_fixture()
      |> open(id)
      # Records `[whether the spinner is visible, width of the search input]` whenever the loading state changes.
      |> run_js("""
      ((root) => {
        window.searchStates = []
        const spinner = root.querySelector('[data-part=search-loading]')
        const search = document.getElementById('#{id}-search')
        const record = () => {
          const state = [getComputedStyle(spinner).visibility === 'visible', search.offsetWidth]
          if (JSON.stringify(window.searchStates.at(-1)) !== JSON.stringify(state)) window.searchStates.push(state)
        }
        record()
        new MutationObserver(record).observe(root, { attributes: true, attributeFilter: ['data-loading'] })
      })(document.getElementById('#{id}'))
      """)
      |> press_sequentially(search(id), "ada")
      |> assert(contain_text(by_css("#people-query"), "ada"))
      |> assert(count(shown_options(id), 1))
      |> check_js("window.searchStates", fn states ->
        assert [[false, width], [true, width], [false, width]] = states
      end)
    end

    test "searches on the server and keeps the label of a selected option that the search filtered out",
         %{session: session} do
      id = "combobox_person"

      session
      |> visit_fixture()
      |> open(id)
      |> press_sequentially(search(id), "rené")
      |> assert(contain_text(by_css("#people-query"), "rené"))
      |> assert(count(shown_options(id), 1))
      |> assert(attribute(option(id, "rené"), "data-active", ""))
      |> press(search(id), "Enter")
      |> assert_state(id, anchor: "rené", label: "René")
      |> assert(contain_text(by_css("#changes"), "Changes: 1"))
      # Closing pushed the empty query.
      |> assert(text(by_css("#people-query"), ""))
      |> open(id)
      |> press_sequentially(search(id), "ada")
      |> assert(contain_text(by_css("#people-query"), "ada"))
      |> refute_has(option(id, "rené"))
      |> assert_state(id, anchor: "rené", label: "René")
      |> press(search(id), "Escape")
      # Multiple: badges keep the labels of options from earlier searches.
      |> open("combobox_people")
      |> press_sequentially(search("combobox_people"), "guido")
      |> assert(contain_text(by_css("#people-query"), "guido"))
      |> click(option("combobox_people", "guido"))
      |> press_sequentially(search("combobox_people"), "x")
      |> assert(contain_text(by_css("#people-query"), "guidox"))
      |> select_text(search("combobox_people"))
      |> press_sequentially(search("combobox_people"), "linus")
      |> assert(contain_text(by_css("#people-query"), "linus"))
      |> click(option("combobox_people", "linus"))
      |> assert_state("combobox_people",
        values: ["guido", "linus"],
        badges: [["guido", "Guido", true], ["linus", "Linus", true]]
      )
      |> assert(contain_text(by_css("#changes"), "Changes: 3"))
      |> assert_state(id, anchor: "rené", label: "René")
    end

    test "pushes the search to phx-target and shows the loading state while it is pending", %{session: session} do
      id = "component-person"

      session
      |> visit_fixture()
      |> open(id)
      |> record_popup_states(id)
      |> press_sequentially(search(id), "slow")
      |> assert_has(by_css("##{id}[data-loading] ##{id}-listbox[aria-busy]"))
      |> assert(contain_text(by_css("#component-query"), "slow"))
      |> refute_has(by_css("##{id}[data-loading]"))
      |> refute_has(by_css("##{id}-listbox[aria-busy]"))
      |> assert_status(id, "No options found")
      # While the server searched, the options of the last result stayed, so the popup announced that it is loading
      # without showing its loading state.
      |> check_js("window.popupStates", fn states ->
        assert ["Loading...", false, false] in states
        assert List.last(states) == ["No options found", false, true]
      end)
      |> select_text(search(id))
      |> press_sequentially(search(id), "gu")
      |> assert(contain_text(by_css("#component-query"), "gu"))
      |> assert(count(shown_options(id), 1))
      |> click(option(id, "guido"))
      |> assert(contain_text(by_css("#component-value"), "guido"))
      |> assert_state(id, anchor: "guido", label: "Guido")
      # The LiveView itself got no search and no change.
      |> assert(text(by_css("#search-events"), "0"))
      |> assert(contain_text(by_css("#changes"), "Changes: 0"))
    end
  end

  describe "popup" do
    test "closes on Escape without closing a surrounding dialog or Backpex modal", %{session: session} do
      session
      |> visit_fixture()
      |> click(by_css("#open-dialog"))
      |> assert_has(by_css("#combobox-dialog[open]"))
      |> open("combobox_dialog_choice")
      |> click(option("combobox_dialog_choice", "ch"))
      |> assert_state("combobox_dialog_choice", anchor: "ch", label: "Switzerland")
      |> assert_has(by_css("#combobox-dialog[open]"))
      |> press(trigger("combobox_dialog_choice"), "Enter")
      |> assert_open("combobox_dialog_choice")
      |> press(search("combobox_dialog_choice"), "Escape")
      |> assert_closed("combobox_dialog_choice")
      |> assert_has(by_css("#combobox-dialog[open]"))
      |> press(trigger("combobox_dialog_choice"), "Escape")
      |> refute_has(by_css("#combobox-dialog[open]"))
      |> click(by_css("#open-modal"))
      |> assert_has(by_css("#backpex-modal"))
      |> open("modal-choice")
      |> press(search("modal-choice"), "Escape")
      |> assert_closed("modal-choice")
      |> assert_has(by_css("#backpex-modal"))
      |> press(trigger("modal-choice"), "Escape")
      |> refute_has(by_css("#backpex-modal"))
    end

    test "closes on a click outside and when focus leaves", %{session: session} do
      session
      |> visit_fixture()
      |> open("combobox_country")
      |> click(by_css("h1"))
      |> assert_closed("combobox_country")
      |> open("combobox_country")
      |> open("combobox_fruit")
      |> assert_closed("combobox_country")
      |> run_js("document.getElementById('standalone-trigger').focus()")
      |> assert_closed("combobox_fruit")
    end

    test "opens above a control near the bottom of the viewport", %{session: session} do
      id = "combobox_bottom_choice"

      session
      |> visit_fixture()
      |> run_js("document.getElementById('#{id}').scrollIntoView({ block: 'end' })")
      |> run_js("document.getElementById('#{id}-trigger').click()")
      |> assert_open(id)
      |> assert_has(by_css("##{id}-popup[data-placement=top]"))
      |> check_js(
        """
        (() => {
          const control = document.querySelector('##{id} [data-part=control]').getBoundingClientRect()
          const popup = document.getElementById('#{id}-popup').getBoundingClientRect()
          return [popup.top >= 0, popup.bottom <= control.top, popup.width >= control.width - 1]
        })()
        """,
        &assert(&1 == [true, true, true])
      )
    end

    test "fades and scales in from the side of the control it opens on", %{session: session} do
      bottom = "combobox_bottom_choice"

      # `[transition properties, vertical transform origin relative to the popup's height]`
      motion = fn id ->
        """
        (() => {
          const popup = document.getElementById('#{id}-popup')
          const style = getComputedStyle(popup)
          const originY = parseFloat(style.transformOrigin.split(' ')[1])
          return [style.transitionProperty, Math.round(originY / popup.offsetHeight)]
        })()
        """
      end

      # The opening transition runs right after the click, before `assert_open` waits for it to finish.
      opening = """
      new Promise((resolve) => {
        const popup = document.getElementById('combobox_country-popup')
        document.getElementById('combobox_country-trigger').click()
        requestAnimationFrame(() => resolve(popup.getAnimations().map((animation) => animation.transitionProperty).sort()))
      })
      """

      session
      |> visit_fixture()
      |> check_js(opening, &assert(&1 == ["opacity", "scale"]))
      |> assert_open("combobox_country")
      |> check_js(motion.("combobox_country"), &assert(&1 == ["opacity, scale, display, overlay", 0]))
      |> click(by_css("h1"))
      |> assert_closed("combobox_country")
      |> run_js("document.getElementById('#{bottom}').scrollIntoView({ block: 'end' })")
      |> run_js("document.getElementById('#{bottom}-trigger').click()")
      |> assert_open(bottom)
      |> assert_has(by_css("##{bottom}-popup[data-placement=top]"))
      |> check_js(motion.(bottom), &assert(&1 == ["opacity, scale, display, overlay", 1]))
    end

    test "stays next to the control while it fades out after a patch", %{session: session} do
      id = "combobox_country"

      # `[still fading out, side it shrinks towards, popup touches the control below it, popup starts at its left edge]`
      # Without the `overlay` property (Safari) a closing popover leaves the top layer right away, so the popup closes
      # without fading out.
      geometry = """
      (() => {
        if (!CSS.supports('overlay', 'auto')) return 'no fade-out'
        const control = document.querySelector('##{id} [data-part=control]').getBoundingClientRect()
        const popup = document.getElementById('#{id}-popup')
        const rect = popup.getBoundingClientRect()
        return [
          !popup.matches(':popover-open') && getComputedStyle(popup).display !== 'none',
          popup.dataset.placement,
          Math.abs(rect.top - control.bottom - 4) < 1,
          Math.abs(rect.left - control.left) < 1
        ]
      })()
      """

      session
      |> visit_fixture()
      # A long fade-out outlasts the patch that answers the change.
      |> run_js("""
      const style = document.createElement('style')
      style.textContent = '##{id}-popup:not(:popover-open) { transition-duration: 5s !important }'
      document.head.append(style)
      """)
      |> open(id)
      |> click(option(id, "ch"))
      |> assert(contain_text(by_css("#changes"), "Changes: 1"))
      |> check_js(geometry, &assert(&1 in [[true, "bottom", true, true], "no fade-out"]))
    end

    test "follows the control when the layout shifts without a scroll or resize", %{session: session} do
      id = "combobox_country"

      # `[top of the control, popup touches the control below or above it, popup starts at its left edge]`
      geometry = """
      (() => {
        const control = document.querySelector('##{id} [data-part=control]').getBoundingClientRect()
        const popup = document.getElementById('#{id}-popup').getBoundingClientRect()
        const below = Math.abs(popup.top - control.bottom - 4) < 1
        const above = Math.abs(control.top - popup.bottom - 4) < 1
        return [Math.round(control.top), below || above, Math.abs(popup.left - control.left) < 1]
      })()
      """

      session
      |> visit_fixture()
      |> open(id)
      |> poll_js("#{geometry}[1]", &assert/1)
      |> check_js(geometry, fn [top, true, true] -> send(self(), {:control_top, top}) end)
      |> run_js("""
      document.getElementById('combobox-form').insertAdjacentHTML('beforebegin', '<div id="shift" style="height: 120px"></div>')
      """)
      |> assert_has(by_css("#shift"))
      |> poll_js("#{geometry}[1]", &assert/1)
      |> check_js(geometry, fn [top, true, true] ->
        assert_received {:control_top, top_before}
        assert top >= top_before + 120
      end)
    end

    test "keeps the height of a native input of its size with and without a value", %{session: session} do
      heights = """
      ['xs', 'sm', 'md', 'lg', 'xl'].map((size) => {
        const input = document.createElement('input')
        input.className = `input input-${size}`
        document.body.append(input)
        const native = input.getBoundingClientRect().height
        input.remove()
        return [size, document.querySelector(`#size-${size} [data-part=control]`).getBoundingClientRect().height, native]
      })
      """

      with_value =
        session
        |> visit_fixture()
        |> check_js(heights, fn result ->
          for [size, height, native] <- result, do: assert({size, height} == {size, native})
        end)

      ~w(xs sm md lg xl)
      |> Enum.reduce(with_value, &click(&2, by_css("#size-#{&1} [data-part=clear]")))
      |> assert_state("size-xl", placeholder: true)
      |> check_js(heights, fn result ->
        for [size, height, native] <- result, do: assert({size, height} == {size, native})
      end)
    end

    test "is as wide as its longest label up to its maximum width, but never narrower than the control", %{
      session: session
    } do
      # `[width of the popup, width of the control, whether the options fit the popup without scrolling sideways]`
      widths = fn id ->
        """
        (() => {
          const root = document.getElementById('#{id}')
          const listbox = document.getElementById('#{id}-listbox')
          const width = (element) => Math.round(element.getBoundingClientRect().width)
          return [
            width(document.getElementById('#{id}-popup')),
            width(root.querySelector('[data-part=control]')),
            listbox.scrollWidth <= listbox.clientWidth
          ]
        })()
        """
      end

      session
      |> visit_fixture()
      # The long labels wrap at the default maximum width `max-w-sm`.
      |> open("long-labels")
      |> check_js(widths.("long-labels"), &assert(&1 == [384, 224, true]))
      |> press(search("long-labels"), "Escape")
      # `popup_class` replaces it, here with `max-w-xl`, which the longest label doesn't fill.
      |> open("long-labels-wide")
      |> check_js(widths.("long-labels-wide"), fn [popup, control, fits] ->
        assert popup > 384 and popup <= 576
        assert control == 224
        assert fits
      end)
      |> press(trigger("long-labels-wide"), "Escape")
      # A control wider than the maximum width keeps a popup of its own width.
      |> open("combobox_country")
      |> check_js(widths.("combobox_country"), fn [popup, control, fits] ->
        assert control > 384
        assert popup == control
        assert fits
      end)
    end

    test "keeps its width while a search changes the options", %{session: session} do
      id = "long-labels"
      width = "Math.round(document.getElementById('#{id}-popup').getBoundingClientRect().width)"

      session
      |> visit_fixture()
      |> open(id)
      |> check_js(width, &assert(&1 == 384))
      |> press_sequentially(search(id), "short")
      |> assert(count(shown_options(id), 1))
      |> check_js(width, &assert(&1 == 384))
      |> press_sequentially(search(id), "xyz")
      |> assert_has(by_css("##{id}-popup [data-part=empty]"))
      |> check_js(width, &assert(&1 == 384))
    end

    @tag Playwright.Test.use(viewport: %{width: 360, height: 640})
    test "fits a mobile viewport", %{session: session} do
      id = "combobox_tags"

      session
      |> visit_fixture()
      |> open(id)
      |> check_js(
        """
        (() => {
          const popup = document.getElementById('#{id}-popup').getBoundingClientRect()
          return [popup.left >= 0, popup.right <= document.documentElement.clientWidth, popup.bottom <= window.innerHeight]
        })()
        """,
        &assert(&1 == [true, true, true])
      )
      |> click(option(id, "LiveView"))
      |> assert_state(id, values: ["LiveView"])
      |> press(trigger(id), "Escape")
      # Also a popup whose classes allow more than the viewport is wide.
      |> open("long-labels-wide")
      |> check_js(
        """
        (() => {
          const popup = document.getElementById('long-labels-wide-popup').getBoundingClientRect()
          return [popup.left >= 0, popup.right <= document.documentElement.clientWidth]
        })()
        """,
        &assert(&1 == [true, true])
      )
      |> check_js("document.documentElement.scrollWidth <= document.documentElement.clientWidth", &assert/1)
    end

    test "leaves nothing behind when the page is left while it is open", %{session: session} do
      session
      |> visit_fixture()
      # A function: Playwright would call the value of a script whose last statement assigns one.
      |> run_js("""
      () => {
        window.comboboxErrors = []
        window.addEventListener('error', (event) => window.comboboxErrors.push(event.message))
        const consoleError = console.error
        console.error = (...args) => { window.comboboxErrors.push(args.join(' ')); consoleError(...args) }
      }
      """)
      |> open("combobox_person")
      |> press_sequentially(search("combobox_person"), "a")
      |> run_js(~s|document.querySelector('a[href="/admin/posts"]').click()|)
      |> assert(page_path("/admin/posts"))
      |> run_js("""
      document.dispatchEvent(new Event('scroll'))
      window.dispatchEvent(new Event('resize'))
      document.body.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true }))
      new Promise((resolve) => setTimeout(resolve, 300))
      """)
      |> check_js("[window.comboboxErrors, document.querySelectorAll(':popover-open').length]", fn result ->
        assert result == [[], 0]
      end)
    end
  end
end
