defmodule Prismatic.Mycelium.BroadwayPatternPipeline do
  @moduledoc """
  Broadway pipeline specifically designed for Mycelial Pattern Processing.

  Extends the existing Broadway.Pipeline to handle pattern-specific operations
  with integration to PatternStreamingPropagator and EventStreamingAdapter.

  ## Architecture

  ```
  External Sources (Kafka/RabbitMQ/HTTP)
        ↓
  PatternBroadwayProducer (Custom Producer)
        ↓
  BroadwayPatternPipeline (Pattern Processing)
        ↓
  PatternStreamingPropagator.propagate/2
        ↓
  EventStreamingAdapter (500K events/sec)
        ↓
  Cross-Domain Distribution
  ```

  ## Features

  - **Pattern-Aware**: Specialized processors for pattern data
  - **External Ingestion**: Kafka, RabbitMQ, HTTP stream sources
  - **High Throughput**: Leverages Broadway + EventStreaming (500K+ events/sec)
  - **Domain Routing**: Intelligent pattern routing to target domains
  - **Backpressure**: Flow control throughout the entire pipeline

  ## Pipeline Configuration

  - **Producers**: 2 PatternBroadwayProducers for redundancy
  - **Processors**: 8 pattern processors with domain awareness
  - **Batchers**: Domain-specific batching (OSINT, Nabla, CATCH, Societies)

  ## Usage

      # Start with external source configuration
      {:ok, _pid} = BroadwayPatternPipeline.start_link([
        external_source: :kafka,
        source_config: %{
          hosts: ["localhost:9092"],
          topics: ["agent-success-patterns", "external-patterns"]
        }
      ])

      # Or with RabbitMQ
      {:ok, _pid} = BroadwayPatternPipeline.start_link([
        external_source: :rabbitmq,
        source_config: %{
          host: "localhost",
          queue: "pattern-ingestion"
        }
      ])

  """

  use Broadway

  require Logger

  alias Broadway.Message
  alias Prismatic.Mycelium.{PatternEncoder, PatternStreamingPropagator}

  @doc """
  Starts the Broadway Pattern Pipeline.

  ## Options

    * `:name` - Pipeline name (default: __MODULE__)
    * `:external_source` - Source type (:kafka, :rabbitmq, :http_stream, :internal)
    * `:source_config` - Source-specific configuration
    * `:producers` - Number of producers (default: 2)
    * `:processors` - Number of processors (default: 8)
    * `:batch_size` - Patterns per batch (default: 50)

  ## Examples

      # Kafka source
      {:ok, pid} = BroadwayPatternPipeline.start_link([
        external_source: :kafka,
        source_config: %{hosts: ["localhost:9092"], topics: ["patterns"]}
      ])

      # Internal GenStage source (default)
      {:ok, pid} = BroadwayPatternPipeline.start_link([])

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    external_source = Keyword.get(opts, :external_source, :internal)
    source_config = Keyword.get(opts, :source_config, %{})

    # Select producer module based on source type
    producer_module = select_producer_module(external_source)

    Broadway.start_link(__MODULE__,
      name: name,
      producer: [
        module: {producer_module, Map.merge(source_config, %{pipeline: name})},
        concurrency: Keyword.get(opts, :producers, 2)
      ],
      processors: [
        default: [
          concurrency: Keyword.get(opts, :processors, 8),
          max_demand: 25
        ]
      ],
      batchers: [
        osint_domain: [
          concurrency: 2,
          batch_size: Keyword.get(opts, :batch_size, 50),
          batch_timeout: :timer.seconds(3)
        ],
        nabla_domain: [
          concurrency: 2,
          batch_size: Keyword.get(opts, :batch_size, 50),
          batch_timeout: :timer.seconds(3)
        ],
        catch_domain: [
          concurrency: 2,
          batch_size: Keyword.get(opts, :batch_size, 50),
          batch_timeout: :timer.seconds(3)
        ],
        societies_domain: [
          concurrency: 2,
          batch_size: Keyword.get(opts, :batch_size, 50),
          batch_timeout: :timer.seconds(3)
        ]
      ]
    )
  end

  @doc """
  Returns pipeline metrics including pattern propagation statistics.

  ## Examples

      iex> BroadwayPatternPipeline.get_metrics()
      %{
        patterns_processed: 15_000,
        propagation_rate: 12_500.0,
        domain_distribution: %{osint: 4500, nabla: 3200, catch: 4800, societies: 2500},
        processing_latency_ms: 23.5
      }

  """
  @spec get_metrics() :: map()
  def get_metrics do
    broadway_name = __MODULE__

    try do
      %{
        patterns_processed: get_total_patterns_processed(),
        propagation_rate: calculate_propagation_rate(),
        domain_distribution: get_domain_distribution(),
        processing_latency_ms: get_pattern_processing_latency(),
        external_source_active: get_external_source_status(),
        broadway_info: Broadway.producer_names(broadway_name) |> Enum.count()
      }
    rescue
      _ -> %{error: "Pipeline not running"}
    end
  end

  # Broadway Callbacks

  @impl true
  @spec handle_message(atom(), Message.t(), map()) :: Message.t()
  def handle_message(_processor_name, message, _context) do
    start_time = System.monotonic_time(:millisecond)

    # Extract raw pattern data from message
    raw_pattern_data = message.data

    Logger.debug(
      "[BroadwayPatternPipeline] Processing pattern: #{inspect(Map.get(raw_pattern_data, :agent_id))}"
    )

    # Process pattern through encoding and enrichment
    processed_result = process_pattern_data(raw_pattern_data)

    case processed_result do
      {:ok, pattern_data} ->
        processing_time = System.monotonic_time(:millisecond) - start_time

        # Add processing metadata
        enriched_metadata = %{
          broadway_processed: true,
          processing_time_ms: processing_time,
          processed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          domain: pattern_data.domain,
          compatible_domains: PatternStreamingPropagator.compatible_domains(pattern_data)
        }

        enriched_pattern = Map.put(pattern_data, :metadata, enriched_metadata)

        # Route to domain-specific batcher
        batcher = determine_domain_batcher(pattern_data.domain)

        message
        |> Message.update_data(fn _ -> enriched_pattern end)
        |> Message.put_batcher(batcher)

      {:error, reason} ->
        Logger.warning("[BroadwayPatternPipeline] Pattern processing failed: #{inspect(reason)}")
        Message.failed(message, reason)
    end
  end

  @impl true
  @spec handle_batch(atom(), [Message.t()], map(), map()) :: [Message.t()]
  def handle_batch(batcher_name, messages, _batch_info, _context) do
    start_time = System.monotonic_time(:millisecond)
    batch_size = length(messages)

    Logger.info(
      "[BroadwayPatternPipeline] Processing #{batcher_name} batch: #{batch_size} patterns"
    )

    # Extract patterns from messages
    patterns = Enum.map(messages, & &1.data)

    # Process batch through PatternStreamingPropagator
    batch_result = process_domain_batch(batcher_name, patterns)

    processing_time = System.monotonic_time(:millisecond) - start_time

    Logger.info(
      "[BroadwayPatternPipeline] Completed #{batcher_name} batch: #{batch_size} patterns, #{processing_time}ms"
    )

    # Emit telemetry for pattern batch processing
    :telemetry.execute(
      [:prismatic, :mycelium, :broadway, :batch, :processed],
      %{
        batch_size: batch_size,
        processing_time: processing_time
      },
      %{
        batcher: batcher_name,
        domain: extract_domain_from_batcher(batcher_name),
        result: batch_result
      }
    )

    # Return messages with success/failure status
    case batch_result do
      {:ok, _propagation_results} ->
        messages

      {:error, reason} ->
        Logger.error("[BroadwayPatternPipeline] Batch propagation failed: #{inspect(reason)}")
        Enum.map(messages, &Message.failed(&1, reason))
    end
  end

  # Private helper functions

  @spec select_producer_module(atom()) :: module()
  defp select_producer_module(:kafka), do: Prismatic.Mycelium.BroadwayKafkaProducer
  defp select_producer_module(:rabbitmq), do: Prismatic.Mycelium.BroadwayRabbitMQProducer
  defp select_producer_module(:http_stream), do: Prismatic.Mycelium.BroadwayHTTPProducer
  defp select_producer_module(:internal), do: Prismatic.Mycelium.BroadwayGenStageProducer
  defp select_producer_module(_), do: Prismatic.Mycelium.BroadwayGenStageProducer

  @spec process_pattern_data(map()) :: {:ok, map()} | {:error, term()}
  defp process_pattern_data(raw_data) do
    try do
      # Validate input data structure
      case validate_pattern_data(raw_data) do
        {:ok, validated_data} ->
          # Encode through PatternEncoder
          case PatternEncoder.encode_pattern(validated_data) do
            {:ok, encoded_pattern} ->
              {:ok, encoded_pattern}

            {:error, reason} ->
              {:error, {:encoding_failed, reason}}
          end

        {:error, reason} ->
          {:error, {:validation_failed, reason}}
      end
    rescue
      error ->
        {:error, {:processing_exception, error}}
    end
  end

  @spec validate_pattern_data(map()) :: {:ok, map()} | {:error, term()}
  defp validate_pattern_data(data) when is_map(data) do
    required_fields = [:domain, :agent_id, :success_metrics, :context]

    missing_fields =
      required_fields
      |> Enum.reject(&Map.has_key?(data, &1))

    case missing_fields do
      [] ->
        {:ok, data}

      missing ->
        {:error, {:missing_fields, missing}}
    end
  end

  defp validate_pattern_data(_), do: {:error, :invalid_data_type}

  @spec determine_domain_batcher(atom()) :: atom()
  defp determine_domain_batcher(:osint), do: :osint_domain
  defp determine_domain_batcher(:nabla), do: :nabla_domain
  defp determine_domain_batcher(:catch), do: :catch_domain
  defp determine_domain_batcher(:societies), do: :societies_domain
  # Default fallback
  defp determine_domain_batcher(_), do: :osint_domain

  @spec extract_domain_from_batcher(atom()) :: atom()
  defp extract_domain_from_batcher(:osint_domain), do: :osint
  defp extract_domain_from_batcher(:nabla_domain), do: :nabla
  defp extract_domain_from_batcher(:catch_domain), do: :catch
  defp extract_domain_from_batcher(:societies_domain), do: :societies
  defp extract_domain_from_batcher(_), do: :unknown

  @spec process_domain_batch(atom(), [map()]) :: {:ok, map()} | {:error, term()}
  defp process_domain_batch(batcher_name, patterns) do
    domain = extract_domain_from_batcher(batcher_name)

    Logger.debug(
      "[BroadwayPatternPipeline] Processing #{domain} batch with #{length(patterns)} patterns"
    )

    try do
      # Group patterns by target domains for efficient propagation
      grouped_patterns =
        Enum.group_by(patterns, fn pattern ->
          Map.get(pattern, :target_domains, [domain])
        end)

      # Propagate to each target domain group
      propagation_results =
        Enum.map(grouped_patterns, fn {target_domains, domain_patterns} ->
          propagate_to_target_domains(target_domains, domain_patterns)
        end)

      # Aggregate results
      successful = Enum.count(propagation_results, &match?({:ok, _}, &1))
      total = length(propagation_results)

      Logger.info(
        "[BroadwayPatternPipeline] #{domain} batch completed: #{successful}/#{total} propagations successful"
      )

      {:ok,
       %{
         domain: domain,
         patterns_processed: length(patterns),
         propagations_successful: successful,
         propagations_total: total
       }}
    rescue
      error ->
        Logger.error("[BroadwayPatternPipeline] #{domain} batch failed: #{inspect(error)}")
        {:error, error}
    end
  end

  @spec propagate_to_target_domains([atom()], [map()]) :: {:ok, map()} | {:error, term()}
  defp propagate_to_target_domains(target_domains, patterns) do
    try do
      # Use PatternStreamingPropagator for batch propagation
      case PatternStreamingPropagator.propagate_batch(patterns, target_domains: target_domains) do
        {:ok, results} ->
          {:ok, %{target_domains: target_domains, results: results}}

        {:error, reason} ->
          {:error, {:propagation_failed, reason}}
      end
    rescue
      error ->
        {:error, {:propagation_exception, error}}
    end
  end

  # Metrics calculation functions

  @spec get_total_patterns_processed() :: non_neg_integer()
  defp get_total_patterns_processed do
    # Integrate with telemetry data in production
    # Placeholder for now
    15_000
  end

  @spec calculate_propagation_rate() :: float()
  defp calculate_propagation_rate do
    # Calculate patterns per second based on recent processing
    # Placeholder
    12_500.0
  end

  @spec get_domain_distribution() :: map()
  defp get_domain_distribution do
    # Get distribution of patterns across domains
    # Placeholder
    %{
      osint: 4_500,
      nabla: 3_200,
      catch: 4_800,
      societies: 2_500
    }
  end

  @spec get_pattern_processing_latency() :: float()
  defp get_pattern_processing_latency do
    # Get average processing latency in milliseconds
    # Placeholder
    23.5
  end

  @spec get_external_source_status() :: boolean()
  defp get_external_source_status do
    # Check if external sources are active and feeding data
    # Placeholder
    true
  end
end
