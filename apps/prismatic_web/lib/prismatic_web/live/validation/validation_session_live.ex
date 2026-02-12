defmodule PrismaticWeb.ValidationSessionLive do
  @moduledoc """
  Session detail view - displays complete validation results for a specific session.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Validation.Orchestrator

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => session_id}, _session, socket) do
    if connected?(socket) do
      Process.send_after(self(), :update, 1000)
    end

    {:ok,
     socket
     |> assign(:page_title, "Session: #{session_id}")
     |> assign(:current_page, :validation)
     |> assign(:session_id, session_id)
     |> load_result()}
  end

  @impl true
  def handle_info(:update, socket) do
    Process.send_after(self(), :update, 2000)
    {:noreply, load_result(socket)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <h1 class="text-2xl font-bold mb-6">Session: {@session_id}</h1>

      <%= if @result do %>
        <div class="space-y-6">
          <!-- Status -->
          <div class="p-4 bg-white/[0.03] border rounded">
            <h2 class="text-lg font-semibold mb-2">Status</h2>
            <p class="text-sm">{@result.status}</p>
          </div>
          
    <!-- Overall Confidence -->
          <div class="p-4 bg-white/[0.03] border rounded">
            <h2 class="text-lg font-semibold mb-2">Overall Confidence</h2>
            <p class="text-3xl font-bold text-blue-600">
              {Float.round(@result.overall_confidence * 100, 1)}%
            </p>
          </div>
          
    <!-- Individual Results -->
          <%= if @result.individual_results.prolog do %>
            <div class="p-4 bg-white/[0.03] border rounded">
              <h3 class="font-semibold mb-2">Prolog Result</h3>
              <pre class="text-xs bg-white/[0.03] p-2 rounded overflow-auto"><%= Jason.encode!(@result.individual_results.prolog, pretty: true) %></pre>
            </div>
          <% end %>

          <%= if @result.individual_results.lean do %>
            <div class="p-4 bg-white/[0.03] border rounded">
              <h3 class="font-semibold mb-2">Lean4 Result</h3>
              <pre class="text-xs bg-white/[0.03] p-2 rounded overflow-auto"><%= Jason.encode!(@result.individual_results.lean, pretty: true) %></pre>
            </div>
          <% end %>

          <%= if @result.individual_results.nabla do %>
            <div class="p-4 bg-white/[0.03] border rounded">
              <h3 class="font-semibold mb-2">Nabla Result</h3>
              <pre class="text-xs bg-white/[0.03] p-2 rounded overflow-auto"><%= Jason.encode!(@result.individual_results.nabla, pretty: true) %></pre>
            </div>
          <% end %>
          
    <!-- Metadata -->
          <div class="p-4 bg-white/[0.03] border rounded">
            <h2 class="text-lg font-semibold mb-2">Metadata</h2>
            <pre class="text-xs bg-white/[0.03] p-2 rounded overflow-auto"><%= Jason.encode!(@result.metadata, pretty: true) %></pre>
          </div>
        </div>
      <% else %>
        <p class="text-gray-500">Session not found or still processing...</p>
      <% end %>
    </div>
    """
  end

  defp load_result(socket) do
    result =
      case Orchestrator.get_result(socket.assigns.session_id) do
        {:ok, res} -> res
        _ -> nil
      end

    assign(socket, :result, result)
  end
end
