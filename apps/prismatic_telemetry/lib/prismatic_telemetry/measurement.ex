defmodule PrismaticTelemetry.Measurement do
  @moduledoc """
  Performance measurement utilities with telemetry integration.

  Provides span-based measurement for tracking operation duration,
  automatic error handling, and telemetry event emission.
  """

  @type event_name :: [atom()]
  @type metadata :: map()

  @doc """
  Measure execution time of a function and emit telemetry events.

  Automatically emits start, stop, and error events with timing information.
  Preserves exceptions and emits error events with timing data.

  ## Examples

      result = PrismaticTelemetry.Measurement.span(
        [:storage, :write],
        %{adapter: :ets, table: :cache},
        fn ->
          # Expensive operation
          Storage.write(:cache, "key", "value")
        end
      )

      # Emits:
      # [:prismatic, :storage, :write, :start] with %{system_time: ...}
      # [:prismatic, :storage, :write, :stop] with %{duration: ...}
      # Or [:prismatic, :storage, :write, :error] with %{duration: ...}

  """
  @spec span(event_name(), metadata(), (-> result)) :: result when result: var
  def span(event_name, metadata \\ %{}, fun) when is_function(fun, 0) do
    normalized_event = [:prismatic | List.wrap(event_name)]
    start_time = System.monotonic_time()
    system_time = System.system_time()

    # Emit start event
    :telemetry.execute(
      normalized_event ++ [:start],
      %{system_time: system_time},
      metadata
    )

    try do
      result = fun.()
      duration = System.monotonic_time() - start_time

      # Emit stop event
      :telemetry.execute(
        normalized_event ++ [:stop],
        %{duration: duration},
        Map.put(metadata, :result, :ok)
      )

      result
    rescue
      exception ->
        duration = System.monotonic_time() - start_time

        error_metadata =
          metadata
          |> Map.put(:error, true)
          |> Map.put(:error_type, exception.__struct__)
          |> Map.put(:error_message, Exception.message(exception))

        # Emit error event
        :telemetry.execute(
          normalized_event ++ [:error],
          %{duration: duration},
          error_metadata
        )

        reraise exception, __STACKTRACE__
    end
  end

  @doc """
  Create a timed function wrapper that automatically measures execution time.

  ## Examples

      timed_write = PrismaticTelemetry.Measurement.timed(
        [:storage, :write],
        &Storage.write/3
      )

      result = timed_write.(:cache, "key", "value")

  """
  @spec timed(event_name(), (... -> result)) :: (... -> result) when result: var
  def timed(event_name, function) when is_function(function) do
    arity = :erlang.fun_info(function, :arity)[:arity]

    case arity do
      0 ->
        fn ->
          span(event_name, %{}, function)
        end

      1 ->
        fn arg1 ->
          span(event_name, %{}, fn -> function.(arg1) end)
        end

      2 ->
        fn arg1, arg2 ->
          span(event_name, %{}, fn -> function.(arg1, arg2) end)
        end

      3 ->
        fn arg1, arg2, arg3 ->
          span(event_name, %{}, fn -> function.(arg1, arg2, arg3) end)
        end

      _ ->
        # For higher arity, use apply
        fn args when is_list(args) ->
          span(event_name, %{}, fn -> apply(function, args) end)
        end
    end
  end

  @doc """
  Measure multiple operations and return aggregated timing statistics.

  ## Examples

      results = PrismaticTelemetry.Measurement.benchmark([
        {:cache_read, fn -> Storage.read(:cache, "key") end},
        {:db_read, fn -> Storage.read(:database, "key") end},
        {:search_read, fn -> Storage.read(:search, "key") end}
      ])

      # Returns: %{
      #   cache_read: %{result: ..., duration: 1_500, status: :ok},
      #   db_read: %{result: ..., duration: 15_000, status: :ok},
      #   search_read: %{error: ..., duration: 500, status: :error}
      # }

  """
  @spec benchmark([{atom(), (-> term())}]) :: map()
  def benchmark(operations) when is_list(operations) do
    operations
    |> Enum.map(&benchmark_single/1)
    |> Enum.into(%{})
  end

  @doc """
  Create a periodic measurement process for monitoring metrics.

  ## Examples

      # Monitor memory usage every 5 seconds
      {:ok, pid} = PrismaticTelemetry.Measurement.periodic(
        [:system, :memory],
        5_000,
        fn -> :erlang.memory(:total) end
      )

  """
  @spec periodic(event_name(), pos_integer(), (-> term())) :: {:ok, pid()}
  def periodic(event_name, interval_ms, measurement_fun)
      when is_integer(interval_ms) and interval_ms > 0 and is_function(measurement_fun, 0) do
    GenServer.start_link(
      PrismaticTelemetry.Measurement.PeriodicReporter,
      {event_name, interval_ms, measurement_fun}
    )
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec benchmark_single({atom(), (-> term())}) :: {atom(), map()}
  defp benchmark_single({name, fun}) do
    start_time = System.monotonic_time()

    result =
      try do
        value = fun.()
        duration = System.monotonic_time() - start_time

        %{
          result: value,
          duration: duration,
          status: :ok
        }
      rescue
        exception ->
          duration = System.monotonic_time() - start_time

          %{
            error: Exception.message(exception),
            error_type: exception.__struct__,
            duration: duration,
            status: :error
          }
      end

    {name, result}
  end
end
