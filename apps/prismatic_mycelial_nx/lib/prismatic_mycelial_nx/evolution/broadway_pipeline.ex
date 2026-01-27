defmodule PrismaticMycelialNx.Evolution.BroadwayPipeline do
  @moduledoc """
  Broadway Pipeline for Evolution Event Processing

  High-throughput event processing for evolution operations using Broadway.
  Supports batched processing, rate limiting, and backpressure handling.

  ## Features

  - **Event Batching**: Groups evolution events for efficient processing
  - **Rate Limiting**: Prevents evolution overload
  - **Backpressure**: Automatic flow control
  - **Dead Letter Queue**: Failed events are preserved for retry
  - **Telemetry Integration**: Metrics for all pipeline stages

  ## Usage

  Start the pipeline in your supervision tree:

      children = [
        {PrismaticMycelialNx.Evolution.BroadwayPipeline, []}
      ]

  Publish evolution events:

      BroadwayPipeline.publish_event(%{
        type: :module_changed,
        module: MyModule,
        changes: changes
      })

  ## Configuration

      config :prismatic_mycelial_nx, :evolution_broadway,
        producer_concurrency: 2,
        processor_concurrency: 4,
        batch_size: 10,
        batch_timeout: 1000
  """

  use Broadway

  require Logger

  alias Broadway.Message
  alias PrismaticMycelialNx.Evolution.Orchestrator

  @default_config %{
    producer_concurrency: 2,
    processor_concurrency: 4,
    batch_size: 10,
    batch_timeout: 1000,
    rate_limit_count: 100,
    rate_limit_interval: 1000
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Broadway pipeline.
  """
  def start_link(opts \\ []) do
    config = Keyword.get(opts, :config, %{})
    merged_config = Map.merge(@default_config, config)

    Broadway.start_link(__MODULE__,
      name: __MODULE__,
      producer: [
        module: {__MODULE__.Producer, merged_config},
        concurrency: merged_config.producer_concurrency,
        rate_limiting: [
          allowed_messages: merged_config.rate_limit_count,
          interval: merged_config.rate_limit_interval
        ]
      ],
      processors: [
        default: [concurrency: merged_config.processor_concurrency]
      ],
      batchers: [
        evolution: [
          batch_size: merged_config.batch_size,
          batch_timeout: merged_config.batch_timeout,
          concurrency: 2
        ],
        validation: [
          batch_size: merged_config.batch_size,
          batch_timeout: merged_config.batch_timeout,
          concurrency: 1
        ]
      ]
    )
  end

  @doc """
  Child spec for supervision.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent
    }
  end

  @doc """
  Publishes an evolution event to the pipeline.

  ## Parameters

  - `event` - Evolution event map with:
    - `:type` - Event type (:module_changed, :quality_degraded, :pattern_detected, etc.)
    - `:payload` - Event-specific data

  ## Returns

  - `:ok` - Event published
  - `{:error, reason}` - Publication failed

  ## Examples

      :ok = BroadwayPipeline.publish_event(%{
        type: :module_changed,
        module: MyModule,
        changes: [%{line: 10, type: :function_added}]
      })
  """
  @spec publish_event(map()) :: :ok | {:error, term()}
  def publish_event(event) when is_map(event) do
    __MODULE__.Producer.publish(event)
  end

  @doc """
  Returns pipeline statistics.
  """
  @spec stats() :: map()
  def stats do
    case Process.whereis(__MODULE__) do
      nil ->
        %{status: :not_running}

      _pid ->
        %{
          status: :running,
          # Broadway doesn't expose direct stats, but we can get telemetry
          telemetry_enabled: true
        }
    end
  end

  # ============================================================================
  # Broadway Callbacks
  # ============================================================================

  @impl Broadway
  def handle_message(_processor, %Message{data: event} = message, _context) do
    Logger.debug("[BroadwayPipeline] Processing event: #{inspect(event.type)}")

    case classify_event(event) do
      :evolution ->
        message
        |> Message.put_batcher(:evolution)
        |> Message.put_data(enrich_event(event))

      :validation ->
        message
        |> Message.put_batcher(:validation)
        |> Message.put_data(enrich_event(event))

      :unknown ->
        Logger.warning("[BroadwayPipeline] Unknown event type: #{inspect(event)}")
        Message.failed(message, :unknown_event_type)
    end
  rescue
    e ->
      Logger.error("[BroadwayPipeline] Message handling failed: #{Exception.message(e)}")
      Message.failed(message, {:exception, Exception.message(e)})
  end

  @impl Broadway
  def handle_batch(:evolution, messages, _batch_info, _context) do
    Logger.info("[BroadwayPipeline] Processing evolution batch of #{length(messages)} events")

    events = Enum.map(messages, & &1.data)

    # Group events by module for efficient processing
    events_by_module =
      events
      |> Enum.group_by(&Map.get(&1, :module))

    # Process each module's events
    results =
      Enum.map(events_by_module, fn {module, module_events} ->
        process_module_evolution(module, module_events)
      end)

    # Mark messages based on results
    Enum.zip(messages, results)
    |> Enum.map(fn {message, result} ->
      case result do
        {:ok, _} -> message
        {:error, reason} -> Message.failed(message, reason)
      end
    end)
  end

  @impl Broadway
  def handle_batch(:validation, messages, _batch_info, _context) do
    Logger.info("[BroadwayPipeline] Processing validation batch of #{length(messages)} events")

    events = Enum.map(messages, & &1.data)

    # Run batch validation
    case validate_batch(events) do
      :ok ->
        messages

      {:error, failures} ->
        # Mark failed validations
        Enum.map(messages, fn message ->
          if Enum.member?(failures, message.data.id) do
            Message.failed(message, :validation_failed)
          else
            message
          end
        end)
    end
  end

  @impl Broadway
  def handle_failed(messages, _context) do
    # Log failed messages for dead letter processing
    Enum.each(messages, fn %Message{data: data, status: status} ->
      Logger.warning("[BroadwayPipeline] Failed message: #{inspect(data)}, status: #{inspect(status)}")

      # Publish to dead letter queue
      publish_to_dead_letter(data, status)
    end)

    messages
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp classify_event(event) do
    case Map.get(event, :type) do
      type when type in [:module_changed, :pattern_detected, :quality_degraded] ->
        :evolution

      type when type in [:pre_validation, :post_validation, :quality_check] ->
        :validation

      _ ->
        :unknown
    end
  end

  defp enrich_event(event) do
    event
    |> Map.put_new(:id, generate_event_id())
    |> Map.put_new(:timestamp, DateTime.utc_now())
    |> Map.put_new(:correlation_id, generate_correlation_id())
  end

  defp process_module_evolution(nil, events) do
    # Events without module - process globally
    Logger.debug("[BroadwayPipeline] Processing #{length(events)} global events")
    {:ok, :processed}
  end

  defp process_module_evolution(module, events) do
    Logger.debug("[BroadwayPipeline] Processing #{length(events)} events for #{inspect(module)}")

    try do
      # Aggregate changes
      all_changes =
        events
        |> Enum.flat_map(&Map.get(&1, :changes, []))

      if all_changes != [] do
        # Trigger evolution for module
        case Orchestrator.evolve_module(module, strategy: :performance_optimization) do
          {:ok, _result} -> {:ok, :evolved}
          {:error, reason} -> {:error, reason}
        end
      else
        {:ok, :no_changes}
      end
    rescue
      e ->
        Logger.error("[BroadwayPipeline] Module evolution failed: #{Exception.message(e)}")
        {:error, {:exception, Exception.message(e)}}
    end
  end

  defp validate_batch(events) do
    # Run validation on batch
    failures =
      events
      |> Enum.filter(fn event ->
        case validate_event(event) do
          :ok -> false
          {:error, _} -> true
        end
      end)
      |> Enum.map(& &1.id)

    if failures == [] do
      :ok
    else
      {:error, failures}
    end
  end

  defp validate_event(event) do
    cond do
      not Map.has_key?(event, :type) ->
        {:error, :missing_type}

      not Map.has_key?(event, :timestamp) ->
        {:error, :missing_timestamp}

      true ->
        :ok
    end
  end

  defp publish_to_dead_letter(data, status) do
    # Store in dead letter queue for later processing
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "evolution:dead_letter",
      {:failed_event, %{data: data, status: status, timestamp: DateTime.utc_now()}}
    )
  rescue
    _ -> :ok
  end

  defp generate_event_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp generate_correlation_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  # ============================================================================
  # Producer Module
  # ============================================================================

  defmodule Producer do
    @moduledoc false

    use GenStage

    @doc false
    def start_link(config) do
      GenStage.start_link(__MODULE__, config, name: __MODULE__)
    end

    @doc false
    def publish(event) do
      GenStage.cast(__MODULE__, {:publish, event})
    end

    @impl GenStage
    def init(config) do
      {:producer, %{config: config, queue: :queue.new(), demand: 0}}
    end

    @impl GenStage
    def handle_cast({:publish, event}, state) do
      updated_queue = :queue.in(event, state.queue)
      dispatch_events(%{state | queue: updated_queue}, [])
    end

    @impl GenStage
    def handle_demand(incoming_demand, state) do
      dispatch_events(%{state | demand: state.demand + incoming_demand}, [])
    end

    defp dispatch_events(%{demand: 0} = state, events) do
      {:noreply, Enum.reverse(events), state}
    end

    defp dispatch_events(%{queue: queue, demand: demand} = state, events) do
      case :queue.out(queue) do
        {:empty, _} ->
          {:noreply, Enum.reverse(events), state}

        {{:value, event}, updated_queue} ->
          dispatch_events(
            %{state | queue: updated_queue, demand: demand - 1},
            [event | events]
          )
      end
    end
  end
end
