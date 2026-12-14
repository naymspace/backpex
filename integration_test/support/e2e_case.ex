defmodule Backpex.E2ECase do
  @moduledoc """
  The case for browser tests of the test app. It runs the tests with Fluffy in Chromium, or in the browser `PW_BROWSER`
  names (`firefox`, `webkit`), and tags them `:e2e`, so they only run with `mix test --only e2e`.

  The browser loads the assets of `bun run e2e:assets` from `tmp/e2e/assets`.
  """
  use ExUnit.CaseTemplate

  import Fluffy
  import Fluffy.Assert, only: [assert_has: 2]
  import Fluffy.Locator

  using opts do
    quote do
      use Playwright.Test, unquote(opts)
      use Fluffy.Assert
      use Phoenix.VerifiedRoutes, endpoint: Backpex.Test.Endpoint, router: Backpex.Test.Router

      import Backpex.E2ECase
      import Backpex.Test.EctoFactory
      import Fluffy
      import Fluffy.Locator
      import Fluffy.Locator.Roles

      @moduletag :e2e

      setup do
        %{session: start_session(:playwright)}
      end
    end
  end

  setup tags do
    Backpex.DataCase.setup_sandbox(tags)
    :ok
  end

  @doc """
  The select or combobox with the given label, as `Fluffy.Locator.Roles.button/2` is the button. Its accessible name
  starts with the label, followed by the selected value or the placeholder. Pass a locator first to match inside it.
  """
  def combobox(scope_or_label, label_or_options \\ [])
  def combobox(%Fluffy.Locator{} = scope, label), do: by_role(scope, :combobox, label)
  def combobox(label, options), do: by_role(:combobox, label, options)

  def combobox(%Fluffy.Locator{} = scope, label, options), do: by_role(scope, :combobox, label, options)

  @doc """
  The options in the open popup of the combobox with the given label, whose listbox has the same label.
  """
  def options(label), do: label |> listbox() |> by_role(:option)

  @doc """
  An option in the open popup of the combobox with the given label.
  """
  def option(label, name), do: label |> listbox() |> by_role(:option, name, exact: true)

  @doc """
  The search input in the open popup of the combobox with the given label.
  """
  def combobox_search(label), do: :dialog |> by_role(label, exact: true) |> by_role(:combobox, "Search")

  defp listbox(label), do: by_role(:listbox, label, exact: true)

  @doc """
  Opens the popup of the combobox with the given label.
  """
  def open_combobox(session, label) do
    session
    |> click(combobox(label))
    |> assert_has(combobox(label, expanded: true))
  end

  # Turns off animations and transitions during the audit (e.g. a dropdown fading in), so axe measures the final colors
  # instead of colors blended with the background.
  @axe_run_without_animations """
  (async () => {
    const style = document.createElement('style')
    style.textContent = '*, *::before, *::after { animation: none !important; transition: none !important; }'
    document.head.appendChild(style)
    try {
      return await axe.run()
    } finally {
      style.remove()
    }
  })()
  """

  @doc """
  Runs axe-core on the current page and fails on any accessibility violation.

  Chromium and WebKit audit the markup; Firefox skips the audit. In Firefox, about one in four audits of a form whose
  inputs have an `aria-labelledby` with two ids (`InlineCRUD`, `HasMany`) crashed the page, while a page with only such
  an input did not. Firefox also does not support the customizable select yet, so axe flagged its unused `<button>`.
  """
  def assert_a11y(%Fluffy.Session{} = session) do
    if browser_name() == :firefox, do: session, else: audit(session)
  end

  defp audit(session) do
    session
    |> Fluffy.Playwright.add_script_tag(content: A11yAudit.JS.axe_core())
    |> Fluffy.Playwright.evaluate(@axe_run_without_animations)
    |> A11yAudit.Results.from_json()
    |> A11yAudit.Assertions.assert_no_violations()

    session
  end

  @doc """
  The key that moves the focus to the next focusable element, for `Fluffy.press/4`.

  WebKit on macOS moves the focus with Tab only between text fields, like Safari by default, and with Alt+Tab to every
  focusable element. Everywhere else, including WebKit on Linux in CI, Tab does that.
  """
  def tab_key do
    if browser_name() == :webkit and :os.type() == {:unix, :darwin}, do: "Alt+Tab", else: "Tab"
  end

  defp browser_name, do: Playwright.Test.config().browser_name
end
