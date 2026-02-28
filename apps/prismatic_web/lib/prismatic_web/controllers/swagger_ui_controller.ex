defmodule PrismaticWeb.SwaggerUIController do
  @moduledoc """
  Custom Swagger UI controller with Flowbite theming integration.

  Provides a branded Swagger UI experience that matches the Prismatic Platform
  design system with Flowbite components and styling.
  """

  use PrismaticWeb, :controller

  @doc """
  Renders the custom Swagger UI with Flowbite theming.

  Features:
  - Prismatic Platform branding and colors
  - Flowbite design system integration
  - Dark mode support
  - Responsive design
  - Custom logo and styling
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    base_url = conn |> Phoenix.Controller.current_url() |> String.replace(~r{/swaggerui/?$}, "")
    spec_url = base_url <> "/api/openapi"

    render(conn, :index, spec_url: spec_url, page_title: "API Documentation")
  end
end
