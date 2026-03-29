defmodule PrismaticWeb.Demo.AgentsDemoLive do
  @moduledoc """
  Simulated multi-agent decision visualization.

  Shows how multiple agents coordinate, vote, and reach consensus
  on investigation decisions. All data is synthetic.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Demo.SimulationEngine

  @impl true
  def mount(_params, _session, socket) do
    {:ok, result} = SimulationEngine.simulate(:agent_decision, %{target: "investigation-001"})

    socket =
      socket
      |> assign(:page_title, "Agent Decision Demo")
      |> assign(:result, result)
      |> assign(:show_detail, nil)

    {:ok, socket}
  end

  @impl true
  def handle_event("rerun", _params, socket) do
    # Re-run with different input to show different execution ID
    input = %{target: "investigation-#{:erlang.unique_integer([:positive])}"}
    {:ok, result} = SimulationEngine.simulate(:agent_decision, input)
    {:noreply, assign(socket, :result, result)}
  end

  @impl true
  def handle_event("toggle_detail", %{"agent" => agent_name}, socket) do
    new_detail = if socket.assigns.show_detail == agent_name, do: nil, else: agent_name
    {:noreply, assign(socket, :show_detail, new_detail)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <div class="bg-yellow-600 px-4 py-2 text-center text-sm font-medium text-white">
        DEMO MODE - Agent coordination is simulated. No real agent execution.
      </div>

      <div class="container mx-auto px-4 py-8 max-w-5xl">
        <div class="mb-8">
          <.link navigate="/demo" class="text-blue-400 hover:text-blue-300 text-sm">
            &larr; Back to Demo Hub
          </.link>
          <h1 class="text-3xl font-bold text-white mt-2">Multi-Agent Decision Process</h1>
          <p class="text-gray-400 mt-1">
            See how agents coordinate, vote, and reach consensus on decisions.
          </p>
        </div>
        
    <!-- Decision Summary -->
        <div class="bg-gray-800 rounded-xl border border-gray-700 p-6 mb-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-bold text-white">Decision: {Map.get(@result.result, :decision, "N/A")}</h2>
            <button
              phx-click="rerun"
              class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white text-sm rounded-lg"
            >
              Re-run Decision
            </button>
          </div>
          <p class="text-gray-300">{Map.get(@result.result, :reasoning, "")}</p>
          <div class="mt-3 flex gap-4 text-sm">
            <span class="text-gray-400">
              Consensus: <span class="text-white font-medium">{Map.get(@result.result, :consensus, "N/A")}</span>
            </span>
            <span class="text-gray-400">
              Confidence: <span class="text-blue-400 font-medium">{Float.round(@result.confidence * 100, 1)}%</span>
            </span>
          </div>
        </div>
        
    <!-- Agent Votes -->
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4 mb-6">
          <div
            :for={agent <- Map.get(@result.result, :agents_involved, [])}
            phx-click="toggle_detail"
            phx-value-agent={Map.get(agent, :name, "")}
            class="bg-gray-800 rounded-xl border border-gray-700 p-5 cursor-pointer hover:border-blue-500 transition-colors"
          >
            <div class="flex items-center justify-between mb-3">
              <h3 class="text-white font-semibold text-sm">{Map.get(agent, :name, "unknown")}</h3>
              <span class={"px-2 py-1 rounded-full text-xs font-medium #{vote_class(Map.get(agent, :vote, ""))}"}>
                {Map.get(agent, :vote, "N/A")}
              </span>
            </div>
            
    <!-- Confidence Bar -->
            <div class="mb-2">
              <div class="flex justify-between text-xs text-gray-400 mb-1">
                <span>Confidence</span>
                <span>{Float.round((Map.get(agent, :confidence, 0) || 0) * 100, 1)}%</span>
              </div>
              <div class="w-full bg-gray-700 rounded-full h-2">
                <div
                  class="bg-blue-500 rounded-full h-2"
                  style={"width: #{Float.round((Map.get(agent, :confidence, 0) || 0) * 100, 0)}%"}
                >
                </div>
              </div>
            </div>
            
    <!-- Expanded Detail -->
            <div
              :if={@show_detail == Map.get(agent, :name, "")}
              class="mt-3 pt-3 border-t border-gray-700 text-xs text-gray-400"
            >
              <p>Vote: {Map.get(agent, :vote, "N/A")}</p>
              <p>Confidence: {Map.get(agent, :confidence, 0)}</p>
              <p>Source: Synthetic simulation</p>
            </div>
          </div>
        </div>
        
    <!-- Decision Pipeline -->
        <div class="bg-gray-800 rounded-xl border border-gray-700 p-6 mb-6">
          <h2 class="text-lg font-bold text-white mb-4">Decision Pipeline</h2>
          <div class="space-y-3">
            <div
              :for={{step, idx} <- Enum.with_index(@result._trace.decision_path)}
              class="flex items-center gap-3"
            >
              <div class="flex-shrink-0 w-8 h-8 bg-purple-600 rounded-full flex items-center justify-center text-white text-sm font-bold">
                {idx + 1}
              </div>
              <div class="flex-1 bg-gray-700 rounded-lg px-4 py-2">
                <code class="text-purple-400 text-sm">{step}</code>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Trace Footer -->
        <div class="bg-gray-800/50 rounded-lg border border-gray-700/50 p-4 flex items-center justify-between text-xs text-gray-500">
          <span>
            Execution #{@result._trace.execution_id} | {length(Map.get(@result.result, :agents_involved, []))} agents | {@result._trace.duration_us}us
          </span>
          <span class="text-yellow-500 font-medium">SYNTHETIC DATA</span>
        </div>
      </div>
    </div>
    """
  end

  defp vote_class("investigate"), do: "bg-yellow-600/20 text-yellow-300"
  defp vote_class("clear"), do: "bg-green-600/20 text-green-300"
  defp vote_class("escalate"), do: "bg-red-600/20 text-red-300"
  defp vote_class(_), do: "bg-gray-600/20 text-gray-300"
end
