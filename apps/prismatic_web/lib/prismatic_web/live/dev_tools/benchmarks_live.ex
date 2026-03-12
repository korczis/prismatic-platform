defmodule PrismaticWeb.DevTools.BenchmarksLive do
  @moduledoc """
  Performance benchmarking dashboard for development.
  """

  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Benchmarks")
     |> assign(:benchmark_results, get_benchmark_results())}
  end

  @impl Phoenix.LiveView
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  defp get_benchmark_results do
    [
      %{
        name: "Database Query Performance",
        avg_time: "12.3ms",
        ops_per_sec: 813,
        status: :good
      },
      %{
        name: "API Response Time",
        avg_time: "45.2ms",
        ops_per_sec: 221,
        status: :good
      },
      %{
        name: "LiveView Mount Time",
        avg_time: "89.1ms",
        ops_per_sec: 112,
        status: :warning
      }
    ]
  end
end
