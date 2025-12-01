defmodule Prismatic.MCP.Audit do
  @moduledoc """
  MCP Audit Logging module with telemetry integration.

  Provides comprehensive audit logging for all MCP operations including:
  - Execution request logging
  - Success/failure tracking
  - Exception logging
  - Telemetry event emission
  - Audit trail persistence

  All audit logs include:
  - Timestamp
  - Execution ID
  - User information (if authenticated)
  - Tool/operation details
  - Result status
  - Error details (if failed)

  ## Telemetry Events

  - `[:prismatic, :mcp, :audit, :exec_request]`
  - `[:prismatic, :mcp, :audit, :exec_success]`
  - `[:prismatic, :mcp, :audit, :exec_error]`
  - `[:prismatic, :mcp, :audit, :exec_exception]`
  """

  require Logger

  @doc """
  Log execution request with caller information.

  ## Examples

      Audit.log_exec_request("exec_abc123", %{
        tool: "blackboard.list",
        args: %{topic: "agents"},
        dry_run: false,
        caller: %{ip: "127.0.0.1", user: "admin"},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })
  """
  @spec log_exec_request(String.t(), map()) :: :ok
  def log_exec_request(execution_id, request_data) do
    Logger.info("MCP exec request",
      execution_id: execution_id,
      tool: request_data.tool,
      dry_run: request_data.dry_run,
      caller: format_caller(request_data.caller)
    )

    emit_telemetry([:audit, :exec_request], %{timestamp: timestamp_ms()}, %{
      execution_id: execution_id,
      tool: request_data.tool,
      dry_run: request_data.dry_run,
      caller: request_data.caller
    })

    # Persist audit log (placeholder - would store in database)
    persist_audit_log(:exec_request, execution_id, request_data)

    :ok
  end

  @doc """
  Log successful execution with result summary.

  ## Examples

      Audit.log_exec_success("exec_abc123", %{
        tool: "blackboard.list",
        result: %{count: 5},
        execution_time_ms: 123.45
      })
  """
  @spec log_exec_success(String.t(), map()) :: :ok
  def log_exec_success(execution_id, result_data) do
    Logger.info("MCP exec success",
      execution_id: execution_id,
      execution_time_ms: Map.get(result_data, :execution_time_ms)
    )

    emit_telemetry([:audit, :exec_success], %{timestamp: timestamp_ms()}, %{
      execution_id: execution_id,
      result_summary: summarize_result(result_data)
    })

    persist_audit_log(:exec_success, execution_id, result_data)

    :ok
  end

  @doc """
  Log execution error with reason.

  ## Examples

      Audit.log_exec_error("exec_abc123", :timeout)
      Audit.log_exec_error("exec_abc123", {:error, "Blackboard unavailable"})
  """
  @spec log_exec_error(String.t(), term()) :: :ok
  def log_exec_error(execution_id, reason) do
    Logger.warning("MCP exec error",
      execution_id: execution_id,
      reason: inspect(reason)
    )

    emit_telemetry([:audit, :exec_error], %{timestamp: timestamp_ms()}, %{
      execution_id: execution_id,
      error_type: classify_error(reason),
      reason: reason
    })

    persist_audit_log(:exec_error, execution_id, %{reason: reason})

    :ok
  end

  @doc """
  Log execution exception with full error details.

  ## Examples

      Audit.log_exec_exception("exec_abc123", %RuntimeError{message: "Something went wrong"})
  """
  @spec log_exec_exception(String.t(), Exception.t()) :: :ok
  def log_exec_exception(execution_id, exception) do
    Logger.error("MCP exec exception",
      execution_id: execution_id,
      exception: Exception.message(exception)
    )

    emit_telemetry([:audit, :exec_exception], %{timestamp: timestamp_ms()}, %{
      execution_id: execution_id,
      exception_type: exception.__struct__,
      exception_message: Exception.message(exception)
    })

    persist_audit_log(:exec_exception, execution_id, %{
      exception: Exception.message(exception),
      type: exception.__struct__
    })

    :ok
  end

  @doc """
  Log authentication attempt.

  ## Examples

      Audit.log_auth_attempt(:success, %{user: "admin", ip: "127.0.0.1"})
      Audit.log_auth_attempt(:failure, %{ip: "192.168.1.1", reason: :invalid_token})
  """
  @spec log_auth_attempt(atom(), map()) :: :ok
  def log_auth_attempt(result, data) do
    case result do
      :success ->
        Logger.info("MCP auth success",
          user: data.user,
          ip: Map.get(data, :ip)
        )

      :failure ->
        Logger.warning("MCP auth failure",
          ip: Map.get(data, :ip),
          reason: Map.get(data, :reason)
        )
    end

    emit_telemetry([:audit, :auth_attempt], %{timestamp: timestamp_ms()}, %{
      result: result,
      data: data
    })

    :ok
  end

  @doc """
  Log rate limit event.

  ## Examples

      Audit.log_rate_limit(%{ip: "192.168.1.1", endpoint: "/mcp/describe", limit_hit: true})
  """
  @spec log_rate_limit(map()) :: :ok
  def log_rate_limit(data) do
    Logger.warning("MCP rate limit",
      ip: Map.get(data, :ip),
      endpoint: Map.get(data, :endpoint),
      limit_hit: Map.get(data, :limit_hit)
    )

    emit_telemetry([:audit, :rate_limit], %{timestamp: timestamp_ms()}, data)

    :ok
  end

  # Private functions

  defp emit_telemetry(event_suffix, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :mcp] ++ event_suffix,
      measurements,
      metadata
    )
  end

  defp format_caller(caller) do
    "#{Map.get(caller, :user, "anonymous")}@#{Map.get(caller, :ip)}"
  end

  defp summarize_result(result_data) do
    # Create concise summary for audit log (avoid logging full data)
    %{
      has_data: Map.has_key?(result_data, :data),
      execution_time_ms: Map.get(result_data, :execution_time_ms)
    }
  end

  defp classify_error(reason) when is_atom(reason), do: reason

  defp classify_error({:error, reason}) when is_atom(reason), do: reason

  defp classify_error({:error, _reason}), do: :error

  defp classify_error(_), do: :unknown_error

  defp persist_audit_log(event_type, execution_id, data) do
    # Placeholder for database persistence
    # In production, would store in audit_logs table with:
    # - timestamp
    # - event_type
    # - execution_id
    # - data (JSONB)
    # - retention period enforcement

    # For now, just ensure ETS table exists for in-memory audit
    ensure_audit_ets()

    :ets.insert(:mcp_audit_log, {
      {event_type, execution_id, DateTime.utc_now() |> DateTime.truncate(:second)},
      data
    })

    :ok
  end

  defp ensure_audit_ets do
    case :ets.whereis(:mcp_audit_log) do
      :undefined ->
        try do
          :ets.new(:mcp_audit_log, [:bag, :public, :named_table])
        catch
          :error, :badarg ->
            # Table already exists
            :ok
        end

      _table ->
        :ok
    end
  end

  defp timestamp_ms do
    System.system_time(:millisecond)
  end
end
