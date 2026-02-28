defmodule PrismaticWeb.MCP.Telemetry do
  @moduledoc """
  Centralized telemetry helpers for MCP controllers.

  Provides consistent telemetry event emission across all MCP controllers with:
  - Standardized event naming
  - Automatic duration calculation
  - Metadata enrichment
  - Error tracking

  ## Event Structure

  All MCP telemetry events follow the pattern:
  `[:prismatic, :mcp, :action, :stage]`

  Where:
  - `action` - Controller action name (e.g., :describe, :exec, :blackboard_put)
  - `stage` - Event stage (:start, :stop, :exception)

  ## Measurements

  - `:start` events: Empty map `%{}`
  - `:stop` events: `%{duration: microseconds}`
  - `:exception` events: `%{duration: microseconds}` (if available)

  ## Metadata

  Metadata varies by action but commonly includes:
  - `tool` - Tool name for exec actions
  - `frame` - Blackboard frame name
  - `agent_type` - Agent type for invocations
  - `error` - Error information for exceptions
  - `client_id` - Client identifier for connections

  ## Usage

      defmodule PrismaticWeb.MCP.SomeController do
        use PrismaticWeb, :controller
        import PrismaticWeb.MCP.Telemetry

        @spec some_action(term(), term()) :: term()
        def some_action(conn, params) do
          start_time = emit_start(:some_action, %{param: params["value"]})

          try do
            result = do_work()

            emit_stop(:some_action, start_time, %{success: true})
            json(conn, result)
          rescue
            error ->
              emit_exception(:some_action, start_time, error, %{context: "work_failed"})
              reraise error, __STACKTRACE__
          end
        end
      end

  ## Telemetry Handlers

  To attach handlers for MCP events:

      :telemetry.attach_many(
        "mcp-metrics",
        [
          [:prismatic, :mcp, :exec, :stop],
          [:prismatic, :mcp, :blackboard_put, :stop],
          # ... other events
        ],
        &MyMetrics.handle_event/4,
        nil
      )
  """

  @doc """
  Emit telemetry start event for an MCP action.

  Returns the start time (monotonic) for duration calculation.

  ## Examples

      iex> start_time = emit_start(:describe, %{scope: "all"})
      iex> is_integer(start_time)
      true
  """
  @spec emit_start(term(), term()) :: term()
  def emit_start(action, metadata \\ %{}) do
    start_time = System.monotonic_time()

    :telemetry.execute(
      [:prismatic, :mcp, action, :start],
      %{},
      metadata
    )

    start_time
  end

  @doc """
  Emit telemetry stop event for an MCP action.

  Calculates duration from start_time and includes in measurements.

  ## Examples

      iex> start_time = emit_start(:describe)
      iex> receive do after 10 -> :ok end
      iex> emit_stop(:describe, start_time, %{success: true})
      :ok
  """
  @spec emit_stop(term(), term(), term()) :: term()
  def emit_stop(action, start_time, metadata \\ %{}) do
    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :mcp, action, :stop],
      %{duration: duration},
      metadata
    )
  end

  @doc """
  Emit telemetry exception event for an MCP action.

  Includes error information in metadata and duration if start_time provided.

  ## Examples

      iex> start_time = emit_start(:exec)
      iex> try do
      ...>   raise "something went wrong"
      ...> rescue
      ...>   error -> emit_exception(:exec, start_time, error, %{tool: "test"})
      ...> end
      :ok
  """
  def emit_exception(action, start_time, error, metadata \\ %{})

  @spec emit_exception(term(), term(), term(), term()) :: term()
  def emit_exception(action, start_time, error, metadata) when is_integer(start_time) do
    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :mcp, action, :exception],
      %{duration: duration},
      Map.put(metadata, :error, error)
    )
  end

  @spec emit_exception(term(), term(), term(), term()) :: term()
  def emit_exception(action, nil, error, metadata) do
    :telemetry.execute(
      [:prismatic, :mcp, action, :exception],
      %{},
      Map.put(metadata, :error, error)
    )
  end

  @doc """
  Emit telemetry client connected event (for SSE streams).

  ## Examples

      iex> emit_client_connected("client_abc123", "event_456", %{filter: "system.*"})
      :ok
  """
  @spec emit_client_connected(term(), term(), term()) :: term()
  def emit_client_connected(client_id, last_event_id, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :mcp, :events, :client_connected],
      %{},
      Map.merge(metadata, %{
        client_id: client_id,
        last_event_id: last_event_id
      })
    )
  end

  @doc """
  Emit telemetry client disconnected event (for SSE streams).

  ## Examples

      iex> emit_client_disconnected("client_abc123", %{duration_ms: 30_000})
      :ok
  """
  @spec emit_client_disconnected(term(), term()) :: term()
  def emit_client_disconnected(client_id, metadata \\ %{}) do
    :telemetry.execute(
      [:prismatic, :mcp, :events, :client_disconnected],
      %{},
      Map.put(metadata, :client_id, client_id)
    )
  end

  @doc """
  Emit custom MCP telemetry event.

  For specialized events not covered by standard patterns.

  ## Examples

      iex> emit_custom([:mcp, :migration, :started], %{duration: 0}, %{from: :ets, to: :ecto})
      :ok
  """
  @spec emit_custom(term(), term(), term()) :: term()
  def emit_custom(event_name, measurements, metadata) when is_list(event_name) do
    :telemetry.execute(
      [:prismatic | event_name],
      measurements,
      metadata
    )
  end

  @doc """
  Wrap a function with automatic telemetry timing.

  Emits start/stop events and handles exceptions automatically.

  ## Examples

      iex> result = with_telemetry(:describe, %{scope: "all"}, fn ->
      ...>   %{version: "1.0.0"}
      ...> end)
      iex> result
      %{version: "1.0.0"}
  """
  @spec with_telemetry(term(), term(), term()) :: term()
  def with_telemetry(action, metadata, fun) when is_function(fun, 0) do
    start_time = emit_start(action, metadata)

    try do
      result = fun.()
      emit_stop(action, start_time, Map.put(metadata, :success, true))
      result
    rescue
      error ->
        emit_exception(action, start_time, error, metadata)
        reraise error, __STACKTRACE__
    end
  end

  @doc """
  Calculate duration in microseconds from monotonic start time.

  ## Examples

      iex> start_time = System.monotonic_time()
      iex> receive do after 10 -> :ok end
      iex> duration = calculate_duration(start_time)
      iex> duration > 10_000
      true
  """
  @spec calculate_duration(term()) :: term()
  def calculate_duration(start_time) when is_integer(start_time) do
    System.monotonic_time() - start_time
  end

  @doc """
  Convert duration from native units to milliseconds.

  ## Examples

      iex> duration_us = 5_000_000  # 5ms in microseconds
      iex> duration_to_ms(duration_us)
      5.0
  """
  @spec duration_to_ms(term()) :: term()
  def duration_to_ms(duration_us) when is_integer(duration_us) do
    System.convert_time_unit(duration_us, :native, :millisecond) * 1.0
  end

  @doc """
  Convert duration from native units to seconds.

  ## Examples

      iex> duration_us = 2_000_000_000  # 2 seconds in microseconds
      iex> duration_to_s(duration_us)
      2.0
  """
  @spec duration_to_s(term()) :: term()
  def duration_to_s(duration_us) when is_integer(duration_us) do
    System.convert_time_unit(duration_us, :native, :second) * 1.0
  end
end
