defmodule PrismaticWeb.DevTools.CoverageLive do
  @moduledoc """
  Test coverage reporting dashboard for development.
  """

  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Test Coverage")
     |> assign(:coverage_data, get_coverage_data())}
  end

  @impl Phoenix.LiveView
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  defp get_coverage_data do
    # Mock coverage data - in production this would fetch from ExCoveralls
    %{
      overall: 85.3,
      modules: [
        %{name: "PrismaticWeb.Router", coverage: 92.1},
        %{name: "PrismaticWeb.HealthController", coverage: 88.7},
        %{name: "PrismaticWeb.Live.DashboardLive", coverage: 79.3}
      ]
    }
  end
end
