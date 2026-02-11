defmodule AppIdeWeb.Router do
  use AppIdeWeb, :router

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
  end

  scope "/ide/api", AppIdeWeb do
    pipe_through :api

    get "/health", HealthController, :index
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
