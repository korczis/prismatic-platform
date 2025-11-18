defmodule PrismaticWeb.Components.Telemetry.AbStatisticsComponent do
  @moduledoc """
  Mycelial Component: A/B Test Statistics

  ## Mycelial Architecture Pattern

  This component represents an **experiment analysis node** in the telemetry network:

  - **Input Hyphae**: Receives ab_statistics from parent
  - **Processing**: Statistical analysis per cohort
  - **Output**: Test run cards and cohort comparison table
  - **Evolution**: Tracks experimental fitness across cohorts

  ## Nutrient Structure

  The ab_statistics map contains:
  - `total_runs`: Integer - total experiment executions
  - `by_cohort`: Map of cohort-specific statistics
    - Each cohort has: %{count: n, mean: f, std_dev: f}

  ## Usage

      <.ab_statistics ab_statistics={@ab_statistics} />

  """
  use Phoenix.Component

  import PrismaticWeb.CoreComponents, except: [stat_card: 1]

  attr :ab_statistics, :map, required: true, doc: "A/B test statistics data"

  @spec ab_statistics(term()) :: term()
  def ab_statistics(assigns) do
    ~H"""
    <div class="mb-6">
      <h2 class="text-2xl font-semibold text-gray-900 dark:text-white mb-4">
        A/B Test Statistics
      </h2>

      <%= if map_size(@ab_statistics) == 0 do %>
        <.empty_state message="No A/B test results recorded yet" />
      <% else %>
        <!-- Summary Cards Grid -->
        <div class="grid grid-cols-1 md:grid-cols-2 gap-4 mb-4">
          <.stat_card
            title="Total Runs"
            value={@ab_statistics.total_runs}
            icon="hero-beaker"
            icon_color="text-purple-500"
          />

          <.stat_card
            title="Active Cohorts"
            value={map_size(@ab_statistics.by_cohort)}
            icon="hero-user-group"
            icon_color="text-indigo-500"
          />
        </div>
        
    <!-- Cohort Statistics Table -->
        <.cohorts_table cohorts={@ab_statistics.by_cohort} />
      <% end %>
    </div>
    """
  end

  # Private Components

  attr :title, :string, required: true
  attr :value, :integer, required: true
  attr :icon, :string, required: true
  attr :icon_color, :string, required: true

  defp stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <h3 class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</h3>
        <.icon name={@icon} class={"w-5 h-5 #{@icon_color}"} />
      </div>
      <p class="text-3xl font-bold text-gray-900 dark:text-white">
        {@value}
      </p>
    </div>
    """
  end

  attr :cohorts, :map, required: true

  defp cohorts_table(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
      <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white">
          Statistics by Cohort
        </h3>
      </div>
      <div class="overflow-x-auto">
        <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <th scope="col" class="px-6 py-3">Cohort</th>
              <th scope="col" class="px-6 py-3">Runs</th>
              <th scope="col" class="px-6 py-3">Mean</th>
              <th scope="col" class="px-6 py-3">Std Deviation</th>
              <th scope="col" class="px-6 py-3">Fitness</th>
            </tr>
          </thead>
          <tbody>
            <%= for {cohort, stats} <- @cohorts do %>
              <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
                <td class="px-6 py-4 font-medium text-gray-900 dark:text-white capitalize">
                  {cohort}
                </td>
                <td class="px-6 py-4">{stats.count}</td>
                <td class="px-6 py-4">{Float.round(stats.mean, 3)}</td>
                <td class="px-6 py-4">{Float.round(stats.std_dev, 3)}</td>
                <td class="px-6 py-4">
                  <.fitness_badge fitness={calculate_fitness(stats)} />
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  attr :fitness, :float, required: true

  defp fitness_badge(assigns) do
    {badge_class, label} = fitness_class_and_label(assigns.fitness)

    assigns = assign(assigns, :badge_class, badge_class)
    assigns = assign(assigns, :label, label)

    ~H"""
    <span class={"px-2 py-1 rounded text-xs font-medium #{@badge_class}"}>
      {@label}
    </span>
    """
  end

  attr :message, :string, required: true

  defp empty_state(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 text-center">
      <p class="text-gray-500 dark:text-gray-400">{@message}</p>
    </div>
    """
  end

  # Helper Functions

  defp calculate_fitness(%{mean: mean, std_dev: std_dev, count: count}) do
    # Fitness score: higher mean with lower variance and more samples = better
    # Normalize: mean * sample_weight / (std_dev + epsilon)
    sample_weight = :math.log(count + 1) / :math.log(10)
    epsilon = 0.01

    mean * sample_weight / (std_dev + epsilon)
  end

  defp fitness_class_and_label(fitness) when fitness >= 2.0,
    do: {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300", "Excellent"}

  defp fitness_class_and_label(fitness) when fitness >= 1.0,
    do: {"bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300", "Good"}

  defp fitness_class_and_label(fitness) when fitness >= 0.5,
    do: {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300", "Fair"}

  defp fitness_class_and_label(_fitness), do: {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300", "Poor"}
end
