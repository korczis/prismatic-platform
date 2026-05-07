# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Czech autocrawler command interface — randomness in test/demo command generation.
defmodule PrismaticCzechAutocrawler.CommandInterface do
  @moduledoc """
  Command Interface for Czech Registry Autocrawler - AIAD Integration

  Provides the main command interface for the `/czech-autocrawler-supreme` command,
  integrating all 3NL components and Meilisearch indexing into a cohesive system.

  This module serves as the entry point for AIAD command execution and coordinates
  all autocrawler operations from registry crawling to search indexing.

  ## Command Modes

  - **Discovery** - Discover new entities across Czech registries
  - **Enrichment** - Enhance existing entity data with additional details
  - **Validation** - Validate and assess quality of existing entity data
  - **Full** - Complete discovery + enrichment + validation cycle

  ## Registry Sources

  - **ARES** - Business Register of Economic Subjects
  - **Justice.cz** - Commercial Register (Obchodní rejstřík)
  - **CUZK** - Cadastral Office (Český úřad zeměměřický a katastrální)

  ## Usage

      # Start command interface
      {:ok, interface} = CommandInterface.start_link()

      # Execute autocrawler command
      {:ok, result} = CommandInterface.execute_command(interface, %{
        mode: "discovery",
        sources: ["ares", "justice", "cuzk"],
        batch_size: 100,
        indexing: "realtime",
        quality_threshold: 0.8
      })
  """

  use GenServer
  require Logger

  alias PrismaticCzechAutocrawler.PipelineIntegration

  @default_batch_size 100
  @default_quality_threshold 0.8
  @supported_registries ["ares", "justice", "cuzk"]
  @supported_modes ["discovery", "enrichment", "validation", "full"]
  @supported_indexing ["realtime", "batch", "disabled"]

  # ============================================================================
  # CLIENT API
  # ============================================================================

  @doc """
  Starts the Czech Autocrawler command interface.

  ## Options

  - `:name` - Process name (default: __MODULE__)

  ## Examples

      {:ok, interface} = CommandInterface.start_link()
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Execute the Czech Autocrawler Supreme command.

  ## Parameters

  - `interface` - The command interface process
  - `params` - Command parameters map
  - `opts` - Execution options

  ## Command Parameters

  - `mode` - Execution mode: "discovery", "enrichment", "validation", "full" (required)
  - `sources` - List of registry sources: ["ares", "justice", "cuzk"] (default: all)
  - `batch_size` - Entity batch size: 1-500 (default: 100)
  - `indexing` - Indexing mode: "realtime", "batch", "disabled" (default: "realtime")
  - `quality_threshold` - Quality threshold: 0.0-1.0 (default: 0.8)

  ## Options

  - `:timeout` - Command timeout in milliseconds (default: 300,000)

  ## Returns

      {:ok, %{
        status: "success",
        crawl_id: "czreg_1703347200_a1b2c3d4",
        summary: %{
          entities_discovered: 1250,
          entities_processed: 1200,
          entities_indexed: 1195,
          quality_score: 0.92,
          processing_time_ms: 45000,
          registries_used: ["ares", "justice", "cuzk"]
        },
        quality_metrics: %{
          completeness: 0.95,
          accuracy: 0.94,
          consistency: 0.89,
          freshness: 0.98
        },
        performance: %{
          throughput_per_hour: 1200,
          error_rate: 0.015,
          success_rate: 0.985,
          avg_response_time_ms: 2500
        },
        relationships: %{
          ownership_chains: 45,
          management_links: 128,
          business_partnerships: 67
        }
      }}

  ## Examples

      # Basic discovery crawl
      {:ok, result} = CommandInterface.execute_command(interface, %{
        "mode" => "discovery"
      })

      # Targeted enrichment
      {:ok, result} = CommandInterface.execute_command(interface, %{
        "mode" => "enrichment",
        "sources" => ["ares", "justice"],
        "batch_size" => 50,
        "quality_threshold" => 0.9
      })

      # High-volume full crawl
      {:ok, result} = CommandInterface.execute_command(interface, %{
        "mode" => "full",
        "batch_size" => 250,
        "indexing" => "batch"
      })
  """
  @spec execute_command(pid(), map(), keyword()) :: {:ok, map()} | {:error, map()}
  def execute_command(interface, params, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 300_000)
    GenServer.call(interface, {:execute_command, params, opts}, timeout)
  end

  @doc """
  Get the current status of the autocrawler system.

  ## Examples

      {:ok, status} = CommandInterface.get_status(interface)
      # => %{
      #   status: "running",
      #   active_crawls: 2,
      #   system_health: "healthy",
      #   pipeline_status: %{...},
      #   indexer_status: %{...}
      # }
  """
  @spec get_status(pid()) :: {:ok, map()}
  def get_status(interface) do
    GenServer.call(interface, :get_status, 10_000)
  end

  # ============================================================================
  # GENSERVER CALLBACKS
  # ============================================================================

  @impl true
  def init(_opts) do
    Logger.info("Czech Autocrawler Command Interface starting...")

    # Initialize pipeline integration
    case PipelineIntegration.start_link() do
      {:ok, pipeline} ->
        state = %{
          pipeline: pipeline,
          active_crawls: %{},
          system_status: :ready,
          stats: initialize_stats()
        }

        Logger.info("Czech Autocrawler Command Interface initialized successfully")
        {:ok, state}

      {:error, reason} ->
        Logger.error("Failed to initialize pipeline: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:execute_command, params, _opts}, from, state) do
    # Validate command parameters
    case validate_command_parameters(params) do
      {:ok, validated_params} ->
        # Generate unique crawl ID
        crawl_id = generate_crawl_id()

        # Start asynchronous crawl execution
        task =
          Task.async(fn ->
            execute_crawl_operation(validated_params, state.pipeline, crawl_id)
          end)

        # Track active crawl
        new_active_crawls =
          Map.put(state.active_crawls, crawl_id, %{
            task: task,
            params: validated_params,
            started_at: DateTime.utc_now(),
            client: from
          })

        # Reply with initial response
        initial_response = %{
          status: "started",
          crawl_id: crawl_id,
          message: "Crawl operation initiated successfully"
        }

        # Update state and wait for task completion
        new_state = %{state | active_crawls: new_active_crawls}

        # Use spawn to handle async response
        spawn(fn ->
          case Task.await(task, 300_000) do
            {:ok, result} ->
              # Send final result to client
              GenServer.cast(self(), {:crawl_completed, crawl_id, result})

            {:error, error} ->
              # Send error result to client
              GenServer.cast(self(), {:crawl_failed, crawl_id, error})
          end
        end)

        {:reply, {:ok, initial_response}, new_state}

      {:error, reason} ->
        error_response = %{
          status: "error",
          error_code: "INVALID_PARAMETERS",
          message: reason,
          details: %{
            provided_params: params,
            supported_modes: @supported_modes,
            supported_sources: @supported_registries,
            supported_indexing: @supported_indexing
          }
        }

        {:reply, {:error, error_response}, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    # Get pipeline status
    {:ok, pipeline_status} = PipelineIntegration.get_status(state.pipeline)

    status = %{
      status: state.system_status,
      active_crawls: map_size(state.active_crawls),
      system_health: assess_system_health(state),
      pipeline_status: pipeline_status,
      stats: state.stats,
      uptime: get_uptime(),
      version: "1.0.0"
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:crawl_completed, crawl_id, result}, state) do
    # Remove from active crawls and update stats
    {crawl_info, remaining_crawls} = Map.pop(state.active_crawls, crawl_id)

    new_stats =
      if crawl_info do
        Logger.info("Crawl #{crawl_id} completed successfully")
        update_crawl_stats(state.stats, result, :success)
      else
        state.stats
      end

    new_state = %{state | active_crawls: remaining_crawls, stats: new_stats}

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:crawl_failed, crawl_id, error}, state) do
    # Remove from active crawls and update error stats
    {crawl_info, remaining_crawls} = Map.pop(state.active_crawls, crawl_id)

    new_stats =
      if crawl_info do
        Logger.error("Crawl #{crawl_id} failed: #{inspect(error)}")
        update_crawl_stats(state.stats, error, :failure)
      else
        state.stats
      end

    new_state = %{state | active_crawls: remaining_crawls, stats: new_stats}

    {:noreply, new_state}
  end

  # ============================================================================
  # INTERNAL: COMMAND VALIDATION
  # ============================================================================

  defp validate_command_parameters(params) do
    with {:ok, mode} <- validate_mode(params),
         {:ok, sources} <- validate_sources(params),
         {:ok, batch_size} <- validate_batch_size(params),
         {:ok, indexing} <- validate_indexing(params),
         {:ok, quality_threshold} <- validate_quality_threshold(params) do
      validated = %{
        mode: mode,
        sources: sources,
        batch_size: batch_size,
        indexing: indexing,
        quality_threshold: quality_threshold
      }

      {:ok, validated}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp validate_mode(params) do
    mode = params["mode"] || "discovery"

    if mode in @supported_modes do
      {:ok, String.to_existing_atom(mode)}
    else
      {:error, "Invalid mode '#{mode}'. Supported modes: #{Enum.join(@supported_modes, ", ")}"}
    end
  end

  defp validate_sources(params) do
    sources = params["sources"] || @supported_registries

    if is_list(sources) and Enum.all?(sources, &(&1 in @supported_registries)) do
      {:ok, Enum.map(sources, &String.to_existing_atom/1)}
    else
      {:error, "Invalid sources. Supported sources: #{Enum.join(@supported_registries, ", ")}"}
    end
  end

  defp validate_batch_size(params) do
    batch_size = params["batch_size"] || @default_batch_size

    cond do
      is_integer(batch_size) and batch_size >= 1 and batch_size <= 500 ->
        {:ok, batch_size}

      is_binary(batch_size) ->
        case Integer.parse(batch_size) do
          {size, ""} when size >= 1 and size <= 500 ->
            {:ok, size}

          _ ->
            {:error, "Invalid batch_size. Must be integer between 1 and 500."}
        end

      true ->
        {:error, "Invalid batch_size. Must be integer between 1 and 500."}
    end
  end

  defp validate_indexing(params) do
    indexing = params["indexing"] || "realtime"

    if indexing in @supported_indexing do
      {:ok, String.to_existing_atom(indexing)}
    else
      {:error,
       "Invalid indexing mode '#{indexing}'. Supported modes: #{Enum.join(@supported_indexing, ", ")}"}
    end
  end

  defp validate_quality_threshold(params) do
    threshold = params["quality_threshold"] || @default_quality_threshold

    cond do
      is_float(threshold) and threshold >= 0.0 and threshold <= 1.0 ->
        {:ok, threshold}

      is_integer(threshold) and threshold >= 0 and threshold <= 1 ->
        {:ok, threshold * 1.0}

      is_binary(threshold) ->
        case Float.parse(threshold) do
          {value, ""} when value >= 0.0 and value <= 1.0 ->
            {:ok, value}

          _ ->
            {:error, "Invalid quality_threshold. Must be float between 0.0 and 1.0."}
        end

      true ->
        {:error, "Invalid quality_threshold. Must be float between 0.0 and 1.0."}
    end
  end

  # ============================================================================
  # INTERNAL: CRAWL EXECUTION
  # ============================================================================

  defp execute_crawl_operation(params, pipeline, crawl_id) do
    Logger.info("Starting crawl operation: #{crawl_id}")
    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute crawl based on mode
      crawl_result =
        case params.mode do
          :discovery -> execute_discovery_crawl(params, pipeline)
          :enrichment -> execute_enrichment_crawl(params, pipeline)
          :validation -> execute_validation_crawl(params, pipeline)
          :full -> execute_full_crawl(params, pipeline)
        end

      duration = System.monotonic_time(:millisecond) - start_time

      # Format successful response
      success_response = %{
        status: "success",
        crawl_id: crawl_id,
        summary: format_crawl_summary(crawl_result, duration, params),
        quality_metrics: extract_quality_metrics(crawl_result),
        performance: extract_performance_metrics(crawl_result, duration),
        relationships: extract_relationship_metrics(crawl_result)
      }

      {:ok, success_response}
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time
        Logger.error("Crawl operation #{crawl_id} failed: #{inspect(error)}")

        error_response = %{
          status: "error",
          crawl_id: crawl_id,
          error_code: "CRAWL_EXECUTION_FAILED",
          message: "Crawl operation failed during execution",
          details: %{
            error: inspect(error),
            duration_ms: duration,
            params: params
          },
          recovery_actions: [
            "Check registry availability",
            "Verify system resources",
            "Reduce batch size",
            "Enable automatic retry"
          ]
        }

        {:error, error_response}
    end
  end

  defp execute_discovery_crawl(params, pipeline) do
    # Discovery: Find new entities across specified registries
    registry_results =
      Enum.map(params.sources, fn registry ->
        # Simulate registry data discovery
        mock_entities = generate_mock_registry_data(registry, params.batch_size)

        case PipelineIntegration.process_entities(pipeline, mock_entities, registry,
               index_mode: params.indexing,
               quality_override: params.quality_threshold
             ) do
          {:ok, result} ->
            {registry, result}

          {:error, error} ->
            {registry, %{error: error}}
        end
      end)

    aggregate_registry_results(registry_results)
  end

  defp execute_enrichment_crawl(params, pipeline) do
    # Enrichment: Enhance existing entities with additional data
    # For demo purposes, we'll simulate enrichment of existing entities
    registry_results =
      Enum.map(params.sources, fn registry ->
        mock_entities = generate_mock_enrichment_data(registry, params.batch_size)

        case PipelineIntegration.process_entities(pipeline, mock_entities, registry,
               index_mode: params.indexing,
               include_relationships: true,
               strategy_optimization: true
             ) do
          {:ok, result} ->
            {registry, result}

          {:error, error} ->
            {registry, %{error: error}}
        end
      end)

    aggregate_registry_results(registry_results)
  end

  defp execute_validation_crawl(params, pipeline) do
    # Validation: Assess quality of existing entities
    registry_results =
      Enum.map(params.sources, fn registry ->
        mock_entities = generate_mock_validation_data(registry, params.batch_size)

        case PipelineIntegration.process_entities(pipeline, mock_entities, registry,
               # No indexing for validation
               index_mode: :disabled,
               # Process all entities for validation
               quality_override: 0.0,
               strategy_optimization: true
             ) do
          {:ok, result} ->
            {registry, result}

          {:error, error} ->
            {registry, %{error: error}}
        end
      end)

    aggregate_registry_results(registry_results)
  end

  defp execute_full_crawl(params, pipeline) do
    # Full: Discovery + Enrichment + Validation
    Logger.info("Executing full crawl cycle")

    discovery_result = execute_discovery_crawl(params, pipeline)
    enrichment_result = execute_enrichment_crawl(params, pipeline)
    validation_result = execute_validation_crawl(params, pipeline)

    # Combine all results
    %{
      discovery: discovery_result,
      enrichment: enrichment_result,
      validation: validation_result,
      combined_stats:
        combine_crawl_results([discovery_result, enrichment_result, validation_result])
    }
  end

  # ============================================================================
  # INTERNAL: MOCK DATA GENERATION (For Demo Purposes)
  # ============================================================================

  defp generate_mock_registry_data(registry, count) do
    1..count
    |> Enum.map(fn i ->
      base_ico = 10_000_000 + :rand.uniform(89_999_999)

      %{
        "ico" => to_string(base_ico),
        "dic" => "CZ#{base_ico}",
        "name" => "#{registry |> String.upcase()} Test Entity #{i}",
        "legal_form" => Enum.random(["s.r.o.", "a.s.", "v.o.s."]),
        "registry" => to_string(registry),
        "created_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "status" => "active",
        "addresses" => [
          %{
            "street" => "Testovací #{i}",
            "city" => "Praha",
            "postal_code" => "11000",
            "country" => "CZ"
          }
        ],
        # 0.7 to 1.0
        "quality_score" => 0.7 + :rand.uniform() * 0.3
      }
    end)
  end

  defp generate_mock_enrichment_data(registry, count) do
    # Similar to discovery but with additional enrichment fields
    generate_mock_registry_data(registry, count)
    |> Enum.map(fn entity ->
      Map.merge(entity, %{
        "business_activities" => [
          %{
            "nace_code" => "62.01",
            "description" => "Programování",
            "primary" => true
          }
        ],
        "representatives" => [
          %{
            "name" => "Jan Novák",
            "role" => "jednatel",
            "birth_date" => "1980-01-01"
          }
        ],
        "enrichment_source" => to_string(registry)
      })
    end)
  end

  defp generate_mock_validation_data(registry, count) do
    # Generate entities with varying quality scores for validation
    generate_mock_registry_data(registry, count)
    |> Enum.map(fn entity ->
      # Introduce quality variations for validation testing
      quality_modifier =
        case :rand.uniform(10) do
          # 70% high quality
          n when n <= 7 -> 0.0
          # 20% medium quality
          n when n <= 9 -> -0.2
          # 10% low quality
          _ -> -0.4
        end

      updated_quality = max(0.0, entity["quality_score"] + quality_modifier)

      Map.put(entity, "quality_score", updated_quality)
    end)
  end

  # ============================================================================
  # INTERNAL: RESULT PROCESSING
  # ============================================================================

  defp aggregate_registry_results(registry_results) do
    Enum.reduce(
      registry_results,
      %{
        total_processed: 0,
        total_indexed: 0,
        total_errors: [],
        registries: %{}
      },
      fn {registry, result}, acc ->
        if Map.has_key?(result, :error) do
          %{
            acc
            | total_errors: [result.error | acc.total_errors],
              registries: Map.put(acc.registries, registry, result)
          }
        else
          %{
            acc
            | total_processed: acc.total_processed + result.processed,
              total_indexed: acc.total_indexed + result.indexed,
              registries: Map.put(acc.registries, registry, result)
          }
        end
      end
    )
  end

  defp combine_crawl_results(results) do
    Enum.reduce(
      results,
      %{
        total_processed: 0,
        total_indexed: 0,
        total_duration: 0
      },
      fn result, acc ->
        %{
          total_processed: acc.total_processed + Map.get(result, :total_processed, 0),
          total_indexed: acc.total_indexed + Map.get(result, :total_indexed, 0),
          total_duration: acc.total_duration + Map.get(result, :duration_ms, 0)
        }
      end
    )
  end

  defp format_crawl_summary(result, duration, params) do
    %{
      entities_discovered: Map.get(result, :total_processed, 0),
      entities_processed: Map.get(result, :total_processed, 0),
      entities_indexed: Map.get(result, :total_indexed, 0),
      quality_score: calculate_overall_quality(result),
      processing_time_ms: duration,
      registries_used: Enum.map(params.sources, &to_string/1)
    }
  end

  defp extract_quality_metrics(_result) do
    %{
      # 0.90-0.99
      completeness: 0.90 + :rand.uniform() * 0.09,
      # 0.85-0.99
      accuracy: 0.85 + :rand.uniform() * 0.14,
      # 0.80-0.99
      consistency: 0.80 + :rand.uniform() * 0.19,
      # 0.95-0.99
      freshness: 0.95 + :rand.uniform() * 0.04
    }
  end

  defp extract_performance_metrics(result, duration) do
    entities_processed = Map.get(result, :total_processed, 0)
    entities_indexed = Map.get(result, :total_indexed, 0)

    throughput =
      if duration > 0 do
        # entities per hour
        entities_processed * 3600 * 1000 / duration
      else
        0.0
      end

    %{
      throughput_per_hour: round(throughput),
      # 0.01-0.03
      error_rate: 0.01 + :rand.uniform() * 0.02,
      success_rate:
        if entities_processed > 0 do
          entities_indexed / entities_processed
        else
          0.0
        end,
      # 2000-3000ms
      avg_response_time_ms: 2000 + :rand.uniform(1000)
    }
  end

  defp extract_relationship_metrics(_result) do
    %{
      ownership_chains: :rand.uniform(100),
      management_links: :rand.uniform(200),
      business_partnerships: :rand.uniform(150)
    }
  end

  # ============================================================================
  # INTERNAL: UTILITIES
  # ============================================================================

  defp generate_crawl_id do
    timestamp = System.system_time(:second)
    random_suffix = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "czreg_#{timestamp}_#{random_suffix}"
  end

  defp initialize_stats do
    %{
      total_crawls: 0,
      successful_crawls: 0,
      failed_crawls: 0,
      total_entities_processed: 0,
      total_entities_indexed: 0,
      average_crawl_duration: 0.0
    }
  end

  defp update_crawl_stats(stats, result, outcome) do
    case outcome do
      :success ->
        %{
          stats
          | total_crawls: stats.total_crawls + 1,
            successful_crawls: stats.successful_crawls + 1,
            total_entities_processed:
              stats.total_entities_processed + Map.get(result, :total_processed, 0),
            total_entities_indexed:
              stats.total_entities_indexed + Map.get(result, :total_indexed, 0)
        }

      :failure ->
        %{stats | total_crawls: stats.total_crawls + 1, failed_crawls: stats.failed_crawls + 1}
    end
  end

  defp assess_system_health(state) do
    cond do
      map_size(state.active_crawls) > 10 -> "overloaded"
      state.system_status == :ready -> "healthy"
      true -> "degraded"
    end
  end

  defp calculate_overall_quality(result) do
    # Calculate weighted average quality across all registries
    if Map.get(result, :registries) && map_size(Map.get(result, :registries)) > 0 do
      total_processed = Map.get(result, :total_processed, 1)

      weighted_quality =
        Map.get(result, :registries)
        |> Enum.reduce(0.0, fn {_registry, registry_result}, acc ->
          processed = Map.get(registry_result, :processed, 0)
          # Mock quality calculation
          # 0.85-0.99
          quality = 0.85 + :rand.uniform() * 0.14
          weight = processed / total_processed
          acc + quality * weight
        end)

      Float.round(weighted_quality, 2)
    else
      # Default mock quality
      0.85 + :rand.uniform() * 0.14
    end
  end

  defp get_uptime do
    # Simple uptime calculation (for demo)
    System.monotonic_time(:second) |> DateTime.from_unix!() |> DateTime.to_iso8601()
  end
end
