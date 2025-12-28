defmodule PrismaticHawkeyeWeb.Router do
  @moduledoc """
  Router for Hawkeye Web application.

  Provides basic routing infrastructure for Hawkeye Visitor Intelligence interface.
  Routes will be migrated from PrismaticWeb.Router in future issues.
  """

  use PrismaticHawkeyeWeb, :router

  alias PrismaticHawkeyeWeb.Auth

  # Browser pipeline for Hawkeye with session and security
  pipeline :hawkeye_browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {PrismaticHawkeyeWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  # API pipeline for Hawkeye
  pipeline :api do
    plug :accepts, ["json"]
  end

  # Fetch current Hawkeye user from session
  pipeline :fetch_hawkeye_user do
    plug Auth, :fetch_current_hawkeye_user
  end

  # Require authenticated Hawkeye user
  pipeline :require_auth do
    plug Auth, :require_hawkeye_user
  end

  # Redirect if already authenticated
  pipeline :redirect_if_authenticated do
    plug Auth, :redirect_if_hawkeye_authenticated
  end

  # Public authentication routes (redirect to dashboard if already logged in)
  scope "/", PrismaticHawkeyeWeb do
    pipe_through [:hawkeye_browser, :fetch_hawkeye_user, :redirect_if_authenticated]

    get "/login", HawkeyeAuthController, :login
    post "/login", HawkeyeAuthController, :create_session
    get "/register", HawkeyeAuthController, :register
    post "/register", HawkeyeAuthController, :create_register
  end

  # Protected routes (require authentication)
  scope "/", PrismaticHawkeyeWeb do
    pipe_through [:hawkeye_browser, :fetch_hawkeye_user, :require_auth]

    get "/dashboard", HawkeyeDashboardController, :index
    post "/logout", HawkeyeAuthController, :logout
  end

  # Basic routes - minimal for endpoint functionality
  scope "/", PrismaticHawkeyeWeb do
    pipe_through :hawkeye_browser

    # Placeholder landing page - returns simple status
    get "/", PageController, :index
  end

  # NOTE: Legacy Prismatic redirects moved to PrismaticWeb.Router (port 4000)
  # /users/log_in and /users/register now redirect from 4000 → 4001

  # Health check endpoint
  scope "/api", PrismaticHawkeyeWeb do
    pipe_through :api

    get "/health", HealthController, :check
  end

  # TODO: Migrate Hawkeye routes from PrismaticWeb.Router in future issues:
  # - GET "/hawkeye/register" - User registration
  # - Live routes: /hawkeye, /hawkeye/analytics, /hawkeye/gdpr, /hawkeye/settings/billing
  # - Session replay routes
end