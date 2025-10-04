defmodule PrismaticWeb.PromptIdeLive do
  @moduledoc """
  Root LiveView for the Prompt IDE interface.

  Provides a comprehensive environment for prompt engineering with:
  - Real-time prompt editing with syntax highlighting
  - Context attachment management (code, state, metrics)
  - Plan analysis (dry-run) and execution
  - Live SSE stream consumption from /mcp/events
  - Timeline-based execution replay
  - Diff visualization for changes

  ## Architecture

  The IDE is split into a responsive layout:
  - **Left Panel (65%)**: Editor canvas
  - **Right Top (35%)**: Plan/Result/Diff panels (tabbed)
  - **Right Bottom**: Events/Logs stream
  - **Bottom Drawer**: Timeline/Replay (collapsible)

  ## State Management

  The socket assigns contain:
  - `prompt`: Current prompt being edited
  - `execution`: Active execution state
  - `context_attachments`: Selected code/state/metrics
  - `sse_connection`: SSE stream connection state
  - `ui_state`: UI preferences and panel visibility
  - `timeline`: Execution history with replay capability
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.PromptIde.{
    EditorComponent,
    PlanPanelComponent,
    ResultPanelComponent,
    DiffPanelComponent,
    TimelineComponent,
    EventsStreamComponent
  }

  alias PrismaticWeb.SSEConsumer

  # ============================================================================
  # Lifecycle Callbacks
  # ============================================================================

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to SSE events if execution is active
    if connected?(socket) do
      # Phoenix PubSub subscription for SSE events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:events")
    end

    {:ok,
     socket
     |> assign_initial_state()
     |> assign_ui_preferences()
     |> maybe_start_sse_consumer()}
  end

  @impl true
  def handle_params(%{"execution_id" => execution_id}, _uri, socket) do
    # Load existing execution for replay/continuation
    {:noreply,
     socket
     |> load_execution(execution_id)
     |> push_event("scroll_to_execution", %{id: execution_id})}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # ============================================================================
  # Event Handlers - Editor Interactions
  # ============================================================================

  @impl true
  def handle_event("prompt_changed", %{"content" => content}, socket) do
    {:noreply,
     socket
     |> update(:prompt, &Map.put(&1, :content, content))
     |> put_flash(:info, nil)
     |> maybe_auto_save()}
  end

  def handle_event("attach_context", %{"type" => type, "id" => id}, socket) do
    attachment = fetch_context_attachment(type, id)

    {:noreply,
     socket
     |> update(:context_attachments, &[attachment | &1])
     |> put_flash(:info, "Attached #{type}: #{attachment.name}")}
  end

  def handle_event("detach_context", %{"id" => id}, socket) do
    {:noreply,
     socket
     |> update(:context_attachments, &Enum.reject(&1, fn a -> a.id == id end))
     |> put_flash(:info, "Context attachment removed")}
  end

  # ============================================================================
  # Event Handlers - Execution Control
  # ============================================================================

  def handle_event("analyze_plan", _params, socket) do
    # Dry-run analysis without execution
    case execute_dry_run(socket.assigns.prompt, socket.assigns.context_attachments) do
      {:ok, plan} ->
        {:noreply,
         socket
         |> assign(:execution_plan, plan)
         |> assign(:active_right_panel, :plan)
         |> put_flash(:info, "Plan analysis complete")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Plan analysis failed: #{reason}")}
    end
  end

  def handle_event("execute_prompt", _params, socket) do
    # Start execution and begin SSE stream consumption
    case start_execution(socket.assigns.prompt, socket.assigns.context_attachments) do
      {:ok, execution} ->
        # Start SSE consumer for this execution
        {:ok, consumer_pid} = SSEConsumer.start_link(execution.id)

        {:noreply,
         socket
         |> assign(:execution, execution)
         |> assign(:sse_consumer_pid, consumer_pid)
         |> assign(:active_right_panel, :result)
         |> assign(:events_stream, [])
         |> put_flash(:info, "Execution started: #{execution.id}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Execution failed to start: #{reason}")}
    end
  end

  def handle_event("cancel_execution", _params, socket) do
    case cancel_execution(socket.assigns.execution.id) do
      :ok ->
        {:noreply,
         socket
         |> update(:execution, &Map.put(&1, :status, :cancelled))
         |> put_flash(:warning, "Execution cancelled")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to cancel: #{reason}")}
    end
  end

  # ============================================================================
  # Event Handlers - UI State
  # ============================================================================

  def handle_event("toggle_panel", %{"panel" => panel}, socket) do
    {:noreply,
     socket
     |> update(:ui_state, fn ui ->
       Map.update!(ui, :collapsed_panels, fn panels ->
         if panel in panels, do: List.delete(panels, panel), else: [panel | panels]
       end)
     end)}
  end

  def handle_event("switch_right_panel", %{"panel" => panel}, socket) do
    {:noreply, assign(socket, :active_right_panel, String.to_atom(panel))}
  end

  def handle_event("toggle_timeline", _params, socket) do
    {:noreply,
     socket
     |> update(:ui_state, fn ui -> Map.update!(ui, :timeline_visible, &(!&1)) end)
     |> push_event("timeline_toggle", %{visible: !socket.assigns.ui_state.timeline_visible})}
  end

  def handle_event("command_palette_open", _params, socket) do
    {:noreply,
     socket
     |> assign(:command_palette_open, true)
     |> push_event("focus_command_palette", %{})}
  end

  def handle_event("command_palette_close", _params, socket) do
    {:noreply, assign(socket, :command_palette_open, false)}
  end

  # ============================================================================
  # Event Handlers - Timeline & Replay
  # ============================================================================

  def handle_event("timeline_select", %{"execution_id" => id}, socket) do
    {:noreply,
     socket
     |> load_execution(id)
     |> push_patch(to: ~p"/prompt-ide?execution_id=#{id}")}
  end

  def handle_event("replay_step", %{"step_index" => index}, socket) do
    step = Enum.at(socket.assigns.execution.steps, String.to_integer(index))

    {:noreply,
     socket
     |> assign(:replay_step, step)
     |> push_event("highlight_replay_step", %{index: index})}
  end

  # ============================================================================
  # Info Handlers - SSE Events
  # ============================================================================

  @impl true
  def handle_info({:sse_event, event}, socket) do
    # Handle SSE events from /mcp/events
    socket =
      socket
      |> update(:events_stream, &[event | &1])
      |> handle_sse_event(event)

    {:noreply, socket}
  end

  def handle_info({:sse_heartbeat, _timestamp}, socket) do
    # Update heartbeat indicator
    {:noreply, assign(socket, :last_heartbeat, System.system_time(:millisecond))}
  end

  def handle_info({:sse_error, reason}, socket) do
    {:noreply,
     socket
     |> put_flash(:error, "SSE connection error: #{reason}")
     |> maybe_reconnect_sse()}
  end

  # ============================================================================
  # Private Functions - State Initialization
  # ============================================================================

  defp assign_initial_state(socket) do
    assign(socket, %{
      prompt: %{
        id: nil,
        content: "",
        name: "Untitled Prompt",
        created_at: DateTime.utc_now()
      },
      execution: nil,
      execution_plan: nil,
      context_attachments: [],
      sse_connection: %{status: :disconnected, consumer_pid: nil},
      events_stream: [],
      timeline: %{executions: [], selected: nil},
      replay_step: nil,
      active_right_panel: :plan,
      command_palette_open: false,
      last_heartbeat: nil
    })
  end

  defp assign_ui_preferences(socket) do
    # Load from user preferences or defaults
    assign(socket, :ui_state, %{
      editor_theme: "vs-dark",
      editor_font_size: 14,
      collapsed_panels: [],
      timeline_visible: false,
      events_filter: :all
    })
  end

  # ============================================================================
  # Private Functions - SSE Management
  # ============================================================================

  defp maybe_start_sse_consumer(socket) do
    # SSE consumer starts when execution begins
    socket
  end

  defp maybe_reconnect_sse(socket) do
    if socket.assigns.execution && socket.assigns.execution.status == :running do
      # Attempt reconnection
      case SSEConsumer.start_link(socket.assigns.execution.id) do
        {:ok, pid} ->
          assign(socket, :sse_consumer_pid, pid)

        {:error, _reason} ->
          # Schedule retry
          Process.send_after(self(), :retry_sse_connection, 5_000)
          socket
      end
    else
      socket
    end
  end

  defp handle_sse_event(socket, %{type: "execution.progress"} = event) do
    update(socket, :execution, fn exec ->
      Map.update!(exec, :progress, fn _ -> event.data.progress end)
    end)
  end

  defp handle_sse_event(socket, %{type: "execution.step_complete"} = event) do
    socket
    |> update(:execution, fn exec ->
      Map.update!(exec, :completed_steps, &(&1 + 1))
    end)
    |> push_event("step_complete_animation", %{step: event.data.step})
  end

  defp handle_sse_event(socket, %{type: "execution.complete"} = event) do
    socket
    |> assign(:execution, Map.merge(socket.assigns.execution, event.data))
    |> assign(:active_right_panel, :result)
    |> put_flash(:info, "Execution completed successfully")
  end

  defp handle_sse_event(socket, %{type: "execution.error"} = event) do
    socket
    |> update(:execution, &Map.put(&1, :status, :failed))
    |> put_flash(:error, "Execution failed: #{event.data.error}")
  end

  defp handle_sse_event(socket, _event), do: socket

  # ============================================================================
  # Private Functions - Execution
  # ============================================================================

  defp execute_dry_run(prompt, context_attachments) do
    # Call MCP /exec with dry_run: true
    # This returns execution plan without executing
    {:ok, %{steps: [], estimated_duration: 0}}
  end

  defp start_execution(prompt, context_attachments) do
    # Call MCP /exec to start execution
    # Returns execution ID and initial state
    {:ok, %{id: "exec_#{:rand.uniform(10000)}", status: :running, progress: 0}}
  end

  defp cancel_execution(execution_id) do
    # Call MCP to cancel execution
    :ok
  end

  defp load_execution(socket, execution_id) do
    # Load execution from timeline/history
    assign(socket, :execution, %{id: execution_id, status: :completed})
  end

  defp fetch_context_attachment(type, id) do
    # Fetch code/state/metrics based on type
    %{id: id, type: type, name: "Sample #{type}"}
  end

  defp maybe_auto_save(socket) do
    # Auto-save prompt every N seconds
    # Use debouncing to prevent excessive saves
    socket
  end
end
