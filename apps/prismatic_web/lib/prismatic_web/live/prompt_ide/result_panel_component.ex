defmodule PrismaticWeb.PromptIde.ResultPanelComponent do
  @moduledoc """
  Live Component for displaying execution results.

  Visualizes:
  - Real-time execution progress
  - Completed steps with status
  - Generated outputs (text, code, data)
  - Error messages and stack traces
  - Execution metrics (duration, token usage)

  ## Real-Time Updates

  Updates via LiveView streaming using `phx-update="stream"` for efficient
  rendering of large result sets without re-rendering the entire component.
  """

  use PrismaticWeb, :live_component

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:execution, fn -> nil end)
     |> stream_execution_steps()}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="result-panel h-full flex flex-col bg-white dark:bg-gray-800">
      <div class="result-header px-4 py-2 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-sm font-medium text-gray-900 dark:text-white">Execution Results</h3>
      </div>

      <%= if @execution do %>
        <div class="result-content flex-1 overflow-y-auto p-4 space-y-4">
          <%!-- Execution Status --%>
          <div class="execution-status bg-gray-50 dark:bg-gray-800/50 border border-gray-200 dark:border-gray-700 rounded-lg p-3">
            <div class="flex items-center justify-between">
              <div class="flex items-center space-x-3">
                <%= case @execution.status do %>
                  <% :running -> %>
                    <div class="flex items-center space-x-2 text-blue-600 dark:text-blue-400">
                      <svg class="animate-spin h-5 w-5" fill="none" viewBox="0 0 24 24">
                        <circle
                          class="opacity-25"
                          cx="12"
                          cy="12"
                          r="10"
                          stroke="currentColor"
                          stroke-width="4"
                        >
                        </circle>
                        <path
                          class="opacity-75"
                          fill="currentColor"
                          d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                        >
                        </path>
                      </svg>
                      <span class="font-semibold">Running</span>
                    </div>
                  <% :completed -> %>
                    <div class="flex items-center space-x-2 text-green-600 dark:text-green-400">
                      <svg class="h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                          clip-rule="evenodd"
                        >
                        </path>
                      </svg>
                      <span class="font-semibold">Completed</span>
                    </div>
                  <% :failed -> %>
                    <div class="flex items-center space-x-2 text-red-600 dark:text-red-400">
                      <svg class="h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                          clip-rule="evenodd"
                        >
                        </path>
                      </svg>
                      <span class="font-semibold">Failed</span>
                    </div>
                  <% :cancelled -> %>
                    <div class="flex items-center space-x-2 text-yellow-600 dark:text-yellow-400">
                      <svg class="h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                        <path
                          fill-rule="evenodd"
                          d="M10 18a8 8 0 100-16 8 8 0 000 16zM8 7a1 1 0 00-1 1v4a1 1 0 001 1h4a1 1 0 001-1V8a1 1 0 00-1-1H8z"
                          clip-rule="evenodd"
                        >
                        </path>
                      </svg>
                      <span class="font-semibold">Cancelled</span>
                    </div>
                <% end %>
              </div>

              <%= if @execution.progress do %>
                <span class="text-sm text-gray-600 dark:text-gray-400">
                  {@execution.progress}%
                </span>
              <% end %>
            </div>

            <%!-- Progress Bar --%>
            <%= if @execution.status == :running && @execution.progress do %>
              <div class="mt-2 w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                <div
                  class="bg-blue-600 dark:bg-blue-500 h-2 rounded-full transition-all duration-500"
                  style={"width: #{@execution.progress}%"}
                >
                </div>
              </div>
            <% end %>
          </div>

          <%!-- Execution Metrics --%>
          <%= if @execution.metrics do %>
            <div class="execution-metrics grid grid-cols-2 gap-2 text-sm">
              <div class="metric-item bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-800 rounded-lg p-2">
                <div class="text-gray-600 dark:text-gray-400 text-xs">Duration</div>
                <div class="text-blue-600 dark:text-blue-400 font-semibold">
                  {format_duration(@execution.metrics.duration)}
                </div>
              </div>
              <div class="metric-item bg-purple-50 dark:bg-purple-900/20 border border-purple-200 dark:border-purple-800 rounded-lg p-2">
                <div class="text-gray-600 dark:text-gray-400 text-xs">Token Usage</div>
                <div class="text-purple-600 dark:text-purple-400 font-semibold">
                  {@execution.metrics.token_usage}
                </div>
              </div>
            </div>
          <% end %>

          <%!-- Execution Steps (Streaming) --%>
          <div class="execution-steps space-y-2">
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Steps</h4>
            <div id="execution-steps-stream" phx-update="stream" class="space-y-2">
              <%= for {id, step} <- @streams.execution_steps do %>
                <div
                  id={id}
                  class="step-result border border-gray-200 dark:border-gray-700 rounded-lg p-3"
                >
                  <div class="flex items-center justify-between mb-2">
                    <div class="flex items-center space-x-2">
                      <%= case step.status do %>
                        <% :completed -> %>
                          <svg class="w-4 h-4 text-green-500" fill="currentColor" viewBox="0 0 20 20">
                            <path
                              fill-rule="evenodd"
                              d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                              clip-rule="evenodd"
                            >
                            </path>
                          </svg>
                        <% :failed -> %>
                          <svg class="w-4 h-4 text-red-500" fill="currentColor" viewBox="0 0 20 20">
                            <path
                              fill-rule="evenodd"
                              d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                              clip-rule="evenodd"
                            >
                            </path>
                          </svg>
                        <% :running -> %>
                          <svg
                            class="animate-spin w-4 h-4 text-blue-500"
                            fill="none"
                            viewBox="0 0 24 24"
                          >
                            <circle
                              class="opacity-25"
                              cx="12"
                              cy="12"
                              r="10"
                              stroke="currentColor"
                              stroke-width="4"
                            >
                            </circle>
                            <path
                              class="opacity-75"
                              fill="currentColor"
                              d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                            >
                            </path>
                          </svg>
                        <% _ -> %>
                          <svg class="w-4 h-4 text-gray-400" fill="currentColor" viewBox="0 0 20 20">
                            <path
                              fill-rule="evenodd"
                              d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"
                              clip-rule="evenodd"
                            >
                            </path>
                          </svg>
                      <% end %>
                      <span class="text-sm font-medium text-gray-900 dark:text-white">
                        {step.name}
                      </span>
                    </div>
                    <span class="text-xs text-gray-500 dark:text-gray-400">{step.duration}ms</span>
                  </div>

                  <%= if step.output do %>
                    <div class="step-output bg-gray-50 dark:bg-gray-900 rounded p-2 text-xs font-mono text-gray-700 dark:text-gray-300 overflow-x-auto">
                      {step.output}
                    </div>
                  <% end %>

                  <%= if step.error do %>
                    <div class="step-error bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded p-2 text-xs text-red-700 dark:text-red-300 mt-2">
                      <div class="font-semibold mb-1">Error:</div>
                      <div>{step.error}</div>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>

          <%!-- Final Output --%>
          <%= if @execution.output do %>
            <div class="final-output">
              <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Final Output</h4>
              <div class="bg-gray-50 dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg p-3">
                <pre class="text-sm text-gray-800 dark:text-gray-200 whitespace-pre-wrap font-mono"><%= @execution.output %></pre>
              </div>
            </div>
          <% end %>
        </div>
      <% else %>
        <div class="result-empty flex-1 flex items-center justify-center text-center p-4">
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
                d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"
              >
              </path>
            </svg>
            <p class="text-gray-500 dark:text-gray-400">No execution results yet</p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-1">
              Click "Execute" to run the prompt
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

  defp stream_execution_steps(socket) do
    if socket.assigns.execution && socket.assigns.execution.steps do
      stream(socket, :execution_steps, socket.assigns.execution.steps, reset: true)
    else
      stream(socket, :execution_steps, [], reset: true)
    end
  end

  defp format_duration(milliseconds) when is_integer(milliseconds) do
    cond do
      milliseconds < 1_000 -> "#{milliseconds}ms"
      milliseconds < 60_000 -> "#{div(milliseconds, 1_000)}s"
      true -> "#{div(milliseconds, 60_000)}m #{rem(div(milliseconds, 1_000), 60)}s"
    end
  end

  defp format_duration(_), do: "N/A"
end
