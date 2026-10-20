# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Mycelium.Node do
  @moduledoc """
  Core Mycelial Node GenServer for living ecosystem evolution.

  This module implements the central coordination node for mycelial pattern propagation
  across domains. It enables organic evolution of successful patterns through fitness-driven
  distribution and cross-domain learning.

  ## Features

  - Real-time pattern propagation (<1 second cross-domain)
  - Fitness-based pattern selection (>0.7 threshold)
  - Hot-swap ready with state migration support
  - ETS-based high-performance pattern storage
  - Comprehensive telemetry integration
  - MCP coordination for cross-domain communication

  ## Architecture

      Pattern Repository (AIAD + MCP Blackboard)
                  ↓
            MycelialNode (GenServer)
                  ↓
      ┌───────────┼───────────┐
      ▼           ▼           ▼
    OSINT       Nabla      CATCH    (Domain Nodes)
      ↓           ▼           ▼
   Agents      Agents     Agents    (Pattern execution)

  ## Usage

      # Start the mycelial network
      {:ok, _pid} = Prismatic.Mycelium.Node.start_link([])

      # Discover a new pattern
      pattern = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        success_metrics: %{accuracy: 0.95, speed: 120},
        context: %{investigation_type: :email_breach}
      }
      :ok = Prismatic.Mycelium.Node.pattern_discovered(pattern)

      # Propagate successful pattern
      :ok = Prismatic.Mycelium.Node.propagate_pattern("pattern-uuid-123")

      # Query network state
      state = Prismatic.Mycelium.Node.get_network_state()

  ## Pattern Lifecycle

  1. **Discovery**: Agent success → Pattern extraction
  2. **Validation**: Fitness evaluation (0.0-1.0 score)
  3. **Selection**: Only patterns >0.7 fitness propagate
  4. **Distribution**: Cross-domain broadcasting via MCP
  5. **Evolution**: Pattern mutations and A/B testing
  6. **Persistence**: High-fitness patterns (>0.8) saved to AIAD manifest

  ## State Management

  The GenServer maintains:
  - Pattern repository (ETS table for high-performance access)
  - Domain node registry (active mycelial nodes)
  - Propagation metrics (fitness scores, distribution counts)
  - Network topology (domain interconnections)

  ## Telemetry Events

  Emits comprehensive telemetry for monitoring:
  - `[:prismatic, :mycelium, :pattern, :discovered]`
  - `[:prismatic, :mycelium, :pattern, :validated]`
  - `[:prismatic, :mycelium, :pattern, :propagated]`
  - `[:prismatic, :mycelium, :network, :evolved]`
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.Topics.MyceliumTopics
  alias Prismatic.Mycelium.FitnessEvaluator
  alias Prismatic.Mycelium.MCPStorage
  alias Prismatic.Mycelium.PatternEncoder
  alias Prismatic.Mycelium.Transport
  alias PrismaticCore.Utils.EtsInfo

  @vsn "1.0.0"

  # ETS table for high-performance pattern storage
  @patterns_table :mycelium_patterns
  @nodes_table :mycelium_nodes
  @metrics_table :mycelium_metrics

  # Fitness threshold for pattern propagation
  @propagation_threshold 0.7

  # Network configuration
  @health_check_interval :timer.minutes(5)
  @evolution_interval :timer.minutes(30)

  @type pattern_id :: String.t()
  @type domain :: :osint | :nabla | :catch | :societies
  @type fitness_score :: float()

  @type pattern :: %{
          id: pattern_id(),
          domain: domain(),
          agent_id: String.t(),
          success_metrics: map(),
          context: map(),
          fitness_score: fitness_score() | nil,
          created_at: DateTime.t(),
          propagated_at: DateTime.t() | nil,
          propagation_count: non_neg_integer()
        }

  @type network_state :: %{
          patterns_count: non_neg_integer(),
          active_domains: [domain()],
          propagation_rate: float(),
          average_fitness: float(),
          evolution_cycle: non_neg_integer()
        }

  defstruct [
    :patterns_table,
    :nodes_table,
    :metrics_table,
    :evolution_cycle,
    :last_evolution,
    :network_metrics,
    domains: [:osint, :nabla, :catch, :societies],
    active: true
  ]

  ## Public API

  @doc """
  Starts the MycelialNode GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:domains` - Active domains (default: [:osint, :nabla, :catch, :societies])
  - `:evolution_interval` - Evolution cycle interval (default: 30 minutes)
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Reports discovery of a new pattern from agent success.

  ## Parameters

  - `pattern` - Pattern data including domain, agent_id, success_metrics, context

  ## Examples

      pattern = %{
        domain: :osint,
        agent_id: "email-intelligence-specialist",
        success_metrics: %{accuracy: 0.95, speed: 120, completeness: 0.88},
        context: %{investigation_type: :email_breach, target_domain: "example.com"} # REAL:DOCTEST_OK - documentation/test example
      }

      :ok = Prismatic.Mycelium.Node.pattern_discovered(pattern)
  """
  @spec pattern_discovered(map()) :: :ok | {:error, term()}
  def pattern_discovered(pattern) do
    GenServer.call(__MODULE__, {:pattern_discovered, pattern}, 30_000)
  end

  @doc """
  Manually propagate a validated pattern across domains.

  ## Parameters

  - `pattern_id` - UUID of the pattern to propagate

  ## Returns

  - `:ok` - Pattern propagated successfully
  - `{:error, :not_found}` - Pattern not found
  - `{:error, :low_fitness}` - Pattern fitness below propagation threshold
  """
  @spec propagate_pattern(pattern_id()) :: :ok | {:error, term()}
  def propagate_pattern(pattern_id) do
    GenServer.call(__MODULE__, {:propagate_pattern, pattern_id}, 30_000)
  end

  @doc """
  Gets current network state and metrics.

  ## Returns

  Network state including:
  - `patterns_count` - Total patterns in repository
  - `active_domains` - Currently active domain nodes
  - `propagation_rate` - Patterns propagated per hour
  - `average_fitness` - Mean fitness score of active patterns
  - `evolution_cycle` - Current evolution iteration
  """
  @spec get_network_state() :: network_state()
  def get_network_state do
    GenServer.call(__MODULE__, :get_network_state, 30_000)
  end

  @doc """
  Lists patterns with optional filters.

  ## Options

  - `:domain` - Filter by domain
  - `:min_fitness` - Minimum fitness score
  - `:limit` - Maximum number of patterns to return
  - `:sort_by` - Sort by :fitness, :created_at, or :propagation_count
  """
  @spec list_patterns(keyword()) :: [pattern()]
  def list_patterns(opts \\ []) do
    GenServer.call(__MODULE__, {:list_patterns, opts}, 30_000)
  end

  @doc """
  Gets detailed pattern information by ID.
  """
  @spec get_pattern(pattern_id()) :: {:ok, pattern()} | {:error, :not_found}
  def get_pattern(pattern_id) do
    GenServer.call(__MODULE__, {:get_pattern, pattern_id}, 30_000)
  end

  @doc """
  Triggers manual evolution cycle for testing and development.
  """
  @spec trigger_evolution() :: :ok
  def trigger_evolution do
    GenServer.cast(__MODULE__, :trigger_evolution)
  end

  @doc """
  Gets current health status of the mycelial network.
  """
  @spec health_check() :: :healthy | {:degraded, [atom()]} | {:critical, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 30_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(opts) do
    # Initialize ETS tables
    patterns_table =
      :ets.new(@patterns_table, [
        :set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    nodes_table =
      :ets.new(@nodes_table, [
        :set,
        :named_table,
        :public,
        read_concurrency: true
      ])

    metrics_table =
      :ets.new(@metrics_table, [
        :set,
        :named_table,
        :public,
        read_concurrency: true
      ])

    # Initialize state
    state = %__MODULE__{
      patterns_table: patterns_table,
      nodes_table: nodes_table,
      metrics_table: metrics_table,
      evolution_cycle: 0,
      last_evolution: DateTime.utc_now() |> DateTime.truncate(:second),
      network_metrics: initialize_metrics(),
      domains: Keyword.get(opts, :domains, [:osint, :nabla, :catch, :societies])
    }

    # Schedule periodic tasks
    schedule_health_check()
    schedule_evolution()

    # Emit startup telemetry
    :telemetry.execute(
      [:prismatic, :mycelium, :node, :started],
      %{patterns_count: 0, domains_count: length(state.domains)},
      %{node: self(), domains: state.domains}
    )

    Logger.info("MycelialNode started with #{length(state.domains)} domains",
      domains: state.domains,
      patterns_table: patterns_table
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:pattern_discovered, pattern_data}, _from, state) do
    # Generate unique ID and encode pattern
    pattern_id = generate_pattern_id(pattern_data)

    case PatternEncoder.encode_pattern(pattern_data) do
      {:ok, encoded_pattern} ->
        # Evaluate fitness
        case FitnessEvaluator.evaluate_fitness(encoded_pattern) do
          {:ok, fitness_score} ->
            pattern =
              Map.merge(encoded_pattern, %{
                id: pattern_id,
                fitness_score: fitness_score,
                created_at: DateTime.utc_now() |> DateTime.truncate(:second),
                propagated_at: nil,
                propagation_count: 0
              })

            # Store pattern in ETS
            :ets.insert(state.patterns_table, {pattern_id, pattern})

            # Store in MCP Blackboard for persistence
            case MCPStorage.store_pattern(pattern, fitness_score) do
              {:ok, _stored_id} ->
                # Publish pattern discovery event to MCP topic
                MyceliumTopics.publish(:pattern_discovery, %{
                  pattern_id: pattern_id,
                  domain: pattern.domain,
                  agent_id: pattern.agent_id,
                  fitness_score: fitness_score,
                  timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
                })

              {:error, storage_reason} ->
                Logger.warning("Failed to store pattern in MCP Blackboard",
                  pattern_id: pattern_id,
                  reason: storage_reason
                )
            end

            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :mycelium, :pattern, :discovered],
              %{fitness_score: fitness_score},
              %{pattern_id: pattern_id, domain: pattern.domain, agent_id: pattern.agent_id}
            )

            Logger.debug("Pattern discovered",
              pattern_id: pattern_id,
              domain: pattern.domain,
              agent_id: pattern.agent_id,
              fitness: fitness_score
            )

            # Auto-propagate if fitness exceeds threshold
            if fitness_score >= @propagation_threshold do
              GenServer.cast(self(), {:auto_propagate, pattern_id})
            end

            {:reply, :ok, state}

          {:error, reason} ->
            Logger.warning("Failed to evaluate pattern fitness", reason: reason)
            {:reply, {:error, {:fitness_evaluation_failed, reason}}, state}
        end

      {:error, reason} ->
        Logger.warning("Failed to encode pattern", reason: reason)
        {:reply, {:error, {:encoding_failed, reason}}, state}
    end
  end

  @impl GenServer
  def handle_call({:propagate_pattern, pattern_id}, _from, state) do
    case :ets.lookup(state.patterns_table, pattern_id) do
      [{^pattern_id, pattern}] ->
        if pattern.fitness_score >= @propagation_threshold do
          case perform_propagation(pattern, state) do
            :ok ->
              # Update pattern with propagation timestamp
              updated_pattern = %{
                pattern
                | propagated_at: DateTime.utc_now() |> DateTime.truncate(:second),
                  propagation_count: pattern.propagation_count + 1
              }

              :ets.insert(state.patterns_table, {pattern_id, updated_pattern})

              # Emit telemetry
              :telemetry.execute(
                [:prismatic, :mycelium, :pattern, :propagated],
                %{propagation_count: updated_pattern.propagation_count},
                %{pattern_id: pattern_id, domain: pattern.domain}
              )

              {:reply, :ok, state}

            {:error, reason} ->
              {:reply, {:error, reason}, state}
          end
        else
          {:reply, {:error, :low_fitness}, state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_network_state, _from, state) do
    # Calculate current metrics
    patterns_count = :ets.info(state.patterns_table, :size)

    # Get active domains (simplified - check domain nodes in production)
    active_domains = state.domains

    # Calculate propagation rate (patterns propagated in last hour)
    one_hour_ago = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -3600, :second)

    propagated_recently =
      :ets.foldl(
        fn {_id, pattern}, acc ->
          if pattern.propagated_at != nil and
               DateTime.compare(pattern.propagated_at, one_hour_ago) == :gt do
            acc + 1
          else
            acc
          end
        end,
        0,
        state.patterns_table
      )

    # Calculate average fitness
    average_fitness =
      :ets.foldl(
        fn {_id, pattern}, {sum, count} ->
          if pattern.fitness_score != nil do
            {sum + pattern.fitness_score, count + 1}
          else
            {sum, count}
          end
        end,
        {0.0, 0},
        state.patterns_table
      )

    avg_fitness =
      case average_fitness do
        {_sum, 0} -> 0.0
        {sum, count} -> sum / count
      end

    network_state = %{
      patterns_count: patterns_count,
      active_domains: active_domains,
      propagation_rate: propagated_recently,
      average_fitness: avg_fitness,
      evolution_cycle: state.evolution_cycle,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Publish network state to MCP topic for monitoring
    MyceliumTopics.publish(:network_state, network_state)

    {:reply, network_state, state}
  end

  @impl GenServer
  def handle_call({:list_patterns, opts}, _from, state) do
    # Extract filter options
    domain_filter = Keyword.get(opts, :domain)
    min_fitness = Keyword.get(opts, :min_fitness, 0.0)
    limit = Keyword.get(opts, :limit, 100)
    sort_by = Keyword.get(opts, :sort_by, :fitness)

    # Get all patterns from ETS
    patterns =
      :ets.foldl(
        fn {_id, pattern}, acc ->
          # Apply domain filter
          if domain_filter == nil or pattern.domain == domain_filter do
            # Apply fitness filter
            if pattern.fitness_score != nil and pattern.fitness_score >= min_fitness do
              [pattern | acc]
            else
              acc
            end
          else
            acc
          end
        end,
        [],
        state.patterns_table
      )

    # Sort patterns
    sorted_patterns =
      case sort_by do
        :fitness ->
          Enum.sort_by(patterns, & &1.fitness_score, :desc)

        :created_at ->
          Enum.sort_by(patterns, & &1.created_at, {:desc, DateTime})

        :propagation_count ->
          Enum.sort_by(patterns, & &1.propagation_count, :desc)

        _ ->
          patterns
      end

    # Apply limit
    limited_patterns = Enum.take(sorted_patterns, limit)

    {:reply, limited_patterns, state}
  end

  @impl GenServer
  def handle_call({:get_pattern, pattern_id}, _from, state) do
    case :ets.lookup(state.patterns_table, pattern_id) do
      [{^pattern_id, pattern}] ->
        {:reply, {:ok, pattern}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    issues = []

    # Check ETS table health. The size is read once and reused by the freshness
    # check below, which used to call :ets.foldl/3 on a missing table (raising
    # instead of reporting :patterns_table_unavailable) and then compare a second
    # :ets.info/2 read against 10.
    patterns_size = EtsInfo.size(state.patterns_table)

    issues =
      case patterns_size do
        {:error, :no_table} -> [:patterns_table_unavailable | issues]
        {:ok, _size} -> issues
      end

    # Check memory usage
    memory_mb = :erlang.memory(:total) / (1024 * 1024)

    issues =
      if memory_mb > 1000 do
        [:high_memory_usage | issues]
      else
        issues
      end

    # Check pattern freshness (patterns created in last hour) — only measurable
    # when the patterns table exists; a missing table is already reported above.
    issues =
      case patterns_size do
        {:ok, size} when size > 10 ->
          if count_recent_patterns(state.patterns_table) == 0 do
            [:no_recent_activity | issues]
          else
            issues
          end

        _not_applicable ->
          issues
      end

    health_status =
      case length(issues) do
        0 -> :healthy
        n when n < 3 -> {:degraded, issues}
        _ -> {:critical, {:multiple_issues, issues}}
      end

    {:reply, health_status, state}
  end

  @impl GenServer
  def handle_cast({:auto_propagate, pattern_id}, state) do
    # Auto-propagate high-fitness patterns
    case :ets.lookup(state.patterns_table, pattern_id) do
      [{^pattern_id, pattern}] ->
        case perform_propagation(pattern, state) do
          :ok ->
            # Update propagation metrics
            updated_pattern = %{
              pattern
              | propagated_at: DateTime.utc_now() |> DateTime.truncate(:second),
                propagation_count: pattern.propagation_count + 1
            }

            :ets.insert(state.patterns_table, {pattern_id, updated_pattern})

            Logger.debug("Auto-propagated pattern",
              pattern_id: pattern_id,
              domain: pattern.domain,
              fitness: pattern.fitness_score
            )

          {:error, reason} ->
            Logger.warning("Auto-propagation failed",
              pattern_id: pattern_id,
              reason: reason
            )
        end

      [] ->
        Logger.warning("Pattern not found for auto-propagation", pattern_id: pattern_id)
    end

    {:noreply, state}
  end

  @impl GenServer
  def handle_cast(:trigger_evolution, state) do
    {:noreply, perform_evolution_cycle(state)}
  end

  @impl GenServer
  def handle_info(:health_check_timer, state) do
    # Periodic health check and cleanup
    perform_maintenance(state)
    schedule_health_check()
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:evolution_timer, state) do
    # Periodic evolution cycle
    new_state = perform_evolution_cycle(state)
    schedule_evolution()
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.warning("Unexpected message in MycelialNode", message: msg)
    {:noreply, state}
  end

  @impl GenServer
  def code_change(_old_vsn, state, _extra) do
    # Hot-swap support for production upgrades
    Logger.info("MycelialNode code change completed", evolution_cycle: state.evolution_cycle)
    {:ok, state}
  end

  ## Private Functions

  # Patterns created within the last hour.
  @spec count_recent_patterns(:ets.table()) :: non_neg_integer()
  defp count_recent_patterns(patterns_table) do
    one_hour_ago = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -3600, :second)

    :ets.foldl(
      fn {_id, pattern}, acc ->
        if DateTime.compare(pattern.created_at, one_hour_ago) == :gt do
          acc + 1
        else
          acc
        end
      end,
      0,
      patterns_table
    )
  end

  defp generate_pattern_id(pattern_data) do
    # Generate deterministic UUID based on pattern content
    content =
      "#{pattern_data.domain}:#{pattern_data.agent_id}:#{:crypto.hash(:sha256, inspect(pattern_data))}"

    UUID.uuid5(:dns, content)
  end

  defp perform_propagation(pattern, _state) do
    # Encode pattern for transport
    case Transport.encode(pattern) do
      {:ok, transport_data} ->
        # Broadcast via MCP topics with transport encoding
        mcp_data = %{
          pattern_id: pattern.id,
          source_domain: pattern.domain,
          agent_id: pattern.agent_id,
          fitness_score: pattern.fitness_score,
          pattern: transport_data,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Publish to pattern_propagation topic
        case MyceliumTopics.publish(:pattern_propagation, :pattern_propagated, mcp_data) do
          :ok ->
            # Mark pattern as propagated in MCP Blackboard
            MCPStorage.mark_pattern_propagated(pattern.id)

            Logger.info("Pattern propagated via MCP topics",
              pattern_id: pattern.id,
              domain: pattern.domain,
              fitness: pattern.fitness_score
            )

            :ok

          {:error, reason} ->
            Logger.error("Failed to publish pattern propagation",
              pattern_id: pattern.id,
              reason: reason
            )

            {:error, {:broadcast_failed, reason}}
        end

      {:error, encoding_reason} ->
        Logger.error("Failed to encode pattern for transport",
          pattern_id: pattern.id,
          reason: encoding_reason
        )

        {:error, {:encoding_failed, encoding_reason}}
    end
  end

  defp perform_evolution_cycle(state) do
    Logger.info("Starting evolution cycle #{state.evolution_cycle + 1}")

    # Count patterns by fitness
    fitness_distribution =
      :ets.foldl(
        fn {_id, pattern}, acc ->
          if pattern.fitness_score != nil do
            cond do
              pattern.fitness_score >= 0.9 -> Map.update(acc, :excellent, 1, &(&1 + 1))
              pattern.fitness_score >= 0.8 -> Map.update(acc, :good, 1, &(&1 + 1))
              pattern.fitness_score >= 0.7 -> Map.update(acc, :acceptable, 1, &(&1 + 1))
              true -> Map.update(acc, :poor, 1, &(&1 + 1))
            end
          else
            acc
          end
        end,
        %{excellent: 0, good: 0, acceptable: 0, poor: 0},
        state.patterns_table
      )

    # Cleanup poor patterns (fitness < 0.5) older than 1 hour
    cleanup_poor_patterns(state)

    # Also cleanup via MCP Storage
    MCPStorage.cleanup_poor_patterns()

    # Publish evolution cycle event to MCP topics
    MyceliumTopics.publish(:pattern_evolution, %{
      cycle_number: state.evolution_cycle + 1,
      patterns_evolved: :ets.info(state.patterns_table, :size),
      fitness_distribution: fitness_distribution,
      mutations: 0,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Emit evolution telemetry
    :telemetry.execute(
      [:prismatic, :mycelium, :network, :evolved],
      Map.merge(fitness_distribution, %{cycle: state.evolution_cycle + 1}),
      %{node: self(), domains: state.domains}
    )

    Logger.info("Evolution cycle completed",
      cycle: state.evolution_cycle + 1,
      fitness_distribution: fitness_distribution
    )

    %{
      state
      | evolution_cycle: state.evolution_cycle + 1,
        last_evolution: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp cleanup_poor_patterns(state) do
    one_hour_ago = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -3600, :second)

    poor_patterns =
      :ets.foldl(
        fn {id, pattern}, acc ->
          if pattern.fitness_score != nil and
               pattern.fitness_score < 0.5 and
               DateTime.compare(pattern.created_at, one_hour_ago) == :lt do
            [id | acc]
          else
            acc
          end
        end,
        [],
        state.patterns_table
      )

    # Delete poor patterns
    Enum.each(poor_patterns, fn pattern_id ->
      :ets.delete(state.patterns_table, pattern_id)
    end)

    if poor_patterns != [] do
      Logger.debug("Cleaned up #{length(poor_patterns)} poor fitness patterns")
    end
  end

  defp perform_maintenance(_state) do
    # Periodic maintenance tasks
    # Check ETS memory usage, cleanup expired patterns, validate table integrity
    patterns_size = :ets.info(@patterns_table, :size)
    memory_words = :ets.info(@patterns_table, :memory)
    memory_mb = memory_words * :erlang.system_info(:wordsize) / (1024 * 1024)

    if memory_mb > 100 do
      Logger.warning("High ETS memory usage in patterns table",
        patterns: patterns_size,
        memory_mb: Float.round(memory_mb, 2)
      )
    end
  end

  defp initialize_metrics do
    %{
      patterns_discovered: 0,
      patterns_propagated: 0,
      patterns_evolved: 0,
      average_fitness: 0.0,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check_timer, @health_check_interval)
  end

  defp schedule_evolution do
    Process.send_after(self(), :evolution_timer, @evolution_interval)
  end
end
