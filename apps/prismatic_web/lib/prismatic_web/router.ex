defmodule PrismaticWeb.Router do
  use PrismaticWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PrismaticWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", PrismaticWeb do
    pipe_through :browser

    get "/", PageController, :home
    live "/dashboard", DashboardLive, :index
    live "/adapters", AdapterLive, :index
    live "/adapters/new", AdapterLive, :new
    live "/adapters/status", AdapterLive, :status
    live "/adapters/:id", AdapterLive, :show
    live "/migrations", MigrationLive, :index
    live "/migrations/:id", MigrationLive, :show
    live "/flowbite-ai", FlowbiteLive, :index
    live "/system/cpu", SystemHealthLive, :cpu
    live "/system/memory", SystemHealthLive, :memory
    live "/system/storage", SystemHealthLive, :storage
    live "/analytics/operations", AnalyticsLive, :operations
    live "/analytics/latency", AnalyticsLive, :latency
  end

  # API routes
  scope "/api", PrismaticWeb do
    pipe_through :api

    get "/health", ApiController, :health
    get "/adapters", ApiController, :adapters
    get "/adapters/:id/health", ApiController, :adapter_health
    get "/metrics", ApiController, :metrics
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:prismatic_web, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/phoenix-dashboard", metrics: PrismaticWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
