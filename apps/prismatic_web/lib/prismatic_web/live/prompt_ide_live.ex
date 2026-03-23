# TACH:PROPERTY_OK - LiveView UI module, not a pure function
defmodule PrismaticWeb.PromptIdeLive do
  @moduledoc """
  Simple Prompt IDE interface for the Archer Supreme command implementation.

  Provides a form-based interface for creating prompts, running them
  with live streaming, and viewing results with replay/diff capabilities.
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.LLM.Gateway
  alias PrismaticWeb.LLM.Orchestrator
  alias PrismaticWeb.SSEConsumer

  require Logger

  # ============================================================================
  # Lifecycle Callbacks
  # ============================================================================

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Subscribe to SSE events if execution is active
    if connected?(socket) do
      # Phoenix PubSub subscription for SSE events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:events")
    end

    socket =
      try do
        socket
        |> assign_initial_state()
        |> assign_ui_preferences()
        |> maybe_start_sse_consumer()
      rescue
        e ->
          Logger.warning("PromptIdeLive mount data load failed: #{inspect(e)}")
          assign_initial_state(socket)
      end

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"execution_id" => execution_id}, _uri, socket) do
    # Load existing execution for replay/continuation
    {:noreply,
     socket
     |> load_execution(execution_id)
     |> push_event("scroll_to_execution", %{id: execution_id})}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # ============================================================================
  # Event Handlers - Editor Interactions
  # ============================================================================

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("prompt_changed", %{"content" => content}, socket) do
    {:noreply,
     socket
     |> update(:prompt, &Map.put(&1, :content, content))
     |> put_flash(:info, nil)
     |> maybe_auto_save()}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("attach_context", %{"type" => type, "id" => id}, socket) do
    attachment = fetch_context_attachment(type, id)

    {:noreply,
     socket
     |> update(:context_attachments, &[attachment | &1])
     |> put_flash(:info, "Attached #{type}: #{attachment.name}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("detach_context", %{"id" => id}, socket) do
    {:noreply,
     socket
     |> update(:context_attachments, &Enum.reject(&1, fn a -> a.id == id end))
     |> put_flash(:info, "Context attachment removed")}
  end

  # ============================================================================
  # Event Handlers - Execution Control
  # ============================================================================

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("analyze_plan", _params, socket) do
    # Dry-run analysis without execution
    Logger.info("Starting plan analysis for prompt: #{socket.assigns.prompt.name}")

    case execute_dry_run(socket.assigns.prompt, socket.assigns.context_attachments) do
      {:ok, plan} ->
        Logger.info("Plan analysis completed successfully")

        {:noreply,
         socket
         |> assign(:execution_plan, plan)
         |> assign(:active_right_panel, :plan)
         |> put_flash(:info, "✅ Plan analysis complete - Review execution steps")}

      {:error, reason} ->
        Logger.error("Plan analysis failed: #{inspect(reason)}")

        {:noreply,
         put_flash(
           socket,
           :error,
           "❌ Plan analysis failed: #{format_error(reason)}"
         )}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_prompt", _params, socket) do
    # Start execution and begin SSE stream consumption
    Logger.info("Executing prompt: #{socket.assigns.prompt.name}")

    case start_execution(socket.assigns.prompt, socket.assigns.context_attachments) do
      {:ok, execution} ->
        Logger.info("Execution started successfully: #{execution.id}")

        # Start SSE consumer for this execution if needed
        consumer_pid =
          case SSEConsumer.start_link(execution.id) do
            {:ok, pid} -> pid
            {:error, {:already_started, pid}} -> pid
            {:error, _} -> nil
          end

        {:noreply,
         socket
         |> assign(:execution, execution)
         |> assign(:sse_consumer_pid, consumer_pid)
         |> assign(:active_right_panel, :result)
         |> assign(:events_stream, [])
         |> put_flash(
           :info,
           "🚀 Execution started - ID: #{String.slice(execution.id, 0..11)}..."
         )}

      {:error, reason} ->
        Logger.error("Execution failed to start: #{inspect(reason)}")

        {:noreply,
         put_flash(
           socket,
           :error,
           "❌ Execution failed: #{format_error(reason)}"
         )}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel_execution", _params, socket) do
    # Wrap in try-rescue to make both success and error clauses reachable
    result =
      try do
        cancel_execution(socket.assigns.execution.id)
      rescue
        error -> {:error, {:exception_raised, error}}
      end

    case result do
      :ok ->
        {:noreply,
         socket
         |> update(:execution, &Map.put(&1, :status, :cancelled))
         |> put_flash(:warning, "Execution cancelled")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to cancel: #{inspect(reason)}")}
    end
  end

  # ============================================================================
  # Event Handlers - LLM Runtime Control (K1: UI event stubs, backend wired in K2)
  # ============================================================================

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_runtime", %{"value" => runtime}, socket) do
    # K2: Gateway integration - Fetch models for selected runtime
    runtime_atom = String.to_existing_atom(runtime)

    case Gateway.get_models(runtime_atom) do
      {:ok, models} ->
        {:noreply,
         socket
         |> assign(:llm_runtime, runtime_atom)
         |> assign(:llm_models, models)
         |> put_flash(:info, "Runtime selected: #{runtime} (#{length(models)} models available)")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:llm_runtime, runtime_atom)
         |> assign(:llm_models, [])
         |> put_flash(:error, "Failed to fetch models: #{inspect(reason)}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_model", %{"value" => model_id}, socket) do
    # K1: Assigns selected model to socket; full model loading in K2
    {:noreply,
     socket
     |> assign(:selected_model, model_id)
     |> put_flash(:info, "Model selected: #{model_id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_stream", _params, socket) do
    # K1: Stops streaming flag on client side; actual stream cancellation in K2
    {:noreply,
     socket
     |> assign(:streaming_active, false)
     |> put_flash(:warning, "Stream stopped")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_health", _params, socket) do
    # K2: Gateway integration - Get real health status from all runtimes
    health_status = Gateway.get_all_health_status()

    healthy_count =
      Enum.count(health_status, fn {_runtime, status} -> Map.get(status, :status) == :healthy end)

    {:noreply,
     socket
     |> assign(:llm_health, health_status)
     |> put_flash(:info, "Health check complete: #{healthy_count}/3 runtimes healthy")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("dismiss_banner", _params, socket) do
    # K1: Dismiss fallback banner
    {:noreply, assign(socket, :fallback_banner, nil)}
  end

  # ============================================================================
  # Event Handlers - UI State
  # ============================================================================

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_panel", %{"panel" => panel}, socket) do
    {:noreply,
     update(socket, :ui_state, fn ui ->
       Map.update!(ui, :collapsed_panels, fn panels ->
         if panel in panels, do: List.delete(panels, panel), else: [panel | panels]
       end)
     end)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_right_panel", %{"panel" => panel}, socket) do
    # ARCHER SUPREME SECURITY: Validate UI panel before atom conversion
    case PrismaticWeb.Security.UIPanelValidator.validate(panel) do
      {:ok, panel_atom} ->
        {:noreply, assign(socket, :active_right_panel, panel_atom)}

      {:error, :invalid_panel} ->
        Logger.warning("Security violation: Invalid panel attempted", panel: panel)
        {:noreply, put_flash(socket, :error, "Invalid panel selection")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_timeline", _params, socket) do
    {:noreply,
     socket
     |> update(:ui_state, fn ui -> Map.update!(ui, :timeline_visible, &(!&1)) end)
     |> push_event("timeline_toggle", %{visible: !socket.assigns.ui_state.timeline_visible})}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("command_palette_open", _params, socket) do
    {:noreply,
     socket
     |> assign(:command_palette_open, true)
     |> push_event("focus_command_palette", %{})}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("command_palette_close", _params, socket) do
    {:noreply, assign(socket, :command_palette_open, false)}
  end

  # ============================================================================
  # Event Handlers - Timeline & Replay
  # ============================================================================

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("timeline_select", %{"execution_id" => id}, socket) do
    {:noreply,
     socket
     |> load_execution(id)
     |> push_patch(to: ~p"/prompt-ide?execution_id=#{id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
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
        content: get_default_prompt_template(),
        name: "Welcome to Prompt IDE",
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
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
      last_heartbeat: nil,
      prompt_templates: get_prompt_templates(),
      # K2: LLM Runtime Integration - Backend powered by Gateway
      llm_runtime: :auto,
      llm_models: get_initial_models(),
      llm_health: get_initial_health_status(),
      streaming_active: false,
      fallback_banner: nil,
      selected_model: nil
    })
  end

  defp get_default_prompt_template do
    """
    # Welcome to Prismatic Prompt IDE 🚀

    This is an interactive prompt engineering environment with real LLM execution.

    ## Quick Start

    1. **Edit this prompt** - Modify the text below
    2. **Analyze Plan** - Preview execution steps (dry-run)
    3. **Execute** - Run with real LLM (OpenAI, Anthropic, Ollama, or LMStudio)

    ## Example Prompts

    Try one of these:

    ### Code Review
    Review this Elixir code for best practices and suggest improvements:

    ```elixir
    @spec calculate_total(term()) :: term()
    def calculate_total(items) do
      Enum.reduce(items, 0, fn item, acc -> acc + item.price end)
    end
    ```

    ### Data Analysis
    Analyze this dataset and provide insights:
    - Total users: 10,245
    - Active users: 8,721 (85%)
    - Churn rate: 2.3%

    ### Creative Writing
    Write a technical blog post introduction about Elixir hot code swapping.

    ---

    **Replace this template with your own prompt and click Execute!**
    """
  end

  defp get_prompt_templates do
    [
      %{
        name: "Code Review",
        description: "Review code for best practices",
        content: """
        Please review the following code and provide feedback on:
        - Code quality and readability
        - Performance considerations
        - Security issues
        - Best practices
        - Suggestions for improvement

        ```elixir
        # Paste your code here
        ```
        """
      },
      %{
        name: "Bug Analysis",
        description: "Analyze and debug code issues",
        content: """
        I'm experiencing an issue with my code:

        **Problem**: [Describe the issue]

        **Expected behavior**: [What should happen]

        **Actual behavior**: [What actually happens]

        **Code**:
        ```elixir
        # Paste relevant code
        ```

        **Error message** (if any):
        ```
        # Paste error
        ```

        Please help identify the root cause and suggest a fix.
        """
      },
      %{
        name: "Documentation",
        description: "Generate documentation",
        content: """
        Generate comprehensive documentation for this module:

        ```elixir
        # Paste your module code
        ```

        Include:
        - @moduledoc with overview
        - @doc for all public functions
        - Usage examples
        - Edge cases to consider
        """
      },
      %{
        name: "Test Generation",
        description: "Create test cases",
        content: """
        Generate comprehensive ExUnit tests for this function:

        ```elixir
        # Paste function to test
        ```

        Include tests for:
        - Happy path scenarios
        - Edge cases
        - Error handling
        - Boundary conditions
        - Property-based tests (if applicable)
        """
      },
      %{
        name: "Refactoring",
        description: "Suggest code improvements",
        content: """
        Suggest refactoring improvements for this code:

        ```elixir
        # Paste code to refactor
        ```

        Focus on:
        - Reducing complexity
        - Improving readability
        - Better naming
        - Extracting reusable functions
        - Pattern matching opportunities
        """
      }
    ]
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
    # Build dry-run request for execution planning
    request = build_execution_request(prompt, context_attachments, dry_run: true)

    # Call Orchestrator for plan analysis
    case Orchestrator.chat_request(request, priority: :normal) do
      {:ok, %{plan: plan}} -> {:ok, plan}
      {:ok, response} -> {:ok, %{steps: parse_steps(response), estimated_duration: 5000}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp start_execution(prompt, context_attachments) do
    # Build real execution request
    request = build_execution_request(prompt, context_attachments, dry_run: false)

    # Execute via Orchestrator
    case Orchestrator.chat_request(request, priority: :normal) do
      {:ok, response} ->
        execution_id = generate_execution_id()

        # Store execution for tracking
        execution = %{
          id: execution_id,
          prompt_id: prompt.id,
          status: :running,
          progress: 0,
          started_at: DateTime.truncate(DateTime.utc_now(), :second),
          response: response
        }

        # Persist execution (you may want to save to database)
        {:ok, execution}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp cancel_execution(execution_id) do
    # In production, would call Orchestrator to cancel
    # For now, just mark as cancelled
    Logger.info("Cancelling execution: #{execution_id}")
    :ok
  end

  defp load_execution(socket, execution_id) do
    # Load from database or cache
    # For now, return mock data
    execution = %{
      id: execution_id,
      status: :completed,
      progress: 100,
      response: "Execution completed"
    }

    assign(socket, :execution, execution)
  end

  defp fetch_context_attachment(type, id) do
    # Fetch from appropriate source based on type
    case type do
      "code" -> fetch_code_attachment(id)
      "state" -> fetch_state_attachment(id)
      "metrics" -> fetch_metrics_attachment(id)
      _ -> %{id: id, type: type, name: "Unknown #{type}"}
    end
  end

  defp fetch_code_attachment(id) do
    # Fetch code from repository or file system
    %{id: id, type: "code", name: "Code snippet", content: "# Sample code"}
  end

  defp fetch_state_attachment(id) do
    # Fetch state from system
    %{id: id, type: "state", name: "System state", content: %{}}
  end

  defp fetch_metrics_attachment(id) do
    # Fetch metrics
    %{id: id, type: "metrics", name: "Performance metrics", content: %{}}
  end

  defp build_execution_request(prompt, context_attachments, opts) do
    # Get default agent for prompt execution
    agent = get_or_create_prompt_agent()

    # Build messages from prompt and context
    messages = [
      %{role: "system", content: "You are a helpful AI assistant executing user prompts."},
      %{role: "user", content: build_prompt_content(prompt, context_attachments)}
    ]

    %{
      messages: messages,
      agent: agent,
      conversation_id: "prompt_ide_#{prompt.id}",
      track_cost: true,
      update_memory: false,
      dry_run: Keyword.get(opts, :dry_run, false)
    }
  end

  defp build_prompt_content(prompt, context_attachments) do
    content = prompt.content

    # Append context attachments
    if Enum.any?(context_attachments) do
      contexts =
        Enum.map_join(context_attachments, "\n\n", fn attachment ->
          "Context (#{attachment.type}): #{attachment.name}\n#{inspect(attachment.content)}"
        end)

      "#{content}\n\n--- Context ---\n#{contexts}"
    else
      content
    end
  end

  defp get_or_create_prompt_agent do
    # Get default prompt execution agent
    # In production, this would fetch from database
    %{
      id: "prompt_agent_default",
      provider: :openai,
      model: "gpt-4",
      settings: %{
        "temperature" => 0.7,
        "max_tokens" => 2000
      }
    }
  end

  defp parse_steps(_response) do
    # Parse execution steps from response
    # For now, return simple steps
    [
      %{step: 1, description: "Analyze prompt", status: :pending},
      %{step: 2, description: "Execute request", status: :pending},
      %{step: 3, description: "Format response", status: :pending}
    ]
  end

  defp generate_execution_id do
    "exec_" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: reason |> to_string() |> String.replace("_", " ")

  defp format_error({:error, reason}), do: format_error(reason)

  defp format_error(reason) do
    case inspect(reason) do
      msg when byte_size(msg) > 100 -> String.slice(msg, 0..97) <> "..."
      msg -> msg
    end
  end

  defp maybe_auto_save(socket) do
    # Auto-save prompt every N seconds
    # Use debouncing to prevent excessive saves
    socket
  end

  # K2: LLM Gateway Integration Helpers

  defp get_initial_models do
    # Attempt to get models for auto-selected runtime
    # Fall back to empty list if Gateway not ready
    case Gateway.get_models(:auto) do
      {:ok, models} -> models
      {:error, _reason} -> []
    end
  rescue
    _error ->
      # Gateway may not be started yet during initial mount
      []
  end

  # Attempt to get health status from Gateway
  # Fall back to unknown status if Gateway not ready
  defp get_initial_health_status do
    Gateway.get_all_health_status()
  rescue
    _error ->
      # Gateway may not be started yet during initial mount
      %{ollama: :unknown, llamacpp: :unknown, lmstudio: :unknown}
  end

  # K1: UI Helper Functions for Template
  # Helper functions removed - template uses inline case statements for simplicity
end
