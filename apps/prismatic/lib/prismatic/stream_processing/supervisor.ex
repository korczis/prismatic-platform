defmodule Prismatic.StreamProcessing.Supervisor do
  @moduledoc """
  Supervisor for Stream Processing Architecture (Phase 2).

  Manages the complete stream processing pipeline:
  - GenStage event pipeline for society coordination
  - Flow-based backpressure management
  - Broadway high-throughput processing
  - Integration with existing Phoenix.PubSub infrastructure

  ## Architecture

  This supervisor orchestrates three main components:

  1. **GenStage Pipeline** (PLAT-4010)
     - EventProducer: Bridge PubSub → GenStage events
     - EventProcessor: Transform and enrich events
     - EventConsumer: Execute coordination actions

  2. **Flow Backpressure** (PLAT-4011)
     - Intelligent backpressure handling
     - Circuit breaker patterns
     - Adaptive partitioning

  3. **Broadway Processing** (PLAT-4012)
     - High-throughput batch processing
     - 10,000+ events/sec capability
     - Reliable acknowledgment

  ## Supervision Tree

      StreamProcessing.Supervisor
      ├── EventProducer (GenStage)
      ├── EventProcessor (GenStage + Flow)
      ├── EventConsumer (GenStage)
      ├── Broadway.Pipeline
      └── Telemetry.Reporter

  ## Performance Targets

  - GenStage: 1,000+ concurrent events
  - Backpressure: 10x overload handling
  - Broadway: 10,000+ events/sec
  - Response time: <100ms (maintaining Phase 1 gains)
  """

  use Supervisor

  require Logger

  @doc """
  Starts the Stream Processing supervisor.

  ## Options

    * `:name` - Name for the supervisor (default: __MODULE__)
    * `:pubsub` - PubSub server name (default: Prismatic.PubSub)
    * `:telemetry` - Enable telemetry reporting (default: true)

  ## Examples

      {:ok, pid} = StreamProcessing.Supervisor.start_link([])

      # Custom configuration
      {:ok, pid} = StreamProcessing.Supervisor.start_link([
        name: MyApp.StreamProcessing,
        pubsub: MyApp.PubSub,
        telemetry: false
      ])
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(opts) do
    pubsub = Keyword.get(opts, :pubsub, Prismatic.PubSub)
    telemetry = Keyword.get(opts, :telemetry, true)

    Logger.info("[StreamProcessing.Supervisor] Starting Phase 2 stream processing architecture")

    children =
      [
        # GenStage Event Pipeline (PLAT-4010)
        {Prismatic.StreamProcessing.EventProducer, [pubsub: pubsub]},
        {Prismatic.StreamProcessing.EventProcessor, [pubsub: pubsub]},
        {Prismatic.StreamProcessing.EventConsumer, [pubsub: pubsub]},

        # Broadway High-Throughput Pipeline (PLAT-4012)
        # TEMPORARILY DISABLED: Conflicts with EventProcessor subscription to EventProducer
        # {Prismatic.StreamProcessing.Broadway.Pipeline, [pubsub: pubsub]},

        # Flow Backpressure Manager (PLAT-4011)
        {Prismatic.StreamProcessing.BackpressureManager, [pubsub: pubsub]},

        # Telemetry and monitoring
        if telemetry do
          {Prismatic.StreamProcessing.TelemetryReporter, []}
        end
      ]
      |> Enum.reject(&is_nil/1)

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns health status of all stream processing components.

  ## Returns

  Map with component health status:
  - `:healthy` - Component operating normally
  - `:degraded` - Component operating but with issues
  - `:unhealthy` - Component not functioning

  ## Examples

      iex> StreamProcessing.Supervisor.health_check()
      %{
        event_producer: :healthy,
        event_processor: :healthy,
        event_consumer: :healthy,
        broadway_pipeline: :healthy,
        backpressure_manager: :healthy,
        overall_status: :healthy
      }
  """
  @spec health_check() :: term()
  def health_check do
    components = [
      {:event_producer, Prismatic.StreamProcessing.EventProducer},
      {:event_processor, Prismatic.StreamProcessing.EventProcessor},
      {:event_consumer, Prismatic.StreamProcessing.EventConsumer},
      {:broadway_pipeline, Prismatic.StreamProcessing.Broadway.Pipeline},
      {:backpressure_manager, Prismatic.StreamProcessing.BackpressureManager}
    ]

    health_map =
      Map.new(components, fn {name, module} ->
        status =
          case GenServer.whereis(module) do
            nil ->
              :unhealthy

            pid when is_pid(pid) ->
              try do
                if function_exported?(module, :health_check, 0) do
                  apply(module, :health_check, [])
                else
                  :healthy
                end
              rescue
                _ -> :degraded
              end
          end

        {name, status}
      end)

    overall_status = determine_overall_status(Map.values(health_map))
    Map.put(health_map, :overall_status, overall_status)
  end

  @doc """
  Returns performance metrics for stream processing components.

  ## Examples

      iex> StreamProcessing.Supervisor.get_metrics()
      %{
        events_processed: 12_450,
        throughput_per_second: 1_245,
        average_latency_ms: 85,
        backpressure_events: 3,
        circuit_breaker_state: :closed
      }
  """
  @spec get_metrics() :: {:ok, term()} | {:error, term()}
  def get_metrics do
    %{
      events_processed: get_total_events_processed(),
      throughput_per_second: get_current_throughput(),
      average_latency_ms: get_average_latency(),
      backpressure_events: get_backpressure_count(),
      circuit_breaker_state: get_circuit_breaker_state()
    }
  end

  # Private helper functions

  defp determine_overall_status(statuses) do
    unhealthy_count = Enum.count(statuses, &(&1 == :unhealthy))
    degraded_count = Enum.count(statuses, &(&1 == :degraded))
    total_count = length(statuses)

    cond do
      unhealthy_count > total_count / 2 -> :unhealthy
      unhealthy_count > 0 or degraded_count > total_count / 2 -> :degraded
      true -> :healthy
    end
  end

  defp get_total_events_processed do
    # Aggregate from all processors
    try do
      GenServer.call(Prismatic.StreamProcessing.EventProcessor, :get_processed_count, 5_000)
    rescue
      _ -> 0
    end
  end

  defp get_current_throughput do
    # Calculate events per second
    try do
      GenServer.call(Prismatic.StreamProcessing.TelemetryReporter, :get_throughput, 5_000)
    rescue
      _ -> 0
    end
  end

  defp get_average_latency do
    # Get average processing latency
    try do
      GenServer.call(Prismatic.StreamProcessing.TelemetryReporter, :get_avg_latency, 5_000)
    rescue
      _ -> 0
    end
  end

  defp get_backpressure_count do
    # Get backpressure event count
    try do
      GenServer.call(Prismatic.StreamProcessing.BackpressureManager, :get_event_count, 5_000)
    rescue
      _ -> 0
    end
  end

  defp get_circuit_breaker_state do
    # Get circuit breaker status
    try do
      GenServer.call(Prismatic.StreamProcessing.BackpressureManager, :get_circuit_state, 5_000)
    rescue
      _ -> :unknown
    end
  end
end
