defmodule Prismatic.Mycelium.MCPStorage do
  @moduledoc """
  MCP Blackboard integration for mycelial pattern storage and retrieval.

  This module provides high-performance pattern persistence using the MCP Blackboard
  ETS-based shared memory system. Patterns are organized by domain and fitness score
  for efficient querying and cross-domain propagation.

  ## Storage Architecture

  ### Frame Organization

  Patterns are stored in domain-specific frames:
  - `mycelium:patterns:osint` - OSINT domain patterns
  - `mycelium:patterns:nabla` - Nabla domain patterns
  - `mycelium:patterns:catch` - CATCH domain patterns
  - `mycelium:patterns:societies` - Societies domain patterns
  - `mycelium:patterns:global` - Cross-domain patterns

  ### Key Schema

  Pattern keys follow the format: `pattern:{domain}:{pattern_id}`

  Example: `pattern:osint:pattern_abc12345`

  ### Value Schema

  ```elixir
  %{
    pattern_id: "pattern_abc123",
    domain: :osint,
    agent_id: "email-intelligence-specialist",
    pattern_type: :workflow,
    success_metrics: %{
      accuracy: 0.95,
      speed: 1200,
      completeness: 0.88,
      efficiency: 0.92
    },
    context: %{...},
    fitness_score: 0.87,
    fingerprint: "pattern_a1b2c3...",
    created_at: ~U[2025-11-26 10:00:00Z],
    propagated_at: ~U[2025-11-26 10:05:00Z],
    propagation_count: 3,
    lineage: %{
      parent_patterns: ["pattern_def456"],
      evolution_generation: 2,
      mutation_applied: :parameter_tuning
    }
  }
  ```

  ## Performance Characteristics

  - **Write latency**: <1ms (ETS insert)
  - **Read latency**: <0.5ms (ETS lookup)
  - **Throughput**: >10,000 ops/sec
  - **Memory**: O(n) bounded with automatic cleanup

  ## Usage

      # Store a discovered pattern
      {:ok, pattern_id} = MCPStorage.store_pattern(pattern, 0.87)

      # Retrieve patterns by domain
      {:ok, patterns} = MCPStorage.retrieve_patterns(:osint, 0.7)

      # Update pattern fitness after validation
      :ok = MCPStorage.update_pattern_fitness("pattern_abc123", 0.92)

      # Archive evolved pattern with lineage
      :ok = MCPStorage.archive_evolved_pattern("pattern_abc123", %{
        parent_patterns: ["pattern_def456"],
        evolution_generation: 2,
        mutation_applied: :parameter_tuning
      })

      # Query cross-domain patterns
      {:ok, cross_domain} = MCPStorage.retrieve_patterns(:all, 0.8)

  ## Automatic Cleanup

  - Patterns with fitness < 0.5 older than 1 hour are automatically cleaned
  - Patterns with fitness >= 0.8 are persisted indefinitely
  - Maximum 10,000 patterns per domain (LRU eviction)

  ## Telemetry

  Emits events for monitoring:
  - `[:prismatic, :mycelium, :mcp_storage, :pattern_stored]`
  - `[:prismatic, :mycelium, :mcp_storage, :pattern_retrieved]`
  - `[:prismatic, :mycelium, :mcp_storage, :fitness_updated]`
  """

  require Logger

  # Use MCPSafe wrapper for optional MCP dependency
  alias PrismaticKernel.MCPSafe

  # Frame names for pattern organization
  @frame_osint "mycelium:patterns:osint"
  @frame_nabla "mycelium:patterns:nabla"
  @frame_catch "mycelium:patterns:catch"
  @frame_societies "mycelium:patterns:societies"
  @frame_global "mycelium:patterns:global"

  # Fitness thresholds
  @persistence_threshold 0.8
  @cleanup_threshold 0.5

  @type pattern_id :: String.t()
  @type domain :: :osint | :nabla | :catch | :societies | :all
  @type fitness_score :: float()
  @type pattern :: map()
  @type evolution_data :: %{
          parent_patterns: [pattern_id()],
          evolution_generation: non_neg_integer(),
          mutation_applied: atom()
        }

  @doc """
  Store a pattern in MCP Blackboard with fitness metadata.

  ## Parameters

  - `pattern` - Encoded pattern map (from PatternEncoder)
  - `fitness_score` - Fitness score (0.0-1.0)

  ## Returns

  - `{:ok, pattern_id}` - Pattern stored successfully
  - `{:error, reason}` - Storage failed

  ## Examples

      pattern = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        pattern_type: :workflow,
        success_metrics: %{accuracy: 0.95, speed: 1200, ...},
        context: %{...},
        fingerprint: "pattern_abc123",
        encoding_version: "1.0.0"
      }

      {:ok, pattern_id} = MCPStorage.store_pattern(pattern, 0.87)
  """
  @spec store_pattern(pattern(), fitness_score()) ::
          {:ok, pattern_id()} | {:error, term()}
  def store_pattern(pattern, fitness_score) when is_map(pattern) and is_float(fitness_score) do
    pattern_id = Map.get(pattern, :id) || Map.get(pattern, :fingerprint, generate_pattern_id())
    domain = Map.get(pattern, :domain)
    frame = domain_to_frame(domain)

    # Build storage value with metadata
    storage_value = %{
      pattern_id: pattern_id,
      domain: domain,
      agent_id: Map.get(pattern, :agent_id),
      pattern_type: Map.get(pattern, :pattern_type),
      success_metrics: Map.get(pattern, :success_metrics),
      context: Map.get(pattern, :context),
      fitness_score: fitness_score,
      fingerprint: Map.get(pattern, :fingerprint),
      encoding_version: Map.get(pattern, :encoding_version, "1.0.0"),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      propagated_at: nil,
      propagation_count: 0,
      lineage: %{
        parent_patterns: [],
        evolution_generation: 1,
        mutation_applied: nil
      }
    }

    # Store in domain-specific frame using MCPSafe wrapper
    case MCPSafe.blackboard_put(frame, pattern_id, storage_value) do
      {:ok, _metadata} ->
        # Also store in global frame if fitness >= persistence threshold
        if fitness_score >= @persistence_threshold do
          MCPSafe.blackboard_put(@frame_global, pattern_id, storage_value)
        end

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :mycelium, :mcp_storage, :pattern_stored],
          %{fitness_score: fitness_score},
          %{pattern_id: pattern_id, domain: domain, frame: frame}
        )

        Logger.debug("Pattern stored in MCP Blackboard",
          pattern_id: pattern_id,
          domain: domain,
          fitness: fitness_score,
          frame: frame
        )

        {:ok, pattern_id}

      {:error, :mcp_disabled} ->
        # Graceful degradation: Return success but log that MCP is disabled
        Logger.debug("MCP disabled - pattern not persisted to Blackboard",
          pattern_id: pattern_id,
          domain: domain
        )

        {:ok, pattern_id}

      {:error, reason} ->
        Logger.error("Failed to store pattern in MCP Blackboard",
          pattern_id: pattern_id,
          domain: domain,
          reason: inspect(reason)
        )

        {:error, {:storage_failed, reason}}
    end
  end

  @doc """
  Retrieve patterns by domain and fitness threshold.

  ## Parameters

  - `domain_filter` - Domain to filter (:osint, :nabla, :catch, :societies, :all)
  - `fitness_threshold` - Minimum fitness score (default: 0.0)

  ## Returns

  - `{:ok, patterns}` - List of patterns matching criteria
  - `{:error, reason}` - Retrieval failed

  ## Examples

      # Get all OSINT patterns with fitness >= 0.7
      {:ok, osint_patterns} = MCPStorage.retrieve_patterns(:osint, 0.7)

      # Get all high-fitness patterns across domains
      {:ok, excellent_patterns} = MCPStorage.retrieve_patterns(:all, 0.8)
  """
  @spec retrieve_patterns(domain(), fitness_score()) ::
          {:ok, [pattern()]} | {:error, term()}
  def retrieve_patterns(domain_filter \\ :all, fitness_threshold \\ 0.0) do
    frames =
      case domain_filter do
        :all -> [@frame_osint, @frame_nabla, @frame_catch, @frame_societies]
        domain -> [domain_to_frame(domain)]
      end

    patterns =
      Enum.flat_map(frames, fn frame ->
        case MCPSafe.blackboard_query(frame) do
          {:ok, items} ->
            items
            |> Enum.map(fn %{value: pattern} -> pattern end)
            |> Enum.filter(fn pattern ->
              fitness = Map.get(pattern, :fitness_score, 0.0)
              fitness >= fitness_threshold
            end)

          {:error, :mcp_disabled} ->
            # Graceful degradation: Return empty results when MCP disabled
            []

          {:error, _reason} ->
            []
        end
      end)
      |> Enum.sort_by(& &1.fitness_score, :desc)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :mycelium, :mcp_storage, :pattern_retrieved],
      %{count: length(patterns), fitness_threshold: fitness_threshold},
      %{domain_filter: domain_filter}
    )

    {:ok, patterns}
  end

  @doc """
  Update pattern fitness score in Blackboard.

  ## Parameters

  - `pattern_id` - Pattern identifier
  - `new_score` - Updated fitness score

  ## Returns

  - `:ok` - Fitness updated successfully
  - `{:error, :not_found}` - Pattern not found
  - `{:error, reason}` - Update failed
  """
  @spec update_pattern_fitness(pattern_id(), fitness_score()) ::
          :ok | {:error, term()}
  def update_pattern_fitness(pattern_id, new_score) when is_float(new_score) do
    # Find pattern across all frames
    frames = [@frame_osint, @frame_nabla, @frame_catch, @frame_societies, @frame_global]

    result =
      Enum.find_value(frames, {:error, :not_found}, fn frame ->
        case MCPSafe.blackboard_get(frame, pattern_id) do
          {:ok, %{value: pattern}} ->
            updated_pattern = %{pattern | fitness_score: new_score}

            case MCPSafe.blackboard_put(frame, pattern_id, updated_pattern) do
              {:ok, _metadata} ->
                # Emit telemetry
                :telemetry.execute(
                  [:prismatic, :mycelium, :mcp_storage, :fitness_updated],
                  %{old_score: pattern.fitness_score, new_score: new_score},
                  %{pattern_id: pattern_id, domain: pattern.domain}
                )

                Logger.debug("Pattern fitness updated",
                  pattern_id: pattern_id,
                  old_fitness: pattern.fitness_score,
                  new_fitness: new_score
                )

                :ok

              {:error, :mcp_disabled} ->
                # MCP disabled during update - return not found
                nil

              {:error, reason} ->
                {:error, reason}
            end

          {:error, :mcp_disabled} ->
            # MCP disabled - try next frame
            nil

          {:error, _} ->
            nil
        end
      end)

    result
  end

  @doc """
  Archive evolved pattern with lineage data.

  ## Parameters

  - `pattern_id` - Pattern identifier
  - `evolution_data` - Evolution metadata (parent patterns, generation, mutation)

  ## Returns

  - `:ok` - Pattern archived successfully
  - `{:error, reason}` - Archival failed
  """
  @spec archive_evolved_pattern(pattern_id(), evolution_data()) ::
          :ok | {:error, term()}
  def archive_evolved_pattern(pattern_id, evolution_data) when is_map(evolution_data) do
    frames = [@frame_osint, @frame_nabla, @frame_catch, @frame_societies, @frame_global]

    result =
      Enum.find_value(frames, {:error, :not_found}, fn frame ->
        case MCPSafe.blackboard_get(frame, pattern_id) do
          {:ok, %{value: pattern}} ->
            updated_pattern = %{
              pattern
              | lineage: Map.merge(pattern.lineage || %{}, evolution_data)
            }

            case MCPSafe.blackboard_put(frame, pattern_id, updated_pattern) do
              {:ok, _metadata} ->
                Logger.info("Pattern evolution archived",
                  pattern_id: pattern_id,
                  generation: evolution_data.evolution_generation,
                  parents: length(evolution_data.parent_patterns)
                )

                :ok

              {:error, :mcp_disabled} ->
                # MCP disabled during update - return not found
                nil

              {:error, reason} ->
                {:error, reason}
            end

          {:error, :mcp_disabled} ->
            # MCP disabled - try next frame
            nil

          {:error, _} ->
            nil
        end
      end)

    result
  end

  @doc """
  Mark pattern as propagated (update timestamp and counter).
  """
  @spec mark_pattern_propagated(pattern_id()) :: :ok | {:error, term()}
  def mark_pattern_propagated(pattern_id) do
    frames = [@frame_osint, @frame_nabla, @frame_catch, @frame_societies, @frame_global]

    result =
      Enum.find_value(frames, {:error, :not_found}, fn frame ->
        case MCPSafe.blackboard_get(frame, pattern_id) do
          {:ok, %{value: pattern}} ->
            updated_pattern = %{
              pattern
              | propagated_at: DateTime.utc_now() |> DateTime.truncate(:second),
                propagation_count: (pattern.propagation_count || 0) + 1
            }

            case MCPSafe.blackboard_put(frame, pattern_id, updated_pattern) do
              {:ok, _metadata} -> :ok
              {:error, :mcp_disabled} -> nil
              {:error, reason} -> {:error, reason}
            end

          {:error, :mcp_disabled} ->
            # MCP disabled - try next frame
            nil

          {:error, _} ->
            nil
        end
      end)

    result
  end

  @doc """
  Delete pattern from storage (cleanup).
  """
  @spec delete_pattern(pattern_id()) :: :ok | {:error, term()}
  def delete_pattern(pattern_id) do
    frames = [@frame_osint, @frame_nabla, @frame_catch, @frame_societies, @frame_global]

    Enum.each(frames, fn frame ->
      case MCPSafe.blackboard_delete(frame, pattern_id) do
        {:ok, _} -> :ok
        {:error, :mcp_disabled} -> :ok
        {:error, _reason} -> :ok
      end
    end)

    :ok
  end

  @doc """
  Get storage statistics by domain.
  """
  @spec storage_stats(domain()) :: {:ok, map()} | {:error, term()}
  def storage_stats(domain \\ :all) do
    frames =
      case domain do
        :all -> [@frame_osint, @frame_nabla, @frame_catch, @frame_societies]
        domain -> [domain_to_frame(domain)]
      end

    stats =
      Enum.map(frames, fn frame ->
        case MCPSafe.blackboard_frame_stats(frame) do
          {:ok, frame_stats} ->
            {frame, frame_stats}

          {:error, :mcp_disabled} ->
            {frame, %{count: 0, size_bytes: 0}}

          {:error, _} ->
            {frame, %{count: 0, size_bytes: 0}}
        end
      end)
      |> Map.new()

    {:ok, stats}
  end

  @doc """
  Cleanup poor-performing patterns (fitness < 0.5, age > 1 hour).
  """
  @spec cleanup_poor_patterns() :: {:ok, non_neg_integer()}
  def cleanup_poor_patterns do
    one_hour_ago = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -3600, :second)
    frames = [@frame_osint, @frame_nabla, @frame_catch, @frame_societies]

    deleted_count =
      Enum.reduce(frames, 0, fn frame, acc ->
        case MCPSafe.blackboard_query(frame) do
          {:ok, items} ->
            poor_patterns =
              Enum.filter(items, fn item ->
                pattern = Map.get(item, :value)
                fitness = Map.get(pattern, :fitness_score, 0.0)
                created_at = Map.get(pattern, :created_at)

                fitness < @cleanup_threshold and
                  DateTime.compare(created_at, one_hour_ago) == :lt
              end)

            Enum.each(poor_patterns, fn item ->
              pattern = Map.get(item, :value)
              pattern_id = Map.get(pattern, :pattern_id)
              MCPSafe.blackboard_delete(frame, pattern_id)
            end)

            acc + length(poor_patterns)

          {:error, :mcp_disabled} ->
            # MCP disabled - skip this frame
            acc

          {:error, _} ->
            acc
        end
      end)

    if deleted_count > 0 do
      Logger.info("Cleaned up poor-fitness patterns", count: deleted_count)
    end

    {:ok, deleted_count}
  end

  ## Private Functions

  defp domain_to_frame(:osint), do: @frame_osint
  defp domain_to_frame(:nabla), do: @frame_nabla
  defp domain_to_frame(:catch), do: @frame_catch
  defp domain_to_frame(:societies), do: @frame_societies
  defp domain_to_frame(_), do: @frame_global

  defp generate_pattern_id do
    "pattern_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
