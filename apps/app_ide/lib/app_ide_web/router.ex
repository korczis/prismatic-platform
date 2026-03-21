defmodule AppIdeWeb.Router do
  use AppIdeWeb, :router
  @moduledoc false

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {AppIdeWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/ide", AppIdeWeb do
    pipe_through :browser

    live "/", IdeLive, :index
    live "/session/:session_id", IdeLive, :session

    # AIAD Command Center routes
    live "/aiad", AIADLive, :dashboard
    live "/aiad/:type", AIADLive, :type_list
    live "/aiad/:type/:id", AIADLive, :detail
  end

  scope "/ide/api", AppIdeWeb do
    pipe_through :api

    get "/health", HealthController, :index

    # AIAD API endpoints
    get "/aiad/stats", AIADController, :stats
    get "/aiad/resources", AIADController, :list_resources
    get "/aiad/resources/:type", AIADController, :list_by_type
    get "/aiad/resources/:type/:id", AIADController, :show_resource
    get "/aiad/search", AIADController, :search
    post "/aiad/rescan", AIADController, :rescan
    get "/aiad/quality", AIADController, :quality
    get "/aiad/sessions", AIADController, :sessions
  end

  # Development routes
  if Mix.env() in [:dev, :test] do
    import Phoenix.LiveDashboard.Router

    scope "/ide/dev" do
      pipe_through :browser
      live_dashboard "/dashboard", metrics: AppIde.Telemetry.Supervisor
    end
  end
end
