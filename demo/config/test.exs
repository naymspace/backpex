import Config

config :demo, Demo.Repo, pool: Ecto.Adapters.SQL.Sandbox
config :demo, DemoWeb.Endpoint, server: true
# Compiles the sandbox plug of the endpoint and Fluffy's hook of the LiveViews, so the browser's requests and LiveViews
# use the test's database connection.
config :demo, sql_sandbox: true

# The LiveView socket gets the sandbox metadata through the `user-agent` header, which is in its `connect_info`.
config :fluffy, Fluffy.Sandbox, header: "user-agent"
config :fluffy, ecto_repos: [Demo.Repo], endpoint: DemoWeb.Endpoint

config :phoenix, :plug_init_mode, :runtime

config :phoenix_test,
  endpoint: DemoWeb.Endpoint,
  otp_app: :demo

config :playwright, :test,
  trace: if(System.get_env("PW_TRACE", "false") in ~w(t true), do: :on, else: :off),
  output_dir: "tmp"
