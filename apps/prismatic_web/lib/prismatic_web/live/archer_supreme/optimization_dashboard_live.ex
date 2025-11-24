defmodule PrismaticWeb.ArcherSupreme.OptimizationDashboardLive do
  @moduledoc """
  LiveView for ARCHER SUPREME Nabla Domain Adapter with convergence visualization.

  Task T9.2: LiveView optimization dashboard with convergence visualization

  Pattern Library Reference:
  - Module: PrismaticPatterns.ArcherSupreme.Adapters.NablaDomainAdapter
  - Convergence Criteria: gradient_norm, function_change, parameter_change
  - Constraints: box, equality, inequality
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Optimization Dashboard")
     |> assign(:active_optimizations, fetch_active_optimizations())
     |> assign(:convergence_metrics, fetch_convergence_metrics())}
  end

  defp fetch_active_optimizations do
    [
      %{id: "opt-001", name: "Gradient Descent", type: :gradient_optimization, progress: 85, convergence: 0.92},
      %{id: "opt-002", name: "Neural Network Tuning", type: :hyperparameter_tuning, progress: 60, convergence: 0.78},
      %{id: "opt-003", name: "Statistical Model Fit", type: :statistical_modeling, progress: 95, convergence: 0.98}
    ]
  end

  defp fetch_convergence_metrics do
    %{
      gradient_norm: 1.2e-7,
      function_change: 3.4e-8,
      parameter_change: 2.1e-7,
      iterations: 142,
      convergence_status: :converged
    }
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900 p-8">
      <h1 class="text-3xl font-bold mb-8 text-gray-900 dark:text-white">Optimization Dashboard</h1>
      <div class="bg-white dark:bg-gray-800 p-6 rounded-lg shadow mb-8">
        <h2 class="text-xl font-semibold mb-4 text-gray-900 dark:text-white">Convergence Metrics</h2>
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div>
            <p class="text-sm text-gray-600 dark:text-gray-400">Gradient Norm</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white">
              {:erlang.float_to_binary(@convergence_metrics.gradient_norm, decimals: 8)}
            </p>
          </div>
          <div>
            <p class="text-sm text-gray-600 dark:text-gray-400">Function Change</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white">
              {:erlang.float_to_binary(@convergence_metrics.function_change, decimals: 8)}
            </p>
          </div>
          <div>
            <p class="text-sm text-gray-600 dark:text-gray-400">Parameter Change</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white">
              {:erlang.float_to_binary(@convergence_metrics.parameter_change, decimals: 8)}
            </p>
          </div>
          <div>
            <p class="text-sm text-gray-600 dark:text-gray-400">Iterations</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white">{@convergence_metrics.iterations}</p>
          </div>
        </div>
        <div class="mt-4 p-4 bg-green-50 dark:bg-green-900/20 rounded-lg border border-green-200 dark:border-green-800">
          <p class="text-green-800 dark:text-green-200 font-semibold">
            Status: {String.upcase(to_string(@convergence_metrics.convergence_status))}
          </p>
        </div>
      </div>
      <div class="space-y-4">
        <%= for opt <- @active_optimizations do %>
          <div class="bg-white dark:bg-gray-800 p-6 rounded-lg shadow">
            <div class="flex justify-between items-center mb-4">
              <div>
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white">{opt.name}</h3>
                <p class="text-sm text-gray-600 dark:text-gray-400">
                  {String.replace(to_string(opt.type), "_", " ") |> String.capitalize()}
                </p>
              </div>
              <span class="text-2xl font-bold text-blue-600">{opt.progress}%</span>
            </div>
            <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3 mb-2">
              <div class="bg-blue-600 h-3 rounded-full" style={"width: #{opt.progress}%"}></div>
            </div>
            <p class="text-sm text-gray-600 dark:text-gray-400">Convergence: {trunc(opt.convergence * 100)}%</p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end
