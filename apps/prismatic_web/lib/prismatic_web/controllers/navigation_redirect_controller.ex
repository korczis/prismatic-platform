defmodule PrismaticWeb.NavigationRedirectController do
  @moduledoc """
  Navigation redirect controller for legacy route compatibility.

  Redirects old route patterns to their new hub-based equivalents,
  maintaining backward compatibility for bookmarked URLs.
  """

  use PrismaticWeb, :controller

  @doc """
  Redirect /osint to /hub/osint
  """
  def osint_to_hub(conn, _params) do
    redirect(conn, to: "/hub/osint")
  end

  @doc """
  Redirect /academy to /hub/academy
  """
  def academy_to_hub(conn, _params) do
    redirect(conn, to: "/hub/academy")
  end

  @doc """
  Redirect /mcp to /hub/mcp
  """
  def mcp_to_hub(conn, _params) do
    redirect(conn, to: "/hub/mcp")
  end

  @doc """
  Redirect /dd to /hub/dd
  """
  def dd_to_hub(conn, _params) do
    redirect(conn, to: "/hub/dd")
  end

  @doc """
  Redirect /perimeter to /hub/perimeter
  """
  def perimeter_to_hub(conn, _params) do
    redirect(conn, to: "/hub/perimeter")
  end

  @doc """
  Redirect /learn to /hub/academy
  """
  def learn_to_hub(conn, _params) do
    redirect(conn, to: "/hub/academy")
  end

  @doc """
  Redirect /health-dashboard to /hub/health
  """
  def health_to_hub(conn, _params) do
    redirect(conn, to: "/hub/health")
  end

  @doc """
  Redirect /ops/center to /hub/ops
  """
  def ops_to_hub(conn, _params) do
    redirect(conn, to: "/hub/ops")
  end
end
