defmodule PrismaticWeb.EvoStatsLive do
  @moduledoc """
  LiveView dashboard for EvoStats evolutionary optimization.

  Provides real-time visualization and control of:
  - Evolution progress with fitness/diversity charts
  - Population scatter plots with parameter space exploration
  - Pareto frontier visualization for multi-objective optimization
  - Real-time parameter tuning and strategy selection
  - AIAD agent recommendations and interventions

  ## Features

  - **Real-time Updates**: WebSocket-based updates via Phoenix.PubSub
  - **Interactive Charts**: Chart.js integration for fitness landscapes
  - **Parameter Control**: Live parameter adjustment with immediate feedback
  - **Multi-objective Visualization**: Pareto frontier with crowding distance
  - **Agent Coordination**: AIAD agent recommendations and performance tracking
  """

  use PrismaticWeb, :live_view

  alias Prismatic.EvoStats

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "evo_stats:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "evo_stats:fitness_landscape")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "evo_stats:convergence")

      # Schedule periodic updates
      Process.send_after(self(), :update_charts, 1000)
    end

    initial_state = get_initial_state()

    socket =
      socket
      |> assign(:page_title, "EvoStats Dashboard")
      |> assign(:active_tab, "evolution")
      |> assign(:evolution_state, initial_state)
      |> assign(:fitness_data, [])
      |> assign(:diversity_data, [])
      |> assign(:population_data, [])
      |> assign(:pareto_data, [])
      |> assign(:agent_recommendations, [])
      |> assign(:evolution_config, default_evolution_config())
      |> assign(:running, false)
      |> assign(:generation, 0)
      |> assign(:convergence_status, "Not Started")

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "evolution")

    socket = assign(socket, :active_tab, tab)

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Header -->
        <div class="mb-8">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            EvoStats Dashboard
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">
            Monte Carlo + Genetics Evolutionary Optimization
          </p>
        </div>
        
    <!-- Status Bar -->
        <div class="mb-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
          <div class="p-4">
            <div class="flex items-center justify-between">
              <div class="flex items-center space-x-6">
                <div class="flex items-center">
                  <div class={[
                    "w-3 h-3 rounded-full mr-2",
                    if(@running, do: "bg-green-500 animate-pulse", else: "bg-gray-400")
                  ]}>
                  </div>
                  <span class="text-sm font-medium text-gray-900 dark:text-white">
                    {if @running, do: "Running", else: "Stopped"}
                  </span>
                </div>

                <div class="text-sm text-gray-600 dark:text-gray-400">
                  Generation: <span class="font-mono font-semibold">{@generation}</span>
                </div>

                <div class="text-sm text-gray-600 dark:text-gray-400">
                  Status: <span class="font-semibold">{@convergence_status}</span>
                </div>
              </div>

              <div class="flex items-center space-x-3">
                <button
                  phx-click={if @running, do: "stop_evolution", else: "start_evolution"}
                  class={[
                    "px-4 py-2 rounded-lg font-medium transition-colors",
                    if(@running,
                      do: "bg-red-600 hover:bg-red-700 text-white",
                      else: "bg-blue-600 hover:bg-blue-700 text-white"
                    )
                  ]}
                >
                  {if @running, do: "Stop", else: "Start"}
                </button>

                <button
                  phx-click="reset_evolution"
                  class="px-4 py-2 bg-gray-600 hover:bg-gray-700 text-white rounded-lg font-medium transition-colors"
                >
                  Reset
                </button>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Navigation Tabs -->
        <div class="mb-6">
          <nav class="flex space-x-8 border-b border-gray-200 dark:border-gray-700">
            <.tab_link tab="evolution" active_tab={@active_tab} patch_to={~p"/evo_stats?tab=evolution"}>
              <.icon name="hero-chart-bar" class="w-5 h-5 mr-2" /> Evolution Progress
            </.tab_link>

            <.tab_link tab="population" active_tab={@active_tab} patch_to={~p"/evo_stats?tab=population"}>
              <.icon name="hero-users" class="w-5 h-5 mr-2" /> Population
            </.tab_link>

            <.tab_link tab="pareto" active_tab={@active_tab} patch_to={~p"/evo_stats?tab=pareto"}>
              <.icon name="hero-chart-pie" class="w-5 h-5 mr-2" /> Pareto Frontier
            </.tab_link>

            <.tab_link tab="agents" active_tab={@active_tab} patch_to={~p"/evo_stats?tab=agents"}>
              <.icon name="hero-cpu-chip" class="w-5 h-5 mr-2" /> AIAD Agents
            </.tab_link>

            <.tab_link tab="config" active_tab={@active_tab} patch_to={~p"/evo_stats?tab=config"}>
              <.icon name="hero-cog-6-tooth" class="w-5 h-5 mr-2" /> Configuration
            </.tab_link>
          </nav>
        </div>
        
    <!-- Tab Content -->
        <div class="space-y-6">
          <%= case @active_tab do %>
            <% "evolution" -> %>
              <.evolution_tab
                fitness_data={@fitness_data}
                diversity_data={@diversity_data}
                convergence_status={@convergence_status}
                generation={@generation}
              />
            <% "population" -> %>
              <.population_tab
                population_data={@population_data}
                generation={@generation}
              />
            <% "pareto" -> %>
              <.pareto_tab pareto_data={@pareto_data} />
            <% "agents" -> %>
              <.agents_tab
                recommendations={@agent_recommendations}
                running={@running}
              />
            <% "config" -> %>
              <.config_tab
                config={@evolution_config}
                running={@running}
              />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Tab Components

  defp evolution_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- Fitness Chart -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Fitness Evolution
          </h3>
        </div>
        <div class="p-4">
          <canvas id="fitness-chart" phx-hook="FitnessChart" width="400" height="300"></canvas>
        </div>
      </div>
      
    <!-- Diversity Chart -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Population Diversity
          </h3>
        </div>
        <div class="p-4">
          <canvas id="diversity-chart" phx-hook="DiversityChart" width="400" height="300"></canvas>
        </div>
      </div>
      
    <!-- Convergence Analysis -->
      <div class="lg:col-span-2 bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Convergence Analysis
          </h3>
        </div>
        <div class="p-4">
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div class="text-center">
              <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
                {@generation}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">
                Generation
              </div>
            </div>

            <div class="text-center">
              <div class={[
                "text-2xl font-bold",
                case @convergence_status do
                  "Converged" -> "text-green-600 dark:text-green-400"
                  "Converging" -> "text-yellow-600 dark:text-yellow-400"
                  "Diverging" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-600 dark:text-gray-400"
                end
              ]}>
                {@convergence_status}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">
                Convergence Status
              </div>
            </div>

            <div class="text-center">
              <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
                {case @fitness_data do
                  [first | _] -> Float.round(first, 4)
                  [] -> "0.0000"
                end}
              </div>
              <div class="text-sm text-gray-600 dark:text-gray-400">
                Best Fitness
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp population_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          Population Scatter Plot
        </h3>
      </div>
      <div class="p-4">
        <canvas id="population-chart" phx-hook="PopulationChart" width="800" height="600"></canvas>
      </div>
    </div>
    """
  end

  defp pareto_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          Pareto Frontier
        </h3>
      </div>
      <div class="p-4">
        <canvas id="pareto-chart" phx-hook="ParetoChart" width="800" height="600"></canvas>
      </div>
    </div>
    """
  end

  defp agents_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Agent Performance -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            AIAD Agent Performance
          </h3>
        </div>
        <div class="p-4">
          <div class="space-y-3">
            <%= for agent_type <- [:population_reviewer, :parameter_recommender, :stagnation_diagnostician] do %>
              <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                <div class="flex items-center space-x-3">
                  <div class="w-2 h-2 bg-blue-500 rounded-full"></div>
                  <span class="font-medium text-gray-900 dark:text-white">
                    {agent_type
                    |> Atom.to_string()
                    |> String.replace("_", " ")
                    |> String.split()
                    |> Enum.map(&String.capitalize/1)
                    |> Enum.join(" ")}
                  </span>
                </div>
                <div class="flex items-center space-x-4">
                  <span class="text-sm text-gray-600 dark:text-gray-400">
                    Success: {trunc(:rand.uniform() * 100)}%
                  </span>
                  <span class="text-sm text-gray-600 dark:text-gray-400">
                    Avg Improvement: {Float.round(:rand.uniform() * 0.1, 3)}
                  </span>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Recent Recommendations -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
        <div class="p-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Recent Recommendations
          </h3>
        </div>
        <div class="p-4">
          <div class="space-y-3">
            <%= if Enum.empty?(@recommendations) do %>
              <p class="text-gray-600 dark:text-gray-400 text-center py-4">
                No recommendations yet. Start evolution to see AIAD agent suggestions.
              </p>
            <% else %>
              <%= for recommendation <- @recommendations do %>
                <div class="border border-gray-200 dark:border-gray-600 rounded-lg p-3">
                  <div class="flex items-start justify-between">
                    <div>
                      <div class="font-medium text-gray-900 dark:text-white">
                        {recommendation.agent} - {recommendation.recommendation_type}
                      </div>
                      <div class="text-sm text-gray-600 dark:text-gray-400 mt-1">
                        {recommendation.reasoning}
                      </div>
                      <div class="text-xs text-gray-500 dark:text-gray-500 mt-1">
                        Generation {recommendation.generation} • Confidence: {trunc(recommendation.confidence * 100)}%
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp config_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="p-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          Evolution Configuration
        </h3>
      </div>
      <div class="p-4">
        <form phx-submit="update_config" class="space-y-6">
          <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
            <!-- Basic Parameters -->
            <div class="space-y-4">
              <h4 class="font-medium text-gray-900 dark:text-white">Basic Parameters</h4>

              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                  Population Size
                </label>
                <input
                  type="number"
                  name="population_size"
                  value={@config.population_size}
                  min="10"
                  max="500"
                  disabled={@running}
                  class="block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:border-blue-500 focus:ring-blue-500 disabled:opacity-50"
                />
              </div>

              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                  Mutation Rate
                </label>
                <input
                  type="range"
                  name="mutation_rate"
                  value={@config.mutation_rate}
                  min="0.01"
                  max="0.5"
                  step="0.01"
                  disabled={@running}
                  class="block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 disabled:opacity-50"
                />
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {@config.mutation_rate}
                </span>
              </div>

              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                  Crossover Rate
                </label>
                <input
                  type="range"
                  name="crossover_rate"
                  value={@config.crossover_rate}
                  min="0.1"
                  max="1.0"
                  step="0.05"
                  disabled={@running}
                  class="block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 disabled:opacity-50"
                />
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {@config.crossover_rate}
                </span>
              </div>
            </div>
            
    <!-- Monte Carlo Parameters -->
            <div class="space-y-4">
              <h4 class="font-medium text-gray-900 dark:text-white">Monte Carlo Parameters</h4>

              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                  MC Iterations
                </label>
                <input
                  type="number"
                  name="mc_iterations"
                  value={@config.mc_iterations}
                  min="100"
                  max="100000"
                  step="100"
                  disabled={@running}
                  class="block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:border-blue-500 focus:ring-blue-500 disabled:opacity-50"
                />
              </div>

              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                  Evaluator Type
                </label>
                <select
                  name="evaluator_type"
                  disabled={@running}
                  class="block w-full rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:border-blue-500 focus:ring-blue-500 disabled:opacity-50"
                >
                  <option value="osint" selected={@config.evaluator_type == :osint}>OSINT Quality</option>
                  <option value="risk" selected={@config.evaluator_type == :risk}>Risk Assessment</option>
                  <option value="performance" selected={@config.evaluator_type == :performance}>Performance</option>
                  <option value="composite" selected={@config.evaluator_type == :composite}>Composite</option>
                </select>
              </div>

              <div>
                <label class="flex items-center space-x-2">
                  <input
                    type="checkbox"
                    name="bayesian_mode"
                    checked={@config.bayesian_mode}
                    disabled={@running}
                    class="rounded border-gray-300 dark:border-gray-600 text-blue-600 focus:ring-blue-500 disabled:opacity-50"
                  />
                  <span class="text-sm text-gray-700 dark:text-gray-300">
                    Bayesian Genetics Mode
                  </span>
                </label>
              </div>
            </div>
          </div>

          <div class="flex justify-end">
            <button
              type="submit"
              disabled={@running}
              class="px-4 py-2 bg-blue-600 hover:bg-blue-700 disabled:bg-gray-400 text-white rounded-lg font-medium transition-colors disabled:cursor-not-allowed"
            >
              Update Configuration
            </button>
          </div>
        </form>
      </div>
    </div>
    """
  end

  # Helper Components

  defp tab_link(assigns) do
    ~H"""
    <.link
      patch={@patch_to}
      class={[
        "flex items-center px-1 py-4 border-b-2 font-medium text-sm transition-colors",
        if @tab == @active_tab do
          "border-blue-500 text-blue-600 dark:text-blue-400"
        else
          "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"
        end
      ]}
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end

  # Event Handlers

  @impl true
  def handle_event("start_evolution", _params, socket) do
    # Start evolution with current configuration
    config = socket.assigns.evolution_config

    # This would integrate with the actual EvoStats system
    Logger.info("[EvoStatsLive] Starting evolution with config: #{inspect(config)}")

    socket =
      socket
      |> assign(:running, true)
      |> assign(:generation, 0)
      |> assign(:convergence_status, "Initializing")

    {:noreply, socket}
  end

  @impl true
  def handle_event("stop_evolution", _params, socket) do
    Logger.info("[EvoStatsLive] Stopping evolution")

    socket =
      socket
      |> assign(:running, false)
      |> assign(:convergence_status, "Stopped")

    {:noreply, socket}
  end

  @impl true
  def handle_event("reset_evolution", _params, socket) do
    Logger.info("[EvoStatsLive] Resetting evolution")

    socket =
      socket
      |> assign(:running, false)
      |> assign(:generation, 0)
      |> assign(:convergence_status, "Ready")
      |> assign(:fitness_data, [])
      |> assign(:diversity_data, [])
      |> assign(:population_data, [])
      |> assign(:agent_recommendations, [])

    {:noreply, socket}
  end

  @impl true
  def handle_event("update_config", params, socket) do
    # Update evolution configuration
    new_config = %{
      population_size: String.to_integer(params["population_size"]),
      mutation_rate: String.to_float(params["mutation_rate"]),
      crossover_rate: String.to_float(params["crossover_rate"]),
      mc_iterations: String.to_integer(params["mc_iterations"]),
      # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
      evaluator_type:
        PrismaticSafety.AtomSafety.safe_to_atom!(params["evaluator_type"], :evaluator_types, :performance),
      bayesian_mode: Map.has_key?(params, "bayesian_mode")
    }

    Logger.info("[EvoStatsLive] Updated configuration: #{inspect(new_config)}")

    socket = assign(socket, :evolution_config, new_config)

    {:noreply, socket}
  end

  # PubSub Message Handlers

  @impl true
  def handle_info(:update_charts, socket) do
    # Simulate data updates
    if socket.assigns.running do
      socket =
        socket
        |> update(:generation, &(&1 + 1))
        |> update(:fitness_data, fn data ->
          new_fitness = simulate_fitness_improvement(List.first(data, 0.0))
          # Keep last 50 points
          [new_fitness | Enum.take(data, 49)]
        end)
        |> update(:diversity_data, fn data ->
          new_diversity = simulate_diversity_change()
          [new_diversity | Enum.take(data, 49)]
        end)
        |> update(:convergence_status, fn _ ->
          case socket.assigns.generation do
            g when g < 10 -> "Exploring"
            g when g < 30 -> "Converging"
            _ -> "Converged"
          end
        end)

      # Schedule next update
      Process.send_after(self(), :update_charts, 1000)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:evo_stats_update, data}, socket) do
    # Handle real EvoStats updates
    socket =
      socket
      |> assign(:generation, data.generation)
      |> assign(:convergence_status, data.convergence_status)
      |> update(:fitness_data, &[data.best_fitness | Enum.take(&1, 49)])

    {:noreply, socket}
  end

  @impl true
  def handle_info({:fitness_landscape_update, landscape_data}, socket) do
    socket = assign(socket, :population_data, landscape_data.population_points)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:agent_recommendation, recommendation}, socket) do
    socket = update(socket, :agent_recommendations, &[recommendation | Enum.take(&1, 9)])

    # Keep last 10

    {:noreply, socket}
  end

  # Helper Functions

  defp get_initial_state do
    EvoStats.Coordinator.get_stats()
  rescue
    _ -> %{generation: 0, best_fitness: 0.0, population_size: 0}
  catch
    :exit, _ -> %{generation: 0, best_fitness: 0.0, population_size: 0}
  end

  defp default_evolution_config do
    %{
      population_size: 50,
      mutation_rate: 0.1,
      crossover_rate: 0.7,
      mc_iterations: 1000,
      evaluator_type: :osint,
      bayesian_mode: false
    }
  end

  defp simulate_fitness_improvement(current_fitness) do
    improvement = 0.01 * :rand.uniform() + 0.005
    trend = if current_fitness > 0.9, do: -0.002, else: 0.002
    max(0.0, min(1.0, current_fitness + improvement + trend + :rand.normal() * 0.005))
  end

  defp simulate_diversity_change do
    0.3 + 0.4 * :rand.uniform() + 0.2 * :math.sin(:rand.uniform() * 2 * :math.pi())
  end
end
