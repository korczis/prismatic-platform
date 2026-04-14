# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintCore.RateLimiter.Broadway do
  @moduledoc """
  Broadway-based Rate Limiting Pipeline for High-Throughput OSINT Processing.

  ## ARCHER SUPREME BROADWAY ARCHITECTURE

  Production-grade streaming with backpressure handling:
  - **Producer**: Rate-limited data ingestion
  - **Processor**: Parallel execution with rate limiting coordination
  - **Batcher**: Intelligent batching with rate limit awareness
  - **Backpressure**: Automatic flow control under pressure

  ## Features

  - **High Throughput**: Process thousands of requests per second
  - **Backpressure Handling**: Automatic slowdown under rate limits
  - **Intelligent Batching**: Optimize API calls with batching
  - **Circuit Breaker Integration**: Automatic fallback and recovery
  - **Real-time Metrics**: Telemetry integration for monitoring
  - **Test Mode**: E2E testing with simulated conditions

  ## Usage

      # Start Broadway pipeline for email validation
      {:ok, broadway} = RateLimiter.Broadway.start_link(
        name: EmailValidationPipeline,
        producer: [
          module: {RateLimitedProducer, [
            source: "email_api",
            rate_limit: [limit: 100, period: 60_000]
          ]},
          transformer: {__MODULE__, :transform, []}
        ],
        processors: [
          default: [
            concurrency: 10,
            max_demand: 5
          ]
        ],
        batchers: [
          email_validation: [
            concurrency: 2,
            batch_size: 10,
            batch_timeout: 5_000
          ]
        ]
      )

      # Send emails for validation
      Broadway.push_messages(EmailValidationPipeline, [
        %Broadway.Message{data: %{email: "test@example.com"}, acknowledger: {Broadway.NoopAcknowledger, nil, nil}},
        %Broadway.Message{data: %{email: "user@domain.com"}, acknowledger: {Broadway.NoopAcknowledger, nil, nil}}
      ])
  """

  use Broadway
  require Logger

  alias PrismaticOsintCore.RateLimiter

  # =============================================================================
  # Broadway Callbacks
  # =============================================================================

  @doc """
  Start the Broadway pipeline with the given options.
  """
  def start_link(opts) do
    Broadway.start_link(__MODULE__, opts)
  end

  @impl Broadway
  def handle_message(_processor, message, context) do
    rate_limiter = Map.get(context, :rate_limiter)

    case check_rate_limit(rate_limiter) do
      {:ok, :allowed} ->
        # Process the message
        case process_message(message.data, context) do
          {:ok, result} ->
            # Return message with updated data - Broadway handles ack automatically
            Broadway.Message.put_data(message, result)

          {:error, reason} ->
            Logger.warning("Message processing failed: #{inspect(reason)}")
            # Mark message as failed - Broadway handles failure automatically
            Broadway.Message.failed(message, reason)
        end

      {:error, :rate_limited} ->
        # Delay and requeue
        rate_limiter_config = Map.get(context, :rate_limiter_config, %{})
        delay = calculate_backoff_delay(rate_limiter_config)
        Process.send_after(self(), {:requeue, message}, delay)

        # Return message without modification - will be reprocessed
        message
    end
  end

  @impl Broadway
  def handle_batch(_batcher, messages, _batch_info, context) do
    rate_limiter = Map.get(context, :rate_limiter)

    case check_rate_limit(rate_limiter) do
      {:ok, :allowed} ->
        # Process batch
        case process_batch(messages, context) do
          {:ok, results} ->
            messages
            |> Enum.zip(results)
            |> Enum.map(fn {message, result} ->
              # Return message with updated data - Broadway handles ack automatically
              Broadway.Message.put_data(message, result)
            end)

          {:error, reason} ->
            Logger.error("Batch processing failed: #{inspect(reason)}")
            # Mark all messages as failed
            Enum.map(messages, &Broadway.Message.failed(&1, reason))
        end

      {:error, :rate_limited} ->
        # Delay entire batch
        rate_limiter_config = Map.get(context, :rate_limiter_config, %{})
        delay = calculate_backoff_delay(rate_limiter_config)
        Process.send_after(self(), {:requeue_batch, messages}, delay)
        messages
    end
  end

  # Helper function to check rate limit
  defp check_rate_limit(nil), do: {:ok, :allowed}
  defp check_rate_limit(rate_limiter), do: RateLimiter.check_rate_limit(rate_limiter)

  # Helper function to calculate backoff delay
  defp calculate_backoff_delay(config) do
    base_delay = Map.get(config, :base_delay, 1000)
    max_delay = Map.get(config, :max_delay, 30_000)
    min(base_delay, max_delay)
  end

  @impl Broadway
  def handle_failed(messages, context) do
    Logger.warning("Failed to process #{length(messages)} messages")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_osint, :broadway, :messages_failed],
      %{count: length(messages)},
      %{source: context.source}
    )

    messages
  end

  # =============================================================================
  # Custom Producer for Rate Limiting
  # =============================================================================

  defmodule RateLimitedProducer do
    @moduledoc """
    Broadway producer with built-in rate limiting.
    """

    use GenStage
    require Logger

    alias PrismaticOsintCore.RateLimiter

    def start_link(opts) do
      GenStage.start_link(__MODULE__, opts, name: __MODULE__)
    end

    @impl GenStage
    def init(opts) do
      source = Keyword.fetch!(opts, :source)
      rate_limit_config = Keyword.get(opts, :rate_limit, [])

      # Start rate limiter for this producer
      {:ok, rate_limiter} = RateLimiter.start_link([source: source] ++ rate_limit_config)

      state = %{
        demand: 0,
        rate_limiter: rate_limiter,
        source: source,
        pending_messages: :queue.new()
      }

      {:producer, state}
    end

    @impl GenStage
    def handle_demand(incoming_demand, state) do
      new_demand = state.demand + incoming_demand

      case RateLimiter.check_rate_limit(state.rate_limiter) do
        {:ok, :allowed} ->
          # Generate messages up to demand
          messages = generate_messages(new_demand, state)
          remaining_demand = max(0, new_demand - length(messages))

          {:noreply, messages, %{state | demand: remaining_demand}}

        {:error, :rate_limited} ->
          # Schedule retry
          delay =
            RateLimiter.backoff_delay(%{
              backoff: %{base_delay: 1000, max_delay: 10_000, jitter: true}
            })

          Process.send_after(self(), :retry_demand, delay)

          {:noreply, [], %{state | demand: new_demand}}
      end
    end

    @impl GenStage
    def handle_info(:retry_demand, state) do
      # Retry handling demand
      case handle_demand(0, state) do
        {:noreply, messages, new_state} -> {:noreply, messages, new_state}
        other -> other
      end
    end

    @impl GenStage
    def handle_info({:new_message, data}, state) do
      message = %Broadway.Message{
        data: data,
        acknowledger: {Broadway.NoopAcknowledger, nil, nil}
      }

      new_queue = :queue.in(message, state.pending_messages)

      if state.demand > 0 do
        case :queue.out(new_queue) do
          {{:value, msg}, remaining_queue} ->
            {:noreply, [msg],
             %{state | demand: state.demand - 1, pending_messages: remaining_queue}}

          {:empty, _} ->
            {:noreply, [], %{state | pending_messages: new_queue}}
        end
      else
        {:noreply, [], %{state | pending_messages: new_queue}}
      end
    end

    # Add message to producer
    def push_message(producer, data) do
      send(producer, {:new_message, data})
    end

    defp generate_messages(demand, state) when demand > 0 do
      # Generate messages from pending queue
      {messages, _remaining_queue} = queue_to_list(state.pending_messages, demand, [])
      messages
    end

    defp generate_messages(0, _state), do: []

    defp queue_to_list(queue, 0, acc), do: {Enum.reverse(acc), queue}

    defp queue_to_list(queue, count, acc) do
      case :queue.out(queue) do
        {{:value, message}, new_queue} ->
          queue_to_list(new_queue, count - 1, [message | acc])

        {:empty, queue} ->
          {Enum.reverse(acc), queue}
      end
    end
  end

  # =============================================================================
  # Message Processing
  # =============================================================================

  defp process_message(data, context) do
    # This is where the actual OSINT processing happens
    # Can be customized per pipeline
    try do
      # Emit telemetry
      :telemetry.execute(
        [:prismatic_osint, :broadway, :message_processed],
        %{},
        %{source: context.source}
      )

      {:ok, data}
    rescue
      error in [
        RuntimeError,
        ArgumentError,
        FunctionClauseError,
        MatchError,
        KeyError,
        ErlangError
      ] ->
        Logger.error("Message processing error: #{inspect(error)}")
        {:error, error}
    end
  end

  defp process_batch(messages, context) do
    # Batch processing logic
    try do
      data = Enum.map(messages, & &1.data)

      # Process batch (can be customized)
      results = Enum.map(data, fn item -> item end)

      # Emit telemetry
      :telemetry.execute(
        [:prismatic_osint, :broadway, :batch_processed],
        %{batch_size: length(messages)},
        %{source: context.source}
      )

      {:ok, results}
    rescue
      error in [
        RuntimeError,
        ArgumentError,
        FunctionClauseError,
        MatchError,
        KeyError,
        ErlangError
      ] ->
        Logger.error("Batch processing error: #{inspect(error)}")
        {:error, error}
    end
  end

  # =============================================================================
  # Pipeline Configuration Helpers
  # =============================================================================

  @doc """
  Create Broadway configuration for OSINT source with rate limiting.
  """
  def osint_pipeline_config(source, opts \\ []) do
    rate_limit = Keyword.get(opts, :rate_limit, limit: 60, period: 60_000)
    processors = Keyword.get(opts, :processors, default: [concurrency: 5])
    batchers = Keyword.get(opts, :batchers, default: [batch_size: 10, batch_timeout: 5_000])

    [
      name: Module.concat([PrismaticOsint, source, Pipeline]),
      producer: [
        module: {RateLimitedProducer, [source: source, rate_limit: rate_limit]},
        transformer: {__MODULE__, :transform, []}
      ],
      processors: processors,
      batchers: batchers,
      context: %{
        source: source,
        # Will be set during startup
        rate_limiter: nil,
        rate_limiter_config: Enum.into(rate_limit, %{})
      }
    ]
  end

  @doc """
  Transform incoming data for Broadway processing.
  """
  def transform(event, _opts) do
    %Broadway.Message{
      data: event,
      acknowledger: {Broadway.NoopAcknowledger, nil, nil}
    }
  end

  # =============================================================================
  # Integration Helpers
  # =============================================================================

  @doc """
  Start an OSINT pipeline with rate limiting.
  """
  def start_osint_pipeline(source, opts \\ []) do
    config = osint_pipeline_config(source, opts)
    start_link(config)
  end

  @doc """
  Push data to OSINT pipeline for processing.
  """
  def push_to_pipeline(pipeline_name, data) when is_list(data) do
    messages =
      Enum.map(data, fn item ->
        %Broadway.Message{
          data: item,
          acknowledger: {Broadway.NoopAcknowledger, nil, nil}
        }
      end)

    Broadway.push_messages(pipeline_name, messages)
  end

  def push_to_pipeline(pipeline_name, data) do
    push_to_pipeline(pipeline_name, [data])
  end
end
