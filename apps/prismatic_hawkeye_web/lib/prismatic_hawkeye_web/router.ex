defmodule PrismaticHawkeyeWeb.Router do
  @moduledoc """
  Router for Hawkeye Web application - STATIC HTML MODE

  Serves only the landing page HTML without database dependencies.
  For user's visual inspection only.
  """

  use PrismaticHawkeyeWeb, :router

  # Minimal browser pipeline - no auth, no database
  pipeline :hawkeye_browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {PrismaticHawkeyeWeb.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
  end

  # Basic routes - static HTML landing page only
  scope "/", PrismaticHawkeyeWeb do
    pipe_through(:hawkeye_browser)

    # Static landing page - no database dependencies
    get("/", PageController, :index)

    # Auth routes (stubs for route verification - redirects to landing page in static mode)
    get("/login", PageController, :index)
    post("/login", PageController, :index)
    get("/register", PageController, :index)
    post("/register", PageController, :index)
    get("/logout", PageController, :index)
    get("/dashboard", PageController, :index)
  end
end
