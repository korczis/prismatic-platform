defmodule PrismaticBrowser.Telemetry do
  @moduledoc """
  Telemetry integration for browser automation monitoring.

  Emits telemetry events for:
  - Browser pool operations
  - Source adapter performance
  - Evidence capture
  - Error tracking
  """

  use GenServer

  require Logger

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given  opts.

iex> PrismaticBrowser.Telemetry.start_link([])
    result

iex> PrismaticBrowser.Telemetry.start_link([])
    result

iex> PrismaticBrowser.Telemetry.start_link([])
    result
  """
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @doc """
  Execute a telemetry event.

  ## Examples

      Telemetry.execute(
        [:browser_pool, :execute, :start],
        %{},
        %{session_id: "abc123"}
      )
  """
  @spec execute(term(), term(), term()) :: term()
  @doc """
  Executes execute.

iex> PrismaticBrowser.Telemetry.execute("name_1", arg_1, arg_1)
    result

iex> PrismaticBrowser.Telemetry.execute("name_2", arg_2, arg_2)
    result

iex> PrismaticBrowser.Telemetry.execute("name_3", arg_3, arg_3)
    result
  """
  def execute(event_name, measurements, metadata \\ %{}) do
    :telemetry.execute(event_name, measurements, metadata)
  end

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @doc """
  Initializes  given  opts.

iex> PrismaticBrowser.Telemetry.init([])
    result

iex> PrismaticBrowser.Telemetry.init([])
    result

iex> PrismaticBrowser.Telemetry.init([])
    result
  """
  def init(_opts) do
    # Attach telemetry handlers
    events = [
      [:browser_pool, :execute, :start],
      [:browser_pool, :execute, :stop],
      [:browser_pool, :execute, :exception],
      [:source, :search, :start],
      [:source, :search, :stop],
      [:source, :search, :exception],
      [:evidence, :screenshot, :saved]
    ]

    :telemetry.attach_many(
      "prismatic-browser-handler",
      events,
      &__MODULE__.handle_event/4,
      nil
    )

    {:ok, %{}}
  end

  def handle_event([:browser_pool, :execute, :start], _measurements, metadata, _config) do
    session_id = Map.get(metadata, :session_id, "unknown")
    Logger.debug("Browser execution started: #{session_id}")
  end

  def handle_event([:browser_pool, :execute, :stop], measurements, metadata, _config) do
    session_id = Map.get(metadata, :session_id, "unknown")
    Logger.info("Browser execution completed in #{measurements.duration}ms: #{session_id}")
  end

  def handle_event([:browser_pool, :execute, :exception], _measurements, metadata, _config) do
    session_id = Map.get(metadata, :session_id, "unknown")
    error = Map.get(metadata, :error, "unknown error")
    Logger.error("Browser execution failed: #{session_id} - #{error}")
  end

  def handle_event([:source, :search, :start], _measurements, metadata, _config) do
    Logger.debug("Source search started: #{metadata.source}")
  end

  def handle_event([:source, :search, :stop], measurements, metadata, _config) do
    Logger.info(
      "Source search completed in #{measurements.duration}ms: #{metadata.source} (#{metadata.results_count} results)"
    )
  end

  def handle_event([:source, :search, :exception], _measurements, metadata, _config) do
    Logger.error("Source search failed: #{metadata.source} - #{metadata.error}")
  end

  def handle_event([:evidence, :screenshot, :saved], _measurements, metadata, _config) do
    Logger.info("Screenshot saved: #{metadata.path}")
  end

  @doc """
  Emit a start event for an operation.

  ## Examples

      Telemetry.emit_start(:search, %{source: :justice_cz})
  """
  @spec emit_start(term(), term()) :: term()
  @doc """
  Emits start given operation.

iex> PrismaticBrowser.Telemetry.emit_start(arg_1, arg_1)
    result

iex> PrismaticBrowser.Telemetry.emit_start(arg_2, arg_2)
    result

iex> PrismaticBrowser.Telemetry.emit_start(arg_3, arg_3)
    result
  """
  def emit_start(operation, metadata \\ %{}) do
    execute([:browser_pool, :execute, :start], %{}, Map.put(metadata, :operation, operation))
  end

  @doc """
  Emit a stop event for an operation with duration.

  ## Examples

      start_time = System.monotonic_time()
      # ... do work ...
      Telemetry.emit_stop(:search, start_time, %{source: :justice_cz, result: :ok})
  """
  @spec emit_stop(term(), term(), term()) :: term()
  @doc """
  Emits stop given operation and given start time.

iex> PrismaticBrowser.Telemetry.emit_stop(arg_1, ~T[12:00:01], arg_1)
    result

iex> PrismaticBrowser.Telemetry.emit_stop(arg_2, ~T[12:00:02], arg_2)
    result

iex> PrismaticBrowser.Telemetry.emit_stop(arg_3, ~T[12:00:03], arg_3)
    result
  """
  def emit_stop(operation, start_time, metadata \\ %{}) do
    duration = System.monotonic_time() - start_time
    execute([:browser_pool, :execute, :stop], %{duration: duration}, Map.put(metadata, :operation, operation))
  end

  @doc """
  Emit an exception event for an operation.

  ## Examples

      start_time = System.monotonic_time()
      try do
        # ... do work ...
      rescue
        error ->
          Telemetry.emit_exception(:search, start_time, %{reason: error, stacktrace: __STACKTRACE__})
      end
  """
  @spec emit_exception(term(), term(), term()) :: term()
  @doc """
  Emits exception given operation and given start time.

iex> PrismaticBrowser.Telemetry.emit_exception(arg_1, ~T[12:00:01], arg_1)
    result

iex> PrismaticBrowser.Telemetry.emit_exception(arg_2, ~T[12:00:02], arg_2)
    result

iex> PrismaticBrowser.Telemetry.emit_exception(arg_3, ~T[12:00:03], arg_3)
    result
  """
  def emit_exception(operation, start_time, metadata \\ %{}) do
    duration = System.monotonic_time() - start_time
    execute([:browser_pool, :execute, :exception], %{duration: duration}, Map.put(metadata, :operation, operation))
  end

  @doc """
  Wrap a function execution with telemetry span.

  ## Examples

      result = Telemetry.span(:test_operation, %{test: true}, fn ->
        # ... do work ...
        :ok
      end)
  """
  @spec span(term(), term(), term()) :: term()
  @doc """
  Executes span.

iex> PrismaticBrowser.Telemetry.span(arg_1, arg_1, fn x -> x end)
    result

iex> PrismaticBrowser.Telemetry.span(arg_2, arg_2, fn x -> x end)
    result

iex> PrismaticBrowser.Telemetry.span(arg_3, arg_3, fn x -> x end)
    result
  """
  def span(operation, metadata, fun) when is_function(fun, 0) do
    start_time = System.monotonic_time()
    emit_start(operation, metadata)

    try do
      result = fun.()
      emit_stop(operation, start_time, Map.put(metadata, :result, :ok))
      result
    rescue
      error ->
        emit_exception(operation, start_time, metadata |> Map.put(:reason, error) |> Map.put(:stacktrace, __STACKTRACE__) |> Map.put(:kind, :error))
        reraise error, __STACKTRACE__
    catch
      kind, reason ->
        emit_exception(operation, start_time, metadata |> Map.put(:reason, reason) |> Map.put(:stacktrace, __STACKTRACE__) |> Map.put(:kind, kind))
        :erlang.raise(kind, reason, __STACKTRACE__)
    end
  end
end
