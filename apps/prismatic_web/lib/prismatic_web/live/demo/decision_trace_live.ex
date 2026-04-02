defmodule PrismaticWeb.Demo.DecisionTraceLive do
  @moduledoc """
  Interactive decision trace explorer for demo mode.

  Shows how the Prismatic platform makes decisions through
  multi-agent coordination, confidence scoring, and evidence chains.
  All data is synthetic - no real operations are executed.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Demo.SimulationEngine

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Decision Trace - Demo")
      |> assign(:selected_scenario, :osint_email)
      |> assign(:input, %{})
      |> assign(:result, nil)
      |> assign(:running, false)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => scenario_id}, _uri, socket) do
    scenario =
      case scenario_id do
        "osint-email" -> :osint_email
        "dd-company" -> :dd_company
        "agent-decision" -> :agent_decision
        _ -> :osint_email
      end

    {:noreply, assign(socket, :selected_scenario, scenario)}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("run_simulation", _params, socket) do
    socket = assign(socket, :running, true)

    input = scenario_input(socket.assigns.selected_scenario)

    case SimulationEngine.simulate(socket.assigns.selected_scenario, input) do
      {:ok, result} ->
        {:noreply,
         socket
         |> assign(:result, result)
         |> assign(:input, input)
         |> assign(:running, false)}

      {:error, _reason} ->
        {:noreply, assign(socket, :running, false)}
    end
  end

  @impl true
  def handle_event("select_scenario", %{"scenario" => scenario}, socket) do
    scenario_atom =
      case scenario do
        "osint_email" -> :osint_email
        "dd_company" -> :dd_company
        "agent_decision" -> :agent_decision
        _ -> :osint_email
      end

    {:noreply,
     socket
     |> assign(:selected_scenario, scenario_atom)
     |> assign(:result, nil)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900">
      <!-- Demo Banner -->
      <div class="bg-yellow-600 px-4 py-2 text-center text-sm font-medium text-white">
        DEMO MODE - All data is synthetic. No real external queries are executed.
      </div>

      <div class="container mx-auto px-4 py-8 max-w-5xl">
        <div class="mb-8">
          <.link navigate={~p"/demo"} class="text-blue-400 hover:text-blue-300 text-sm">
            &larr; Back to Demo Hub
          </.link>
          <h1 class="text-3xl font-bold text-white mt-2">Decision Trace Explorer</h1>
          <p class="text-gray-400 mt-1">
            See exactly how the system makes decisions - every step, every score.
          </p>
        </div>
        
    <!-- Scenario Selector -->
        <div class="flex gap-3 mb-8">
          <button
            :for={
              {key, label} <- [
                {"osint_email", "Email OSINT"},
                {"dd_company", "Company DD"},
                {"agent_decision", "Agent Decision"}
              ]
            }
            phx-click="select_scenario"
            phx-value-scenario={key}
            class={[
              "px-4 py-2 rounded-lg text-sm font-medium transition-colors",
              if(to_string(@selected_scenario) == key,
                do: "bg-blue-600 text-white",
                else: "bg-gray-700 text-gray-300 hover:bg-gray-600"
              )
            ]}
          >
            {label}
          </button>
        </div>
        
    <!-- Run Button -->
        <button
          phx-click="run_simulation"
          disabled={@running}
          class="mb-8 px-6 py-3 bg-blue-600 hover:bg-blue-700 disabled:bg-gray-600 text-white font-medium rounded-lg transition-colors"
        >
          {if @running, do: "Running...", else: "Run Simulation"}
        </button>
        
    <!-- Results -->
        <div :if={@result} class="space-y-6">
          <!-- Decision Path -->
          <div class="bg-gray-800 rounded-xl border border-gray-700 p-6">
            <h2 class="text-xl font-bold text-white mb-4">Decision Path</h2>
            <div class="space-y-3">
              <div
                :for={{step, idx} <- Enum.with_index(@result._trace.decision_path)}
                class="flex items-center gap-3"
              >
                <div class="flex-shrink-0 w-8 h-8 bg-blue-600 rounded-full flex items-center justify-center text-white text-sm font-bold">
                  {idx + 1}
                </div>
                <div class="flex-1 bg-gray-700 rounded-lg px-4 py-2">
                  <code class="text-green-400 text-sm">{step}</code>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Metrics -->
          <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
            <div class="bg-gray-800 rounded-xl border border-gray-700 p-4 text-center">
              <p class="text-gray-400 text-xs mb-1">Confidence</p>
              <p class="text-2xl font-bold text-white">
                {Float.round(@result._trace.confidence * 100, 1)}%
              </p>
            </div>
            <div class="bg-gray-800 rounded-xl border border-gray-700 p-4 text-center">
              <p class="text-gray-400 text-xs mb-1">Risk Score</p>
              <p class="text-2xl font-bold text-white">
                {Map.get(@result, :risk_score, 0)}
              </p>
            </div>
            <div class="bg-gray-800 rounded-xl border border-gray-700 p-4 text-center">
              <p class="text-gray-400 text-xs mb-1">Duration</p>
              <p class="text-2xl font-bold text-white">
                {@result._trace.duration_us}&#181;s
              </p>
            </div>
            <div class="bg-gray-800 rounded-xl border border-gray-700 p-4 text-center">
              <p class="text-gray-400 text-xs mb-1">Data Source</p>
              <p class="text-2xl font-bold text-yellow-400">Synthetic</p>
            </div>
          </div>
          
    <!-- Result Data -->
          <div class="bg-gray-800 rounded-xl border border-gray-700 p-6">
            <h2 class="text-xl font-bold text-white mb-4">Result</h2>
            <pre class="text-sm text-gray-300 overflow-x-auto bg-gray-900 rounded-lg p-4"><code><%= Jason.encode!(Map.get(@result, :result, %{}), pretty: true) %></code></pre>
          </div>
          
    <!-- Trace Metadata -->
          <div class="bg-gray-800 rounded-xl border border-gray-700 p-6">
            <h2 class="text-xl font-bold text-white mb-4">Execution Trace</h2>
            <div class="grid grid-cols-2 gap-4 text-sm">
              <div>
                <span class="text-gray-400">Operation:</span>
                <span class="text-white ml-2">{@result._trace.operation}</span>
              </div>
              <div>
                <span class="text-gray-400">Execution ID:</span>
                <span class="text-white ml-2">#{@result._trace.execution_id}</span>
              </div>
              <div>
                <span class="text-gray-400">Input Hash:</span>
                <span class="text-white ml-2">{@result._trace.input_hash}</span>
              </div>
              <div>
                <span class="text-gray-400">Simulated:</span>
                <span class="text-yellow-400 ml-2">true</span>
              </div>
              <div>
                <span class="text-gray-400">Timestamp:</span>
                <span class="text-white ml-2">{@result._trace.timestamp}</span>
              </div>
              <div>
                <span class="text-gray-400">Steps:</span>
                <span class="text-white ml-2">{length(@result._trace.decision_path)}</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp scenario_input(:osint_email), do: %{email: "demo@example-corp.com"}
  defp scenario_input(:dd_company), do: %{company: "Demo Technologies s.r.o.", ico: "12345678"}
  defp scenario_input(:agent_decision), do: %{target: "investigation-001", type: "risk_assessment"}
end
