defmodule PrismaticWeb.Admin.LlmPvmReplLive do
  @moduledoc """
  LLM-PVM REPL (Read-Eval-Print-Loop) interface for testing and learning PVM bytecode compilation.

  Provides an interactive environment for:
  - Real-time PVM bytecode compilation
  - Token savings visualization
  - Macro expansion demonstration
  - Example workflow exploration
  - IR JSON generation and preview
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Blackboard
  alias Prismatic.LlmPvm.Compiler
  alias Prismatic.LlmPvm.Examples
  alias Prismatic.LlmPvm.MacroRegistry
  alias Prismatic.MCP.Executor

  require Logger

  # LiveView Lifecycle

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Subscribe to real-time logs (if needed in future)
    if connected?(socket) do
      Prismatic.PubSub.subscribe("llm_pvm_logs")

      # Register with MCP for agent coordination
      register_with_mcp(socket)
    end

    socket =
      socket
      |> assign_initial_state()
      |> load_examples()
      |> load_macros()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    example_id = params["example"]

    socket =
      if example_id do
        load_example(socket, example_id)
      else
        socket
      end

    {:noreply, socket}
  end

  # Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("compile", %{"code" => code}, socket) do
    Logger.info("LLM-PVM REPL: Compiling code (#{String.length(code)} chars)")

    # Generate compilation ID for tracking
    compilation_id = "llm_pvm:compilation:#{System.unique_integer([:positive])}"

    # Post compilation start event to Blackboard (Mycelium integration)
    Blackboard.post_frame(%{
      id: "#{compilation_id}:start",
      type: "llm_pvm_compilation_started",
      source: "llm_pvm_repl_live",
      content: %{
        compilation_id: compilation_id,
        code: code,
        code_length: String.length(code),
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        user_session: Map.get(socket.assigns, :user_id, "anonymous")
      }
    })

    # Set loading state
    socket =
      socket
      |> assign(:compiling, true)
      |> assign(:compilation_error, nil)
      |> assign(:current_compilation_id, compilation_id)

    # Compile asynchronously to avoid blocking
    fn -> Compiler.compile(code) end
    |> Task.async()
    |> then(fn task ->
      # 35s timeout
      case Task.await(task, 35_000) do
        result when is_map(result) ->
          # Post compilation complete event to Blackboard
          Blackboard.post_frame(%{
            id: "#{compilation_id}:complete",
            type: "llm_pvm_compilation_completed",
            source: "llm_pvm_repl_live",
            content: %{
              compilation_id: compilation_id,
              success: result.success,
              compilation_time_ms: result.compilation_time_ms,
              token_savings: result.token_savings,
              macro_count: length(result.macro_expansions),
              timestamp: DateTime.truncate(DateTime.utc_now(), :second)
            }
          })

          handle_compilation_result(socket, result, code)

        error ->
          Logger.error("LLM-PVM compilation error: #{inspect(error)}")

          # Post compilation error event to Blackboard
          Blackboard.post_frame(%{
            id: "#{compilation_id}:error",
            type: "llm_pvm_compilation_error",
            source: "llm_pvm_repl_live",
            content: %{
              compilation_id: compilation_id,
              error: inspect(error),
              timestamp: DateTime.truncate(DateTime.utc_now(), :second)
            }
          })

          socket
          |> assign(:compiling, false)
          |> assign(:compilation_error, "Unexpected compilation error")
      end
    end)
    |> then(&{:noreply, &1})
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("load_example", %{"example_id" => example_id}, socket) do
    socket = load_example(socket, example_id)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_editor", _params, socket) do
    socket =
      socket
      |> assign(:editor_content, "")
      |> assign(:compilation_result, nil)
      |> assign(:compilation_error, nil)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate_macros", %{"code" => code}, socket) do
    case MacroRegistry.validate_macro_usage(code) do
      {:ok, valid_macros} ->
        socket = assign(socket, :macro_validation, %{valid: true, macros: valid_macros, errors: []})
        {:noreply, socket}

      {:error, unknown_macros} ->
        socket = assign(socket, :macro_validation, %{valid: false, macros: [], errors: unknown_macros})
        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("get_macro_suggestions", %{"partial" => partial}, socket) do
    suggestions = MacroRegistry.get_suggestions(partial)
    socket = assign(socket, :macro_suggestions, suggestions)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_result", %{"format" => format}, socket) do
    case Map.get(socket.assigns, :compilation_result) do
      %{success: true, ir_json: ir_json} when not is_nil(ir_json) ->
        handle_export(socket, ir_json, format)

      _ ->
        socket = put_flash(socket, :error, "No successful compilation result to export")
        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_logs", _params, socket) do
    socket = assign(socket, :show_logs, not socket.assigns.show_logs)
    {:noreply, socket}
  end

  # MCP Tool Integration Event Handlers

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_mcp_mode", _params, socket) do
    new_mode = not socket.assigns.mcp_mode

    socket =
      socket
      |> assign(:mcp_mode, new_mode)
      |> assign(:tool_result, nil)
      |> assign(:compilation_error, nil)

    # Auto-estimate tokens when entering MCP mode
    socket =
      if new_mode and String.trim(socket.assigns.editor_content) != "" do
        estimate_tokens(socket, socket.assigns.editor_content)
      else
        socket
      end

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_tool", %{"tool" => tool_id}, socket) do
    socket = assign(socket, :selected_tool, tool_id)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("execute_mcp_tool", %{"code" => code}, socket) do
    tool_id = socket.assigns.selected_tool

    Logger.info("LLM-PVM REPL: Executing MCP tool #{tool_id} (#{String.length(code)} chars)")

    socket =
      socket
      |> assign(:compiling, true)
      |> assign(:compilation_error, nil)
      |> assign(:tool_result, nil)

    # Execute the MCP tool
    task = Task.async(fn -> execute_mcp_tool_async(tool_id, code) end)

    case Task.await(task, 30_000) do
      {:ok, result} ->
        socket =
          socket
          |> assign(:compiling, false)
          |> assign(:tool_result, result)
          |> assign(:compilation_error, nil)

        # Auto-update token estimate for certain tools
        socket =
          if tool_id == "pvm.tokenize" and result.estimated_tokens do
            assign(socket, :token_estimate, result)
          else
            socket
          end

        {:noreply, socket}

      {:error, error} ->
        socket =
          socket
          |> assign(:compiling, false)
          |> assign(:compilation_error, format_mcp_error(error))
          |> assign(:tool_result, nil)

        {:noreply, socket}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("estimate_tokens", %{"code" => code}, socket) do
    socket = estimate_tokens(socket, code)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("get_live_suggestions", %{"partial" => partial}, socket) do
    if String.length(partial) >= 2 do
      task =
        Task.async(fn ->
          case Executor.execute("pvm.macro_suggestions", %{"partial" => partial}, source: :http) do
            {:ok, %{data: result}} -> Map.get(result, :suggestions, [])
            {:error, _} -> []
          end
        end)

      suggestions =
        case Task.await(task, 5_000) do
          suggestions when is_list(suggestions) -> suggestions
          _ -> []
        end

      socket = assign(socket, :macro_suggestions, suggestions)
      {:noreply, socket}
    else
      socket = assign(socket, :macro_suggestions, [])
      {:noreply, socket}
    end
  end

  # Private Functions

  defp assign_initial_state(socket) do
    socket
    |> assign(:page_title, "LLM-PVM REPL")
    |> assign(:editor_content, get_default_code())
    |> assign(:compilation_result, nil)
    |> assign(:compilation_error, nil)
    |> assign(:compiling, false)
    |> assign(:examples, [])
    |> assign(:selected_example, nil)
    |> assign(:macros, [])
    |> assign(:macro_validation, %{valid: true, macros: [], errors: []})
    |> assign(:macro_suggestions, [])
    |> assign(:show_logs, false)
    |> assign(:logs, [])
    # MCP Tool Integration
    |> assign(:mcp_mode, false)
    |> assign(:selected_tool, "pvm.compile")
    |> assign(:tool_result, nil)
    |> assign(:token_estimate, nil)
    |> assign(:available_tools, get_available_pvm_tools())
    |> assign(:show_token_panel, true)
    |> assign(:show_macro_suggestions, true)
  end

  defp load_examples(socket) do
    examples = Examples.get_all_examples()
    assign(socket, :examples, examples)
  end

  defp load_macros(socket) do
    macros = MacroRegistry.get_all_macros()
    assign(socket, :macros, macros)
  end

  defp load_example(socket, example_id) do
    case Examples.get_example(example_id) do
      %{code: code} = example ->
        socket
        |> assign(:editor_content, String.trim(code))
        |> assign(:selected_example, example)
        |> assign(:compilation_result, nil)
        |> assign(:compilation_error, nil)

      nil ->
        put_flash(socket, :error, "Example not found: #{example_id}")
    end
  end

  defp handle_compilation_result(socket, result, original_code) do
    Logger.info("LLM-PVM compilation completed: success=#{result.success}")

    socket =
      socket
      |> assign(:compiling, false)
      |> assign(:compilation_result, result)
      |> assign(:editor_content, original_code)

    # Add log entry
    log_entry = %{
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      type: if(result.success, do: :success, else: :error),
      message: format_compilation_message(result),
      code_length: String.length(original_code)
    }

    # Keep last 50 logs
    logs = Enum.take([log_entry | socket.assigns.logs], 50)

    assign(socket, :logs, logs)
  end

  defp handle_export(socket, ir_json, format) do
    case_result =
      case format do
        "json" ->
          content = Jason.encode!(ir_json, pretty: true)
          filename = "llm_pvm_output_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json"

          socket
          |> push_event("download", %{content: content, filename: filename, type: "application/json"})
          |> put_flash(:info, "IR JSON exported successfully")

        "yaml" ->
          # Note: Would need YamlElixir dependency for full YAML support
          content = Jason.encode!(ir_json, pretty: true)
          filename = "llm_pvm_output_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.yaml"

          socket
          |> push_event("download", %{content: content, filename: filename, type: "text/yaml"})
          |> put_flash(:info, "IR YAML exported successfully")

        _ ->
          put_flash(socket, :error, "Unsupported export format: #{format}")
      end

    then(case_result, &{:noreply, &1})
  end

  defp format_compilation_message(result) do
    case result do
      %{success: true, compilation_time_ms: time, token_savings: %{percentage: savings}} ->
        "Compilation successful (#{time}ms) - #{Float.round(savings, 1)}% token savings"

      %{success: true, compilation_time_ms: time} ->
        "Compilation successful (#{time}ms)"

      %{success: false, errors: [error | _]} ->
        "Compilation failed: #{error}"

      %{success: false} ->
        "Compilation failed: Unknown error"
    end
  end

  defp get_default_code do
    """
    HYGIENE_CHECK → COMPILE → VALIDATE → REPORT
    """
  end

  defp format_token_savings(nil), do: "N/A"

  defp format_token_savings(%{original: orig, compressed: comp, percentage: pct}) do
    "#{orig} → #{comp} tokens (#{Float.round(pct, 1)}% savings)"
  end

  defp format_compilation_time(time_ms) when is_integer(time_ms) do
    cond do
      time_ms < 1000 -> "#{time_ms}ms"
      time_ms < 60_000 -> "#{Float.round(time_ms / 1000, 1)}s"
      true -> "#{Float.round(time_ms / 60_000, 1)}m"
    end
  end

  defp format_compilation_time(_), do: "N/A"

  defp result_panel_class(%{success: true}), do: "border-green-200 bg-green-50 border-green-500/20 bg-green-500/10"
  defp result_panel_class(%{success: false}), do: "border-red-200 bg-red-50 border-red-500/20 bg-red-500/10"
  defp result_panel_class(_), do: "border-white/5 bg-white/[0.03] border-white/5 bg-white/[0.03]"

  defp result_icon(%{success: true}), do: "hero-check-circle text-green-500"
  defp result_icon(%{success: false}), do: "hero-x-circle text-red-500"
  defp result_icon(_), do: "hero-question-mark-circle text-gray-500"

  # MCP Coordination Integration

  defp register_with_mcp(socket) do
    # Register LLM-PVM REPL as an MCP-capable tool
    # Post agent registration to Blackboard
    Blackboard.post_frame(%{
      id: "mcp:llm_pvm_repl:#{System.unique_integer([:positive])}",
      type: "mcp_tool_registered",
      source: "llm_pvm_repl_live",
      content: %{
        tool_name: "llm_pvm_repl",
        tool_type: "compilation_service",
        capabilities: [
          "pvm_bytecode_compilation",
          "token_savings_calculation",
          "macro_expansion",
          "ir_generation"
        ],
        endpoints: [
          %{name: "compile", description: "Compile PVM bytecode to IR JSON"},
          %{name: "validate_macros", description: "Validate macro usage"},
          %{name: "get_suggestions", description: "Get macro suggestions"}
        ],
        status: "ready",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        session_id: socket.id
      }
    })

    Logger.info("LLM-PVM REPL registered with MCP coordination")
  end

  defp get_available_pvm_tools do
    [
      %{id: "pvm.compile", name: "Compile", description: "Compile PVM bytecode to IR JSON", icon: "hero-cog-6-tooth"},
      %{id: "pvm.validate_macros", name: "Validate", description: "Validate macro usage", icon: "hero-check-circle"},
      %{id: "pvm.examples", name: "Examples", description: "Get example workflows", icon: "hero-academic-cap"},
      %{id: "pvm.tokenize", name: "Tokenize", description: "Estimate token count", icon: "hero-calculator"},
      %{id: "pvm.macro_registry", name: "Registry", description: "Get all available macros", icon: "hero-book-open"},
      %{id: "pvm.macro_suggestions", name: "Suggest", description: "Get macro suggestions", icon: "hero-light-bulb"}
    ]
  end

  # MCP Tool Execution Helper Functions

  defp execute_mcp_tool_async(tool_id, code) do
    case Executor.execute(tool_id, %{"code" => code}, source: :http) do
      {:ok, %{data: result}} -> {:ok, result}
      {:error, %{errors: [%{message: msg} | _]}} -> {:error, %{type: "execution_failed", message: msg}}
      {:error, _envelope} -> {:error, %{type: "execution_failed", message: "Unknown error"}}
    end
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.error("MCP tool execution failed: #{inspect(e)}")
      {:error, %{type: "execution_failed", message: Exception.message(e)}}
  end

  defp estimate_tokens(socket, code) do
    case Executor.execute("pvm.tokenize", %{"text" => code}, source: :http) do
      {:ok, %{data: result}} ->
        assign(socket, :token_estimate, result)

      {:error, _envelope} ->
        # Gracefully handle tokenization failure
        socket
    end
  rescue
    _e in [RuntimeError, ArgumentError, ErlangError] ->
      # Graceful fallback - don't crash on tokenization failure
      socket
  end

  defp format_mcp_error(error) when is_map(error) do
    case error do
      %{message: message} -> message
      %{type: type, message: message} -> "#{type}: #{message}"
      %{error: error_msg} -> error_msg
      _ -> "An error occurred during MCP tool execution"
    end
  end

  defp format_mcp_error(error) when is_binary(error) do
    error
  end

  defp format_mcp_error(error) do
    inspect(error)
  end
end
