defmodule DemoWeb.Router do
  use DemoWeb, :router

  import Backpex.Router
  import Phoenix.LiveDashboard.Router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, {DemoWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  scope "/", DemoWeb do
    pipe_through :browser

    get "/", RedirectController, :redirect_to_users
  end

  scope "/phoenix_live_dashboard", DemoWeb do
    pipe_through [:browser, DemoWeb.DashboardAuthPlug]

    live_dashboard "/",
      ecto_repos: [Demo.Repo],
      metrics: DemoWeb.Telemetry,
      metrics_history: {DemoWeb.MetricsStorage, :metrics_history, []}
  end

  scope "/admin", DemoWeb do
    pipe_through :browser

    backpex_routes()

    # In the browser tests, `Fluffy.Sandbox` lets the LiveViews use the test's database connection.
    live_session :default,
      on_mount:
        if(Application.compile_env(:demo, :sql_sandbox), do: [Fluffy.Sandbox], else: []) ++
          [Sentry.LiveViewHook, Backpex.InitAssigns] do
      live_resources "/users", UserLive
      live_resources "/products", ProductLive
      live_resources "/invoices", InvoiceLive, only: [:index]
      live_resources "/posts", PostLive
      live_resources "/categories", CategoryLive
      live_resources "/tags", TagLive
      live_resources "/addresses", AddressLive
      live_resources "/film-reviews", FilmReviewLive
      live_resources "/short-links", ShortLinkLive
      live "/components", ComponentsLive
    end
  end
end
