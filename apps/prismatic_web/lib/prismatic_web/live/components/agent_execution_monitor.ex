defmodule PrismaticWeb.Live.Components.AgentExecutionMonitor do
  @moduledoc """
  Real-time agent execution monitoring component.

  Provides a detailed execution interface with:
  - Phase-based progress visualization (5 phases)
  - Terminal-style streaming log output
  - Execution timer with elapsed time
  - Start/stop/retry controls
  - Execution context summary

  Receives agent updates via `send_update/2` from the parent LiveView,
  which forwards PubSub messages from the AgentExecutionTracker.

  ## Usage

      <.live_component
        module={AgentExecutionMonitor}
        id="agent-execution-monitor"
        investigation_id={@investigation_id}
        agent={@selected_agent}
        case_data={@case_data}
      />
  """

  use PrismaticWeb, :live_component

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Contexts.AgentExecutionContext
  alias PrismaticWeb.Contexts.AgentExecutionTracker

  @phases [:initializing, :collecting, :analyzing, :synthesizing, :completing]
  @search_depth_options [
    {"Quick", "quick"},
    {"Standard", "standard"},
    {"Comprehensive", "comprehensive"}
  ]
  @phase_labels %{
    initializing: "Initialize",
    collecting: "Collect",
    analyzing: "Analyze",
    synthesizing: "Synthesize",
    completing: "Complete"
  }

  # ============================================================================
  # Lifecycle
  # ============================================================================

  @impl true
  @spec render(assigns :: term()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div id={@id} class="agent-execution-monitor space-y-4">
      <%!-- Agent Header --%>
      <div class="p-4 bg-white/[0.03] rounded-lg border border-white/5">
        <div class="flex items-center justify-between">
          <div class="flex items-center gap-3">
            <div class={["w-3 h-3 rounded-full flex-shrink-0", status_indicator(@execution_status)]}></div>
            <div>
              <h3 class="text-lg font-semibold text-white">{@agent.name}</h3>
              <p class="text-xs text-gray-400">{@agent.description}</p>
            </div>
          </div>

          <div class="flex items-center gap-2">
            <%!-- Elapsed Timer --%>
            <div :if={@execution_status in [:running, :completed, :failed]} class="text-right mr-3">
              <div class="text-xs text-gray-500">Elapsed</div>
              <div class={"text-sm font-mono #{timer_color(@execution_status)}"}>
                {format_elapsed(@elapsed_seconds)}
              </div>
            </div>

            <%!-- Controls --%>
            <button
              :if={@execution_status == :idle}
              type="button"
              phx-click="start_execution"
              phx-target={@myself}
              class="px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white text-sm font-medium rounded-lg transition-colors"
            >
              <.icon name="hero-play" class="w-4 h-4 inline-block mr-1" /> Start
            </button>

            <button
              :if={@execution_status == :running}
              type="button"
              phx-click="stop_execution"
              phx-target={@myself}
              class="px-4 py-2 bg-red-600 hover:bg-red-700 text-white text-sm font-medium rounded-lg transition-colors"
            >
              <.icon name="hero-stop" class="w-4 h-4 inline-block mr-1" /> Stop
            </button>

            <button
              :if={@execution_status == :failed}
              type="button"
              phx-click="retry_execution"
              phx-target={@myself}
              class="px-4 py-2 bg-orange-600 hover:bg-orange-700 text-white text-sm font-medium rounded-lg transition-colors"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4 inline-block mr-1" /> Retry
            </button>

            <button
              type="button"
              phx-click="close_monitor"
              phx-target={@myself}
              class="p-2 text-gray-400 hover:text-white hover:bg-white/5 rounded-lg transition-colors"
            >
              <.icon name="hero-x-mark" class="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>

      <%!-- Parameter Customization (shown in idle state) --%>
      <div :if={@execution_status == :idle && @show_params} class="p-4 bg-white/[0.03] rounded-lg border border-white/5">
        <div class="flex items-center justify-between mb-3">
          <span class="text-sm font-medium text-gray-300">Execution Parameters</span>
          <button
            type="button"
            phx-click="toggle_params"
            phx-target={@myself}
            class="text-xs text-gray-500 hover:text-gray-300 transition-colors"
          >
            Collapse
          </button>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
          <%!-- Search Depth --%>
          <div>
            <label class="block text-xs text-gray-400 mb-1">Search Depth</label>
            <select
              phx-change="update_param"
              phx-target={@myself}
              name="search_depth"
              class="w-full bg-gray-900 border border-white/10 rounded-lg text-sm text-white px-3 py-1.5 focus:border-blue-500 focus:ring-1 focus:ring-blue-500"
            >
              <%= for {label, value} <- search_depth_options() do %>
                <option value={value} selected={to_string(@custom_params.search_depth) == value}>
                  {label}
                </option>
              <% end %>
            </select>
          </div>

          <%!-- Max Findings --%>
          <div>
            <label class="block text-xs text-gray-400 mb-1">Max Findings</label>
            <input
              type="number"
              name="max_findings"
              value={@custom_params.max_findings}
              min="1"
              max="200"
              phx-change="update_param"
              phx-target={@myself}
              class="w-full bg-gray-900 border border-white/10 rounded-lg text-sm text-white px-3 py-1.5 focus:border-blue-500 focus:ring-1 focus:ring-blue-500"
            />
          </div>

          <%!-- Min Confidence --%>
          <div>
            <label class="block text-xs text-gray-400 mb-1">
              Min Confidence: <span class="text-blue-400">{Float.round(@custom_params.min_confidence * 100, 0)}%</span>
            </label>
            <input
              type="range"
              name="min_confidence"
              value={@custom_params.min_confidence}
              min="0.0"
              max="1.0"
              step="0.05"
              phx-change="update_param"
              phx-target={@myself}
              class="w-full accent-blue-500"
            />
          </div>

          <%!-- Timeout Minutes --%>
          <div>
            <label class="block text-xs text-gray-400 mb-1">Timeout (minutes)</label>
            <input
              type="number"
              name="timeout_minutes"
              value={@custom_params.timeout_minutes}
              min="1"
              max="120"
              phx-change="update_param"
              phx-target={@myself}
              class="w-full bg-gray-900 border border-white/10 rounded-lg text-sm text-white px-3 py-1.5 focus:border-blue-500 focus:ring-1 focus:ring-blue-500"
            />
          </div>

          <%!-- Focus Areas (full width) --%>
          <div class="col-span-2">
            <label class="block text-xs text-gray-400 mb-1">Focus Areas (comma-separated)</label>
            <input
              type="text"
              name="focus_areas"
              value={Enum.join(@custom_params.focus_areas, ", ")}
              placeholder="e.g. revenue, compliance, market_risk"
              phx-change="update_param"
              phx-target={@myself}
              class="w-full bg-gray-900 border border-white/10 rounded-lg text-sm text-white px-3 py-1.5 focus:border-blue-500 focus:ring-1 focus:ring-blue-500 placeholder-gray-600"
            />
          </div>
        </div>

        <%!-- Reset to defaults --%>
        <div class="mt-3 flex justify-end">
          <button
            type="button"
            phx-click="reset_params"
            phx-target={@myself}
            class="text-xs text-gray-500 hover:text-gray-300 transition-colors"
          >
            Reset to defaults
          </button>
        </div>
      </div>

      <%!-- Collapsed params toggle --%>
      <div
        :if={@execution_status == :idle && !@show_params}
        class="px-4 py-2 bg-white/[0.02] rounded-lg border border-white/5"
      >
        <button
          type="button"
          phx-click="toggle_params"
          phx-target={@myself}
          class="flex items-center gap-2 text-xs text-gray-500 hover:text-gray-300 transition-colors w-full"
        >
          <.icon name="hero-adjustments-horizontal" class="w-3.5 h-3.5" />
          <span>Customize parameters</span>
          <span class="ml-auto text-gray-600">
            {to_string(@custom_params.search_depth)} depth · {Float.round(@custom_params.min_confidence * 100, 0)}% confidence · max {@custom_params.max_findings}
          </span>
        </button>
      </div>

      <%!-- Phase Progress --%>
      <div class="p-4 bg-white/[0.03] rounded-lg border border-white/5">
        <div class="flex items-center justify-between mb-3">
          <span class="text-sm font-medium text-gray-300">Execution Phases</span>
          <span class="text-sm font-mono text-blue-400">{@progress}%</span>
        </div>

        <%!-- Phase Steps --%>
        <div class="flex items-center gap-1 mb-3">
          <%= for {phase, idx} <- Enum.with_index(@phases) do %>
            <div class="flex-1 flex flex-col items-center">
              <div class={[
                "w-full h-2 rounded-full transition-all duration-500",
                phase_bar_color(phase, @current_phase, @execution_status)
              ]}>
              </div>
              <span class={"text-xs mt-1 #{phase_label_color(phase, @current_phase, @execution_status)}"}>
                {phase_label(phase)}
              </span>
            </div>
            <div :if={idx < length(@phases) - 1} class="w-2"></div>
          <% end %>
        </div>

        <%!-- Overall Progress Bar --%>
        <div class="w-full bg-gray-800 rounded-full h-1.5">
          <div
            class={"h-1.5 rounded-full transition-all duration-500 #{progress_bar_color(@execution_status)}"}
            style={"width: #{@progress}%"}
          >
          </div>
        </div>

        <%!-- Status Message --%>
        <div class="mt-2 text-xs text-gray-400">
          {status_message(@execution_status, @status_message, @results_count)}
        </div>
      </div>

      <%!-- Execution Context Summary --%>
      <div :if={@execution_status != :idle} class="p-4 bg-white/[0.03] rounded-lg border border-white/5">
        <div class="flex items-center justify-between mb-2">
          <span class="text-sm font-medium text-gray-300">Execution Context</span>
          <span class="text-xs text-gray-500">{@agent.agent_id}</span>
        </div>
        <div class="grid grid-cols-1 sm:grid-cols-2 gap-2 text-xs">
          <div>
            <span class="text-gray-500">Target:</span>
            <span class="text-white ml-1">{@case_data[:subject] || "N/A"}</span>
          </div>
          <div>
            <span class="text-gray-500">Type:</span>
            <span class="text-white ml-1">{@case_data[:investigation_type] || "N/A"}</span>
          </div>
          <div>
            <span class="text-gray-500">Priority:</span>
            <span class={"ml-1 #{priority_color(@case_data[:priority])}"}>{@case_data[:priority] || "normal"}</span>
          </div>
          <div>
            <span class="text-gray-500">Execution:</span>
            <span class="text-white ml-1">{@execution_id || "—"}</span>
          </div>
        </div>
      </div>

      <%!-- Streaming Log Output --%>
      <div class="bg-gray-950 rounded-lg border border-white/5 overflow-hidden">
        <div class="flex items-center justify-between px-4 py-2 bg-gray-900 border-b border-white/5">
          <div class="flex items-center gap-2">
            <div class="flex gap-1">
              <div class="w-2.5 h-2.5 rounded-full bg-red-500"></div>
              <div class="w-2.5 h-2.5 rounded-full bg-yellow-500"></div>
              <div class="w-2.5 h-2.5 rounded-full bg-green-500"></div>
            </div>
            <span class="text-xs text-gray-400 font-mono">agent-output</span>
          </div>
          <span class="text-xs text-gray-500">{length(@log_entries)} entries</span>
        </div>

        <div
          id={"#{@id}-log-scroll"}
          phx-hook="ScrollToBottom"
          class="p-3 max-h-64 overflow-y-auto font-mono text-xs leading-relaxed"
        >
          <%= if @log_entries == [] do %>
            <div class="text-gray-600 italic">
              <%= if @execution_status == :idle do %>
                Press Start to begin agent execution...
              <% else %>
                Waiting for output...
              <% end %>
            </div>
          <% else %>
            <%= for entry <- @log_entries do %>
              <div class="flex items-start gap-2 py-0.5 hover:bg-white/[0.02]">
                <span class={"flex-shrink-0 w-4 text-center #{log_level_color(entry.level)}"}>
                  {log_level_symbol(entry.level)}
                </span>
                <span class="flex-shrink-0 text-gray-600">
                  {Calendar.strftime(entry.timestamp, "%H:%M:%S")}
                </span>
                <span class={"flex-shrink-0 px-1 rounded text-gray-500 #{phase_tag_color(entry.phase)}"}>
                  [{phase_short(entry.phase)}]
                </span>
                <span class={"flex-1 #{log_message_color(entry.level)}"}>
                  {entry.message}
                </span>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>

      <%!-- Results Summary --%>
      <div
        :if={@execution_status == :completed && @results_count > 0}
        class="p-4 bg-green-500/5 rounded-lg border border-green-500/20"
      >
        <div class="flex items-center gap-2 mb-2">
          <.icon name="hero-check-circle" class="w-5 h-5 text-green-400" />
          <span class="text-sm font-medium text-green-300">Execution Complete</span>
        </div>
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4 text-center">
          <div>
            <div class="text-2xl font-bold text-white">{@results_count}</div>
            <div class="text-xs text-gray-400">Findings</div>
          </div>
          <div>
            <div class="text-2xl font-bold text-white">{length(@log_entries)}</div>
            <div class="text-xs text-gray-400">Log Entries</div>
          </div>
          <div>
            <div class="text-2xl font-bold text-white">{format_elapsed(@elapsed_seconds)}</div>
            <div class="text-xs text-gray-400">Duration</div>
          </div>
        </div>
      </div>

      <%!-- Error Display --%>
      <div :if={@execution_status == :failed && @error_message} class="p-4 bg-red-500/5 rounded-lg border border-red-500/20">
        <div class="flex items-center gap-2 mb-1">
          <.icon name="hero-x-circle" class="w-5 h-5 text-red-400" />
          <span class="text-sm font-medium text-red-300">Execution Failed</span>
        </div>
        <p class="text-xs text-red-400/80">{@error_message}</p>
      </div>
    </div>
    """
  end

  @impl true
  @spec update(assigns :: term(), socket :: Socket.t()) ::
          {:ok, Socket.t()}

  # Handle progress updates from parent
  def update(%{agent_update: {:progress, _agent_id, progress, message}}, socket) do
    phase = progress_to_phase(progress)

    {:ok,
     socket
     |> assign(:progress, progress)
     |> assign(:status_message, message)
     |> assign(:current_phase, phase)
     |> assign(:execution_status, :running)}
  end

  # Handle log entries from parent
  def update(%{agent_update: {:log, _agent_id, log_entry}}, socket) do
    entries = socket.assigns.log_entries ++ [log_entry]
    {:ok, assign(socket, :log_entries, entries)}
  end

  # Handle completion from parent
  def update(%{agent_update: {:completed, _agent_id, results_count}}, socket) do
    elapsed = compute_elapsed(socket.assigns.started_at)

    {:ok,
     socket
     |> assign(:execution_status, :completed)
     |> assign(:progress, 100)
     |> assign(:results_count, results_count)
     |> assign(:current_phase, :completing)
     |> assign(:elapsed_seconds, elapsed)
     |> cancel_timer()}
  end

  # Handle failure from parent
  def update(%{agent_update: {:failed, _agent_id, error_message}}, socket) do
    elapsed = compute_elapsed(socket.assigns.started_at)

    {:ok,
     socket
     |> assign(:execution_status, :failed)
     |> assign(:error_message, error_message)
     |> assign(:elapsed_seconds, elapsed)
     |> cancel_timer()}
  end

  # Handle timer tick
  def update(%{agent_update: :tick}, socket) do
    if socket.assigns.execution_status == :running do
      elapsed = compute_elapsed(socket.assigns.started_at)
      {:ok, assign(socket, :elapsed_seconds, elapsed)}
    else
      {:ok, socket}
    end
  end

  # Default update (initial mount and assign changes)
  def update(assigns, socket) do
    socket =
      socket
      |> assign(assigns)
      |> assign_new(:execution_status, fn -> :idle end)
      |> assign_new(:progress, fn -> 0 end)
      |> assign_new(:current_phase, fn -> nil end)
      |> assign_new(:status_message, fn -> nil end)
      |> assign_new(:log_entries, fn -> [] end)
      |> assign_new(:execution_id, fn -> nil end)
      |> assign_new(:started_at, fn -> nil end)
      |> assign_new(:elapsed_seconds, fn -> 0 end)
      |> assign_new(:results_count, fn -> 0 end)
      |> assign_new(:error_message, fn -> nil end)
      |> assign_new(:timer_ref, fn -> nil end)
      |> assign_new(:phases, fn -> @phases end)
      |> assign_new(:show_params, fn -> false end)
      |> assign_new(:custom_params, fn -> build_default_params(assigns) end)

    {:ok, socket}
  end

  # ============================================================================
  # Event Handlers
  # ============================================================================

  @impl true
  @spec handle_event(event :: String.t(), params :: map(), socket :: Socket.t()) ::
          {:noreply, Socket.t()}

  def handle_event("start_execution", _params, socket) do
    agent = socket.assigns.agent
    investigation_id = socket.assigns.investigation_id
    case_data = socket.assigns.case_data
    custom = socket.assigns.custom_params

    custom_opts = [
      search_depth: custom.search_depth,
      focus_areas: custom.focus_areas,
      min_confidence: custom.min_confidence,
      max_findings: custom.max_findings,
      timeout_minutes: custom.timeout_minutes
    ]

    case AgentExecutionTracker.execute(investigation_id, agent.agent_id, case_data, custom_opts) do
      {:ok, execution_id} ->
        now = DateTime.truncate(DateTime.utc_now(), :second)
        timer_ref = start_timer(socket)

        {:noreply,
         socket
         |> assign(:execution_status, :running)
         |> assign(:execution_id, execution_id)
         |> assign(:started_at, now)
         |> assign(:elapsed_seconds, 0)
         |> assign(:progress, 0)
         |> assign(:current_phase, :initializing)
         |> assign(:log_entries, [])
         |> assign(:results_count, 0)
         |> assign(:error_message, nil)
         |> assign(:timer_ref, timer_ref)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:execution_status, :failed)
         |> assign(:error_message, reason)}
    end
  end

  def handle_event("stop_execution", _params, socket) do
    {:noreply,
     socket
     |> assign(:execution_status, :failed)
     |> assign(:error_message, "Execution stopped by user")
     |> cancel_timer()}
  end

  def handle_event("retry_execution", _params, socket) do
    # Reset state and start again
    socket =
      socket
      |> assign(:execution_status, :idle)
      |> assign(:progress, 0)
      |> assign(:current_phase, nil)
      |> assign(:status_message, nil)
      |> assign(:log_entries, [])
      |> assign(:execution_id, nil)
      |> assign(:started_at, nil)
      |> assign(:elapsed_seconds, 0)
      |> assign(:results_count, 0)
      |> assign(:error_message, nil)

    # Trigger start immediately
    handle_event("start_execution", %{}, socket)
  end

  def handle_event("toggle_params", _params, socket) do
    {:noreply, assign(socket, :show_params, !socket.assigns.show_params)}
  end

  def handle_event("update_param", params, socket) do
    custom = socket.assigns.custom_params

    updated =
      cond do
        Map.has_key?(params, "search_depth") ->
          depth = String.to_existing_atom(params["search_depth"])
          %{custom | search_depth: depth}

        Map.has_key?(params, "max_findings") ->
          val = parse_integer(params["max_findings"], custom.max_findings, 1, 200)
          %{custom | max_findings: val}

        Map.has_key?(params, "min_confidence") ->
          val = parse_float(params["min_confidence"], custom.min_confidence, 0.0, 1.0)
          %{custom | min_confidence: val}

        Map.has_key?(params, "timeout_minutes") ->
          val = parse_integer(params["timeout_minutes"], custom.timeout_minutes, 1, 120)
          %{custom | timeout_minutes: val}

        Map.has_key?(params, "focus_areas") ->
          areas =
            params["focus_areas"]
            |> String.split(",")
            |> Enum.map(&String.trim/1)
            |> Enum.reject(&(&1 == ""))

          %{custom | focus_areas: areas}

        true ->
          custom
      end

    {:noreply, assign(socket, :custom_params, updated)}
  end

  def handle_event("reset_params", _params, socket) do
    {:noreply, assign(socket, :custom_params, build_default_params(socket.assigns))}
  end

  def handle_event("close_monitor", _params, socket) do
    send(self(), {:close_execution_monitor, socket.assigns.agent.agent_id})

    {:noreply,
     socket
     |> cancel_timer()
     |> assign(:execution_status, :idle)}
  end

  # ============================================================================
  # Timer
  # ============================================================================

  defp start_timer(socket) do
    component_id = socket.assigns.id
    # Send tick updates every second via the parent LiveView
    case :timer.apply_interval(1_000, fn ->
           send_update(self(), __MODULE__, id: component_id, agent_update: :tick)
         end) do
      {:ok, timer_ref} -> timer_ref
      _ -> nil
    end
  end

  defp cancel_timer(socket) do
    case socket.assigns[:timer_ref] do
      nil -> :ok
      ref -> :timer.cancel(ref)
    end

    assign(socket, :timer_ref, nil)
  end

  defp compute_elapsed(nil), do: 0

  defp compute_elapsed(started_at) do
    DateTime.diff(DateTime.utc_now(), started_at, :second)
  end

  # ============================================================================
  # View Helpers
  # ============================================================================

  defp format_elapsed(seconds) when seconds < 60 do
    "#{seconds}s"
  end

  defp format_elapsed(seconds) do
    mins = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{mins}m #{String.pad_leading(to_string(secs), 2, "0")}s"
  end

  defp progress_to_phase(progress) when progress <= 15, do: :initializing
  defp progress_to_phase(progress) when progress <= 45, do: :collecting
  defp progress_to_phase(progress) when progress <= 75, do: :analyzing
  defp progress_to_phase(progress) when progress <= 90, do: :synthesizing
  defp progress_to_phase(_), do: :completing

  defp phase_label(phase), do: Map.get(@phase_labels, phase, to_string(phase))

  defp phase_index(phase) do
    Enum.find_index(@phases, &(&1 == phase)) || 0
  end

  defp phase_bar_color(phase, current_phase, status) do
    current_idx = if current_phase, do: phase_index(current_phase), else: -1
    this_idx = phase_index(phase)

    cond do
      status == :completed -> "bg-green-500"
      status == :failed && this_idx <= current_idx -> "bg-red-500"
      this_idx < current_idx -> "bg-blue-500"
      this_idx == current_idx -> "bg-blue-500 animate-pulse"
      true -> "bg-gray-700"
    end
  end

  defp phase_label_color(phase, current_phase, status) do
    current_idx = if current_phase, do: phase_index(current_phase), else: -1
    this_idx = phase_index(phase)

    cond do
      status == :completed -> "text-green-400"
      status == :failed && this_idx == current_idx -> "text-red-400"
      this_idx <= current_idx -> "text-blue-400"
      true -> "text-gray-600"
    end
  end

  defp status_indicator(:idle), do: "bg-gray-500"
  defp status_indicator(:running), do: "bg-blue-500 animate-pulse"
  defp status_indicator(:completed), do: "bg-green-500"
  defp status_indicator(:failed), do: "bg-red-500"

  defp timer_color(:running), do: "text-blue-400"
  defp timer_color(:completed), do: "text-green-400"
  defp timer_color(:failed), do: "text-red-400"
  defp timer_color(_), do: "text-gray-400"

  defp progress_bar_color(:completed), do: "bg-green-500"
  defp progress_bar_color(:failed), do: "bg-red-500"
  defp progress_bar_color(_), do: "bg-blue-500"

  defp priority_color(:critical), do: "text-red-400"
  defp priority_color(:high), do: "text-orange-400"
  defp priority_color(:normal), do: "text-gray-300"
  defp priority_color(:low), do: "text-gray-500"
  defp priority_color(_), do: "text-gray-400"

  defp status_message(:idle, _msg, _count), do: "Ready to execute"
  defp status_message(:running, msg, _count), do: msg || "Processing..."
  defp status_message(:completed, _msg, count), do: "Completed — #{count} findings generated"
  defp status_message(:failed, _msg, _count), do: "Execution failed"

  defp log_level_color(:info), do: "text-blue-400"
  defp log_level_color(:warning), do: "text-yellow-400"
  defp log_level_color(:error), do: "text-red-400"
  defp log_level_color(:success), do: "text-green-400"
  defp log_level_color(_), do: "text-gray-500"

  defp log_level_symbol(:info), do: ">"
  defp log_level_symbol(:warning), do: "!"
  defp log_level_symbol(:error), do: "x"
  defp log_level_symbol(:success), do: "+"
  defp log_level_symbol(_), do: "-"

  defp log_message_color(:error), do: "text-red-300"
  defp log_message_color(:warning), do: "text-yellow-300"
  defp log_message_color(:success), do: "text-green-300"
  defp log_message_color(_), do: "text-gray-300"

  defp phase_tag_color(:initializing), do: "bg-gray-800"
  defp phase_tag_color(:collecting), do: "bg-blue-900/30"
  defp phase_tag_color(:analyzing), do: "bg-purple-900/30"
  defp phase_tag_color(:synthesizing), do: "bg-cyan-900/30"
  defp phase_tag_color(:completing), do: "bg-green-900/30"
  defp phase_tag_color(_), do: "bg-gray-800"

  defp phase_short(:initializing), do: "INIT"
  defp phase_short(:collecting), do: "COLL"
  defp phase_short(:analyzing), do: "ANLZ"
  defp phase_short(:synthesizing), do: "SYNTH"
  defp phase_short(:completing), do: "DONE"
  defp phase_short(_), do: "—"

  # ============================================================================
  # Parameter Customization Helpers
  # ============================================================================

  defp search_depth_options, do: @search_depth_options

  defp build_default_params(assigns) do
    case_data = Map.get(assigns, :case_data, %{})
    agent = Map.get(assigns, :agent, %{})
    priority = Map.get(case_data, :priority, :normal)

    # Build defaults from AgentExecutionContext logic
    context = AgentExecutionContext.build(case_data, agent)

    %{
      search_depth: get_in(context, [:parameters, :search_depth]) || priority_to_default_depth(priority),
      focus_areas: get_in(context, [:parameters, :focus_areas]) || [],
      min_confidence: get_in(context, [:constraints, :min_confidence]) || 0.7,
      max_findings: get_in(context, [:constraints, :max_findings]) || 50,
      timeout_minutes: get_in(context, [:constraints, :timeout_minutes]) || 60
    }
  end

  defp priority_to_default_depth(:critical), do: :comprehensive
  defp priority_to_default_depth(:high), do: :comprehensive
  defp priority_to_default_depth(:normal), do: :standard
  defp priority_to_default_depth(:low), do: :quick
  defp priority_to_default_depth(_), do: :standard

  defp parse_integer(value, default, min, max) do
    case Integer.parse(to_string(value)) do
      {n, _} -> n |> max(min) |> min(max)
      :error -> default
    end
  end

  defp parse_float(value, default, min_val, max_val) do
    case Float.parse(to_string(value)) do
      {n, _} -> n |> max(min_val) |> min(max_val)
      :error -> default
    end
  end
end
