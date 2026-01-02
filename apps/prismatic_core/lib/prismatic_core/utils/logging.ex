defmodule PrismaticCore.Utils.Logging do
  @moduledoc """
  Comprehensive logger wrapper for the Prismatic Platform.
  Provides structured logging with context management and performance measurement.
  """

  require Logger

  @type log_level :: :debug | :info | :warn | :warning | :error

  # Process dictionary key for context
  @context_key :logging_context

  @doc """
  Logs a message at the specified level with metadata.
  """
  @spec log(log_level(), String.t(), map()) :: :ok
  @doc """
  Executes log.

    iex> PrismaticCore.Utils.Logging.log(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Utils.Logging.log(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Utils.Logging.log(arg_3, arg_3, arg_3)
    result
  """
  def log(level, msg, meta \\ %{}) when is_atom(level) and is_binary(msg) do
    context = get_context()
    full_meta = Map.merge(context, meta)
    full_meta = Map.put_new(full_meta, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    do_log(level, msg, full_meta)
    :ok
  end

  defp do_log(:debug, msg, meta), do: Logger.debug(msg, Map.to_list(meta))
  defp do_log(:info, msg, meta), do: Logger.info(msg, Map.to_list(meta))
  defp do_log(:warn, msg, meta), do: Logger.warning(msg, Map.to_list(meta))
  defp do_log(:warning, msg, meta), do: Logger.warning(msg, Map.to_list(meta))
  defp do_log(:error, msg, meta), do: Logger.error(msg, Map.to_list(meta))

  @doc "Logs a warning message with metadata."
  @spec warn(String.t(), map()) :: :ok
  @doc """
  Executes warn.

    iex> PrismaticCore.Utils.Logging.warn(arg_1, arg_1)
    result

    iex> PrismaticCore.Utils.Logging.warn(arg_2, arg_2)
    result

    iex> PrismaticCore.Utils.Logging.warn(arg_3, arg_3)
    result
  """
  def warn(msg, meta \\ %{}), do: log(:warn, msg, meta)

  @doc "Logs an error message with metadata."
  @spec error(String.t(), map()) :: :ok
  @doc """
  Executes error.

    iex> PrismaticCore.Utils.Logging.error(arg_1, arg_1)
    result

    iex> PrismaticCore.Utils.Logging.error(arg_2, arg_2)
    result

    iex> PrismaticCore.Utils.Logging.error(arg_3, arg_3)
    result
  """
  def error(msg, meta \\ %{}), do: log(:error, msg, meta)

  @doc "Logs an info message with metadata."
  @spec info(String.t(), map()) :: :ok
  @doc """
  Executes info.

    iex> PrismaticCore.Utils.Logging.info(arg_1, arg_1)
    result

    iex> PrismaticCore.Utils.Logging.info(arg_2, arg_2)
    result

    iex> PrismaticCore.Utils.Logging.info(arg_3, arg_3)
    result
  """
  def info(msg, meta \\ %{}), do: log(:info, msg, meta)

  @doc "Logs a debug message with metadata."
  @spec debug(String.t(), map()) :: :ok
  @doc """
  Executes debug.

    iex> PrismaticCore.Utils.Logging.debug(arg_1, arg_1)
    result

    iex> PrismaticCore.Utils.Logging.debug(arg_2, arg_2)
    result

    iex> PrismaticCore.Utils.Logging.debug(arg_3, arg_3)
    result
  """
  def debug(msg, meta \\ %{}), do: log(:debug, msg, meta)

  @doc """
  Executes a function within a logging context.
  The context metadata is automatically added to all log calls within the block.
  """
  @spec with_context(map(), (-> result)) :: result when result: any()
  @doc """
  Returns with context given context and given fun.

    iex> PrismaticCore.Utils.Logging.with_context(arg_1, fn x -> x end)
    result

    iex> PrismaticCore.Utils.Logging.with_context(arg_2, fn x -> x end)
    result

    iex> PrismaticCore.Utils.Logging.with_context(arg_3, fn x -> x end)
    result
  """
  def with_context(context, fun) when is_map(context) and is_function(fun, 0) do
    old_context = get_context()
    new_context = Map.merge(old_context, context)
    Process.put(@context_key, new_context)

    try do
      fun.()
    after
      Process.put(@context_key, old_context)
    end
  end

  @doc """
  Measures the execution time of a function and returns {result, duration_microseconds}.
  """
  @spec measure((-> result), keyword()) :: {result, non_neg_integer()} when result: any()
  @doc """
  Executes measure.

    iex> PrismaticCore.Utils.Logging.measure(fn x -> x end, arg_1)
    result

    iex> PrismaticCore.Utils.Logging.measure(fn x -> x end, arg_2)
    result

    iex> PrismaticCore.Utils.Logging.measure(fn x -> x end, arg_3)
    result
  """
  def measure(fun, opts \\ []) when is_function(fun, 0) do
    should_log = Keyword.get(opts, :log, true)
    start_time = System.monotonic_time(:microsecond)
    result = fun.()
    end_time = System.monotonic_time(:microsecond)
    duration = max(0, end_time - start_time)

    if should_log do
      operation = Keyword.get(opts, :operation, "unknown")
      log(:debug, "Measured #{operation}: duration_us=#{duration} duration_ms=#{div(duration, 1000)}", %{
        operation: operation,
        duration_us: duration,
        duration_ms: div(duration, 1000)
      })
    end

    {result, duration}
  end

  @doc """
  Logs an exception with its stacktrace and generates an error_id for tracking.
  """
  @spec log_exception(Exception.t(), list(), map()) :: :ok
  @doc """
  Executes log exception.

    iex> PrismaticCore.Utils.Logging.log_exception(arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.Utils.Logging.log_exception(arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.Utils.Logging.log_exception(arg_3, arg_3, arg_3)
    result
  """
  def log_exception(exception, stacktrace, meta \\ %{}) do
    error_id = generate_id()
    formatted = Exception.format(:error, exception, stacktrace)

    log(:error, "[error_id=#{error_id}] #{formatted}", Map.merge(meta, %{
      error_id: error_id,
      exception: exception.__struct__
    }))
  end

  @doc """
  Logs an operation with start/complete tracking and duration measurement.
  """
  @spec log_operation(String.t(), (-> result), map()) :: result when result: any()
  @doc """
  Executes log operation.

    iex> PrismaticCore.Utils.Logging.log_operation("name_1", fn x -> x end, arg_1)
    result

    iex> PrismaticCore.Utils.Logging.log_operation("name_2", fn x -> x end, arg_2)
    result

    iex> PrismaticCore.Utils.Logging.log_operation("name_3", fn x -> x end, arg_3)
    result
  """
  def log_operation(name, fun, meta \\ %{}) when is_binary(name) and is_function(fun, 0) do
    operation_id = generate_id()

    log(:info, "Operation started: #{name} [operation_id=#{operation_id}]", Map.merge(meta, %{
      operation: name,
      operation_id: operation_id
    }))

    start_time = System.monotonic_time(:microsecond)

    try do
      result = fun.()
      end_time = System.monotonic_time(:microsecond)
      duration = max(0, end_time - start_time)

      status = determine_status(result)

      log(:info, "Operation completed: #{name} [operation_id=#{operation_id}] status=#{status} success=#{status == "success"} duration_us=#{duration} duration_ms=#{div(duration, 1000)}", Map.merge(meta, %{
        operation: name,
        operation_id: operation_id,
        status: status,
        success: status == "success",
        duration_us: duration,
        duration_ms: div(duration, 1000)
      }))

      result
    rescue
      e ->
        end_time = System.monotonic_time(:microsecond)
        duration = max(0, end_time - start_time)

        log(:error, "Operation failed: #{name} [operation_id=#{operation_id}] status=error error=#{Exception.message(e)} duration_us=#{duration}", Map.merge(meta, %{
          operation: name,
          operation_id: operation_id,
          status: "error",
          error: Exception.message(e),
          duration_us: duration,
          duration_ms: div(duration, 1000)
        }))

        reraise e, __STACKTRACE__
    end
  end

  # Private helpers

  defp get_context do
    Process.get(@context_key, %{})
  end

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp determine_status(result) do
    case result do
      {:ok, _} -> "success"
      {:error, _} -> "failure"
      :ok -> "success"
      :error -> "failure"
      _ -> "completed"
    end
  end
end
