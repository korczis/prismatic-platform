defmodule PrismaticWeb.PromptIde.TimelineComponent do
  @moduledoc """
  Live Component for execution timeline and replay.

  Features:
  - Visual timeline of all executions
  - Execution selection for replay
  - Status indicators (completed, failed, running)
  - Execution comparison
  - Pagination for large history

  ## Replay Functionality

  Allows stepping through execution history to understand how results evolved.
  """

  use PrismaticWeb, :live_component

  @page_size 20

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:executions, fn -> [] end)
     |> assign_new(:selected, fn -> nil end)
     |> assign_new(:page, fn -> 1 end)
     |> paginate_executions()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_execution", %{"id" => id}, socket) do
    send(self(), {:timeline_select, id})
    {:noreply, assign(socket, :selected, id)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("next_page", _params, socket) do
    {:noreply,
     socket
     |> update(:page, &(&1 + 1))
     |> paginate_executions()}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("prev_page", _params, socket) do
    {:noreply,
     socket
     |> update(:page, &max(&1 - 1, 1))
     |> paginate_executions()}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("compare_executions", %{"ids" => ids}, socket) do
    # Open comparison view
    send(self(), {:compare_executions, ids})
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="timeline-component h-full flex flex-col bg-white dark:bg-gray-800">
      <%!-- Timeline Header --%>
      <div class="timeline-header px-4 py-2 border-b border-gray-200 dark:border-gray-700 flex items-center justify-between">
        <h3 class="text-sm font-medium text-gray-900 dark:text-white">Execution Timeline</h3>

        <%= if @total_pages > 1 do %>
          <div class="flex items-center space-x-2">
            <button
              type="button"
              phx-click="prev_page"
              phx-target={@myself}
              disabled={@page == 1}
              class="px-2 py-1 text-xs font-medium text-gray-700 bg-white border border-gray-300 rounded hover:bg-gray-50 disabled:opacity-50 disabled:cursor-not-allowed dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M15 19l-7-7 7-7"
                >
                </path>
              </svg>
            </button>

            <span class="text-xs text-gray-600 dark:text-gray-400">
              Page {@page} of {@total_pages}
            </span>

            <button
              type="button"
              phx-click="next_page"
              phx-target={@myself}
              disabled={@page == @total_pages}
              class="px-2 py-1 text-xs font-medium text-gray-700 bg-white border border-gray-300 rounded hover:bg-gray-50 disabled:opacity-50 disabled:cursor-not-allowed dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
            >
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7"></path>
              </svg>
            </button>
          </div>
        <% end %>
      </div>

      <%!-- Timeline Content --%>
      <%= if length(@paginated_executions) > 0 do %>
        <div class="timeline-content flex-1 overflow-x-auto p-4">
          <div class="timeline-track relative">
            <%!-- Timeline Line --%>
            <div class="absolute left-0 top-0 bottom-0 w-0.5 bg-gray-200 dark:bg-gray-700 ml-2"></div>

            <%!-- Timeline Items --%>
            <div class="space-y-4">
              <%= for execution <- @paginated_executions do %>
                <button
                  type="button"
                  phx-click="select_execution"
                  phx-value-id={execution.id}
                  phx-target={@myself}
                  class={[
                    "timeline-item relative pl-10 pr-4 py-3 w-full text-left rounded-lg border transition-all",
                    if(@selected == execution.id,
                      do: "bg-blue-50 dark:bg-blue-900/20 border-blue-500 shadow-md",
                      else:
                        "bg-white dark:bg-gray-800 border-gray-200 dark:border-gray-700 hover:border-gray-300 dark:hover:border-gray-600"
                    )
                  ]}
                >
                  <%!-- Timeline Dot --%>
                  <div class={[
                    "absolute left-0 top-1/2 -translate-y-1/2 ml-1 w-3 h-3 rounded-full border-2 border-white dark:border-gray-800",
                    status_dot_class(execution.status)
                  ]}>
                  </div>

                  <%!-- Execution Info --%>
                  <div class="flex items-start justify-between">
                    <div class="flex-1">
                      <div class="flex items-center space-x-2 mb-1">
                        <%!-- Status Badge --%>
                        <span class={[
                          "px-2 py-0.5 text-xs font-semibold rounded",
                          status_badge_class(execution.status)
                        ]}>
                          {format_status(execution.status)}
                        </span>

                        <%!-- Execution ID --%>
                        <span class="text-xs font-mono text-gray-600 dark:text-gray-400">
                          {execution.id}
                        </span>
                      </div>

                      <%!-- Prompt Name --%>
                      <div class="text-sm font-medium text-gray-900 dark:text-white mb-1">
                        {execution.prompt_name || "Untitled Prompt"}
                      </div>

                      <%!-- Timestamp --%>
                      <div class="text-xs text-gray-500 dark:text-gray-400">
                        {format_relative_time(execution.created_at)}
                      </div>

                      <%!-- Execution Stats --%>
                      <%= if execution.stats do %>
                        <div class="flex items-center space-x-3 mt-2 text-xs text-gray-600 dark:text-gray-400">
                          <div class="flex items-center space-x-1">
                            <svg class="w-3 h-3" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                              <path
                                stroke-linecap="round"
                                stroke-linejoin="round"
                                stroke-width="2"
                                d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                              >
                              </path>
                            </svg>
                            <span>{format_duration(execution.stats.duration)}</span>
                          </div>

                          <%= if execution.stats.steps_completed do %>
                            <div class="flex items-center space-x-1">
                              <svg
                                class="w-3 h-3"
                                fill="none"
                                stroke="currentColor"
                                viewBox="0 0 24 24"
                              >
                                <path
                                  stroke-linecap="round"
                                  stroke-linejoin="round"
                                  stroke-width="2"
                                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
                                >
                                </path>
                              </svg>
                              <span>{execution.stats.steps_completed} steps</span>
                            </div>
                          <% end %>

                          <%= if execution.stats.changes do %>
                            <div class="flex items-center space-x-1">
                              <svg
                                class="w-3 h-3"
                                fill="none"
                                stroke="currentColor"
                                viewBox="0 0 24 24"
                              >
                                <path
                                  stroke-linecap="round"
                                  stroke-linejoin="round"
                                  stroke-width="2"
                                  d="M7 21h10a2 2 0 002-2V9.414a1 1 0 00-.293-.707l-5.414-5.414A1 1 0 0012.586 3H7a2 2 0 00-2 2v14a2 2 0 002 2z"
                                >
                                </path>
                              </svg>
                              <span>{execution.stats.changes} files changed</span>
                            </div>
                          <% end %>
                        </div>
                      <% end %>
                    </div>

                    <%!-- Action Icons --%>
                    <%= if @selected == execution.id do %>
                      <div class="flex items-center space-x-2">
                        <svg
                          class="w-5 h-5 text-blue-600 dark:text-blue-400"
                          fill="currentColor"
                          viewBox="0 0 20 20"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                            clip-rule="evenodd"
                          >
                          </path>
                        </svg>
                      </div>
                    <% end %>
                  </div>
                </button>
              <% end %>
            </div>
          </div>
        </div>
      <% else %>
        <div class="timeline-empty flex-1 flex items-center justify-center text-center p-4">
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
                d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
              >
              </path>
            </svg>
            <p class="text-gray-500 dark:text-gray-400">No execution history</p>
            <p class="text-sm text-gray-400 dark:text-gray-500 mt-1">
              Execute a prompt to start building history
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

  defp paginate_executions(socket) do
    total_executions = length(socket.assigns.executions)
    total_pages = max(ceil(total_executions / @page_size), 1)

    paginated_executions =
      socket.assigns.executions
      |> Enum.drop((socket.assigns.page - 1) * @page_size)
      |> Enum.take(@page_size)

    socket
    |> assign(:total_pages, total_pages)
    |> assign(:paginated_executions, paginated_executions)
  end

  defp status_dot_class(status) do
    case status do
      :completed -> "bg-green-500"
      :failed -> "bg-red-500"
      :running -> "bg-blue-500 animate-pulse"
      :cancelled -> "bg-yellow-500"
      _ -> "bg-gray-400"
    end
  end

  defp status_badge_class(status) do
    case status do
      :completed -> "bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300"
      :failed -> "bg-red-100 dark:bg-red-900/30 text-red-700 dark:text-red-300"
      :running -> "bg-blue-100 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300"
      :cancelled -> "bg-yellow-100 dark:bg-yellow-900/30 text-yellow-700 dark:text-yellow-300"
      _ -> "bg-gray-100 dark:bg-gray-900/30 text-gray-700 dark:text-gray-300"
    end
  end

  defp format_status(status) do
    status
    |> to_string()
    |> String.capitalize()
  end

  defp format_relative_time(datetime) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    diff_seconds = DateTime.diff(now, datetime, :second)

    cond do
      diff_seconds < 60 -> "#{diff_seconds}s ago"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> Calendar.strftime(datetime, "%Y-%m-%d %H:%M")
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
