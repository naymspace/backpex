defmodule Backpex.HTML.ComboboxTest do
  use ExUnit.Case, async: true

  import Phoenix.Component, only: [sigil_H: 2, to_form: 2]
  import Phoenix.LiveViewTest

  alias Backpex.HTML.Combobox

  # The shared behaviour is tested with `combobox/1`, what differs with each component.
  defp render_combobox(assigns), do: render_with(&Combobox.combobox/1, assigns)
  defp render_select(assigns), do: render_with(&Combobox.select/1, assigns)
  defp render_tags(assigns), do: render_with(&Combobox.tags_input/1, assigns)

  defp render_with(component, assigns) do
    assigns = if assigns[:field], do: assigns, else: Keyword.merge([id: "choice", name: "choice"], assigns)

    component
    |> render_component(assigns)
    |> LazyHTML.from_fragment()
  end

  defp render_template(fun) do
    fun |> render_component(%{}) |> LazyHTML.from_fragment()
  end

  defp attribute(doc, selector, name), do: doc |> LazyHTML.query(selector) |> LazyHTML.attribute(name)

  defp texts(doc, selector) do
    doc |> LazyHTML.query(selector) |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
  end

  defp count(doc, selector), do: doc |> LazyHTML.query(selector) |> Enum.count()

  # The options as `{id, value, label, aria-disabled}`.
  defp options(doc) do
    doc
    |> LazyHTML.query("[data-part=option]")
    |> Enum.map(fn option ->
      [id] = LazyHTML.attribute(option, "id")
      [value] = LazyHTML.attribute(option, "data-value")
      [label] = LazyHTML.attribute(option, "data-label")
      {id, value, label, LazyHTML.attribute(option, "aria-disabled") == ["true"]}
    end)
  end

  # Serializes the successful controls in DOM order, as a browser submits them.
  defp submitted_params(doc) do
    doc
    |> LazyHTML.query("input[name]:not([disabled])")
    |> Enum.map(fn input ->
      [name] = LazyHTML.attribute(input, "name")
      [value] = LazyHTML.attribute(input, "value")
      {name, value}
    end)
    |> URI.encode_query()
    |> Plug.Conn.Query.decode()
  end

  describe "options" do
    test "accepts every format of options_for_select/2 and numbers the options across groups" do
      doc =
        render_combobox(
          options: [
            "Plain",
            :atom,
            42,
            {"Tuple", :tuple},
            [key: "Keyword", value: "keyword", disabled: true],
            %{label: "Map", value: 7},
            :hr,
            {:hr, nil},
            {"Group", [{"In group", "in_group"}, "Bare"]},
            {"Map group", %{"Mapped" => "mapped"}}
          ]
        )

      assert options(doc) == [
               {"choice-option-0", "Plain", "Plain", false},
               {"choice-option-1", "atom", "atom", false},
               {"choice-option-2", "42", "42", false},
               {"choice-option-3", "tuple", "Tuple", false},
               {"choice-option-4", "keyword", "Keyword", true},
               {"choice-option-5", "7", "Map", false},
               {"choice-option-6", "in_group", "In group", false},
               {"choice-option-7", "Bare", "Bare", false},
               {"choice-option-8", "mapped", "Mapped", false}
             ]

      assert texts(doc, "[data-part=group-label]") == ["Group", "Map group"]
      assert attribute(doc, "[data-part=group]", "role") == ["group", "group"]
      assert attribute(doc, "[data-part=group]", "aria-labelledby") == ["choice-group-0-label", "choice-group-1-label"]
      assert attribute(doc, "#choice-group-1-label", "data-part") == ["group-label"]
      assert texts(doc, "[aria-labelledby=choice-group-0-label] [data-part=option]") == ["In group", "Bare"]
      # A disabled option is marked as disabled by the server, so the hook can tell it from one disabled by `max`.
      assert attribute(doc, "[data-part=option][data-disabled]", "data-value") == ["keyword"]
    end

    test "puts the options of a group inside a group into the outer group" do
      doc = render_combobox(options: [{"Outer", [{"Inner", [{"Nested", "nested"}]}, {"Direct", "direct"}]}])

      assert texts(doc, "[data-part=group-label]") == ["Outer"]
      assert texts(doc, "[aria-labelledby=choice-group-0-label] [data-part=option]") == ["Nested", "Direct"]
    end

    test "accepts a keyword list of label and value, like a native select" do
      doc = render_combobox(options: [Admin: "admin", User: "user"], value: "user")

      assert options(doc) == [{"choice-option-0", "admin", "Admin", false}, {"choice-option-1", "user", "User", false}]
      assert texts(doc, "[data-part=value-label]") == ["User"]
    end

    test "raises on an option it does not understand" do
      assert_raise ArgumentError, ~r/expected a :key or :label/, fn -> render_combobox(options: [%{value: "x"}]) end
      assert_raise ArgumentError, ~r/invalid combobox option/, fn -> render_combobox(options: [{"a", "b", "c"}]) end
    end

    test "raises on an option with an empty value, which means that nothing is selected" do
      empty_options = [
        {"All", ""},
        {"None", nil},
        [key: "None", value: nil],
        %{label: "None", value: ""},
        "",
        nil,
        {"Group", [{"None", ""}]}
      ]

      for option <- empty_options do
        assert_raise ArgumentError, ~r/has an empty value.*`placeholder` with `clearable`/s, fn ->
          render_combobox(options: [{"A", "a"}, option])
        end
      end

      assert_raise ArgumentError, ~r/\{"None", nil\} has an empty value/, fn ->
        render_combobox(options: [{"A", "a"}], selected_options: [{"None", nil}])
      end
    end

    test "passes the normalized option with its extra keys to the option slot" do
      assigns = %{users: [%{label: "Ada", value: 1, email: "ada@example.com"}]}

      doc =
        render_template(fn _assigns ->
          assigns = assigns

          ~H"""
          <Combobox.combobox id="user" name="user" options={@users}>
            <:option :let={user}>
              <span data-option-label>{user.label}</span>
              <span data-option-email>{user.email} {user.value} {user.disabled}</span>
            </:option>
          </Combobox.combobox>
          """
        end)

      assert texts(doc, "[data-option-label]") == ["Ada"]
      assert texts(doc, "[data-option-email]") == ["ada@example.com 1 false"]
    end
  end

  describe "selection" do
    test "a single combobox renders the selected label, state and form value" do
      doc = render_combobox(options: [{"One", 1}, {"Two", 2}], value: 2, clearable: true)

      assert attribute(doc, "[data-part=option]", "aria-selected") == ["false", "true"]
      assert texts(doc, "[data-part=value-label]") == ["Two"]
      assert attribute(doc, "[data-part=value-label]", "hidden") == []
      assert attribute(doc, "[data-part=placeholder]", "hidden") == [""]
      assert attribute(doc, "[data-part=clear]", "hidden") == []
      assert submitted_params(doc) == %{"choice" => "2"}
      # The hook restores this selection on a form reset.
      assert attribute(doc, "#choice", "data-default-value") == [~s(["2"])]

      # Values are compared as strings, so a list value uses its first element.
      assert render_combobox(options: [{"One", 1}], value: ["1"]) |> texts("[data-part=value-label]") == ["One"]
    end

    test "a single combobox without a value shows the placeholder and submits an empty string" do
      doc = render_combobox(options: [{"One", "1"}], value: nil, clearable: true)

      assert attribute(doc, "[data-part=placeholder]", "hidden") == []
      assert texts(doc, "[data-part=placeholder]") == ["Select an option..."]
      assert attribute(doc, "[data-part=value-label]", "hidden") == [""]
      assert attribute(doc, "[data-part=clear]", "hidden") == [""]
      assert submitted_params(doc) == %{"choice" => ""}
      assert attribute(doc, "#choice", "data-default-value") == ["[]"]
    end

    test "the anchor input is a hidden text input, so LiveView tracks whether it was used" do
      doc = render_combobox(options: ["a"], value: "a")

      [anchor] = LazyHTML.query(doc, "[data-part=inputs] [data-part=anchor]") |> Enum.to_list()
      assert LazyHTML.attribute(anchor, "type") == ["text"]
      assert LazyHTML.attribute(anchor, "hidden") == [""]
      assert LazyHTML.attribute(anchor, "tabindex") == ["-1"]
      assert LazyHTML.attribute(anchor, "aria-hidden") == ["true"]
      assert LazyHTML.attribute(anchor, "autocomplete") == ["off"]
      assert count(doc, "input[type=hidden]") == 0
    end

    test "a multiple combobox renders badges and one hidden input per value after an empty anchor" do
      doc =
        render_combobox(
          options: [{"Elixir", "ex"}, {"Erlang", "erl"}, {"Gleam", "gleam"}],
          value: ["erl", :ex, "erl", ""],
          multiple: true,
          max: 3
        )

      assert attribute(doc, "#choice", "data-multiple") == [""]
      assert attribute(doc, "[data-part=listbox]", "aria-multiselectable") == ["true"]
      assert attribute(doc, "[data-part=option]", "aria-selected") == ["true", "true", "false"]
      assert attribute(doc, "[data-part=value] [data-part=badge]", "data-value") == ["erl", "ex"]
      assert texts(doc, "[data-part=value] [data-part=badge-label]") == ["Erlang", "Elixir"]
      assert count(doc, "[data-part=value] [data-part=badge-remove]") == 2
      # The remove control is a mouse shortcut: hidden from assistive technology and not focusable.
      assert attribute(doc, "[data-part=badge-remove]", "aria-hidden") == ["true", "true"]
      assert attribute(doc, "[data-part=badge-remove]", "tabindex") == []
      # Plain elements without LiveView ids, so a patch never skips a badge the hook removed.
      assert attribute(doc, "[data-part=value] [data-phx-id], [data-part=value][data-phx-id]", "data-phx-id") == []
      assert count(doc, "[data-part=value-label]") == 0

      assert attribute(doc, "[data-part=inputs] input", "name") == ["choice", "choice[]", "choice[]"]
      assert submitted_params(doc) == %{"choice" => ["erl", "ex"]}
      assert attribute(doc, "#choice", "data-default-value") == [~s(["erl","ex"])]
      assert submitted_params(render_combobox(options: ["a"], value: [], multiple: true)) == %{"choice" => ""}
    end

    test "the badge template has the markup of a rendered badge" do
      doc = render_combobox(options: [{"Elixir", "ex"}], value: ["ex"], multiple: true)

      [template] = doc |> LazyHTML.query("template[data-part=badge-template]") |> Enum.to_list()
      [_template, content] = Regex.run(~r{^<template[^>]*>(.*)</template>$}s, LazyHTML.to_html(template))
      template_badge = content |> LazyHTML.from_fragment() |> LazyHTML.query("[data-part=badge]")
      rendered_badge = LazyHTML.query(doc, "[data-part=value] [data-part=badge]")

      assert LazyHTML.attribute(template_badge, "class") == LazyHTML.attribute(rendered_badge, "class")
      assert count(template_badge, "[data-part=badge-label]") == 1
      assert count(template_badge, "[data-part=badge-remove]") == 1
    end

    test "disables the unselected options once max values are selected" do
      doc = render_combobox(options: ~w(a b c), value: ~w(a b), multiple: true, max: 2)

      assert attribute(doc, "#choice", "data-max") == ["2"]
      assert options(doc) |> Enum.map(&elem(&1, 3)) == [false, false, true]
      refute attribute(doc, "[data-part=option][data-value=c]", "data-disabled") == [""]
    end

    test "labels selected values from selected_options, then options, then the value itself" do
      doc =
        render_combobox(
          options: [{"Listed", "listed"}, {"Old label", "both"}],
          selected_options: [{"Searched", "searched"}, {"New label", "both"}],
          value: ~w(searched listed both unknown),
          multiple: true
        )

      assert texts(doc, "[data-part=value] [data-part=badge-label]") == ["Searched", "Listed", "New label", "unknown"]
      # selected_options only label the selection; they are not rendered as options.
      assert attribute(doc, "[data-part=option]", "data-value") == ~w(listed both)
    end
  end

  describe "form field" do
    defp field(params, errors) do
      form = to_form(params, as: :item, errors: errors, action: :validate)
      form[:country]
    end

    test "takes id, name and value from the field and shows its errors once it was used" do
      used = field(%{"country" => "de"}, country: {"is invalid", []})
      doc = render_combobox(field: used, label: "Country", options: [{"Germany", "de"}])

      assert attribute(doc, "[data-part=root]", "id") == ["item_country"]
      assert attribute(doc, "[data-part=anchor]", "name") == ["item[country]"]
      assert texts(doc, "[data-part=value-label]") == ["Germany"]
      assert texts(doc, "#item_country-errors") == ["is invalid"]
      assert attribute(doc, "#item_country-trigger", "aria-invalid") == ["true"]
      assert attribute(doc, "#item_country-trigger", "aria-describedby") == ["item_country-errors"]
      assert attribute(doc, "[data-part=control]", "class") |> hd() =~ "input-error"

      unused = field(%{"country" => "", "_unused_country" => ""}, country: {"can't be blank", []})
      doc = render_combobox(field: unused, options: [{"Germany", "de"}])

      assert count(doc, "#item_country-errors") == 0
      assert attribute(doc, "#item_country-trigger", "aria-invalid") == []
      refute attribute(doc, "[data-part=control]", "class") |> hd() =~ "input-error"
    end

    test "translates errors, hides them on request and lets an explicit id, name and value win" do
      used = field(%{"country" => "de"}, country: {"is invalid", []})

      doc =
        render_combobox(
          id: "custom",
          name: "custom_name",
          value: "at",
          field: used,
          options: [{"Germany", "de"}, {"Austria", "at"}],
          translate_error_fun: fn {msg, _opts} -> {"translated " <> msg, []} end
        )

      assert attribute(doc, "[data-part=root]", "id") == ["custom"]
      assert attribute(doc, "[data-part=anchor]", "name") == ["custom_name"]
      assert texts(doc, "[data-part=value-label]") == ["Austria"]
      assert texts(doc, "#custom-errors") == ["translated is invalid"]

      doc = render_combobox(id: "choice", field: used, options: [], hide_errors: true, error_class: "my-error")
      assert count(doc, "#choice-errors") == 0
      assert attribute(doc, "#choice-trigger", "aria-describedby") == []
      assert attribute(doc, "[data-part=control]", "class") |> hd() =~ "my-error"
    end

    test "requires an id without a field" do
      assert_raise ArgumentError, ~r/requires an id/, fn ->
        render_component(&Combobox.combobox/1, name: "x", options: [])
      end
    end
  end

  describe "disabled and readonly" do
    test "render the selection without the hook, the popup or remove controls" do
      for {state, submitted} <- [disabled: %{}, readonly: %{"choice" => ["a", "c"]}] do
        doc = render_combobox([{state, true}, options: ~w(a b c), value: ~w(a c), multiple: true, clearable: true])

        assert attribute(doc, "#choice", "phx-hook") == []
        assert attribute(doc, "#choice", "data-default-value") == []
        assert count(doc, "[data-part=popup]") == 0
        assert count(doc, "[data-part=clear]") == 0
        assert count(doc, "template") == 0
        assert count(doc, "[data-part=badge-remove]") == 0
        assert texts(doc, "[data-part=badge-label]") == ["a", "c"]
        assert attribute(doc, "#choice-trigger", "aria-controls") == []
        assert attribute(doc, "[data-part=control]", "class") |> hd() =~ "bg-base-200"
        assert submitted_params(doc) == submitted
      end

      disabled = render_combobox(options: ~w(a), value: "a", disabled: true)
      assert attribute(disabled, "#choice-trigger", "disabled") == [""]
      assert attribute(disabled, "[data-part=anchor]", "disabled") == [""]

      readonly = render_combobox(options: ~w(a), value: "a", readonly: true)
      assert attribute(readonly, "#choice-trigger", "aria-readonly") == ["true"]
      assert attribute(readonly, "#choice-trigger", "disabled") == []
      assert texts(readonly, "[data-part=value-label]") == ["a"]
    end

    test "an interactive component has the hook and the popup, and names its control by the label" do
      for render <- [&render_select/1, &render_combobox/1, &render_tags/1] do
        doc = render.(options: ~w(a), label: "Choice")

        assert attribute(doc, "#choice", "phx-hook") == ["BackpexCombobox"]
        assert attribute(doc, "#choice-popup", "popover") == ["manual"]
        assert attribute(doc, "#choice-listbox", "role") == ["listbox"]
        assert attribute(doc, "#choice-listbox", "aria-labelledby") == ["choice-label"]
        # No interactive content nested in a button.
        assert count(doc, "button button, button input, button [data-part]:not([data-part=badge-label])") == 0
      end
    end
  end

  describe "on_activate" do
    test "renders the control with the selection, but no popup, until the component is activated" do
      for render <- [&render_select/1, &render_combobox/1] do
        doc =
          render.(
            options: ~w(a b c),
            value: ~w(a c),
            multiple: true,
            clearable: true,
            on_activate: "activate",
            label: "Choice"
          )

        assert attribute(doc, "#choice", "phx-hook") == ["BackpexCombobox"]
        assert attribute(doc, "#choice", "data-on-activate") == ["activate"]
        assert count(doc, "[data-part=popup], [data-part=option], [data-part=status], template") == 0
        # Nothing to control until the popup is there.
        assert attribute(doc, "#choice-trigger", "aria-controls") == []
        assert attribute(doc, "#choice-trigger", "aria-expanded") == ["false"]
        assert attribute(doc, "#choice-label", "for") == ["choice-trigger"]
        # The selection, its remove controls and the clear button work as before, and the value is submitted.
        assert texts(doc, "[data-part=badge-label]") == ["a", "c"]
        assert count(doc, "[data-part=badge-remove]") == 2
        assert count(doc, "[data-part=clear]") == 1
        assert submitted_params(doc) == %{"choice" => ["a", "c"]}
      end
    end

    test "renders the component in full without on_activate" do
      for render <- [&render_select/1, &render_combobox/1], on_activate <- [nil, false] do
        doc = render.(options: ~w(a b), on_activate: on_activate)

        assert attribute(doc, "#choice", "data-on-activate") == []
        assert count(doc, "[data-part=popup]") == 1
        assert options(doc) |> Enum.map(&elem(&1, 1)) == ["a", "b"]
      end
    end

    test "has nothing to activate while disabled or readonly" do
      for state <- [:disabled, :readonly] do
        doc = render_select([{state, true}, options: ~w(a), value: "a", on_activate: "activate"])

        assert attribute(doc, "#choice", "data-on-activate") == []
        assert attribute(doc, "#choice", "phx-hook") == []
      end
    end
  end

  describe "select/1" do
    test "is a select-only combobox: a button that keeps the focus and controls the listbox" do
      doc = render_select(options: ~w(a b), label: "Choice")

      assert attribute(doc, "#choice", "data-mode") == ["select"]
      assert attribute(doc, "#choice-trigger", "role") == ["combobox"]
      assert attribute(doc, "#choice-trigger", "type") == ["button"]
      assert attribute(doc, "#choice-trigger", "aria-haspopup") == ["listbox"]
      assert attribute(doc, "#choice-trigger", "aria-expanded") == ["false"]
      assert attribute(doc, "#choice-trigger", "aria-controls") == ["choice-listbox"]
      assert attribute(doc, "#choice-trigger", "aria-labelledby") == ["choice-label choice-value"]
      assert attribute(doc, "#choice-label", "for") == ["choice-trigger"]
      # The popup is no dialog and has no text input.
      assert attribute(doc, "#choice-popup", "role") == []
      assert count(doc, "input:not([data-part=anchor]):not([type=hidden])") == 0
    end

    test "has the live region and the loading state only for options the server loads, and the empty state without options" do
      parts = fn opts ->
        doc = render_select(opts)
        {count(doc, "[data-part=status]"), count(doc, "[data-part=loading]"), count(doc, "[data-part=empty]")}
      end

      assert parts.(options: ~w(a b)) == {0, 0, 0}
      assert parts.(options: ~w(a b), on_open: "load") == {1, 1, 1}
      # A select without options says so, but has nothing to announce.
      assert parts.(options: []) == {0, 0, 1}

      doc = render_select(options: [], on_open: "load", loading_text: "Lädt", no_results_text: "Nichts")
      assert attribute(doc, "#choice", "data-on-open") == ["load"]
      assert attribute(doc, "#choice-status", "data-loading-text") == ["Lädt"]
      assert attribute(doc, "#choice-status", "data-empty-text") == ["Nichts"]
      # The active option tells what the popup shows, so there is no number of results to announce.
      assert attribute(doc, "#choice-status", "data-results-text") == []
      assert texts(doc, "[data-part=empty]") == ["Nichts"]
    end
  end

  describe "combobox/1" do
    test "is a button that opens a dialog with the search input and the listbox" do
      doc = render_combobox(options: ~w(a b), label: "Choice")

      assert attribute(doc, "#choice", "data-mode") == ["combobox"]
      assert attribute(doc, "#choice-trigger", "role") == ["combobox"]
      assert attribute(doc, "#choice-trigger", "aria-haspopup") == ["dialog"]
      assert attribute(doc, "#choice-trigger", "aria-controls") == ["choice-popup"]
      assert attribute(doc, "#choice-trigger", "aria-labelledby") == ["choice-label choice-value"]
      assert attribute(doc, "#choice-popup", "role") == ["dialog"]
      assert attribute(doc, "#choice-popup", "aria-labelledby") == ["choice-label"]
      assert count(doc, "#choice-popup #choice-search") == 1

      # Without a label the dialog takes the accessible name of the combobox, or else the one of the search input.
      assert attribute(render_combobox(options: [], "aria-label": "Fruit"), "#choice-popup", "aria-label") == ["Fruit"]
      assert attribute(render_combobox(options: []), "#choice-popup", "aria-label") == ["Search"]
    end

    test "has a search input with an id but no name, so it is never submitted, that controls the listbox" do
      doc = render_combobox(options: ~w(a))

      assert attribute(doc, "[data-part=search]", "name") == []
      # An id instead, so browsers don't flag a form field without id or name.
      assert attribute(doc, "[data-part=search]", "id") == ["choice-search"]
      assert attribute(doc, "[data-part=search]", "role") == ["combobox"]
      assert attribute(doc, "[data-part=search]", "aria-expanded") == ["false"]
      assert attribute(doc, "[data-part=search]", "aria-autocomplete") == ["list"]
      assert attribute(doc, "[data-part=search]", "aria-controls") == ["choice-listbox"]
      assert attribute(doc, "[data-part=search]", "autocomplete") == ["off"]
    end

    test "has a spinner only when the combobox asks the server, which takes its room while invisible" do
      spinner = fn opts ->
        [options: ~w(a b)]
        |> Keyword.merge(opts)
        |> render_combobox()
        |> attribute("[data-part=search-loading]", "class")
      end

      assert spinner.([]) == []
      assert [class] = spinner.(on_search: "search")
      assert "invisible" in String.split(class)
      refute "hidden" in String.split(class)
      assert [_class] = spinner.(on_open: "load")
    end

    test "has a live region with the texts the hook announces after a search" do
      doc = render_combobox(options: ~w(a b), on_open: "load")

      assert attribute(doc, "#choice-popup #choice-status", "role") == ["status"]
      assert attribute(doc, "#choice-status", "aria-live") == ["polite"]
      # A patch must not remove the text the hook wrote.
      assert attribute(doc, "#choice-status", "phx-update") == ["ignore"]
      assert texts(doc, "#choice-status") == [""]
      assert attribute(doc, "#choice-status", "data-results-text") == ["Results: %{number}"]
      assert attribute(doc, "#choice-status", "data-empty-text") == ["No options found"]
      assert attribute(doc, "#choice-status", "data-loading-text") == ["Loading..."]

      doc =
        render_combobox(
          options: [],
          on_search: "search",
          results_text: "%{number} Treffer",
          loading_text: "Lädt",
          no_results_text: "Nichts"
        )

      assert attribute(doc, "#choice-status", "data-results-text") == ["%{number} Treffer"]
      assert attribute(doc, "#choice-status", "data-empty-text") == ["Nichts"]
      assert attribute(doc, "#choice-status", "data-loading-text") == ["Lädt"]

      # A search in the browser never waits for the server.
      assert attribute(render_combobox(options: ~w(a b)), "#choice-status", "data-loading-text") == []
    end

    test "has a hidden loading state only when the server loads the options" do
      for assigns <- [[on_search: "search"], [on_open: "load"]] do
        doc = render_combobox([options: [], loading_text: "One moment"] ++ assigns)

        assert texts(doc, "[data-part=loading]") == ["One moment"]
        assert attribute(doc, "[data-part=loading]", "hidden") == [""]
      end

      assert count(render_combobox(options: []), "[data-part=loading]") == 0
    end

    test "sets the data attributes of server search and of on_open only when they are used" do
      doc = render_combobox(options: [], on_search: "search", search_debounce: 50)
      assert attribute(doc, "#choice", "data-on-search") == ["search"]
      assert attribute(doc, "#choice", "data-search-debounce") == ["50"]

      doc = render_combobox(options: [], on_open: "load")
      assert attribute(doc, "#choice", "data-on-open") == ["load"]

      doc = render_combobox(options: [])
      assert attribute(doc, "#choice", "data-on-open") == []
      assert attribute(doc, "#choice", "data-on-search") == []
      assert attribute(doc, "#choice", "data-search-debounce") == []
      assert attribute(doc, "#choice", "data-multiple") == []
      assert attribute(doc, "#choice", "data-max") == []
    end
  end

  # Backpex fields and filters take one setting for the search input and render the component it asks for.
  describe "field_select/1" do
    defp render_field_select(search, options, assigns \\ []) do
      assigns = Keyword.merge([id: "choice", name: "choice", search: search, options: options], assigns)
      (&Combobox.field_select/1) |> render_component(assigns) |> LazyHTML.from_fragment()
    end

    defp mode(doc), do: doc |> attribute("#choice", "data-mode") |> List.first()

    test "renders a combobox with search: true and a select with search: false, whatever the number of options" do
      many = Enum.map(1..30, &"Option #{&1}")

      assert mode(render_field_select(true, ~w(a))) == "combobox"
      assert mode(render_field_select(false, many)) == "select"

      # The field decides, so a number or nil is no setting.
      for search <- [nil, 8] do
        assert_raise FunctionClauseError, fn -> render_field_select(search, many) end
      end
    end

    test "leaves out the attributes of the search for a select and passes the rest on" do
      doc =
        render_field_select(false, ~w(a b),
          on_search: "search",
          search_debounce: 50,
          multiple: true,
          "phx-target": "1",
          "aria-label": "Choice"
        )

      assert mode(doc) == "select"
      assert attribute(doc, "#choice", "data-on-search") == []
      assert attribute(doc, "#choice", "on_search") == []
      assert attribute(doc, "#choice", "search_debounce") == []
      assert attribute(doc, "#choice", "data-multiple") == [""]
      assert attribute(doc, "#choice", "phx-target") == ["1"]
      assert attribute(doc, "#choice-trigger", "aria-label") == ["Choice"]

      doc = render_field_select(true, ~w(a b), on_search: "search", search_debounce: 50)
      assert attribute(doc, "#choice", "data-on-search") == ["search"]
      assert attribute(doc, "#choice", "data-search-debounce") == ["50"]
    end
  end

  describe "select all" do
    @select_all_options [{"A", "a"}, {"B", "b"}, [key: "C", value: "c", disabled: true]]

    defp select_all_buttons(doc) do
      for part <- ~w(select-all-button deselect-all-button) do
        attribute(doc, "[data-part=#{part}]", "aria-disabled") == ["true"]
      end
    end

    test "shows the number of selected values and disables the button that has nothing to do" do
      render = &render_combobox(options: @select_all_options, multiple: true, select_all: true, value: &1)

      none = render.([])
      assert texts(none, "[data-part=selected-count]") == ["0"]
      assert texts(none, "[data-part=select-all] button") == ["Select all", "Deselect all"]
      assert attribute(none, "[data-part=select-all] button", "type") == ["button", "button"]
      assert select_all_buttons(none) == [false, true]

      some = render.(~w(a))
      assert texts(some, "[data-part=selected-count]") == ["1"]
      assert select_all_buttons(some) == [false, false]

      # The disabled option cannot be selected, so the two others are all there is to select.
      all = render.(~w(a b))
      assert texts(all, "[data-part=selected-count]") == ["2"]
      assert select_all_buttons(all) == [true, false]

      assert select_all_buttons(render_combobox(options: [], multiple: true, select_all: true)) == [true, true]
    end

    test "sits between the search input and the options" do
      doc = render_combobox(options: @select_all_options, multiple: true, select_all: true)

      in_order = "[data-part=popup] > div:has([data-part=search]) + [data-part=select-all] + [data-part=listbox]"
      assert count(doc, in_order) == 1
    end

    test "is left out for a single select, with a maximum and when not interactive" do
      left_out = [[], [multiple: true, max: 2], [multiple: true, readonly: true], [multiple: true, disabled: true]]

      for assigns <- left_out do
        doc = render_combobox([options: @select_all_options, select_all: true] ++ assigns)
        assert count(doc, "[data-part=select-all]") == 0
      end

      assert count(render_combobox(options: @select_all_options, multiple: true), "[data-part=select-all]") == 0
    end

    test "takes its texts from attributes" do
      doc =
        render_combobox(
          options: @select_all_options,
          multiple: true,
          select_all: true,
          value: ~w(a),
          select_all_label: "All",
          deselect_all_label: "None",
          selected_count_label: "chosen"
        )

      assert texts(doc, "[data-part=select-all] button") == ["All", "None"]
      assert texts(doc, "[data-part=select-all] > span:first-child") == ["1 chosen"]
    end
  end

  describe "tags_input/1" do
    test "is an editable combobox with list autocomplete when it has suggestions" do
      doc = render_tags(options: ~w(a b), label: "Tags", separator: ",", max: 3)

      assert attribute(doc, "#choice", "data-mode") == ["tags"]
      assert attribute(doc, "#choice", "data-multiple") == [""]
      assert attribute(doc, "#choice", "data-separator") == [","]
      assert attribute(doc, "#choice", "data-max") == ["3"]
      assert attribute(doc, "#choice-label", "for") == ["choice-input"]
      assert attribute(doc, "#choice-input", "role") == ["combobox"]
      assert attribute(doc, "#choice-input", "aria-autocomplete") == ["list"]
      assert attribute(doc, "#choice-input", "aria-expanded") == ["false"]
      assert attribute(doc, "#choice-input", "aria-controls") == ["choice-listbox"]
      assert attribute(doc, "#choice-input", "aria-labelledby") == ["choice-label"]
      assert attribute(doc, "#choice-input", "name") == []
      assert attribute(doc, "#choice-listbox", "aria-multiselectable") == ["true"]
      # No trigger: the input is the control.
      assert count(doc, "[data-part=trigger]") == 0
      assert attribute(doc, "#choice-popup", "role") == []
    end

    test "is a plain text input without suggestions, which needs no popup" do
      doc = render_tags(options: [], value: ~w(a), label: "Tags")

      assert count(doc, "[data-part=popup]") == 0

      for name <- ~w(role aria-autocomplete aria-expanded aria-controls) do
        assert attribute(doc, "#choice-input", name) == []
      end

      # The live region still announces additions and removals.
      assert attribute(doc, "#choice-status", "data-added-text") == ["%{value} added"]
      assert attribute(doc, "#choice-status", "data-results-text") == []
    end

    test "renders the hidden row that adds the typed text before the options" do
      doc = render_tags(options: ~w(a b))

      assert count(doc, "#choice-listbox > [data-part=create]:first-child + [data-part=option]") == 1
      assert attribute(doc, "#choice-create", "role") == ["option"]
      assert attribute(doc, "#choice-create", "aria-selected") == ["false"]
      assert attribute(doc, "#choice-create", "hidden") == [""]
      # The hook puts the typed text between the two parts of the text.
      assert texts(doc, "#choice-create") == [~s|Add ""|]
      assert count(doc, "#choice-create [data-part=create-value]:empty") == 1

      doc = render_tags(options: ~w(a), create_label: "Neu: %{value} anlegen")
      assert doc |> LazyHTML.query("#choice-create") |> LazyHTML.text() =~ ~r/Neu: \s*anlegen/

      doc = render_tags(options: ~w(a), create_label: "Create")
      assert texts(doc, "#choice-create") == ["Create"]
      assert count(doc, "#choice-create [data-part=create-value]") == 1
    end

    test "shows the values as a list of buttons above the input that name what they do" do
      doc =
        render_tags(
          options: [{"A", "a"}],
          value: ~w(new a other),
          label: "Tags",
          selected_options: [{"Other label", "other"}]
        )

      assert count(doc, "#choice-value + [data-part=control] > #choice-input") == 1
      assert attribute(doc, "ul#choice-value", "aria-labelledby") == ["choice-label"]
      assert attribute(doc, "#choice-value", "hidden") == []
      assert attribute(doc, "#choice-value > li[data-part=badge]", "data-value") == ~w(new a other)
      assert texts(doc, "[data-part=badge-label]") == ["new", "A", "Other label"]

      assert attribute(doc, "button[data-part=badge-remove]", "aria-label") ==
               ["Remove new", "Remove A", "Remove Other label"]

      assert attribute(doc, "button[data-part=badge-remove]", "type") == ~w(button button button)
      # Values that are no option are listed after the options, so the popup shows the whole selection.
      assert options(doc) == [
               {"choice-option-0", "a", "A", false},
               {"choice-option-1", "new", "new", false},
               {"choice-option-2", "other", "Other label", false}
             ]

      assert attribute(doc, "[data-part=option]", "aria-selected") == ~w(true true true)
      assert submitted_params(doc) == %{"choice" => ~w(new a other)}
      # The hook names the buttons it adds from the same text.
      assert attribute(doc, "#choice", "data-remove-label") == ["Remove %{value}"]
      assert count(doc, "template[data-part=badge-template]") == 1

      empty = render_tags(options: [], value: [])
      assert attribute(empty, "#choice-value", "hidden") == [""]
      assert submitted_params(empty) == %{"choice" => ""}
    end

    test "takes its texts from attributes" do
      doc =
        render_tags(
          options: ~w(a),
          value: ~w(a),
          placeholder: "Add a tag",
          remove_label: "%{value} entfernen",
          added_text: "%{value} hinzugefügt",
          removed_text: "%{value} entfernt",
          results_text: "%{number} Vorschläge"
        )

      assert attribute(doc, "#choice-input", "placeholder") == ["Add a tag"]
      assert attribute(doc, "button[data-part=badge-remove]", "aria-label") == ["a entfernen"]
      assert attribute(doc, "#choice-status", "data-added-text") == ["%{value} hinzugefügt"]
      assert attribute(doc, "#choice-status", "data-removed-text") == ["%{value} entfernt"]
      assert attribute(doc, "#choice-status", "data-results-text") == ["%{number} Vorschläge"]
    end

    test "renders the values without buttons, the popup and the hook when disabled or readonly" do
      for {state, submitted} <- [disabled: %{}, readonly: %{"choice" => ["a", "c"]}] do
        doc = render_tags([{state, true}, options: ~w(a b c), value: ~w(a c)])

        assert attribute(doc, "#choice", "phx-hook") == []
        assert count(doc, "[data-part=popup]") == 0
        assert count(doc, "[data-part=status]") == 0
        assert count(doc, "template") == 0
        assert count(doc, "[data-part=badge-remove]") == 0
        assert texts(doc, "[data-part=badge-label]") == ["a", "c"]
        assert attribute(doc, "#choice-input", "#{state}") == [""]
        assert submitted_params(doc) == submitted
      end
    end
  end

  describe "texts" do
    test "have translated defaults" do
      doc = render_combobox(options: [], multiple: true, clearable: true)

      assert texts(doc, "[data-part=placeholder]") == ["Select options..."]
      assert attribute(doc, "[data-part=search]", "placeholder") == ["Search"]
      assert attribute(doc, "[data-part=search]", "aria-label") == ["Search"]
      assert texts(doc, "[data-part=empty]") == ["No options found"]
      assert attribute(doc, "[data-part=clear]", "aria-label") == ["Clear selection"]
    end

    test "can be overridden, and the empty slot replaces the no results text" do
      doc =
        render_combobox(
          options: [],
          clearable: true,
          placeholder: "Pick one",
          search_placeholder: "Find",
          no_results_text: "Nothing",
          clear_label: "Reset"
        )

      assert texts(doc, "[data-part=placeholder]") == ["Pick one"]
      assert attribute(doc, "[data-part=search]", "placeholder") == ["Find"]
      assert texts(doc, "[data-part=empty]") == ["Nothing"]
      assert attribute(doc, "[data-part=clear]", "aria-label") == ["Reset"]

      doc =
        render_template(fn assigns ->
          ~H"""
          <Combobox.combobox id="c" name="c" options={[]} no_results_text="Nothing">
            <:empty><span id="custom-empty">No match</span></:empty>
            <:header><button id="header-button" type="button">All</button></:header>
            <:footer><button id="footer-button" type="button">More</button></:footer>
          </Combobox.combobox>
          """
        end)

      assert texts(doc, "[data-part=empty]") == ["No match"]
      # The header comes before the listbox and the footer after it, both outside the scrolling listbox.
      popup = doc |> LazyHTML.query("[data-part=popup]") |> LazyHTML.to_html()
      assert [_before_header, after_header] = String.split(popup, ~s(id="header-button"))
      assert [between, _after_footer] = String.split(after_header, ~s(id="footer-button"))
      assert between =~ ~s(data-part="listbox")
      assert count(doc, "[data-part=listbox] button") == 0
    end

    test "the empty state is hidden while there are options" do
      assert attribute(render_combobox(options: ~w(a)), "[data-part=empty]", "hidden") == [""]
      assert attribute(render_combobox(options: []), "[data-part=empty]", "hidden") == []
    end
  end

  describe "display" do
    test "count shows the number of selected values instead of a badge for each" do
      doc = render_combobox(options: ~w(a b c), value: ~w(a c), multiple: true, display: "count")

      assert texts(doc, "#choice-value [data-part=value-count]") == ["2 selected"]
      assert texts(doc, "[data-part=value-count-number]") == ["2"]
      assert attribute(doc, "[data-part=value-count]", "hidden") == []
      assert attribute(doc, "[data-part=placeholder]", "hidden") == [""]
      assert count(doc, "[data-part=badge]") == 0
      assert count(doc, "[data-part=badge-template]") == 0
      # The popup marks the selected options, and the form submits them as before.
      assert attribute(doc, "[role=option][aria-selected=true]", "data-value") == ~w(a c)
      assert attribute(doc, "[data-part=inputs] input[type=hidden]", "value") == ~w(a c)
      # The name of the trigger ends with the value, which is the count.
      assert attribute(doc, "#choice-trigger", "aria-labelledby") == ["choice-value"]
    end

    test "count shows the placeholder while nothing is selected, and takes the text of selected_count_label" do
      doc =
        render_combobox(
          options: ~w(a b),
          value: [],
          multiple: true,
          display: "count",
          selected_count_label: "ausgewählt"
        )

      assert attribute(doc, "[data-part=value-count]", "hidden") == [""]
      assert texts(doc, "[data-part=value-count]") == ["0 ausgewählt"]
      assert attribute(doc, "[data-part=placeholder]", "hidden") == []
    end

    test "count only applies to a multiple combobox that opens, as nothing else would show the values" do
      badges = fn opts ->
        doc = render_combobox([options: ~w(a b), value: ~w(a b), multiple: true, display: "count"] ++ opts)
        {count(doc, "[data-part=badge]"), count(doc, "[data-part=value-count]")}
      end

      assert badges.([]) == {0, 1}
      assert badges.(readonly: true) == {2, 0}
      assert badges.(disabled: true) == {2, 0}

      doc = render_combobox(options: ~w(a b), value: "a", display: "count")
      assert count(doc, "[data-part=value-count]") == 0
      assert texts(doc, "[data-part=value-label]") == ["a"]
    end
  end

  describe "attributes" do
    test "maps sizes to full daisyUI class names" do
      for size <- ~w(xs sm md lg xl) do
        doc = render_combobox(options: [], size: size)
        assert attribute(doc, "[data-part=control]", "class") |> hd() =~ "input-#{size}"
      end
    end

    test "scales the badges and the clear button with the size" do
      classes =
        for size <- ~w(xs sm md lg xl) do
          doc = render_combobox(options: ~w(a b), value: ~w(a), multiple: true, clearable: true, size: size)
          [badge] = attribute(doc, "[data-part=badge]", "class")
          [clear] = attribute(doc, "[data-part=clear]", "class")

          badge_size = badge |> String.split() |> Enum.find(&(&1 in ~w(badge-xs badge-sm badge-md badge-lg)))
          clear_size = clear |> String.split() |> Enum.find(&String.starts_with?(&1, "size-"))

          {badge_size, clear_size}
        end

      assert classes == [
               {"badge-xs", "size-4"},
               {"badge-xs", "size-5"},
               {"badge-sm", "size-6"},
               {"badge-md", "size-7"},
               {"badge-lg", "size-8"}
             ]
    end

    test "renders without a name, so the value is not submitted" do
      doc =
        (&Combobox.combobox/1)
        |> render_component(id: "choice", options: ~w(a b), value: "a")
        |> LazyHTML.from_fragment()

      assert attribute(doc, "[data-part=anchor]", "name") == []
      assert texts(doc, "[data-part=value-label]") == ["a"]
      assert submitted_params(doc) == %{}
    end

    test "passes aria attributes to the trigger, form to the inputs and the rest to the root" do
      doc =
        render_combobox(
          options: ~w(a b),
          value: ~w(a),
          multiple: true,
          "aria-label": "Standalone",
          "aria-describedby": "extra",
          "aria-required": "true",
          form: "other-form",
          "phx-target": "3",
          "data-test": "x",
          class: "my-container",
          input_class: "my-input",
          popup_class: "max-h-40"
        )

      assert attribute(doc, "#choice-trigger", "aria-label") == ["Standalone"]
      assert attribute(doc, "#choice-trigger", "aria-labelledby") == ["choice-trigger choice-value"]
      assert attribute(doc, "#choice-trigger", "aria-describedby") == ["extra"]
      assert attribute(doc, "#choice-trigger", "aria-required") == ["true"]
      assert attribute(doc, "#choice-listbox", "aria-label") == ["Standalone"]
      assert attribute(doc, "#choice", "aria-label") == []

      assert attribute(doc, "[data-part=inputs] input", "form") == ["other-form", "other-form"]
      assert attribute(doc, "#choice", "form") == []
      assert attribute(doc, "#choice", "phx-target") == ["3"]
      assert attribute(doc, "#choice", "data-test") == ["x"]

      assert doc |> LazyHTML.query(".my-container > #choice") |> Enum.count() == 1
      control_class = doc |> attribute("[data-part=control]", "class") |> hd()
      assert control_class =~ "my-input"
      refute "input" in String.split(control_class)
      popup_class = doc |> attribute("[data-part=popup]", "class") |> hd()
      assert popup_class =~ "max-h-40"
      refute popup_class =~ "max-h-80"
      refute popup_class =~ "max-w-sm"
    end

    test "limits the size of the popup by default" do
      classes =
        [options: ~w(a b)] |> render_combobox() |> attribute("[data-part=popup]", "class") |> hd() |> String.split()

      assert "max-h-80" in classes
      assert "max-w-sm" in classes
    end

    test "names the trigger and the listbox by a label outside the combobox" do
      doc = render_combobox(options: ~w(a b), value: "a", "aria-labelledby": "field-label")

      assert attribute(doc, "#choice-trigger", "aria-labelledby") == ["field-label choice-value"]
      assert attribute(doc, "#choice-listbox", "aria-labelledby") == ["field-label"]
      assert count(doc, "#choice-label") == 0
    end

    test "treats a false aria-labelledby as not set" do
      doc = render_combobox(options: ~w(a b), value: "a", "aria-labelledby": false, "aria-label": "Hidden label")

      assert attribute(doc, "#choice-trigger", "aria-labelledby") == ["choice-trigger choice-value"]
      assert attribute(doc, "#choice-trigger", "aria-label") == ["Hidden label"]
      assert attribute(doc, "#choice-listbox", "aria-label") == ["Hidden label"]
    end

    test "describes the trigger by errors and help text" do
      doc = render_combobox(options: [], errors: ["is wrong"], help_text: "Pick one", label: "L")

      assert attribute(doc, "#choice-trigger", "aria-describedby") == ["choice-errors choice-help"]
      assert texts(doc, "#choice-help") == ["Pick one"]
      assert texts(doc, "#choice-errors") == ["is wrong"]
    end
  end
end
