defmodule PrismaticWeb.OrchestratorComponents do
  @moduledoc """
  # Orchestrator Components - Reusable Flowbite UI Components

  Production-grade reusable components for the Orchestrator Dashboard.
  All components follow Flowbite design system standards with full dark mode support,
  accessibility features (ARIA labels), and responsive design patterns.

  ## Components

  - `job_progress_bar/1` - Animated progress visualization with ETA
  - `job_status_badge/1` - Color-coded status indicator with icons
  - `resource_gauge/1` - CPU/Memory/Network utilization gauge
  - `node_status_card/1` - Agent/Node health status card
  - `workflow_step_card/1` - Workflow step visualization with status

  ## Usage

  ```heex
  <OrchestratorComponents.job_progress_bar
    progress={85}
    eta_ms={45000}
    show_eta={true}
  />

  <OrchestratorComponents.job_status_badge status={:running} />

  <OrchestratorComponents.resource_gauge
    label="CPU Usage"
    value={67.5}
    max={100}
    color="blue"
  />
  ```

  ## Design Standards

  - **TailwindCSS**: Utility-first styling (platform standard)
  - **Flowbite**: Pre-built component patterns
  - **Dark Mode**: Full `dark:` variant support
  - **Responsive**: Mobile-first breakpoints (sm/md/lg/xl)
  - **Accessible**: ARIA labels, keyboard navigation, screen reader support
  """

  use Phoenix.Component

  @doc """
  Animated progress bar with percentage display and optional ETA.

  ## Attributes

  - `progress` (required) - Progress percentage (0-100)
  - `eta_ms` (optional) - Estimated time remaining in milliseconds
  - `show_eta` (optional) - Display ETA alongside progress (default: false)

  ## Examples

      <.job_progress_bar progress={45} />
      <.job_progress_bar progress={75} eta_ms={120000} show_eta={true} />
  """
  attr :progress, :integer, required: true, doc: "Progress percentage (0-100)"
  attr :eta_ms, :integer, default: nil, doc: "Estimated time to completion (ms)"
  attr :show_eta, :boolean, default: false, doc: "Show ETA display"

  def job_progress_bar(assigns) do
    ~H"""
    <div class="w-full">
      <div class="flex items-center justify-between mb-1">
        <span class="text-xs font-medium text-gray-700 dark:text-gray-300">
          {@progress}%
        </span>
        <%= if @show_eta and @eta_ms do %>
          <span class="text-xs text-gray-600 dark:text-gray-400">
            ETA: {format_eta(@eta_ms)}
          </span>
        <% end %>
      </div>
      <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2.5">
        <div
          class={[
            "h-2.5 rounded-full transition-all duration-500 ease-out",
            progress_color_class(@progress)
          ]}
          style={"width: #{@progress}%"}
          role="progressbar"
          aria-valuenow={@progress}
          aria-valuemin="0"
          aria-valuemax="100"
        >
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Color-coded status badge with icon and label.

  ## Attributes

  - `status` (required) - Job status atom (:pending, :running, :paused, :completed, :failed, :cancelled)

  ## Examples

      <.job_status_badge status={:running} />
      <.job_status_badge status={:failed} />
  """
  attr :status, :atom, required: true, doc: "Job status"

  def job_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-medium",
      status_class(@status)
    ]}>
      <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
        <path fill-rule="evenodd" d={status_icon_path(@status)} clip-rule="evenodd"></path>
      </svg>
      <span>{status_label(@status)}</span>
    </span>
    """
  end

  @doc """
  Resource utilization gauge (CPU/Memory/Network).

  ## Attributes

  - `label` (required) - Gauge label (e.g., "CPU Usage")
  - `value` (required) - Current value
  - `max` (required) - Maximum value (for percentage calculation)
  - `color` (optional) - Color theme: blue, green, yellow, red (default: blue)

  ## Examples

      <.resource_gauge label="CPU" value={45.2} max={100} color="blue" />
      <.resource_gauge label="Memory" value={8192} max={16384} color="green" />
  """
  attr :label, :string, required: true, doc: "Gauge label"
  attr :value, :float, required: true, doc: "Current value"
  attr :max, :float, required: true, doc: "Maximum value"
  attr :color, :string, default: "blue", doc: "Color theme (blue/green/yellow/red)"

  def resource_gauge(assigns) do
    percentage = if assigns.max > 0, do: assigns.value / assigns.max * 100, else: 0
    assigns = assign(assigns, :percentage, percentage)

    ~H"""
    <div class="flex items-center gap-2">
      <div class="flex-1 min-w-[60px]">
        <div class="text-xs font-medium text-gray-700 dark:text-gray-300 mb-1">
          {@label}
        </div>
        <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
          <div
            class={[
              "h-2 rounded-full transition-all duration-300",
              gauge_color_class(@color, @percentage)
            ]}
            style={"width: #{min(@percentage, 100)}%"}
            role="meter"
            aria-valuenow={@value}
            aria-valuemin="0"
            aria-valuemax={@max}
            aria-label={@label}
          >
          </div>
        </div>
      </div>
      <div class={["text-sm font-semibold min-w-[50px] text-right", gauge_text_color(@color)]}>
        {Float.round(@percentage, 1)}%
      </div>
    </div>
    """
  end

  @doc """
  Agent/Node status card with health indicator.

  ## Attributes

  - `agent` (required) - Map with :id, :name, :status, :health_score, :last_seen

  ## Examples

      <.node_status_card agent={%{
        id: "agent-123",
        name: "Worker Node 1",
        status: :healthy,
        health_score: 95,
        last_seen: ~U[2025-01-01 12:00:00Z]
      }} />
  """
  attr :agent, :map, required: true, doc: "Agent data map"

  def node_status_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 border-l-4 border-l-blue-500">
      <div class="flex items-start justify-between mb-2">
        <div class="flex-1">
          <h4 class="text-sm font-semibold text-gray-900 dark:text-white truncate">
            {@agent.name || "Unnamed Agent"}
          </h4>
          <p class="text-xs text-gray-600 dark:text-gray-400 font-mono mt-1">
            {String.slice(@agent.id, 0..11)}...
          </p>
        </div>
        <div class={[
          "w-3 h-3 rounded-full",
          health_indicator_class(@agent.status || :unknown)
        ]}>
        </div>
      </div>

      <div class="space-y-2">
        <div class="flex items-center justify-between text-xs">
          <span class="text-gray-600 dark:text-gray-400">Health Score</span>
          <span class={[
            "font-semibold",
            health_score_color(@agent.health_score || 0)
          ]}>
            {@agent.health_score || 0}%
          </span>
        </div>

        <%= if @agent.last_seen do %>
          <div class="flex items-center justify-between text-xs">
            <span class="text-gray-600 dark:text-gray-400">Last Seen</span>
            <span class="text-gray-900 dark:text-white">
              {format_relative_time(@agent.last_seen)}
            </span>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Workflow step visualization card with status and progress.

  ## Attributes

  - `step` (required) - Map with :name, :status, :duration_ms, :error

  ## Examples

      <.workflow_step_card step={%{
        name: "Data Validation",
        status: :completed,
        duration_ms: 2500,
        error: nil
      }} />
  """
  attr :step, :map, required: true, doc: "Workflow step data"

  def workflow_step_card(assigns) do
    ~H"""
    <div class={[
      "bg-white dark:bg-gray-800 rounded-lg p-4 border-2 transition-all",
      step_border_class(@step.status)
    ]}>
      <div class="flex items-center justify-between mb-2">
        <div class="flex items-center gap-2">
          <div class={[
            "w-8 h-8 rounded-full flex items-center justify-center",
            step_icon_bg_class(@step.status)
          ]}>
            <svg
              class={[
                "w-5 h-5",
                step_icon_color_class(@step.status)
              ]}
              fill="currentColor"
              viewBox="0 0 20 20"
            >
              <path fill-rule="evenodd" d={step_icon_path(@step.status)} clip-rule="evenodd"></path>
            </svg>
          </div>
          <div>
            <h4 class="text-sm font-semibold text-gray-900 dark:text-white">
              {@step.name}
            </h4>
            <%= if @step.duration_ms do %>
              <p class="text-xs text-gray-600 dark:text-gray-400">
                {format_duration(@step.duration_ms)}
              </p>
            <% end %>
          </div>
        </div>
        <.job_status_badge status={@step.status} />
      </div>

      <%= if @step.error do %>
        <div class="mt-2 p-2 bg-red-50 dark:bg-red-900/20 rounded border border-red-200 dark:border-red-800">
          <p class="text-xs text-red-800 dark:text-red-400 font-mono">
            {@step.error}
          </p>
        </div>
      <% end %>
    </div>
    """
  end

  # Private helper functions for styling

  defp progress_color_class(progress) when progress >= 90, do: "bg-green-600 dark:bg-green-500"
  defp progress_color_class(progress) when progress >= 50, do: "bg-blue-600 dark:bg-blue-500"
  defp progress_color_class(progress) when progress >= 25, do: "bg-yellow-500 dark:bg-yellow-400"
  defp progress_color_class(_), do: "bg-gray-400 dark:bg-gray-500"

  defp status_class(:pending), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_class(:running), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

  defp status_class(:paused), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_class(:completed), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_class(:failed), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_class(:cancelled), do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

  defp status_class(:healthy), do: "bg-emerald-100 text-emerald-800 dark:bg-emerald-900 dark:text-emerald-300"

  defp status_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_class(:critical), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp status_icon_path(:pending),
    do:
      "M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"

  defp status_icon_path(:running),
    do: "M10 18a8 8 0 100-16 8 8 0 000 16zM9.555 7.168A1 1 0 008 8v4a1 1 0 001.555.832l3-2a1 1 0 000-1.664l-3-2z"

  defp status_icon_path(:paused),
    do:
      "M18 10a8 8 0 11-16 0 8 8 0 0116 0zM7 8a1 1 0 012 0v4a1 1 0 11-2 0V8zm5-1a1 1 0 00-1 1v4a1 1 0 102 0V8a1 1 0 00-1-1z"

  defp status_icon_path(:completed),
    do:
      "M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"

  defp status_icon_path(:failed),
    do:
      "M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"

  defp status_icon_path(:cancelled), do: "M10 18a8 8 0 100-16 8 8 0 000 16zM7 9a1 1 0 000 2h6a1 1 0 100-2H7z"

  defp status_icon_path(_),
    do:
      "M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"

  defp status_label(:pending), do: "Pending"
  defp status_label(:running), do: "Running"
  defp status_label(:paused), do: "Paused"
  defp status_label(:completed), do: "Completed"
  defp status_label(:failed), do: "Failed"
  defp status_label(:cancelled), do: "Cancelled"
  defp status_label(:healthy), do: "Healthy"
  defp status_label(:degraded), do: "Degraded"
  defp status_label(:critical), do: "Critical"
  defp status_label(_), do: "Unknown"

  defp gauge_color_class("blue", percentage) when percentage >= 80, do: "bg-red-600 dark:bg-red-500"

  defp gauge_color_class("blue", _), do: "bg-blue-600 dark:bg-blue-500"

  defp gauge_color_class("green", percentage) when percentage >= 80, do: "bg-red-600 dark:bg-red-500"

  defp gauge_color_class("green", _), do: "bg-green-600 dark:bg-green-500"

  defp gauge_color_class("yellow", _), do: "bg-yellow-500 dark:bg-yellow-400"
  defp gauge_color_class("red", _), do: "bg-red-600 dark:bg-red-500"
  defp gauge_color_class(_, _), do: "bg-gray-600 dark:bg-gray-500"

  defp gauge_text_color("blue"), do: "text-blue-700 dark:text-blue-400"
  defp gauge_text_color("green"), do: "text-green-700 dark:text-green-400"
  defp gauge_text_color("yellow"), do: "text-yellow-700 dark:text-yellow-400"
  defp gauge_text_color("red"), do: "text-red-700 dark:text-red-400"
  defp gauge_text_color(_), do: "text-gray-700 dark:text-gray-400"

  defp health_indicator_class(:healthy), do: "bg-green-500 animate-pulse"
  defp health_indicator_class(:degraded), do: "bg-yellow-500"
  defp health_indicator_class(:critical), do: "bg-red-500 animate-pulse"
  defp health_indicator_class(_), do: "bg-gray-400"

  defp health_score_color(score) when score >= 90, do: "text-green-600 dark:text-green-400"

  defp health_score_color(score) when score >= 70, do: "text-yellow-600 dark:text-yellow-400"

  defp health_score_color(_), do: "text-red-600 dark:text-red-400"

  defp step_border_class(:completed), do: "border-green-500"
  defp step_border_class(:running), do: "border-blue-500"
  defp step_border_class(:failed), do: "border-red-500"
  defp step_border_class(_), do: "border-gray-300 dark:border-gray-600"

  defp step_icon_bg_class(:completed), do: "bg-green-100 dark:bg-green-900"
  defp step_icon_bg_class(:running), do: "bg-blue-100 dark:bg-blue-900"
  defp step_icon_bg_class(:failed), do: "bg-red-100 dark:bg-red-900"
  defp step_icon_bg_class(_), do: "bg-gray-100 dark:bg-gray-800"

  defp step_icon_color_class(:completed), do: "text-green-600 dark:text-green-400"
  defp step_icon_color_class(:running), do: "text-blue-600 dark:text-blue-400"
  defp step_icon_color_class(:failed), do: "text-red-600 dark:text-red-400"
  defp step_icon_color_class(_), do: "text-gray-600 dark:text-gray-400"

  defp step_icon_path(:completed),
    do:
      "M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"

  defp step_icon_path(:running),
    do: "M10 18a8 8 0 100-16 8 8 0 000 16zM9.555 7.168A1 1 0 008 8v4a1 1 0 001.555.832l3-2a1 1 0 000-1.664l-3-2z"

  defp step_icon_path(:failed),
    do:
      "M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"

  defp step_icon_path(_),
    do:
      "M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"

  # Formatting helper functions

  defp format_eta(ms) when is_integer(ms) and ms > 0 do
    cond do
      ms < 60_000 -> "~#{div(ms, 1000)}s"
      ms < 3_600_000 -> "~#{div(ms, 60_000)}m"
      true -> "~#{Float.round(ms / 3_600_000, 1)}h"
    end
  end

  defp format_eta(_), do: "N/A"

  defp format_duration(ms) when is_integer(ms) do
    cond do
      ms < 1000 -> "#{ms}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 1)}s"
      ms < 3_600_000 -> "#{Float.round(ms / 60_000, 1)}m"
      true -> "#{Float.round(ms / 3_600_000, 1)}h"
    end
  end

  defp format_duration(_), do: "N/A"

  defp format_relative_time(datetime) when is_binary(datetime) do
    case DateTime.from_iso8601(datetime) do
      {:ok, dt, _} -> format_relative_time(dt)
      _ -> "Unknown"
    end
  end

  defp format_relative_time(%DateTime{} = datetime) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    diff_seconds = DateTime.diff(now, datetime)

    cond do
      diff_seconds < 60 -> "Just now"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> "#{div(diff_seconds, 86_400)}d ago"
    end
  end

  defp format_relative_time(_), do: "Unknown"
end
