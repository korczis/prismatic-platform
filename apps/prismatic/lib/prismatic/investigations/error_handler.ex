defmodule Prismatic.Investigations.ErrorHandler do
  @moduledoc """
  Error handling patterns and recovery strategies for epistemic investigations.

  Provides centralized error handling, logging, and recovery mechanisms for
  investigation runs, ensuring graceful degradation and actionable error messages.

  ## Error Categories

  - **Validation Errors** - Invalid input data or schema violations
  - **Storage Errors** - Database or cache failures
  - **Agent Errors** - Agent timeout, crash, or invalid results
  - **MCP Errors** - MCP communication or coordination failures
  - **System Errors** - Resource exhaustion, network issues

  ## Recovery Strategies

  - **Retry with backoff** - Transient failures (network, timeout)
  - **Fallback** - Use cached or default values
  - **Skip** - Continue without failed component
  - **Fail fast** - Stop immediately for critical errors
  """

  require Logger

  @type error_type :: :validation | :storage | :agent | :mcp | :system
  @type error_severity :: :low | :medium | :high | :critical
  @type recovery_strategy :: :retry | :fallback | :skip | :fail_fast

  @doc """
  Handle error with appropriate recovery strategy.

  ## Examples

      iex> ErrorHandler.handle_error(:agent, "timeout", %{run_id: "uuid"})
      {:retry, :exponential_backoff}

      iex> ErrorHandler.handle_error(:validation, "invalid email", %{})
      {:fail_fast, "Invalid input"}
  """
  @spec handle_error(error_type(), term(), map()) :: {:ok, term()} | {:error, term()}
  def handle_error(error_type, error, context \\ %{})

  def handle_error(:validation, error, context) do
    log_error(:validation, :high, error, context)
    {:fail_fast, format_validation_error(error)}
  end

  def handle_error(:storage, error, context) do
    log_error(:storage, :high, error, context)

    case retryable?(error) do
      true -> {:retry, :exponential_backoff}
      false -> {:fail_fast, "Storage error: #{inspect(error)}"}
    end
  end

  def handle_error(:agent, error, context) do
    log_error(:agent, :medium, error, context)

    cond do
      timeout?(error) -> {:retry, :linear_backoff}
      crash?(error) -> {:skip, "Agent unavailable"}
      true -> {:fallback, get_cached_result(context)}
    end
  end

  def handle_error(:mcp, error, context) do
    log_error(:mcp, :high, error, context)
    {:retry, :exponential_backoff}
  end

  def handle_error(:system, error, context) do
    log_error(:system, :critical, error, context)
    {:fail_fast, "System error: #{inspect(error)}"}
  end

  @doc """
  Log error with structured metadata.
  """
  @spec log_error(error_type(), error_severity(), term(), map()) :: :ok
  def log_error(error_type, severity, error, context) do
    metadata =
      Map.merge(context, %{
        error_type: error_type,
        severity: severity,
        timestamp: DateTime.utc_now()
      })

    case severity do
      :critical -> Logger.error("CRITICAL: #{inspect(error)}", metadata)
      :high -> Logger.error("ERROR: #{inspect(error)}", metadata)
      :medium -> Logger.warning("WARNING: #{inspect(error)}", metadata)
      :low -> Logger.info("INFO: #{inspect(error)}", metadata)
    end
  end

  ## Private Helpers

  defp retryable?(error) do
    error_string = inspect(error)
    String.contains?(error_string, ["timeout", "connection", "unavailable"])
  end

  defp timeout?(error) do
    error_string = inspect(error)
    String.contains?(error_string, "timeout")
  end

  defp crash?(error) do
    error_string = inspect(error)
    String.contains?(error_string, ["killed", "noproc", "shutdown"])
  end

  defp format_validation_error(error) when is_binary(error), do: error

  defp format_validation_error(%Ecto.Changeset{} = changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
    |> Enum.map(fn {field, errors} -> "#{field}: #{Enum.join(errors, ", ")}" end)
    |> Enum.join("; ")
  end

  defp format_validation_error(error), do: inspect(error)

  defp get_cached_result(%{run_id: _run_id, agent_id: agent_id}) do
    # TODO(PLAT-002): Implement result caching [priority:medium]
    Logger.info("Attempting to get cached result for agent #{agent_id}")
    nil
  end

  defp get_cached_result(_), do: nil
end
