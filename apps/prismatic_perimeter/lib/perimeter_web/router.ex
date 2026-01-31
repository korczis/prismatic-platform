defmodule PerimeterWeb.Router do
  @moduledoc """
  Router for Prismatic Perimeter standalone web server.

  Provides Swagger UI and API endpoints for External Attack Surface Management.
  """

  use Phoenix.Router
  import Plug.Conn
  import Phoenix.Controller

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
  end

  # Health check endpoint
  scope "/", PerimeterWeb do
    pipe_through :api

    get "/health", HealthController, :index
  end

  # Swagger UI documentation
  scope "/api/perimeter" do
    pipe_through :browser

    get "/docs", PerimeterWeb.DocsController, :index
  end

  # API endpoints will be added here
  scope "/api/perimeter" do
    pipe_through :api

    # OpenAPI spec endpoint
    get "/openapi.json", PerimeterWeb.OpenAPIController, :spec
  end
end
