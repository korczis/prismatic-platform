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
  def warn(msg, meta \\ %{}), do: log(:warn, msg, meta)

  @doc "Logs a warning message with metadata."
  @spec warning(String.t(), map()) :: :ok
  def warning(msg, meta \\ %{}), do: log(:warning, msg, meta)

  @doc "Logs an error message with metadata."
  @spec error(String.t(), map()) :: :ok
  def error(msg, meta \\ %{}), do: log(:error, msg, meta)

  @doc "Logs an info message with metadata."
  @spec info(String.t(), map()) :: :ok
  def info(msg, meta \\ %{}), do: log(:info, msg, meta)

  @doc "Logs a debug message with metadata."
  @spec debug(String.t(), map()) :: :ok
  def debug(msg, meta \\ %{}), do: log(:debug, msg, meta)

  @doc """
  Executes a function within a logging context.
  """
  @spec with_context(map(), (() -> any())) :: any()
  def with_context(context, fun) when is_map(context) and is_function(fun, 0) do
    old_context = get_context()
    new_context = Map.merge(old_context, context)
    
    # Set the new context
    Process.put(@context_key, new_context)
    
    try do
      fun.()
    after
      # Restore the old context
      Process.put(@context_key, old_context)
    end
  end

  @doc """
  Measures the execution time of a function and logs the result.
  """
  @spec measure((() -> any()), keyword()) :: {any(), non_neg_integer()}
  def measure(fun, opts \\ []) when is_function(fun, 0) do
    start_time = System.monotonic_time()
    
    try do
      result = fun.()
      duration = System.monotonic_time() - start_time
      
      if Keyword.get(opts, :log, true) do
        operation = Keyword.get(opts, :operation, "operation")
        log(:info, "#{operation} completed", %{
          duration_microseconds: duration,
          duration_ms: duration / 1000
        })
      end
      
      {result, duration}
    rescue
      e ->
        duration = System.monotonic_time() - start_time
        operation = Keyword.get(opts, :operation, "operation")
        
        log(:error, "#{operation} failed", %{
          error: Exception.message(e),
          duration_microseconds: duration,
          duration_ms: duration / 1000
        })
        
        reraise e, __STACKTRACE__
    end
  end

  @doc """
  Logs an exception with its stacktrace.
  """
  @spec log_exception(Exception.t(), Exception.stacktrace(), map()) :: :ok
  def log_exception(exception, stacktrace, meta \\ %{}) do
    error_meta = Map.merge(meta, %{
      exception: Exception.format(:error, exception, stacktrace),
      exception_type: exception.__struct__,
      exception_message: Exception.message(exception)
    })
    
    log(:error, "Exception occurred", error_meta)
  end

  @doc """
  Logs the start and completion of an operation.
  """
  @spec log_operation(String.t(), (() -> any()), map()) :: any()
  def log_operation(name, fun, meta \\ %{}) when is_binary(name) and is_function(fun, 0) do
    log(:info, "#{name} started", meta)
    
    {result, duration} = measure(fun, log: false)
    
    completion_meta = Map.merge(meta, %{
      duration_microseconds: duration,
      duration_ms: duration / 1000
    })
    
    log(:info, "#{name} completed", completion_meta)
    
    result
  end

  # Private functions

  defp get_context do
    Process.get(@context_key, %{})
  end
end
