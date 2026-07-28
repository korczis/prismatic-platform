defmodule PrismaticCore.Utils.Logging do
  @moduledoc """
  Comprehensive logger wrapper for the Prismatic Platform.
  Provides structured logging with context management and performance measurement.

  ## Message-first substrings

  `Prismatic.Logger` (the platform-wide console/JSON formatter, wired in via
  `config :logger, :default_formatter`) only ever renders a small allowlist of
  metadata keys (`request_id`, `duration_ms`, ...) and abbreviates several of
  them (e.g. `duration_ms` becomes `dur=Xms`). Arbitrary metadata keys such as
  `:error_id`, `:operation_id` or `:success` are silently dropped from the
  rendered line even though they are still passed to `Logger` for
  machine-readable backends (JSON mode, telemetry consumers, etc).

  Because of this, `log_operation/3` and `log_exception/3` embed the
  human-relevant identifiers (operation id, error id, duration, success
  status, exception type/message, stacktrace) directly in the **log
  message text** in addition to passing them as metadata. This guarantees the
  information survives whichever formatter/backend is configured.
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
      # ZERO:BARE_RESCUE_OK - fun/0 is caller-supplied and may raise any
      # exception type; this measures+logs the failure, then reraises it
      # unchanged so callers see the original error.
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

  The rendered message always includes (as plain text, not just metadata):

    * `error_id=<id>` — a fresh, unique identifier for this occurrence
    * `type=<ExceptionModule>` — the exception's struct name
    * `message="<...>"` — `Exception.message/1` for the exception
    * `stacktrace=<...>` — the formatted stacktrace (or `[]` when empty)
  """
  @spec log_exception(Exception.t(), Exception.stacktrace(), map()) :: :ok
  def log_exception(exception, stacktrace, meta \\ %{}) do
    error_id = generate_id("err")
    exception_type = exception_type_name(exception)
    exception_message = safe_exception_message(exception)
    formatted_stacktrace = safe_format_stacktrace(exception, stacktrace)

    message =
      "Exception occurred error_id=#{error_id} type=#{exception_type} " <>
        "message=#{inspect(exception_message)} stacktrace=#{formatted_stacktrace}"

    error_meta =
      Map.merge(meta, %{
        error_id: error_id,
        exception_type: exception_type,
        exception_message: exception_message,
        stacktrace: formatted_stacktrace
      })

    log(:error, message, error_meta)
  end

  @doc """
  Logs the start and completion of an operation.

  Both the start and completion lines embed `operation_id=<id>` as plain
  text. The completion line additionally embeds `duration=<ms>ms` and
  `success=<true|false>` (derived from the function's return value —
  `{:error, _}` / `:error` count as failure, everything else as success).
  """
  @spec log_operation(String.t(), (() -> any()), map()) :: any()
  def log_operation(name, fun, meta \\ %{}) when is_binary(name) and is_function(fun, 0) do
    operation_id = generate_id("op")
    base_meta = Map.merge(meta, %{operation_id: operation_id, operation: name})

    log(:info, "Operation started: #{name} operation_id=#{operation_id}", base_meta)

    {result, duration} = measure(fun, log: false)
    duration_ms = Float.round(duration / 1000, 3)
    success? = operation_success?(result)

    completion_meta =
      Map.merge(base_meta, %{
        duration_microseconds: duration,
        duration_ms: duration_ms,
        success: success?
      })

    log(
      :info,
      "Operation completed: #{name} operation_id=#{operation_id} " <>
        "duration=#{duration_ms}ms success=#{success?}",
      completion_meta
    )

    result
  end

  # Private functions

  defp get_context do
    Process.get(@context_key, %{})
  end

  defp operation_success?({:error, _}), do: false
  defp operation_success?(:error), do: false
  defp operation_success?(_), do: true

  defp exception_type_name(%{__struct__: mod}) when is_atom(mod) do
    mod |> Atom.to_string() |> String.trim_leading("Elixir.")
  end

  defp exception_type_name(other), do: inspect(other)

  defp safe_exception_message(exception) do
    Exception.message(exception)
  rescue
    # ZERO:BARE_RESCUE_OK - Exception.message/1 can itself raise for a
    # malformed exception struct; fall back to inspect rather than crash.
    _ -> inspect(exception)
  end

  defp safe_format_stacktrace(exception, stacktrace) when is_list(stacktrace) do
    case stacktrace do
      [] -> "[]"
      _ -> Exception.format(:error, exception, stacktrace)
    end
  rescue
    # ZERO:BARE_RESCUE_OK - Exception.format/3 can itself raise for a
    # malformed exception/stacktrace; fall back to inspect rather than crash.
    _ -> inspect(stacktrace)
  end

  defp safe_format_stacktrace(_exception, stacktrace), do: inspect(stacktrace)

  defp generate_id(prefix) do
    prefix <> "-" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end
end
