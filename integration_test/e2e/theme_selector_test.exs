defmodule Backpex.E2E.ThemeSelectorTest do
  use Backpex.E2ECase, async: true

  test "selects a theme with the keyboard", %{session: session} do
    light = by_role(:radio, "Light", exact: true)
    dark = by_role(:radio, "Dark", exact: true)

    session
    |> visit(~p"/admin/posts")
    |> assert(attribute(by_css("html"), "data-theme", "light"))
    |> press(button("Theme"), "Enter")
    |> assert_has(light)
    |> assert_a11y()
    # Tab moves from the trigger into the radio group.
    |> press(button("Theme"), tab_key())
    |> assert(focused(light))
    |> press(light, "ArrowDown")
    |> assert(focused(dark))
    |> assert(attribute(by_css("html"), "data-theme", "dark"))
    |> assert(checked(dark))
  end
end
