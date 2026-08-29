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

  ## Result Caching

  Agent results are cached in ETS for performance optimization and recovery.
  Cache entries expire after 1 hour by default.
  """

  require Logger

  @result_cache_table :investigation_result_cache
  @cache_ttl_ms :timer.hours(1)

  @type error_type :: :validation | :storage | :agent | :mcp | :system
  @type error_severity :: :low | :medium | :high | :critical
  @type recovery_strategy :: :retry | :fallback | :skip | :fail_fast

  @doc """
  Initialize the result cache ETS table.
  Called automatically by application startup.
  """
  @spec init_result_cache() :: term()
  def init_result_cache do
    # `:ets.whereis/1` returns the atom `:undefined` for a missing table, and
    # `:undefined` is TRUTHY, so `unless :ets.whereis(t)` never fired and the table
    # was never created. Compare against :undefined explicitly.
    if :ets.whereis(@result_cache_table) == :undefined do
      try do
        :ets.new(@result_cache_table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true
        ])
      rescue
        # Lost a create race with a concurrent caller. The table exists,
        # which is all this function promises.
        ArgumentError -> :ok
      end
    end

    :ok
  end

  @doc """
  Store agent result in cache with current timestamp.

  ## Examples

      iex> ErrorHandler.set_cached_result({run_id, agent_id}, result)
      :ok
  """
  @spec set_cached_result({String.t(), String.t()}, term()) :: :ok
  def set_cached_result(cache_key, result) do
    init_result_cache()
    timestamp = System.system_time(:millisecond)
    :ets.insert(@result_cache_table, {cache_key, {result, timestamp}})
    :ok
  end

  @doc """
  Clear expired entries from cache.
  Should be called periodically by a cleanup process.
  """
  @spec clear_expired_cache() :: :ok
  def clear_expired_cache do
    init_result_cache()
    current_time = System.system_time(:millisecond)

    expired_keys =
      :ets.foldl(
        fn {key, {_result, timestamp}}, acc ->
          if current_time - timestamp >= @cache_ttl_ms do
            [key | acc]
          else
            acc
          end
        end,
        [],
        @result_cache_table
      )

    Enum.each(expired_keys, &:ets.delete(@result_cache_table, &1))
    Logger.debug("Cleared #{length(expired_keys)} expired cache entries")
    :ok
  end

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

  @spec handle_error(term(), term(), term()) :: term()
  def handle_error(:validation, error, context) do
    log_error(:validation, :high, error, context)
    {:fail_fast, format_validation_error(error)}
  end

  @spec handle_error(term(), term(), term()) :: term()
  def handle_error(:storage, error, context) do
    log_error(:storage, :high, error, context)

    case retryable?(error) do
      true -> {:retry, :exponential_backoff}
      false -> {:fail_fast, "Storage error: #{inspect(error)}"}
    end
  end

  @spec handle_error(term(), term(), term()) :: term()
  def handle_error(:agent, error, context) do
    log_error(:agent, :medium, error, context)

    cond do
      timeout?(error) -> {:retry, :linear_backoff}
      crash?(error) -> {:skip, "Agent unavailable"}
      true -> {:fallback, get_cached_result(context)}
    end
  end

  @spec handle_error(term(), term(), term()) :: term()
  def handle_error(:mcp, error, context) do
    log_error(:mcp, :high, error, context)
    {:retry, :exponential_backoff}
  end

  @spec handle_error(term(), term(), term()) :: term()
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
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    case severity do
      :critical -> Logger.error("CRITICAL: #{inspect(error)}", metadata)
      :high -> Logger.error("ERROR: #{inspect(error)}", metadata)
      :medium -> Logger.warning("WARNING: #{inspect(error)}", metadata)
      :low -> Logger.info("INFO: #{inspect(error)}", metadata)
    end
  end

  @doc """
  Format error for human-readable display.

  Used by RunCoordinator when failing runs.

  ## Examples

      iex> ErrorHandler.format_error({:timeout, :mcp_blackboard})
      "Timeout: mcp_blackboard"

      iex> ErrorHandler.format_error("Agent crashed")
      "Agent crashed"
  """
  @spec format_error(term()) :: String.t()
  def format_error(error) when is_binary(error), do: error

  def format_error({:timeout, component}) do
    "Timeout: #{component}"
  end

  def format_error({:error, reason}) when is_binary(reason) do
    "Error: #{reason}"
  end

  def format_error({:error, reason}) do
    "Error: #{inspect(reason)}"
  end

  def format_error({type, details}) when is_atom(type) do
    "#{type |> to_string() |> String.capitalize()}: #{inspect(details)}"
  end

  def format_error(error) do
    inspect(error)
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

  defp get_cached_result(%{run_id: run_id, agent_id: agent_id}) do
    init_result_cache()
    cache_key = {run_id, agent_id}

    case :ets.lookup(@result_cache_table, cache_key) do
      [{^cache_key, {result, timestamp}}] ->
        if System.system_time(:millisecond) - timestamp < @cache_ttl_ms do
          Logger.info("Cache hit for agent #{agent_id} in run #{run_id}")
          {:ok, result}
        else
          Logger.debug("Cache expired for agent #{agent_id}")
          :ets.delete(@result_cache_table, cache_key)
          nil
        end

      [] ->
        Logger.debug("Cache miss for agent #{agent_id}")
        nil
    end
  end

  defp get_cached_result(_), do: nil
end
