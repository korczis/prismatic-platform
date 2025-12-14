defmodule PrismaticWeb.Components.SocietyForm do
  @moduledoc """
  Society orchestration form component for selecting agents, building plans,
  and configuring A/B test parameters.

  UI Contract:
  - Multi-select agent picker with search/filter
  - Plan builder (cohorts A/B, sample_size, stopping_rule, backpressure)
  - IRC/MCP toggle controls with guardrails display
  - Bulk DIFF queue preview with resolver links
  - Launch controls (dry/real mode, progress, cancel)
  """
  use Phoenix.Component
  use PrismaticWeb, :verified_routes

  # CoreComponents and JS not currently needed - no interactive client-side JavaScript
  # or core component usage in this form. If needed in future, uncomment as required.

  attr :society, :map, required: true
  attr :available_agents, :list, default: []
  attr :selected_agents, :list, default: []
  attr :plan_config, :map, default: %{}
  attr :irc_enabled, :boolean, default: false
  attr :mcp_enabled, :boolean, default: false
  attr :diff_queue, :list, default: []
  attr :launch_mode, :string, default: "dry"
  attr :is_launching, :boolean, default: false

  @spec society_orchestration_form(term()) :: term()
  def society_orchestration_form(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          Society Orchestration
        </h3>
        <div class="flex items-center gap-2">
          <span class={"px-2 py-1 text-xs font-medium rounded-full #{society_status_class(@society)}"}>
            {society_status_text(@society)}
          </span>
        </div>
      </div>

      <form phx-submit="launch_society" class="space-y-6">
        <!-- Society Selection -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Society
          </label>
          <select
            name="society_id"
            class="w-full rounded-lg border-gray-300 dark:border-gray-600 dark:bg-gray-700 text-sm"
            value={Map.get(@society, "id", "")}
          >
            <option value="">Select society...</option>
            <option value="lamas" selected={Map.get(@society, "id") == "lamas"}>
              Lamas (Creative Agents)
            </option>
            <option value="wolves" selected={Map.get(@society, "id") == "wolves"}>
              Wolves (Strategic Agents)
            </option>
            <option value="eagles" selected={Map.get(@society, "id") == "eagles"}>
              Eagles (Analysis Agents)
            </option>
          </select>
        </div>
        
    <!-- Agent Multi-Select -->
        <div>
          <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
            Selected Agents ({length(@selected_agents)})
          </label>
          <div class="border border-gray-300 dark:border-gray-600 rounded-lg p-3 max-h-40 overflow-y-auto bg-gray-50 dark:bg-gray-700">
            <%= if Enum.empty?(@selected_agents) do %>
              <p class="text-sm text-gray-500 dark:text-gray-400 italic">No agents selected</p>
            <% else %>
              <div class="flex flex-wrap gap-2">
                <div
                  :for={agent <- @selected_agents}
                  class="flex items-center gap-1 px-2 py-1 bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 rounded text-xs"
                >
                  <span>{Map.get(agent, "name") || Map.get(agent, :name)}</span>
                  <button
                    type="button"
                    phx-click="remove_agent"
                    phx-value-agent-id={Map.get(agent, "id") || Map.get(agent, :id)}
                    class="text-blue-600 hover:text-blue-800 dark:text-blue-300 dark:hover:text-blue-100"
                  >
                    ×
                  </button>
                </div>
              </div>
            <% end %>
          </div>
          
    <!-- Agent Picker -->
          <div class="mt-2">
            <input
              type="text"
              placeholder="Search agents..."
              phx-keyup="search_agents"
              phx-debounce="300"
              class="w-full text-sm rounded border-gray-300 dark:border-gray-600 dark:bg-gray-700"
            />
            <div class="mt-2 border border-gray-200 dark:border-gray-600 rounded max-h-32 overflow-y-auto bg-white dark:bg-gray-800">
              <div
                :for={agent <- Enum.take(@available_agents, 10)}
                class="p-2 hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer border-b border-gray-100 dark:border-gray-600 last:border-b-0"
              >
                <button
                  type="button"
                  phx-click="add_agent"
                  phx-value-agent-id={Map.get(agent, "id") || Map.get(agent, :id)}
                  class="w-full text-left text-sm"
                >
                  <div class="font-medium text-gray-900 dark:text-white">
                    {Map.get(agent, "name") || Map.get(agent, :name)}
                  </div>
                  <div class="text-xs text-gray-500 dark:text-gray-400">
                    {Map.get(agent, "description") || Map.get(agent, :description, "No description")}
                  </div>
                </button>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Plan Builder -->
        <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Sample Size
            </label>
            <input
              type="number"
              name="sample_size"
              value={Map.get(@plan_config, "sample_size", 20)}
              min="1"
              max="100"
              class="w-full rounded border-gray-300 dark:border-gray-600 dark:bg-gray-700 text-sm"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Max Concurrent Runs
            </label>
            <input
              type="number"
              name="max_concurrent_runs"
              value={Map.get(@plan_config, "max_concurrent_runs", 2)}
              min="1"
              max="5"
              class="w-full rounded border-gray-300 dark:border-gray-600 dark:bg-gray-700 text-sm"
            />
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Primary Metric
            </label>
            <select
              name="primary_metric"
              class="w-full rounded border-gray-300 dark:border-gray-600 dark:bg-gray-700 text-sm"
            >
              <option
                value="trust_recovery"
                selected={Map.get(@plan_config, "primary_metric") == "trust_recovery"}
              >
                Trust Recovery
              </option>
              <option
                value="task_completion"
                selected={Map.get(@plan_config, "primary_metric") == "task_completion"}
              >
                Task Completion
              </option>
              <option
                value="cost_efficiency"
                selected={Map.get(@plan_config, "primary_metric") == "cost_efficiency"}
              >
                Cost Efficiency
              </option>
            </select>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              Stopping Rule
            </label>
            <select
              name="stopping_rule"
              class="w-full rounded border-gray-300 dark:border-gray-600 dark:bg-gray-700 text-sm"
            >
              <option
                value="sequential_prob_test"
                selected={Map.get(@plan_config, "stopping_rule") == "sequential_prob_test"}
              >
                Sequential Probability Test (p≤0.05)
              </option>
              <option value="max_runs_60" selected={Map.get(@plan_config, "stopping_rule") == "max_runs_60"}>
                Max Runs (60)
              </option>
              <option
                value="time_budget_1h"
                selected={Map.get(@plan_config, "stopping_rule") == "time_budget_1h"}
              >
                Time Budget (1h)
              </option>
            </select>
          </div>
        </div>
        
    <!-- Bridge Controls -->
        <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div class="flex items-center justify-between p-3 border border-gray-200 dark:border-gray-600 rounded-lg">
            <div>
              <h4 class="text-sm font-medium text-gray-900 dark:text-white">IRC Bridge</h4>
              <p class="text-xs text-gray-500 dark:text-gray-400">Send summaries to IRC channels</p>
            </div>
            <label class="relative inline-flex items-center cursor-pointer">
              <input
                type="checkbox"
                name="irc_enabled"
                checked={@irc_enabled}
                phx-click="toggle_irc"
                class="sr-only peer"
              />
              <div class="w-11 h-6 bg-gray-200 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-blue-300 dark:peer-focus:ring-blue-800 rounded-full peer dark:bg-gray-700 peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:left-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all dark:border-gray-600 peer-checked:bg-blue-600">
              </div>
            </label>
          </div>

          <div class="flex items-center justify-between p-3 border border-gray-200 dark:border-gray-600 rounded-lg">
            <div>
              <h4 class="text-sm font-medium text-gray-900 dark:text-white">MCP Bridge</h4>
              <p class="text-xs text-gray-500 dark:text-gray-400">Pull external evidence</p>
            </div>
            <label class="relative inline-flex items-center cursor-pointer">
              <input
                type="checkbox"
                name="mcp_enabled"
                checked={@mcp_enabled}
                phx-click="toggle_mcp"
                class="sr-only peer"
              />
              <div class="w-11 h-6 bg-gray-200 peer-focus:outline-none peer-focus:ring-4 peer-focus:ring-blue-300 dark:peer-focus:ring-blue-800 rounded-full peer dark:bg-gray-700 peer-checked:after:translate-x-full peer-checked:after:border-white after:content-[''] after:absolute after:top-[2px] after:left-[2px] after:bg-white after:border-gray-300 after:border after:rounded-full after:h-5 after:w-5 after:transition-all dark:border-gray-600 peer-checked:bg-blue-600">
              </div>
            </label>
          </div>
        </div>
        
    <!-- Anti-loop Token Display -->
        <%= if @irc_enabled do %>
          <div class="p-3 bg-yellow-50 dark:bg-yellow-900/20 border border-yellow-200 dark:border-yellow-800 rounded-lg">
            <div class="flex items-center gap-2">
              <div class="w-4 h-4 text-yellow-600 dark:text-yellow-400">⚠️</div>
              <div>
                <h4 class="text-sm font-medium text-yellow-800 dark:text-yellow-200">
                  Anti-loop Token
                </h4>
                <p class="text-xs text-yellow-700 dark:text-yellow-300">
                  Token:
                  <code class="bg-yellow-200 dark:bg-yellow-800 px-1 rounded">
                    ARCHER-{:crypto.strong_rand_bytes(4) |> Base.encode16()}
                  </code>
                </p>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- DIFF Queue Preview -->
        <%= if not Enum.empty?(@diff_queue) do %>
          <div>
            <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-2">
              Pending DIFFs ({length(@diff_queue)})
            </h4>
            <div class="space-y-2 max-h-32 overflow-y-auto">
              <div
                :for={diff <- Enum.take(@diff_queue, 5)}
                class="flex items-center justify-between p-2 bg-gray-50 dark:bg-gray-700 rounded border"
              >
                <div class="text-sm">
                  <span class="font-medium">{Map.get(diff, "agent") || Map.get(diff, :agent)}</span>
                  <span class="text-gray-500 dark:text-gray-400">
                    • {Map.get(diff, "paths_count") || length(Map.get(diff, "paths", []))} paths
                  </span>
                </div>
                <div class="flex gap-1">
                  <button
                    type="button"
                    phx-click="preview_diff"
                    phx-value-diff-id={Map.get(diff, "id") || Map.get(diff, :id)}
                    class="px-2 py-1 text-xs bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 rounded hover:bg-blue-200 dark:hover:bg-blue-800"
                  >
                    Preview
                  </button>
                  <button
                    type="button"
                    phx-click="resolve_diff"
                    phx-value-diff-id={Map.get(diff, "id") || Map.get(diff, :id)}
                    class="px-2 py-1 text-xs bg-amber-100 dark:bg-amber-900 text-amber-800 dark:text-amber-200 rounded hover:bg-amber-200 dark:hover:bg-amber-800"
                  >
                    Resolve
                  </button>
                </div>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Launch Controls -->
        <div class="flex items-center justify-between pt-4 border-t border-gray-200 dark:border-gray-600">
          <div class="flex items-center gap-4">
            <div class="flex items-center gap-2">
              <input
                type="radio"
                id="mode_dry"
                name="launch_mode"
                value="dry"
                checked={@launch_mode == "dry"}
                class="w-4 h-4 text-blue-600 bg-gray-100 border-gray-300 focus:ring-blue-500 dark:focus:ring-blue-600 dark:ring-offset-gray-800 focus:ring-2 dark:bg-gray-700 dark:border-gray-600"
              />
              <label for="mode_dry" class="text-sm font-medium text-gray-900 dark:text-gray-300">
                Dry Run
              </label>
            </div>
            <div class="flex items-center gap-2">
              <input
                type="radio"
                id="mode_real"
                name="launch_mode"
                value="real"
                checked={@launch_mode == "real"}
                class="w-4 h-4 text-blue-600 bg-gray-100 border-gray-300 focus:ring-blue-500 dark:focus:ring-blue-600 dark:ring-offset-gray-800 focus:ring-2 dark:bg-gray-700 dark:border-gray-600"
              />
              <label for="mode_real" class="text-sm font-medium text-gray-900 dark:text-gray-300">
                Real Mode
              </label>
            </div>
          </div>

          <div class="flex items-center gap-2">
            <%= if @is_launching do %>
              <button
                type="button"
                phx-click="cancel_launch"
                class="px-4 py-2 text-sm font-medium text-red-700 bg-red-100 border border-red-300 rounded-lg hover:bg-red-200 focus:ring-4 focus:outline-none focus:ring-red-300 dark:bg-red-900 dark:text-red-300 dark:border-red-800 dark:hover:bg-red-800 dark:focus:ring-red-800"
              >
                Cancel
              </button>
              <div class="flex items-center gap-2 px-4 py-2 bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg">
                <div class="animate-spin h-4 w-4 border-2 border-blue-500 border-t-transparent rounded-full"></div>
                <span class="text-sm text-blue-700 dark:text-blue-300">Launching...</span>
              </div>
            <% else %>
              <button
                type="submit"
                disabled={Enum.empty?(@selected_agents)}
                class={"px-4 py-2 text-sm font-medium text-white rounded-lg focus:ring-4 focus:outline-none #{launch_button_class(@selected_agents)}"}
              >
                Launch Society A/B
              </button>
            <% end %>
          </div>
        </div>
      </form>
    </div>
    """
  end

  # Helper functions for dynamic classes and status

  defp society_status_class(%{"status" => "active"}),
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp society_status_class(%{"status" => "launching"}),
    do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp society_status_class(%{"status" => "error"}), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp society_status_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp society_status_text(%{"status" => "active"}), do: "Active"
  defp society_status_text(%{"status" => "launching"}), do: "Launching"
  defp society_status_text(%{"status" => "error"}), do: "Error"
  defp society_status_text(_), do: "Ready"

  defp launch_button_class(selected_agents) when is_list(selected_agents) and selected_agents != [] do
    "bg-blue-700 hover:bg-blue-800 focus:ring-blue-300 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
  end

  defp launch_button_class(_) do
    "bg-gray-400 cursor-not-allowed"
  end
end
