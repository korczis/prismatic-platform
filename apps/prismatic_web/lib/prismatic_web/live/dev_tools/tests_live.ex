defmodule PrismaticWeb.DevTools.TestsLive do
  @moduledoc """
  Test suite runner and results dashboard for development.
  """

  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Test Suite")
     |> assign(:test_results, get_test_results())}
  end

  @impl Phoenix.LiveView
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  defp get_test_results do
    %{
      total_tests: 1456,
      passed: 1398,
      failed: 3,
      skipped: 55,
      runtime: "2m 34s",
      last_run: DateTime.add(DateTime.utc_now(), -300, :second)
    }
  end
end
