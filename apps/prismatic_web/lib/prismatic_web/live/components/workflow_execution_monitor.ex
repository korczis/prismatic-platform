defmodule PrismaticWeb.Live.Components.WorkflowExecutionMonitor do
  @moduledoc """
  Real-time workflow execution monitoring component.

  Displays:
  - Workflow name and estimated duration
  - Overall progress bar (agents completed / total)
  - Per-agent status list with color-coded states
  - Findings count per completed agent
  - Elapsed timer
  - Cancel button
  - Aggregated results summary on completion

  Receives workflow updates via `send_update/2` from the parent LiveView,
  which forwards PubSub messages from the AgentWorkflowExecutor.

  ## Usage

      <.live_component
        module={WorkflowExecutionMonitor}
        id="workflow-monitor"
        investigation_id={@investigation_id}
        workflow={@selected_workflow}
        workflow_status={@workflow_status}
      />
  """

  use PrismaticWeb, :live_component

  # ============================================================================
  # Lifecycle
  # ============================================================================

  @impl true
  @spec render(assigns :: term()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div id={@id} class="workflow-execution-monitor space-y-4">
      <%!-- Workflow Header --%>
      <div class="p-5 bg-white/[0.03] rounded-lg border border-white/5">
        <div class="flex items-center justify-between mb-3">
          <div class="flex items-center gap-3">
            <div class={["w-3 h-3 rounded-full flex-shrink-0", workflow_status_indicator(@workflow_status.status)]}></div>
            <div>
              <h3 class="text-lg font-semibold text-white">{@workflow.name}</h3>
              <p class="text-xs text-gray-400">{@workflow.description}</p>
            </div>
          </div>

          <div class="flex items-center gap-3">
            <span class="text-xs text-gray-400">
              Est. {@workflow.estimated_duration}
            </span>
            <%= if @workflow_status.status == :running do %>
              <button
                phx-click="cancel_workflow"
                class="px-3 py-1.5 bg-red-600/20 text-red-400 rounded-lg hover:bg-red-600/30 text-xs font-medium transition-colors border border-red-500/20"
              >
                Cancel
              </button>
            <% end %>
          </div>
        </div>

        <%!-- Overall Progress Bar --%>
        <div class="mb-3">
          <div class="flex items-center justify-between mb-1">
            <span class="text-xs text-gray-400">
              Progress: {@workflow_status.completed_agents}/{@workflow_status.total_agents} agents
            </span>
            <span class="text-xs text-gray-400">
              {progress_percent(@workflow_status)}%
            </span>
          </div>
          <div class="w-full bg-gray-800 rounded-full h-2.5">
            <div
              class={["h-2.5 rounded-full transition-all duration-500", progress_bar_color(@workflow_status.status)]}
              style={"width: #{progress_percent(@workflow_status)}%"}
            >
            </div>
          </div>
        </div>

        <%!-- Stats Row --%>
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
          <div>
            <p class="text-xs text-gray-500">Status</p>
            <p class={"text-sm font-semibold #{workflow_status_text_color(@workflow_status.status)}"}>
              {format_status(@workflow_status.status)}
            </p>
          </div>
          <div>
            <p class="text-xs text-gray-500">Findings</p>
            <p class="text-sm font-semibold text-white">{@workflow_status.findings_count}</p>
          </div>
          <div>
            <p class="text-xs text-gray-500">Duration</p>
            <p class="text-sm font-semibold text-white">{format_elapsed(@workflow_status)}</p>
          </div>
          <div>
            <p class="text-xs text-gray-500">Failed</p>
            <p class={"text-sm font-semibold #{if @workflow_status.failed_agents > 0, do: "text-red-400", else: "text-gray-400"}"}>
              {@workflow_status.failed_agents}
            </p>
          </div>
        </div>
      </div>

      <%!-- Per-Agent Status List --%>
      <div class="p-5 bg-white/[0.03] rounded-lg border border-white/5">
        <h4 class="text-sm font-semibold text-white mb-3">Agent Execution</h4>

        <div class="space-y-2">
          <%= for {agent_id, agent_status} <- Enum.sort_by(@workflow_status.agent_statuses, fn {id, _} -> agent_order(id, @workflow_status.execution_plan) end) do %>
            <div class="flex items-center justify-between py-2 px-3 rounded-lg bg-white/[0.02]">
              <div class="flex items-center gap-3">
                <div class={["w-2.5 h-2.5 rounded-full flex-shrink-0", agent_status_dot(agent_status)]}></div>
                <span class="text-sm text-gray-300 font-mono">{agent_id}</span>
              </div>

              <div class="flex items-center gap-3">
                <span class={"text-xs font-medium #{agent_status_text_color(agent_status)}"}>
                  {format_agent_status(agent_status)}
                </span>
              </div>
            </div>
          <% end %>
        </div>
      </div>

      <%!-- Error Display --%>
      <%= if @workflow_status.error do %>
        <div class="p-4 bg-red-500/10 rounded-lg border border-red-500/20">
          <div class="flex items-start gap-3">
            <.icon name="hero-exclamation-triangle" class="w-5 h-5 text-red-400 flex-shrink-0 mt-0.5" />
            <div>
              <h4 class="text-sm font-semibold text-red-300">Workflow Failed</h4>
              <p class="text-xs text-red-400 mt-1">{@workflow_status.error}</p>
            </div>
          </div>
        </div>
      <% end %>

      <%!-- Completion Summary --%>
      <%= if @workflow_status.status == :completed do %>
        <div class="p-4 bg-green-500/10 rounded-lg border border-green-500/20">
          <div class="flex items-start gap-3">
            <.icon name="hero-check-circle" class="w-5 h-5 text-green-400 flex-shrink-0 mt-0.5" />
            <div>
              <h4 class="text-sm font-semibold text-green-300">Workflow Completed</h4>
              <p class="text-xs text-green-400 mt-1">
                {@workflow_status.completed_agents} agents completed, {@workflow_status.findings_count} findings generated
                in {format_elapsed(@workflow_status)}
              </p>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  @impl true
  def mount(socket) do
    {:ok, socket}
  end

  @impl true
  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp progress_percent(%{total_agents: 0}), do: 0
  defp progress_percent(%{status: :completed}), do: 100

  defp progress_percent(%{completed_agents: completed, total_agents: total}) do
    round(completed / total * 100)
  end

  defp workflow_status_indicator(:running), do: "bg-blue-500 animate-pulse"
  defp workflow_status_indicator(:completed), do: "bg-green-500"
  defp workflow_status_indicator(:failed), do: "bg-red-500"
  defp workflow_status_indicator(:cancelled), do: "bg-yellow-500"
  defp workflow_status_indicator(_), do: "bg-gray-500"

  defp workflow_status_text_color(:running), do: "text-blue-400"
  defp workflow_status_text_color(:completed), do: "text-green-400"
  defp workflow_status_text_color(:failed), do: "text-red-400"
  defp workflow_status_text_color(:cancelled), do: "text-yellow-400"
  defp workflow_status_text_color(_), do: "text-gray-400"

  defp progress_bar_color(:running), do: "bg-blue-500"
  defp progress_bar_color(:completed), do: "bg-green-500"
  defp progress_bar_color(:failed), do: "bg-red-500"
  defp progress_bar_color(:cancelled), do: "bg-yellow-500"
  defp progress_bar_color(_), do: "bg-gray-500"

  defp format_status(:running), do: "Running"
  defp format_status(:completed), do: "Completed"
  defp format_status(:failed), do: "Failed"
  defp format_status(:cancelled), do: "Cancelled"
  defp format_status(:pending), do: "Pending"
  defp format_status(_), do: "Unknown"

  defp format_elapsed(%{duration_ms: ms}) when is_integer(ms) and ms > 0 do
    format_ms(ms)
  end

  defp format_elapsed(%{started_at: started_at}) when not is_nil(started_at) do
    now = DateTime.utc_now()
    ms = DateTime.diff(now, started_at, :millisecond)
    format_ms(ms)
  end

  defp format_elapsed(_), do: "-"

  defp format_ms(ms) when ms < 1000, do: "#{ms}ms"
  defp format_ms(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_ms(ms), do: "#{div(ms, 60_000)}m #{rem(div(ms, 1000), 60)}s"

  defp agent_status_dot(:pending), do: "bg-gray-500"
  defp agent_status_dot(:running), do: "bg-blue-500 animate-pulse"
  defp agent_status_dot(:completed), do: "bg-green-500"
  defp agent_status_dot(:failed), do: "bg-red-500"
  defp agent_status_dot(_), do: "bg-gray-500"

  defp agent_status_text_color(:pending), do: "text-gray-500"
  defp agent_status_text_color(:running), do: "text-blue-400"
  defp agent_status_text_color(:completed), do: "text-green-400"
  defp agent_status_text_color(:failed), do: "text-red-400"
  defp agent_status_text_color(_), do: "text-gray-500"

  defp format_agent_status(:pending), do: "Pending"
  defp format_agent_status(:running), do: "Running"
  defp format_agent_status(:completed), do: "Completed"
  defp format_agent_status(:failed), do: "Failed"
  defp format_agent_status(_), do: "Unknown"

  defp agent_order(agent_id, execution_plan) do
    execution_plan
    |> Enum.with_index()
    |> Enum.find_value(fn {{_type, agents}, wave_idx} ->
      case Enum.find_index(agents, &(&1 == agent_id)) do
        nil -> nil
        agent_idx -> wave_idx * 100 + agent_idx
      end
    end) || 999
  end
end
