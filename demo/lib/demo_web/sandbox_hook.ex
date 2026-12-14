defmodule DemoWeb.SandboxHook do
  @moduledoc """
  In the browser tests, lets the LiveViews use the test's database connection through `Fluffy.Sandbox`.

  It does nothing unless `config :demo, sql_sandbox: true` was set at compile time, which only the test config does.
  """

  if Application.compile_env(:demo, :sql_sandbox) do
    defdelegate on_mount(name, params, session, socket), to: Fluffy.Sandbox
  else
    def on_mount(:default, _params, _session, socket), do: {:cont, socket}
  end
end
