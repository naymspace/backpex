defmodule Backpex.Filters.MultiSelectTest do
  use ExUnit.Case, async: true

  import Backpex.Expr, only: [expr: 1]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias Backpex.Filters.MultiSelect, as: MultiSelectFilter

  doctest MultiSelectFilter

  defmodule TranslatingLive do
    @moduledoc false
    def translate({msg, _opts}), do: msg
  end

  describe "prompt/2" do
    test "returns the prompt option, the result of a prompt function or a default prompt" do
      assert MultiSelectFilter.prompt({:user_id, %{prompt: "Any user"}}, %{}) == "Any user"

      assert MultiSelectFilter.prompt({:user_id, %{prompt: fn assigns -> assigns.prompt end}}, %{prompt: "Pick"}) ==
               "Pick"

      assert MultiSelectFilter.prompt({:user_id, %{}}, %{live_resource: TranslatingLive}) == "Select options..."
    end
  end

  describe "condition/3" do
    test "returns nil when no value is selected" do
      assert MultiSelectFilter.condition({:user_id, %{}}, [], %{}) == nil
    end

    test "keeps the items whose field has one of the values" do
      values = ["acdd1860-65ce-4ed6-a37c-433851cf68d7", "9d78ce5e-9334-4a6c-a076-f1e72522de2"]

      assert MultiSelectFilter.condition({:user_id, %{}}, values, %{}) == expr(user_id in ^values)
      assert MultiSelectFilter.condition({:status, %{}}, ["open"], %{}) == expr(status in ["open"])
    end
  end

  describe "changeset/3" do
    defp test_options do
      [
        {"John Doe", "acdd1860-65ce-4ed6-a37c-433851cf68d7"},
        {"Jane Doe", "9d78ce5e-9334-4a6c-a076-f1e72522de2"},
        {"Bob Smith", :bob}
      ]
    end

    test "validates selected values exist in options (single)" do
      changeset =
        {%{}, %{users: {:array, :string}}}
        |> Ecto.Changeset.cast(%{users: ["acdd1860-65ce-4ed6-a37c-433851cf68d7"]}, [:users])

      result = MultiSelectFilter.changeset(changeset, {:users, %{options: test_options()}}, %{})

      assert result.valid?
    end

    test "validates selected values exist in options (multiple)" do
      changeset =
        {%{}, %{users: {:array, :string}}}
        |> Ecto.Changeset.cast(
          %{users: ["acdd1860-65ce-4ed6-a37c-433851cf68d7", "9d78ce5e-9334-4a6c-a076-f1e72522de2"]},
          [:users]
        )

      result = MultiSelectFilter.changeset(changeset, {:users, %{options: test_options()}}, %{})

      assert result.valid?
    end

    test "validates atom options converted to string" do
      changeset =
        {%{}, %{users: {:array, :string}}}
        |> Ecto.Changeset.cast(%{users: ["bob"]}, [:users])

      result = MultiSelectFilter.changeset(changeset, {:users, %{options: test_options()}}, %{})

      assert result.valid?
    end

    test "returns error for invalid option value" do
      changeset =
        {%{}, %{users: {:array, :string}}}
        |> Ecto.Changeset.cast(%{users: ["invalid-uuid"]}, [:users])

      result = MultiSelectFilter.changeset(changeset, {:users, %{options: test_options()}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :users)
    end

    test "returns error when mix of valid and invalid values" do
      changeset =
        {%{}, %{users: {:array, :string}}}
        |> Ecto.Changeset.cast(
          %{users: ["acdd1860-65ce-4ed6-a37c-433851cf68d7", "invalid-uuid"]},
          [:users]
        )

      result = MultiSelectFilter.changeset(changeset, {:users, %{options: test_options()}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :users)
    end

    test "accepts empty list" do
      changeset =
        {%{}, %{users: {:array, :string}}}
        |> Ecto.Changeset.cast(%{users: []}, [:users])

      result = MultiSelectFilter.changeset(changeset, {:users, %{options: test_options()}}, %{})

      assert result.valid?
    end

    test "accepts nil value" do
      changeset =
        {%{}, %{users: {:array, :string}}}
        |> Ecto.Changeset.cast(%{}, [:users])

      result = MultiSelectFilter.changeset(changeset, {:users, %{options: test_options()}}, %{})

      assert result.valid?
    end
  end

  describe "render_form/1" do
    @form_options [{"Open", :open}, {"Closed", :closed}, {"Archived", :archived}]

    test "renders a small combobox for multiple values with the prompt" do
      document = render_form(prompt: "Select statuses", searchable: true)

      assert attribute(document, "#filters_status", "phx-hook") == ["BackpexCombobox"]
      assert attribute(document, "#filters_status", "data-multiple") == [""]
      assert texts(document, "[data-part=placeholder]:not([hidden])") == ["Select statuses"]
      assert attribute(document, "[role=option]", "data-value") == ["open", "closed", "archived"]
      assert attribute(document, "input[data-part=search]", "id") == ["filters_status-search"]

      [class] = attribute(document, "[data-part=control]", "class")
      assert "input-sm" in String.split(class)
    end

    test "has the search input the filter asks for" do
      search_inputs = fn searchable ->
        [prompt: "Select", searchable: searchable] |> render_form() |> attribute("input[data-part=search]", "id")
      end

      assert search_inputs.(nil) == []
      assert search_inputs.(false) == []
      assert search_inputs.(true) == ["filters_status-search"]
    end

    test "submits an empty value without a selection, so the filter can be cleared" do
      document = render_form(prompt: "Select statuses")

      assert attribute(document, "input[name]", "name") == ["filters[status]"]
      assert attribute(document, "input[name]", "value") == [""]
    end

    test "selects the options of the values and submits them" do
      document = render_form(prompt: "Select statuses", value: ["open", "archived"])

      # The control shows how many values are selected, the popup which ones.
      assert texts(document, "[data-part=value-count]") == ["2 selected"]
      assert document |> LazyHTML.query("[data-part=badge]") |> Enum.empty?()
      assert texts(document, "[role=option][aria-selected=true]") == ["Open", "Archived"]
      assert attribute(document, ~s|input[name="filters[status][]"]|, "value") == ["open", "archived"]
    end

    test "is named by the label of the filter, or by the prompt without a label" do
      assert [prompt: "Select statuses", label: "Status"]
             |> render_form()
             |> attribute("#filters_status-trigger", "aria-label") == ["Status"]

      assert [prompt: "Select statuses"] |> render_form() |> attribute("#filters_status-trigger", "aria-label") ==
               ["Select statuses"]
    end

    test "has no search input when it is not searchable" do
      document = render_form(prompt: "Select statuses", searchable: false)

      assert document |> LazyHTML.query("input[data-part=search]") |> Enum.empty?()
    end

    test "shows the errors of the filter" do
      document = render_form(prompt: "Select statuses", errors: ["contains invalid options"])

      assert texts(document, "#filters_status-errors p") == ["contains invalid options"]
      assert attribute(document, "#filters_status-trigger", "aria-invalid") == ["true"]
    end
  end

  defp render_form(assigns) do
    {config, assigns} = Keyword.split(assigns, [:options, :prompt, :searchable])
    config = Map.new([options: @form_options] ++ config)

    assigns =
      Keyword.merge(
        [
          filter: {:status, config},
          form: Phoenix.Component.to_form(%{}, as: :filters),
          field: :status,
          value: nil,
          live_resource: nil
        ],
        assigns
      )

    (&MultiSelectFilter.render_form/1) |> render_component(assigns) |> LazyHTML.from_fragment()
  end

  defp texts(document, selector) do
    document |> LazyHTML.query(selector) |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
  end

  defp attribute(document, selector, name), do: document |> LazyHTML.query(selector) |> LazyHTML.attribute(name)
end
