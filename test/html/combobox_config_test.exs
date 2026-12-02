defmodule Backpex.HTML.ComboboxConfigTest do
  # Not async: the test changes the application environment, which every other test reads.
  use ExUnit.Case, async: false

  import Phoenix.LiveViewTest

  alias Backpex.HTML.Combobox

  setup do
    Application.put_env(:backpex, Combobox, search_threshold: 3)
    on_exit(fn -> Application.delete_env(:backpex, Combobox) end)
  end

  defp search_input?(option_count) do
    options = Enum.map(1..option_count, &"Option #{&1}")

    (&Combobox.combobox/1)
    |> render_component(id: "choice", options: options)
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[data-part=search]")
    |> Enum.any?()
  end

  test "the application configures the number of options from which a combobox has a search input" do
    assert Combobox.default_search_threshold() == 3
    refute search_input?(2)
    assert search_input?(3)
  end

  test "fields and filters take their default from the same place" do
    assert Combobox.search_attrs(nil) == %{searchable: true, search_threshold: 3}
  end
end
