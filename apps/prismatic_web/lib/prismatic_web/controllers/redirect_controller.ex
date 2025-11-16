defmodule PrismaticWeb.RedirectController do
  @moduledoc """
  Controller for handling redirects across the application.

  Provides:
  - API documentation redirects
  - Legacy route redirects
  - SEO-friendly URL canonicalization
  """
  use PrismaticWeb, :controller

  @doc """
  Redirects /docs/api to the SwaggerUI interface at /swaggerui.
  """
  @spec api_docs(term(), term()) :: term()
  def api_docs(conn, _params) do
    redirect(conn, to: "/swaggerui")
  end
end
