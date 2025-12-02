defmodule PrismaticWeb.Helpers.MCPExecution do
  @moduledoc """
  Helper module for seamless UI to MCP tool integration.

  Provides standardized execution, error handling, and response processing
  for all Society Due-Diligence MCP tools from Phoenix LiveView components.

  ## Features

  - Standardized MCP tool execution with error handling
  - UI-friendly result transformation and error messages
  - Logging and telemetry integration for monitoring
  - Async execution support for responsive UI
  - Result caching for performance optimization

  ## Usage

      # Execute society tool
      case MCPExecution.execute_society_tool("society.create", params) do
        {:ok, result} -> handle_success(socket, result)
        {:error, reason} -> handle_error(socket, reason)
      end

      # Execute investigation tool
      {:ok, investigation} = MCPExecution.execute_investigation_tool("investigation.create", params)

      # Handle results in LiveView
      socket = MCPExecution.handle_mcp_result(result, socket,
        success_message: "Society created successfully",
        error_prefix: "Failed to create society"
      )
  """

  alias Phoenix.LiveView.Socket
  alias Prismatic.MCP.Exec

  require Logger

  @type mcp_result :: {:ok, map()} | {:error, term()}
  @type tool_category :: :society | :investigation
  @type execution_options :: [
          timeout: timeout(),
          async: boolean(),
          cache_ttl: non_neg_integer()
        ]

  # Default execution options
  @default_options [
    # 30 second timeout
    timeout: 30_000,
    # Synchronous by default
    async: false,
    # 5 minute cache TTL
    cache_ttl: 300
  ]

  ## Society Tools Execution

  @doc """
  Execute a society-related MCP tool with standardized error handling.

  ## Examples

      # Create society
      {:ok, result} = execute_society_tool("society.create", %{
        case_id: "case-123",
        name: "OSINT Alpha Team",
        type: "osint"
      })

      # Get society status
      {:ok, status} = execute_society_tool("society.status", %{
        society_id: "society-456"
      })
  """
  @spec execute_society_tool(String.t(), map(), execution_options()) :: mcp_result()
  def execute_society_tool(tool_name, params, options \\ []) do
    options = Keyword.merge(@default_options, options)

    Logger.info("Executing society tool: #{tool_name}",
      tool: tool_name,
      params: redact_sensitive_params(params),
      timeout: Map.get(options, :timeout)
    )

    # Add telemetry for monitoring
    :telemetry.execute(
      [:prismatic_web, :mcp_execution, :start],
      %{system_time: System.system_time()},
      %{tool: tool_name, category: :society}
    )

    start_time = System.monotonic_time()

    result =
      if Map.get(options, :async) do
        execute_async(tool_name, params, options)
      else
        execute_sync(tool_name, params, options)
      end

    duration = System.monotonic_time() - start_time

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_web, :mcp_execution, :stop],
      %{duration: duration},
      %{tool: tool_name, category: :society, success: match?({:ok, _}, result)}
    )

    case result do
      {:ok, data} ->
        Logger.info("Society tool executed successfully: #{tool_name}",
          tool: tool_name,
          duration_ms: System.convert_time_unit(duration, :native, :millisecond)
        )

        {:ok, transform_society_result(tool_name, data)}

      {:error, reason} ->
        Logger.error("Society tool execution failed: #{tool_name}",
          tool: tool_name,
          error: inspect(reason),
          duration_ms: System.convert_time_unit(duration, :native, :millisecond)
        )

        {:error, format_error_message(tool_name, reason)}
    end
  end

  ## Investigation Tools Execution

  @doc """
  Execute an investigation-related MCP tool with standardized error handling.

  ## Examples

      # Create investigation
      {:ok, result} = execute_investigation_tool("investigation.create", %{
        subject: "ACME Corp",
        scope: "Financial compliance check"
      })

      # Generate investigation plan
      {:ok, plan} = execute_investigation_tool("investigation.plan", %{
        society_id: "society-789"
      })
  """
  @spec execute_investigation_tool(String.t(), map(), execution_options()) :: mcp_result()
  def execute_investigation_tool(tool_name, params, options \\ []) do
    options = Keyword.merge(@default_options, options)

    Logger.info("Executing investigation tool: #{tool_name}",
      tool: tool_name,
      params: redact_sensitive_params(params),
      timeout: Map.get(options, :timeout)
    )

    # Add telemetry
    :telemetry.execute(
      [:prismatic_web, :mcp_execution, :start],
      %{system_time: System.system_time()},
      %{tool: tool_name, category: :investigation}
    )

    start_time = System.monotonic_time()

    result =
      if Map.get(options, :async) do
        execute_async(tool_name, params, options)
      else
        execute_sync(tool_name, params, options)
      end

    duration = System.monotonic_time() - start_time

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_web, :mcp_execution, :stop],
      %{duration: duration},
      %{tool: tool_name, category: :investigation, success: match?({:ok, _}, result)}
    )

    case result do
      {:ok, data} ->
        Logger.info("Investigation tool executed successfully: #{tool_name}",
          tool: tool_name,
          duration_ms: System.convert_time_unit(duration, :native, :millisecond)
        )

        {:ok, transform_investigation_result(tool_name, data)}

      {:error, reason} ->
        Logger.error("Investigation tool execution failed: #{tool_name}",
          tool: tool_name,
          error: inspect(reason),
          duration_ms: System.convert_time_unit(duration, :native, :millisecond)
        )

        {:error, format_error_message(tool_name, reason)}
    end
  end

  ## LiveView Integration Helpers

  @doc """
  Handle MCP tool result in LiveView context with automatic flash messages and assigns.

  ## Examples

      # Simple success/error handling
      socket = handle_mcp_result(result, socket,
        success_message: "Operation completed successfully",
        error_prefix: "Operation failed"
      )

      # With custom assigns
      socket = handle_mcp_result(result, socket,
        success_message: "Society created",
        error_prefix: "Society creation failed",
        success_assigns: %{show_modal: false, society: result},
        error_assigns: %{form_errors: true}
      )
  """
  @spec handle_mcp_result(mcp_result(), Socket.t(), keyword()) :: Socket.t()
  def handle_mcp_result(result, socket, options \\ []) do
    case result do
      {:ok, data} ->
        socket =
          if message = Map.get(options, :success_message) do
            Phoenix.LiveView.put_flash(socket, :info, message)
          else
            socket
          end

        socket =
          if assigns = Map.get(options, :success_assigns) do
            Enum.reduce(assigns, socket, fn {key, value}, acc ->
              Phoenix.Component.assign(acc, key, value)
            end)
          else
            socket
          end

        Phoenix.Component.assign(socket, :mcp_result, data)

      {:error, reason} ->
        error_message =
          case Map.get(options, :error_prefix) do
            nil -> "Operation failed: #{reason}"
            prefix -> "#{prefix}: #{reason}"
          end

        socket = Phoenix.LiveView.put_flash(socket, :error, error_message)

        socket =
          if assigns = Map.get(options, :error_assigns) do
            Enum.reduce(assigns, socket, fn {key, value}, acc ->
              Phoenix.Component.assign(acc, key, value)
            end)
          else
            socket
          end

        Phoenix.Component.assign(socket, :mcp_error, reason)
    end
  end

  ## Async Execution Support

  @doc """
  Execute MCP tool asynchronously and send result to calling process.

  Useful for long-running operations where UI should remain responsive.
  """
  @spec execute_async(String.t(), map(), execution_options()) :: {:ok, :async} | {:error, term()}
  def execute_async(tool_name, params, options) do
    caller = self()

    Task.start(fn ->
      result = execute_sync(tool_name, params, options)
      send(caller, {:mcp_result, tool_name, result})
    end)

    {:ok, :async}
  end

  ## Tool-Specific Result Transformers

  # Transform society tool results for UI consumption
  defp transform_society_result("society.create", data) do
    %{
      society_id: Map.get(data, "society_id"),
      case_id: Map.get(data, "case_id"),
      room_url: Map.get(data, "room_url"),
      status: Map.get(data, "status"),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      ui_message: "Society created successfully with ID: #{Map.get(data, "society_id")}"
    }
  end

  defp transform_society_result("society.status", data) do
    %{
      society_id: Map.get(data, "society_id"),
      name: Map.get(data, "name"),
      status: Map.get(data, "status"),
      agents: Map.get(data, "agents") || [],
      metrics: Map.get(data, "metrics") || %{},
      health: Map.get(data, "health"),
      last_updated: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp transform_society_result("society.agents.list", data) do
    %{
      agents: Map.get(data, "agents") || [],
      total_count: length(Map.get(data, "agents") || []),
      last_updated: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp transform_society_result("society.agents.add", data) do
    %{
      success: Map.get(data, "success"),
      agent_id: Map.get(data, "agent_id"),
      message: Map.get(data, "message"),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp transform_society_result("society.agents.remove", data) do
    %{
      success: Map.get(data, "success"),
      message: Map.get(data, "message"),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp transform_society_result(_tool_name, data), do: data

  # Transform investigation tool results for UI consumption
  defp transform_investigation_result("investigation.create", data) do
    %{
      case_id: Map.get(data, "case_id"),
      society_id: Map.get(data, "society_id"),
      room_url: Map.get(data, "room_url"),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      status: :active,
      ui_message: "Investigation created with case ID: #{Map.get(data, "case_id")}"
    }
  end

  defp transform_investigation_result("investigation.plan", data) do
    %{
      ir_version: Map.get(data, "ir_version"),
      plan: Map.get(data, "plan"),
      steps: Map.get(data, "steps") || [],
      validation: Map.get(data, "validation") || %{},
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp transform_investigation_result("investigation.step", data) do
    %{
      step_id: Map.get(data, "step_id"),
      status: Map.get(data, "status"),
      result: Map.get(data, "result") || %{},
      findings: Map.get(data, "findings") || [],
      next_steps: Map.get(data, "next_steps") || [],
      executed_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp transform_investigation_result("investigation.autorun", data) do
    %{
      run_id: Map.get(data, "run_id"),
      status: Map.get(data, "status"),
      progress: Map.get(data, "progress") || %{},
      estimated_completion: Map.get(data, "estimated_completion"),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp transform_investigation_result("investigation.snapshot", data) do
    %{
      snapshot_id: Map.get(data, "snapshot_id"),
      hash: Map.get(data, "hash"),
      timestamp: Map.get(data, "timestamp"),
      components: Map.get(data, "components") || %{},
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp transform_investigation_result(_tool_name, data), do: data

  ## Private Helpers

  # Execute MCP tool synchronously
  defp execute_sync(tool_name, params, options) do
    timeout = Map.get(options, :timeout)

    try do
      # Use Task.await for timeout control
      task =
        Task.async(fn ->
          Exec.execute(tool_name, params)
        end)

      Task.await(task, timeout)
    rescue
      e ->
        {:error, "Tool execution error: #{Exception.message(e)}"}
    catch
      :exit, {:timeout, _} ->
        {:error, "Tool execution timed out after #{timeout}ms"}

      :exit, reason ->
        {:error, "Tool execution failed: #{inspect(reason)}"}
    end
  end

  # Format user-friendly error messages
  defp format_error_message(_tool_name, reason) when is_binary(reason), do: reason
  defp format_error_message(_tool_name, :timeout), do: "Operation timed out. Please try again."
  defp format_error_message(_tool_name, :not_found), do: "Requested resource not found."
  defp format_error_message(_tool_name, :unauthorized), do: "Not authorized to perform this operation."
  defp format_error_message(_tool_name, reason), do: "Unexpected error: #{inspect(reason)}"

  # Redact sensitive parameters for logging
  defp redact_sensitive_params(params) do
    sensitive_keys = [:password, :api_key, :secret, :token, :credentials]

    Enum.reduce(sensitive_keys, params, fn key, acc ->
      if Map.has_key?(acc, key) do
        Map.put(acc, key, "[REDACTED]")
      else
        acc
      end
    end)
  end
end
