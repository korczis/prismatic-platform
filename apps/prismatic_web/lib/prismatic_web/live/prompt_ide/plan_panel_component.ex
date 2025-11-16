defmodule PrismaticWeb.PromptIde.PlanPanelComponent do
  @moduledoc """
  Live Component for displaying execution plan analysis.

  Shows the dry-run results from MCP /exec with:
  - Sequential steps to be executed
  - Estimated duration per step
  - Required tools and permissions
  - Resource requirements
  - Potential side effects

  ## Interaction Patterns

  - Collapsible step details
  - Tooltip for step descriptions
  - Warning indicators for risky operations
  - Resource usage estimates
  """

  use PrismaticWeb, :live_component

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:plan, fn -> nil end)
     |> assign_new(:expanded_steps, fn -> MapSet.new() end)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_step", %{"step_index" => index}, socket) do
    index = String.to_integer(index)

    expanded_steps =
      if MapSet.member?(socket.assigns.expanded_steps, index) do
        MapSet.delete(socket.assigns.expanded_steps, index)
      else
        MapSet.put(socket.assigns.expanded_steps, index)
      end

    {:noreply, assign(socket, :expanded_steps, expanded_steps)}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="plan-panel h-full flex flex-col bg-white dark:bg-gray-800">
      <div class="plan-header px-4 py-2 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-sm font-medium text-gray-900 dark:text-white">Execution Plan</h3>
      </div>

      <%= if @plan do %>
        <div class="plan-content flex-1 overflow-y-auto p-4 space-y-3">
          <%!-- Plan Summary --%>
          <div class="plan-summary bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg p-3">
            <div class="flex items-center justify-between text-sm">
              <span class="text-gray-700 dark:text-gray-300">Total Steps:</span>
              <span class="font-semibold text-blue-600 dark:text-blue-400">
                {length(@plan.steps)}
              </span>
            </div>
            <div class="flex items-center justify-between text-sm mt-1">
              <span class="text-gray-700 dark:text-gray-300">Estimated Duration:</span>
              <span class="font-semibold text-blue-600 dark:text-blue-400">
                {format_duration(@plan.estimated_duration)}
              </span>
            </div>
          </div>

          <%!-- Step List --%>
          <div class="steps-list space-y-2">
            <%= for {step, index} <- Enum.with_index(@plan.steps) do %>
              <div class="step-item border border-gray-200 dark:border-gray-700 rounded-lg overflow-hidden">
                <%!-- Step Header --%>
                <button
                  type="button"
                  phx-click="toggle_step"
                  phx-value-step_index={index}
                  phx-target={@myself}
                  class="w-full flex items-center justify-between px-3 py-2 bg-gray-50 dark:bg-gray-800/50 hover:bg-gray-100 dark:hover:bg-gray-700/50 transition-colors"
                >
                  <div class="flex items-center space-x-3">
                    <span class="flex items-center justify-center w-6 h-6 text-xs font-semibold text-white bg-blue-600 rounded-full">
                      {index + 1}
                    </span>
                    <span class="text-sm font-medium text-gray-900 dark:text-white">
                      {step.name}
                    </span>
                    <%= if step.risky do %>
                      <svg class="w-4 h-4 text-yellow-500" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                          clip-rule="evenodd"
                        >
                        </path>
                      </svg>
                    <% end %>
                  </div>
                  <div class="flex items-center space-x-2">
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      {format_duration(step.estimated_duration)}
                    </span>
                    <svg
                      class={[
                        "w-4 h-4 text-gray-500 transition-transform",
                        if(MapSet.member?(@expanded_steps, index), do: "rotate-180", else: "rotate-0")
                      ]}
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M19 9l-7 7-7-7"
                      >
                      </path>
                    </svg>
                  </div>
                </button>

                <%!-- Step Details (Collapsible) --%>
                <%= if MapSet.member?(@expanded_steps, index) do %>
                  <div class="step-details px-3 py-2 bg-white dark:bg-gray-900 text-sm space-y-2">
                    <div>
                      <span class="font-medium text-gray-700 dark:text-gray-300">Description:</span>
                      <p class="text-gray-600 dark:text-gray-400 mt-1">{step.description}</p>
                    </div>

                    <%= if step.tools do %>
                      <div>
                        <span class="font-medium text-gray-700 dark:text-gray-300">
                          Required Tools:
                        </span>
                        <div class="flex flex-wrap gap-1 mt-1">
                          <%= for tool <- step.tools do %>
                            <span class="px-2 py-0.5 text-xs bg-purple-100 dark:bg-purple-900/30 text-purple-700 dark:text-purple-300 rounded">
                              {tool}
                            </span>
                          <% end %>
                        </div>
                      </div>
                    <% end %>

                    <%= if step.side_effects do %>
                      <div>
                        <span class="font-medium text-gray-700 dark:text-gray-300">
                          Side Effects:
                        </span>
                        <ul class="list-disc list-inside text-gray-600 dark:text-gray-400 mt-1">
                          <%= for effect <- step.side_effects do %>
                            <li>{effect}</li>
                          <% end %>
                        </ul>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      <% else %>
        <div class="plan-empty flex-1 flex items-center justify-center text-center p-4">
          <div>
            <svg
              class="w-16 h-16 mx-auto text-gray-300 dark:text-gray-600 mb-3"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              >
              </path>
            </svg>
            <p class="text-gray-500 dark:text-gray-400">No plan generated yet</p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-1">
              Click "Analyze Plan" to see execution steps
            </p>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp format_duration(milliseconds) when is_integer(milliseconds) do
    cond do
      milliseconds < 1_000 -> "#{milliseconds}ms"
      milliseconds < 60_000 -> "#{div(milliseconds, 1_000)}s"
      true -> "#{div(milliseconds, 60_000)}m #{rem(div(milliseconds, 1_000), 60)}s"
    end
  end

  defp format_duration(_), do: "N/A"
end
