defmodule PrismaticDarkWeb.Router do
  use PrismaticDarkWeb, :router

  import Phoenix.LiveDashboard.Router

  @moduledoc """
  Router for PrismaticDark Educational Web Interface.

  **EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE**

  All routes serve educational content with ethical safeguards and
  synthetic data only. Every page includes educational context and
  privacy implications awareness.
  """

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PrismaticDarkWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
    plug PrismaticDarkWeb.Plugs.EthicalValidation
    plug PrismaticDarkWeb.Plugs.EducationalContext
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug PrismaticDarkWeb.Plugs.EthicalValidation
    plug PrismaticDarkWeb.Plugs.APIEducationalContext
  end

  # Educational Dashboard Routes
  scope "/", PrismaticDarkWeb do
    pipe_through :browser

    get "/", PageController, :home

    # Educational simulation routes (implemented)
    live "/dashboard", EducationalDashboardLive, :index
    live "/scenarios", ScenarioBuilderLive, :index
    live "/monitor", AuditMonitorLive, :index
    live "/security", SecurityDashboardLive, :index

    # The following routes are planned but not yet implemented:
    # live "/scenarios/:scenario", ScenarioLive, :show
    # live "/learning", LearningProgressLive, :index
    # live "/ethics", EthicsMonitorLive, :index
    # live "/audit", AuditDashboardLive, :index
    # live "/simulate/osint", OSINTSimulationLive, :index
    # live "/simulate/entity-resolution", EntityResolutionLive, :index
    # live "/simulate/communication", CommunicationAnalysisLive, :index
    # live "/simulate/financial", FinancialTrackingLive, :index
    # live "/simulate/social-network", SocialNetworkLive, :index
    # live "/simulate/geospatial", GeospatialLive, :index
    # live "/learning/tutorials", TutorialsLive, :index
    # live "/learning/privacy", PrivacyEducationLive, :index
    # live "/learning/countermeasures", CountermeasuresLive, :index
    # live "/learning/assessment", AssessmentLive, :index
    # live "/system/status", SystemStatusLive, :index
    # live "/system/constraints", ConstraintMonitorLive, :index
    # live "/system/sandbox", SandboxStatusLive, :index
  end

  # Educational API Routes
  # Note: Controllers are planned but not yet implemented
  # scope "/api", PrismaticDarkWeb do
  #   pipe_through :api
  #
  #   # Educational simulation API
  #   post "/simulations/start", SimulationController, :start
  #   get "/simulations/:id", SimulationController, :show
  #   post "/simulations/:id/stop", SimulationController, :stop
  #
  #   # Synthetic data generation API
  #   post "/synthetic/generate", SyntheticController, :generate
  #   get "/synthetic/:dataset_id", SyntheticController, :show
  #
  #   # Educational progress tracking API
  #   get "/learning/progress", LearningController, :progress
  #   post "/learning/complete", LearningController, :complete_lesson
  #
  #   # System status API
  #   get "/system/status", SystemController, :status
  #   get "/system/ethics", SystemController, :ethics_status
  #   get "/system/audit", SystemController, :audit_log
  # end

  # Development routes
  if Application.compile_env(:prismatic_dark, :dev_routes) do
    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: PrismaticDarkWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
