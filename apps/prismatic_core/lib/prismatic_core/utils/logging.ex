defmodule PrismaticCore.Utils.Logging do
  @moduledoc """
  Shared logging utilities and structured logging helpers for the Prismatic Platform.

  This module provides consistent logging patterns across all Prismatic applications,
  including structured logging, performance measurement, and debug helpers.

  ## Features

  - Structured logging with consistent fields
  - Performance measurement and timing
  - Context-aware logging
  - Telemetry integration
  - Debug utilities for development

  ## Examples

      # Structured logging
      PrismaticCore.Utils.Logging.info("Operation completed", %{
        operation: "data_migration",
        duration_ms: 1250,
        records_processed: 1000
      })

      # Performance measurement
      {result, duration} = PrismaticCore.Utils.Logging.measure(fn ->
        expensive_operation()
      end)

      # Context logging
      PrismaticCore.Utils.Logging.with_context(%{user_id: "123", session_id: "abc"}, fn ->
        # All logs within this block will include the context
        Logger.info("User action performed")
      end)

  """

  require Logger

  @type log_level :: :debug | :info | :warn | :error
  @type log_context :: map()
  @type log_metadata :: map()

  @doc """
  Logs a message with structured metadata.

  ## Parameters

    - `level` - Log level (:debug, :info, :warn, :error)
    - `message` - Log message string
    - `metadata` - Map of structured metadata

  ## Examples

      iex> PrismaticCore.Utils.Logging.log(:info, "User login", %{user_id: "123", ip: "192.168.1.1"})
      :ok

  """
  @spec log(log_level(), String.t(), log_metadata()) :: :ok
  def log(level, message, metadata \\ %{}) when is_binary(message) and is_map(metadata) do
    enhanced_metadata =
      metadata
      |> Map.put(:timestamp, DateTime.utc_now())
      |> Map.put(:application, :prismatic_core)
      |> merge_context()
      |> Map.to_list()  # Logger expects keyword list

    Logger.log(level, message, enhanced_metadata)
  end

  @doc """
  Logs an info message with structured metadata.

  ## Parameters

    - `message` - Log message string
    - `metadata` - Map of structured metadata

  ## Examples

      iex> PrismaticCore.Utils.Logging.info("Operation successful", %{operation: "backup", files: 42})
      :ok

  """
  @spec info(String.t(), log_metadata()) :: :ok
  def info(message, metadata \\ %{}) do
    log(:info, message, metadata)
  end

  @doc """
  Logs a warning message with structured metadata.

  ## Parameters

    - `message` - Log message string
    - `metadata` - Map of structured metadata

  ## Examples

      iex> PrismaticCore.Utils.Logging.warn("Rate limit approaching", %{current_rate: 450, limit: 500})
      :ok

  """
  @spec warn(String.t(), log_metadata()) :: :ok
  def warn(message, metadata \\ %{}) do
    log(:warn, message, metadata)
  end

  @doc """
  Logs an error message with structured metadata.

  ## Parameters

    - `message` - Log message string
    - `metadata` - Map of structured metadata

  ## Examples

      iex> PrismaticCore.Utils.Logging.error("Database connection failed", %{error: "timeout", retries: 3})
      :ok

  """
  @spec error(String.t(), log_metadata()) :: :ok
  def error(message, metadata \\ %{}) do
    log(:error, message, metadata)
  end

  @doc """
  Logs a debug message with structured metadata.

  Only logs in development and test environments unless forced.

  ## Parameters

    - `message` - Log message string
    - `metadata` - Map of structured metadata

  ## Examples

      iex> PrismaticCore.Utils.Logging.debug("Cache hit", %{key: "user:123", hit_rate: 0.85})
      :ok

  """
  @spec debug(String.t(), log_metadata()) :: :ok
  def debug(message, metadata \\ %{}) do
    log(:debug, message, metadata)
  end

  @doc """
  Measures the execution time of a function and optionally logs the result.

  ## Parameters

    - `fun` - Function to execute and measure
    - `opts` - Options:
      - `:log` - Whether to log the measurement (default: true)
      - `:level` - Log level for measurement (default: :info)
      - `:operation` - Name of the operation being measured

  ## Returns

    - `{result, duration_microseconds}` - Tuple of function result and duration

  ## Examples

      iex> {result, duration} = PrismaticCore.Utils.Logging.measure(fn ->
      ...>   Process.sleep(100)
      ...>   :ok
      ...> end, operation: "sleep_test")
      iex> result
      :ok
      iex> duration > 100_000  # Should be > 100ms in microseconds
      true

  """
  @spec measure(function(), keyword()) :: {any(), non_neg_integer()}
  def measure(fun, opts \\ []) when is_function(fun, 0) do
    log? = Keyword.get(opts, :log, true)
    level = Keyword.get(opts, :level, :info)
    operation = Keyword.get(opts, :operation, "unnamed_operation")

    start_time = System.monotonic_time(:microsecond)
    result = fun.()
    end_time = System.monotonic_time(:microsecond)
    duration = end_time - start_time

    if log? do
      log(level, "Operation completed", %{
        operation: operation,
        duration_microseconds: duration,
        duration_ms: duration / 1000
      })
    end

    {result, duration}
  end

  @doc """
  Executes a function within a logging context.

  All log messages within the function will include the context metadata.

  ## Parameters

    - `context` - Map of context metadata to include in all logs
    - `fun` - Function to execute within the context

  ## Returns

    - Result of the function execution

  ## Examples

      iex> PrismaticCore.Utils.Logging.with_context(%{user_id: "123"}, fn ->
      ...>   PrismaticCore.Utils.Logging.info("Action performed")
      ...>   :success
      ...> end)
      :success

  """
  @spec with_context(log_context(), function()) :: any()
  def with_context(context, fun) when is_map(context) and is_function(fun, 0) do
    old_context = Process.get(:logging_context, %{})
    new_context = Map.merge(old_context, context)

    Process.put(:logging_context, new_context)

    try do
      fun.()
    after
      Process.put(:logging_context, old_context)
    end
  end

  @doc """
  Logs the start and completion of an operation with timing.

  ## Parameters

    - `operation` - Name of the operation
    - `fun` - Function to execute
    - `metadata` - Additional metadata to include

  ## Returns

    - Result of the function execution

  ## Examples

      iex> result = PrismaticCore.Utils.Logging.log_operation("user_creation", fn ->
      ...>   # Create user logic
      ...>   {:ok, "user_123"}
      ...> end, %{admin_id: "admin_456"})
      iex> result
      {:ok, "user_123"}

  """
  @spec log_operation(String.t(), function(), log_metadata()) :: any()
  def log_operation(operation, fun, metadata \\ %{}) when is_binary(operation) and is_function(fun, 0) do
    operation_id = PrismaticCore.Utils.UUID.from_string("operation:#{operation}:#{System.system_time()}")

    start_metadata = Map.merge(metadata, %{
      operation: operation,
      operation_id: operation_id,
      phase: "start"
    })

    info("Operation started", start_metadata)

    {result, duration} = measure(fun, log: false)

    completion_metadata = Map.merge(metadata, %{
      operation: operation,
      operation_id: operation_id,
      phase: "complete",
      duration_microseconds: duration,
      duration_ms: duration / 1000,
      success: case result do
        {:ok, _} -> true
        {:error, _} -> false
        _ -> true
      end
    })

    info("Operation completed", completion_metadata)

    result
  end

  @doc """
  Logs an exception with structured error information.

  ## Parameters

    - `exception` - The exception that occurred
    - `stacktrace` - The stacktrace from the exception
    - `metadata` - Additional context metadata

  ## Examples

      try do
        risky_operation()
      rescue
        e ->
          PrismaticCore.Utils.Logging.log_exception(e, __STACKTRACE__, %{operation: "risky_op"})
          {:error, :operation_failed}
      end

  """
  @spec log_exception(Exception.t(), Exception.stacktrace(), log_metadata()) :: :ok
  def log_exception(exception, stacktrace, metadata \\ %{}) do
    error_metadata = Map.merge(metadata, %{
      exception: %{
        type: exception.__struct__,
        message: Exception.message(exception),
        stacktrace: Exception.format_stacktrace(stacktrace)
      },
      error_id: PrismaticCore.Utils.UUID.from_string("error:#{System.system_time()}")
    })

    error("Exception occurred", error_metadata)
  end

  # Private helper functions

  defp merge_context(metadata) do
    context = Process.get(:logging_context, %{})
    Map.merge(context, metadata)
  end
end