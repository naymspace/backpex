defmodule Backpex.Filters.SelectTest do
  use ExUnit.Case, async: true

  import Backpex.Expr, only: [expr: 1]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias Backpex.Filters.Select, as: SelectFilter

  doctest SelectFilter

  defmodule TranslatingLive do
    @moduledoc false
    def translate({msg, _opts}), do: msg
  end

  describe "prompt/2" do
    test "returns the prompt option, the result of a prompt function or a default prompt" do
      assert SelectFilter.prompt({:status, %{prompt: "Any status"}}, %{}) == "Any status"
      assert SelectFilter.prompt({:status, %{prompt: fn assigns -> assigns.prompt end}}, %{prompt: "Pick"}) == "Pick"
      assert SelectFilter.prompt({:status, %{}}, %{live_resource: TranslatingLive}) == "Select an option..."
    end
  end

  describe "condition/3" do
    test "keeps the items whose field equals the value" do
      assert SelectFilter.condition({:status, %{}}, "open", %{}) == expr(status == "open")
      assert SelectFilter.condition({:priority, %{}}, 1, %{}) == expr(priority == 1)
    end
  end

  describe "changeset/3" do
    defp test_options do
      [{"Open", :open}, {"Closed", :closed}, {"Pending", "pending"}]
    end

    test "validates selected value exists in options (atom)" do
      changeset = {%{}, %{status: :string}} |> Ecto.Changeset.cast(%{status: "open"}, [:status])

      result = SelectFilter.changeset(changeset, {:status, %{options: test_options()}}, %{})

      assert result.valid?
    end

    test "validates selected value exists in options (string)" do
      changeset = {%{}, %{status: :string}} |> Ecto.Changeset.cast(%{status: "pending"}, [:status])

      result = SelectFilter.changeset(changeset, {:status, %{options: test_options()}}, %{})

      assert result.valid?
    end

    test "returns error for invalid option value" do
      changeset = {%{}, %{status: :string}} |> Ecto.Changeset.cast(%{status: "invalid"}, [:status])

      result = SelectFilter.changeset(changeset, {:status, %{options: test_options()}}, %{})

      refute result.valid?
      assert Keyword.has_key?(result.errors, :status)
    end

    test "accepts nil value" do
      changeset = {%{}, %{status: :string}} |> Ecto.Changeset.cast(%{}, [:status])

      result = SelectFilter.changeset(changeset, {:status, %{options: test_options()}}, %{})

      assert result.valid?
    end

    test "accepts empty string value" do
      changeset = {%{}, %{status: :string}} |> Ecto.Changeset.cast(%{status: ""}, [:status])

      result = SelectFilter.changeset(changeset, {:status, %{options: test_options()}}, %{})

      assert result.valid?
    end
  end

  describe "render_form/1" do
    @form_options [{"Open", :open}, {"Closed", :closed}]

    test "renders a small combobox with the prompt and a clear button" do
      document = render_form(prompt: "Select a status")

      assert attribute(document, "#filters_status", "phx-hook") == ["BackpexCombobox"]
      assert attribute(document, "#filters_status", "data-multiple") == []
      assert attribute(document, "input[data-part=anchor]", "name") == ["filters[status]"]
      assert attribute(document, "input[data-part=anchor]", "value") == [""]
      assert texts(document, "[data-part=placeholder]:not([hidden])") == ["Select a status"]
      assert document |> LazyHTML.query("[data-part=clear]") |> Enum.count() == 1
      assert attribute(document, "[role=option]", "data-value") == ["open", "closed"]

      [class] = attribute(document, "[data-part=control]", "class")
      assert "input-sm" in String.split(class)
    end

    test "selects the option of the value" do
      document = render_form(prompt: "Select a status", value: "closed")

      assert attribute(document, "input[data-part=anchor]", "value") == ["closed"]
      assert texts(document, "[data-part=value-label]") == ["Closed"]
      assert texts(document, "[role=option][aria-selected=true]") == ["Closed"]
    end

    test "is named by the label of the filter, or by the prompt without a label" do
      assert [prompt: "Select a status", label: "Status"]
             |> render_form()
             |> attribute("#filters_status-trigger", "aria-label") == ["Status"]

      assert [prompt: "Select a status"] |> render_form() |> attribute("#filters_status-trigger", "aria-label") ==
               ["Select a status"]
    end

    test "has a search input only when the filter asks for one, whatever the number of options" do
      options = Enum.map(1..30, &{"Option #{&1}", &1})

      for {searchable, expected} <- [{nil, false}, {false, false}, {true, true}] do
        assigns = if searchable == nil, do: [], else: [searchable: searchable]
        document = render_form([prompt: "Select", options: options] ++ assigns)

        assert document |> LazyHTML.query("input[data-part=search]") |> Enum.any?() == expected
      end
    end

    test "shows the errors of the filter" do
      document = render_form(prompt: "Select", errors: ["is not a valid option"])

      assert texts(document, "#filters_status-errors p") == ["is not a valid option"]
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

    (&SelectFilter.render_form/1) |> render_component(assigns) |> LazyHTML.from_fragment()
  end

  defp texts(document, selector) do
    document |> LazyHTML.query(selector) |> Enum.map(&(&1 |> LazyHTML.text() |> String.trim()))
  end

  defp attribute(document, selector, name), do: document |> LazyHTML.query(selector) |> LazyHTML.attribute(name)
end
