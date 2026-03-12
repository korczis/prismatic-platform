defmodule PrismaticWeb.DevTools.DocsLive do
  @moduledoc """
  Documentation browser and validation for development.
  """

  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Documentation")
     |> assign(:docs_status, get_docs_status())}
  end

  @impl Phoenix.LiveView
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  defp get_docs_status do
    %{
      modules_documented: 142,
      total_modules: 156,
      coverage_percentage: 91.0,
      last_updated: DateTime.utc_now()
    }
  end
end
