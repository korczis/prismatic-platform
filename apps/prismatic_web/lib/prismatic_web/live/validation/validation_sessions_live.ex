# OTEL:NO_LOGGING_OK - LiveView list UI, no controller logging needed
defmodule PrismaticWeb.ValidationSessionsLive do
  @moduledoc """
  Sessions list view - displays all active validation sessions.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Validation.Orchestrator

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Process.send_after(self(), :update, 2000)
    end

    {:ok,
     socket
     |> assign(:page_title, "Validation Sessions")
     |> assign(:current_page, :validation)
     |> load_sessions()}
  end

  @impl true
  def handle_info(:update, socket) do
    Process.send_after(self(), :update, 2000)
    {:noreply, load_sessions(socket)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <h1 class="text-2xl font-bold mb-6">Active Validation Sessions</h1>

      <%= if Enum.empty?(@sessions) do %>
        <p class="text-gray-500">No active sessions</p>
      <% else %>
        <div class="space-y-4">
          <%= for session_id <- @sessions do %>
            <.link
              navigate={~p"/validation/sessions/#{session_id}"}
              class="block p-4 bg-white/[0.03] border rounded hover:bg-white/5"
            >
              <div class="font-mono text-sm">{session_id}</div>
            </.link>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp load_sessions(socket) do
    sessions =
      try do
        case Orchestrator.list_sessions() do
          {:ok, list} -> list
          _ -> []
        end
      rescue
        _ -> []
      end

    assign(socket, :sessions, sessions)
  end
end
