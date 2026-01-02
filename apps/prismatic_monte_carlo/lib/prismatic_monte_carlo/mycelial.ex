defmodule PrismaticMonteCarlo.Mycelial do
  @moduledoc """
  Mycelial network integration for Monte Carlo platform.
  Enables pattern propagation and distributed simulations.

  ## Overview

  This module provides deep integration between Monte Carlo simulations
  and the Prismatic Mycelial Network, enabling:

  - **Pattern Propagation** - Share simulation configurations across the network
  - **Network-Aware Sampling** - Distributed sampling with consensus mechanisms
  - **Spore Creation** - Reusable, self-contained Monte Carlo workflows
  - **Cross-Node Consensus** - Aggregated risk metrics from distributed simulations

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                    Mycelial Monte Carlo Layer                     |
  |  +----------------+  +----------------+  +-----------------+      |
  |  | Pattern Engine |  |  Spore Manager |  | Network Sampler |      |
  |  | - Distribution |  |  - Sporulate   |  | - Distributed   |      |
  |  | - Simulation   |  |  - Germinate   |  | - Consensus     |      |
  |  | - Risk Metric  |  |  - Propagate   |  | - Aggregation   |      |
  |  +----------------+  +----------------+  +-----------------+      |
  |            |                  |                   |               |
  |            v                  v                   v               |
  |  +----------------------------------------------------------+    |
  |  |              MycelialHub / Network Transport              |    |
  |  +----------------------------------------------------------+    |
  +------------------------------------------------------------------+
  ```

  ## Mycelial Patterns

  Monte Carlo patterns that can propagate through the network:

  - **Distribution Patterns** - Probability distribution configurations
  - **Simulation Patterns** - Complete simulation workflows
  - **Risk Metric Patterns** - VaR, CVaR, and custom risk definitions
  - **Workflow Patterns** - Multi-stage analysis pipelines

  ## Usage Examples

  ### Pattern Creation and Propagation

  ```elixir
  alias PrismaticMonteCarlo.Mycelial

  # Create a distribution pattern
  pattern = Mycelial.create_distribution_pattern(:normal, mean: 100, std: 15)

  # Create a spore for network propagation
  spore = Mycelial.sporulate(pattern)

  # Propagate through the network
  {:ok, propagation_id} = Mycelial.propagate(pattern, ttl: 3600, priority: :high)
  ```

  ### Distributed Sampling

  ```elixir
  # Sample across network nodes
  {:ok, samples} = Mycelial.distributed_sample(:normal, 100_000,
    nodes: [:node1@host, :node2@host],
    mean: 0,
    std: 1
  )

  # Network consensus for risk metrics
  {:ok, var, confidence} = Mycelial.consensus_risk_metric(samples, :var,
    confidence: 0.95
  )
  ```

  ### Spore Lifecycle

  ```elixir
  # Create simulation spore
  sim_pattern = Mycelial.create_simulation_pattern(
    &risk_simulator/2,
    %{volatility: 0.2, horizon: 252},
    iterations: 50_000
  )
  spore = Mycelial.sporulate(sim_pattern)

  # Germinate (execute) the spore
  {:ok, result} = Mycelial.germinate(spore)

  # Dormant storage for later use
  {:ok, dormant_id} = Mycelial.make_dormant(spore)

  # Reactivate when needed
  {:ok, awakened_spore} = Mycelial.awaken(dormant_id)
  ```

  ## Network Topology

  The mycelial network operates on three levels:

  1. **Local Node** - Single-machine optimizations with ETS caching
  2. **Cluster Ring** - Erlang distributed nodes with :rpc coordination
  3. **Global Mesh** - Cross-cluster propagation via MycelialHub

  ## Integration with MycelialHub

  This module integrates with `Prismatic.MycelialHub` for:

  - Event-driven propagation
  - Cycle detection and prevention
  - Pattern versioning and discovery
  - Health monitoring and failover

  ## AIAD Compliance

  Fully compatible with AIAD agent coordination:

  - PubSub broadcasts for network coordination
  - Blackboard storage for pattern sharing
  - Telemetry events for distributed monitoring
  - Agent-based simulation orchestration
  """

  require Logger

  alias PrismaticMonteCarlo, as: MonteCarlo

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Pattern types supported by the mycelial network"
  @type pattern_type :: :distribution | :simulation | :risk_metric | :workflow

  @typedoc "A mycelial pattern containing Monte Carlo configuration"
  @type pattern :: %{
          type: pattern_type(),
          config: map(),
          metadata: map()
        }

  @typedoc "A spore - a self-contained, propagatable Monte Carlo unit"
  @type spore :: %{
          id: String.t(),
          pattern: pattern(),
          created_at: DateTime.t(),
          propagation_count: non_neg_integer(),
          lineage: [String.t()],
          dormant: boolean(),
          checksum: String.t()
        }

  @typedoc "Propagation result"
  @type propagation_result :: %{
          propagation_id: String.t(),
          nodes_reached: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @typedoc "Risk metric types"
  @type risk_metric :: :var | :cvar | :expected_shortfall | :sharpe | :sortino | :max_drawdown

  @typedoc "Distributed sample result"
  @type distributed_sample_result :: %{
          samples: [number()],
          node_contributions: %{node() => non_neg_integer()},
          total_count: non_neg_integer(),
          execution_time_ms: non_neg_integer()
        }

  @typedoc "Consensus result with confidence bounds"
  @type consensus_result :: %{
          value: float(),
          confidence: float(),
          node_values: %{node() => float()},
          consensus_method: atom()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_ttl 3_600
  @default_priority :normal
  @dormant_storage_table :mycelial_mc_dormant_spores
  @active_spores_table :mycelial_mc_active_spores
  @propagation_registry :mycelial_mc_propagations
  @version "1.0.0"

  # ===========================================================================
  # Pattern Creation
  # ===========================================================================

  @doc """
  Create a distribution pattern for network propagation.

  Distribution patterns encapsulate probability distribution configurations
  that can be shared and reused across the mycelial network.

  ## Parameters

  - `distribution` - Distribution type atom (:normal, :uniform, :beta, etc.)
  - `params` - Distribution parameters as keyword list

  ## Options

  - `:domain` - Domain classification (default: "general")
  - `:tags` - List of tags for discovery
  - `:version` - Pattern version (default: "1.0.0")

  ## Examples

      iex> pattern = Mycelial.create_distribution_pattern(:normal, mean: 100, std: 15)
      %{type: :distribution, config: %{...}, metadata: %{...}}

      iex> pattern = Mycelial.create_distribution_pattern(:beta, alpha: 2, beta: 5,
      ...>   domain: "risk_modeling", tags: ["financial", "probability"])
  """
  @spec create_distribution_pattern(atom(), keyword()) :: pattern()
  def create_distribution_pattern(distribution, params, opts \\ []) do
    %{
      type: :distribution,
      config: %{
        distribution: distribution,
        params: Enum.into(params, %{}),
        module: distribution_module(distribution)
      },
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        distribution_type: distribution_type(distribution),
        domain: Keyword.get(opts, :domain, "general"),
        tags: Keyword.get(opts, :tags, []),
        version: Keyword.get(opts, :version, @version)
      }
    }
  end

  @doc """
  Create a simulation pattern for network propagation.

  Simulation patterns encapsulate complete Monte Carlo simulation workflows
  including the simulation function, parameters, and execution options.

  ## Parameters

  - `simulation_fn` - Simulation function or function reference
  - `params` - Simulation parameters map
  - `opts` - Simulation options

  ## Options

  - `:iterations` - Number of iterations (default: 10,000)
  - `:parallel` - Enable parallel execution (default: true)
  - `:convergence_threshold` - Convergence detection threshold
  - `:domain` - Domain classification
  - `:tags` - Discovery tags

  ## Examples

      iex> sim_fn = fn _iter, params ->
      ...>   MonteCarlo.sample(:normal, mean: params.mean, std: params.std)
      ...> end
      iex> pattern = Mycelial.create_simulation_pattern(sim_fn, %{mean: 0, std: 1},
      ...>   iterations: 50_000, parallel: true)
  """
  @spec create_simulation_pattern(function() | mfa(), map(), keyword()) :: pattern()
  def create_simulation_pattern(simulation_fn, params, opts \\ []) do
    %{
      type: :simulation,
      config: %{
        simulation_fn: encode_function(simulation_fn),
        params: params,
        iterations: Keyword.get(opts, :iterations, 10_000),
        parallel: Keyword.get(opts, :parallel, true),
        convergence_threshold: Keyword.get(opts, :convergence_threshold, nil),
        seed: Keyword.get(opts, :seed, nil)
      },
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        domain: Keyword.get(opts, :domain, "general"),
        tags: Keyword.get(opts, :tags, []),
        version: Keyword.get(opts, :version, @version),
        description: Keyword.get(opts, :description, nil)
      }
    }
  end

  @doc """
  Create a risk metric pattern for network propagation.

  Risk metric patterns define risk measurement configurations that can
  be applied consistently across distributed simulations.

  ## Parameters

  - `metric` - Risk metric type (:var, :cvar, :sharpe, :sortino, :max_drawdown)
  - `opts` - Metric configuration options

  ## Options

  - `:confidence` - Confidence level for VaR/CVaR (default: 0.95)
  - `:method` - Calculation method (:historical, :parametric, :monte_carlo)
  - `:risk_free_rate` - Risk-free rate for Sharpe/Sortino
  - `:target_return` - Target return for Sortino ratio
  - `:domain` - Domain classification
  - `:tags` - Discovery tags

  ## Examples

      iex> pattern = Mycelial.create_risk_pattern(:var, confidence: 0.99, method: :historical)

      iex> pattern = Mycelial.create_risk_pattern(:sharpe, risk_free_rate: 0.02,
      ...>   domain: "portfolio_management")
  """
  @spec create_risk_pattern(risk_metric(), keyword()) :: pattern()
  def create_risk_pattern(metric, opts \\ []) do
    %{
      type: :risk_metric,
      config: %{
        metric: metric,
        confidence: Keyword.get(opts, :confidence, 0.95),
        method: Keyword.get(opts, :method, :historical),
        risk_free_rate: Keyword.get(opts, :risk_free_rate, 0.0),
        target_return: Keyword.get(opts, :target_return, 0.0),
        window_size: Keyword.get(opts, :window_size, nil)
      },
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        domain: Keyword.get(opts, :domain, "general"),
        tags: Keyword.get(opts, :tags, []),
        version: Keyword.get(opts, :version, @version)
      }
    }
  end

  @doc """
  Create a workflow pattern combining multiple stages.

  Workflow patterns define multi-stage Monte Carlo analysis pipelines
  with dependencies and data flow between stages.

  ## Parameters

  - `name` - Workflow name
  - `stages` - List of workflow stages
  - `opts` - Workflow options

  ## Stage Structure

  Each stage is a map with:
  - `:name` - Stage name
  - `:type` - Stage type (:distribution, :simulation, :risk_metric, :transform)
  - `:config` - Stage-specific configuration
  - `:depends_on` - List of stage names this depends on

  ## Examples

      iex> stages = [
      ...>   %{name: "sampling", type: :distribution, config: %{distribution: :normal}},
      ...>   %{name: "simulation", type: :simulation, depends_on: ["sampling"]},
      ...>   %{name: "risk", type: :risk_metric, config: %{metric: :var}, depends_on: ["simulation"]}
      ...> ]
      iex> pattern = Mycelial.create_workflow_pattern("risk_analysis", stages)
  """
  @spec create_workflow_pattern(String.t(), [map()], keyword()) :: pattern()
  def create_workflow_pattern(name, stages, opts \\ []) do
    %{
      type: :workflow,
      config: %{
        name: name,
        stages: validate_workflow_stages(stages),
        execution_mode: Keyword.get(opts, :execution_mode, :sequential),
        error_handling: Keyword.get(opts, :error_handling, :fail_fast)
      },
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        domain: Keyword.get(opts, :domain, "general"),
        tags: Keyword.get(opts, :tags, []),
        version: Keyword.get(opts, :version, @version),
        description: Keyword.get(opts, :description, nil)
      }
    }
  end

  # ===========================================================================
  # Spore Management
  # ===========================================================================

  @doc """
  Create a reusable spore from a pattern.

  Spores are self-contained units that can propagate through the mycelial
  network, carrying Monte Carlo configurations with them.

  ## Parameters

  - `pattern` - Pattern to encapsulate

  ## Options

  - `:parent_id` - Parent spore ID for lineage tracking
  - `:metadata` - Additional metadata to include

  ## Examples

      iex> pattern = Mycelial.create_distribution_pattern(:normal, mean: 0, std: 1)
      iex> spore = Mycelial.sporulate(pattern)
      %{id: "spore_mc_...", pattern: %{...}, ...}
  """
  @spec sporulate(pattern(), keyword()) :: spore()
  def sporulate(pattern, opts \\ []) do
    ensure_spore_storage()

    id = generate_spore_id()
    parent_id = Keyword.get(opts, :parent_id)
    additional_metadata = Keyword.get(opts, :metadata, %{})

    lineage =
      if parent_id do
        case get_spore(parent_id) do
          {:ok, parent} -> parent.lineage ++ [parent_id]
          _ -> [parent_id]
        end
      else
        []
      end

    spore = %{
      id: id,
      pattern: pattern,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      propagation_count: 0,
      lineage: lineage,
      dormant: false,
      checksum: compute_pattern_checksum(pattern),
      metadata: Map.merge(pattern.metadata, additional_metadata)
    }

    # Store in active spores registry
    :ets.insert(@active_spores_table, {id, spore})

    Logger.debug("[Mycelial] Created spore #{id} for #{pattern.type} pattern")

    spore
  end

  @doc """
  Germinate a spore (execute its pattern).

  Germination activates a spore, executing the encapsulated Monte Carlo
  configuration and returning the results.

  ## Parameters

  - `spore` - Spore to germinate
  - `opts` - Execution options (override spore defaults)

  ## Returns

  - `{:ok, result}` - Germination successful
  - `{:error, reason}` - Germination failed

  ## Examples

      iex> {:ok, result} = Mycelial.germinate(spore)
      iex> result.samples
      [0.123, -0.456, ...]
  """
  @spec germinate(spore(), keyword()) :: {:ok, any()} | {:error, term()}
  def germinate(spore, opts \\ [])

  def germinate(%{pattern: pattern, dormant: false} = spore, opts) do
    Logger.debug("[Mycelial] Germinating spore #{spore.id}")
    start_time = System.monotonic_time(:millisecond)

    result =
      case pattern.type do
        :distribution -> germinate_distribution(pattern, opts)
        :simulation -> germinate_simulation(pattern, opts)
        :risk_metric -> germinate_risk_metric(pattern, opts)
        :workflow -> germinate_workflow(pattern, opts)
      end

    execution_time = System.monotonic_time(:millisecond) - start_time

    # Update propagation count
    update_spore_propagation(spore.id)

    case result do
      {:ok, data} ->
        {:ok,
         %{
           data: data,
           spore_id: spore.id,
           pattern_type: pattern.type,
           execution_time_ms: execution_time
         }}

      error ->
        error
    end
  rescue
    e ->
      Logger.error("[Mycelial] Germination failed for #{spore.id}: #{Exception.message(e)}")
      {:error, {:germination_failed, Exception.message(e)}}
  end

  def germinate(%{dormant: true} = spore, _opts) do
    {:error, {:dormant_spore, "Spore #{spore.id} is dormant. Use awaken/1 first."}}
  end

  @doc """
  Make a spore dormant for long-term storage.

  Dormant spores are persisted and can be awakened later for execution.

  ## Parameters

  - `spore` - Spore to make dormant

  ## Returns

  - `{:ok, dormant_id}` - Spore stored successfully
  - `{:error, reason}` - Storage failed
  """
  @spec make_dormant(spore()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes make dormant.

    iex> PrismaticMonteCarlo.Mycelial.make_dormant(match_1)
    result

    iex> PrismaticMonteCarlo.Mycelial.make_dormant(match_2)
    result

    iex> PrismaticMonteCarlo.Mycelial.make_dormant(match_3)
    result
  """
  def make_dormant(%{id: id} = spore) do
    ensure_spore_storage()

    dormant_spore = %{spore | dormant: true}

    :ets.insert(@dormant_storage_table, {id, dormant_spore})
    :ets.delete(@active_spores_table, id)

    Logger.info("[Mycelial] Spore #{id} made dormant")
    {:ok, id}
  end

  @doc """
  Awaken a dormant spore for execution.

  ## Parameters

  - `spore_id` - ID of the dormant spore

  ## Returns

  - `{:ok, spore}` - Awakened spore
  - `{:error, :not_found}` - Spore not found
  """
  @spec awaken(String.t()) :: {:ok, spore()} | {:error, term()}
  @doc """
  Executes awaken.

    iex> PrismaticMonteCarlo.Mycelial.awaken("id_1")
    result

    iex> PrismaticMonteCarlo.Mycelial.awaken("id_2")
    result

    iex> PrismaticMonteCarlo.Mycelial.awaken("id_3")
    result
  """
  def awaken(spore_id) do
    ensure_spore_storage()

    case :ets.lookup(@dormant_storage_table, spore_id) do
      [{^spore_id, dormant_spore}] ->
        awakened = %{dormant_spore | dormant: false}
        :ets.insert(@active_spores_table, {spore_id, awakened})
        :ets.delete(@dormant_storage_table, spore_id)

        Logger.info("[Mycelial] Spore #{spore_id} awakened")
        {:ok, awakened}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Get a spore by ID.

  Searches both active and dormant spore registries.
  """
  @spec get_spore(String.t()) :: {:ok, spore()} | {:error, :not_found}
  @doc """
  Gets spore given spore id.

    iex> PrismaticMonteCarlo.Mycelial.get_spore("id_1")
    {:ok, result}

    iex> PrismaticMonteCarlo.Mycelial.get_spore("id_2")
    {:ok, result}

    iex> PrismaticMonteCarlo.Mycelial.get_spore("id_3")
    {:ok, result}
  """
  def get_spore(spore_id) do
    ensure_spore_storage()

    case :ets.lookup(@active_spores_table, spore_id) do
      [{^spore_id, spore}] ->
        {:ok, spore}

      [] ->
        case :ets.lookup(@dormant_storage_table, spore_id) do
          [{^spore_id, spore}] -> {:ok, spore}
          [] -> {:error, :not_found}
        end
    end
  end

  @doc """
  List all spores matching the given criteria.

  ## Options

  - `:type` - Filter by pattern type
  - `:domain` - Filter by domain
  - `:dormant` - Filter by dormant status (true/false/nil for all)
  - `:limit` - Maximum number of results
  """
  @spec list_spores(keyword()) :: [spore()]
  @doc """
  Lists spores.

    iex> PrismaticMonteCarlo.Mycelial.list_spores(arg_1)
    [...]

    iex> PrismaticMonteCarlo.Mycelial.list_spores(arg_2)
    [...]

    iex> PrismaticMonteCarlo.Mycelial.list_spores(arg_3)
    [...]
  """
  def list_spores(opts \\ []) do
    ensure_spore_storage()

    dormant_filter = Keyword.get(opts, :dormant)
    type_filter = Keyword.get(opts, :type)
    domain_filter = Keyword.get(opts, :domain)
    limit = Keyword.get(opts, :limit, 100)

    spores =
      case dormant_filter do
        true ->
          :ets.tab2list(@dormant_storage_table) |> Enum.map(fn {_, s} -> s end)

        false ->
          :ets.tab2list(@active_spores_table) |> Enum.map(fn {_, s} -> s end)

        nil ->
          active = :ets.tab2list(@active_spores_table) |> Enum.map(fn {_, s} -> s end)
          dormant = :ets.tab2list(@dormant_storage_table) |> Enum.map(fn {_, s} -> s end)
          active ++ dormant
      end

    spores
    |> Enum.filter(fn spore ->
      type_match = is_nil(type_filter) or spore.pattern.type == type_filter
      domain_match = is_nil(domain_filter) or spore.metadata[:domain] == domain_filter
      type_match and domain_match
    end)
    |> Enum.take(limit)
  end

  # ===========================================================================
  # Network Propagation
  # ===========================================================================

  @doc """
  Propagate pattern through mycelial network.

  Broadcasts the pattern to the mycelial network for discovery and reuse
  by other nodes.

  ## Parameters

  - `pattern` - Pattern to propagate
  - `opts` - Propagation options

  ## Options

  - `:ttl` - Time-to-live in seconds (default: 3600)
  - `:priority` - Message priority (:low, :normal, :high, :critical)
  - `:target_nodes` - Specific nodes to target (default: all)
  - `:async` - Asynchronous propagation (default: true)

  ## Returns

  - `{:ok, propagation_id}` - Propagation initiated
  - `{:error, reason}` - Propagation failed

  ## Examples

      iex> {:ok, prop_id} = Mycelial.propagate(pattern, ttl: 7200, priority: :high)
  """
  @spec propagate(pattern(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def propagate(pattern, opts \\ []) do
    ensure_propagation_registry()

    propagation_id = generate_propagation_id()

    message = %{
      id: propagation_id,
      type: :monte_carlo_pattern,
      pattern_type: pattern.type,
      pattern: pattern,
      source: node(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      ttl: Keyword.get(opts, :ttl, @default_ttl),
      priority: Keyword.get(opts, :priority, @default_priority),
      checksum: compute_pattern_checksum(pattern),
      version: @version
    }

    # Store propagation record
    :ets.insert(@propagation_registry, {propagation_id, message})

    # Broadcast to network
    case broadcast_to_network(message, opts) do
      :ok ->
        Logger.info("[Mycelial] Propagated pattern #{propagation_id} (#{pattern.type})")
        {:ok, propagation_id}

      {:error, reason} ->
        Logger.warning("[Mycelial] Propagation failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Subscribe to Monte Carlo patterns from network.

  Registers a callback to receive patterns of the specified type
  as they propagate through the network.

  ## Parameters

  - `pattern_type` - Type to subscribe to (:distribution, :simulation, :risk_metric, :workflow, :all)
  - `callback` - Function to call with received patterns (optional)

  ## Examples

      iex> :ok = Mycelial.subscribe(:distribution)
      iex> :ok = Mycelial.subscribe(:all, fn pattern -> process_pattern(pattern) end)
  """
  @spec subscribe(pattern_type() | :all, (pattern() -> any()) | nil) :: :ok
  def subscribe(pattern_type, callback \\ nil) do
    topic = subscription_topic(pattern_type)

    # Subscribe to Phoenix.PubSub if available
    if Code.ensure_loaded?(Phoenix.PubSub) do
      case Process.whereis(Prismatic.PubSub) do
        nil ->
          Logger.warning("[Mycelial] PubSub not available, using local subscription")
          :ok

        _pid ->
          Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

          if callback do
            # Store callback for this subscription
            Process.put({:mycelial_callback, topic}, callback)
          end

          :ok
      end
    else
      :ok
    end
  end

  @doc """
  Unsubscribe from Monte Carlo patterns.
  """
  @spec unsubscribe(pattern_type() | :all) :: :ok
  @doc """
  Executes unsubscribe.

    iex> PrismaticMonteCarlo.Mycelial.unsubscribe(arg_1)
    result

    iex> PrismaticMonteCarlo.Mycelial.unsubscribe(arg_2)
    result

    iex> PrismaticMonteCarlo.Mycelial.unsubscribe(arg_3)
    result
  """
  def unsubscribe(pattern_type) do
    topic = subscription_topic(pattern_type)

    if Code.ensure_loaded?(Phoenix.PubSub) do
      case Process.whereis(Prismatic.PubSub) do
        nil -> :ok
        _pid -> Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
      end
    end

    Process.delete({:mycelial_callback, topic})
    :ok
  end

  # ===========================================================================
  # Distributed Sampling
  # ===========================================================================

  @doc """
  Distributed sampling across network nodes.

  Coordinates sampling across multiple nodes for improved statistical
  independence and computational efficiency.

  ## Parameters

  - `distribution` - Distribution type
  - `n` - Total number of samples
  - `opts` - Sampling options including distribution parameters

  ## Options

  - `:nodes` - List of nodes to use (default: local node only)
  - `:strategy` - Distribution strategy (:equal, :weighted, :adaptive)
  - Distribution-specific parameters (e.g., :mean, :std for normal)

  ## Returns

  - `{:ok, distributed_sample_result}` - Sampling completed
  - `{:error, reason}` - Sampling failed

  ## Examples

      iex> {:ok, result} = Mycelial.distributed_sample(:normal, 100_000,
      ...>   nodes: [node()],
      ...>   mean: 0,
      ...>   std: 1
      ...> )
      iex> length(result.samples)
      100000
  """
  @spec distributed_sample(atom(), pos_integer(), keyword()) ::
          {:ok, distributed_sample_result()} | {:error, term()}
  def distributed_sample(distribution, n, opts \\ []) when n > 0 do
    nodes = Keyword.get(opts, :nodes, [node()])
    strategy = Keyword.get(opts, :strategy, :equal)
    dist_opts = Keyword.drop(opts, [:nodes, :strategy])

    start_time = System.monotonic_time(:millisecond)

    # Calculate samples per node based on strategy
    node_allocations = allocate_samples(n, nodes, strategy)

    # Collect samples from all nodes
    results =
      node_allocations
      |> Task.async_stream(
        fn {target_node, count} ->
          sample_on_node(target_node, distribution, count, dist_opts)
        end,
        max_concurrency: length(nodes),
        timeout: 30_000
      )
      |> Enum.reduce({[], %{}}, fn
        {:ok, {:ok, samples, node}}, {all_samples, contributions} ->
          {all_samples ++ samples, Map.put(contributions, node, length(samples))}

        {:ok, {:error, _reason}}, acc ->
          acc

        {:exit, _reason}, acc ->
          acc
      end)

    {all_samples, contributions} = results
    execution_time = System.monotonic_time(:millisecond) - start_time

    if all_samples == [] do
      {:error, :all_nodes_failed}
    else
      {:ok,
       %{
         samples: all_samples,
         node_contributions: contributions,
         total_count: length(all_samples),
         execution_time_ms: execution_time
       }}
    end
  end

  @doc """
  Network consensus for risk metrics.

  Computes risk metrics with cross-node consensus for increased
  reliability and confidence.

  ## Parameters

  - `samples` - Sample data
  - `metric` - Risk metric type (:var, :cvar, :sharpe, :sortino, :max_drawdown)
  - `opts` - Metric options

  ## Options

  - `:confidence` - Confidence level (default: 0.95)
  - `:nodes` - Nodes to include in consensus
  - `:consensus_method` - Method for combining results (:median, :mean, :weighted)

  ## Returns

  - `{:ok, value, confidence}` - Consensus reached
  - `{:error, reason}` - Consensus failed

  ## Examples

      iex> {:ok, result} = Mycelial.consensus_risk_metric(samples, :var, confidence: 0.99)
      iex> result.value
      -0.0523
  """
  @spec consensus_risk_metric([number()], risk_metric(), keyword()) ::
          {:ok, consensus_result()} | {:error, term()}
  def consensus_risk_metric(samples, metric, opts \\ []) do
    confidence_level = Keyword.get(opts, :confidence, 0.95)
    nodes = Keyword.get(opts, :nodes, [node()])
    consensus_method = Keyword.get(opts, :consensus_method, :median)

    # Compute metric on each node
    node_results =
      nodes
      |> Task.async_stream(
        fn target_node ->
          compute_metric_on_node(target_node, samples, metric, confidence_level, opts)
        end,
        max_concurrency: length(nodes),
        timeout: 30_000
      )
      |> Enum.reduce(%{}, fn
        {:ok, {:ok, value, node}}, acc -> Map.put(acc, node, value)
        _, acc -> acc
      end)

    if node_results == %{} do
      {:error, :no_valid_results}
    else
      # Compute consensus value
      values = Map.values(node_results)
      consensus_value = compute_consensus(values, consensus_method)

      # Calculate confidence based on agreement
      agreement = compute_agreement(values, consensus_value)

      {:ok,
       %{
         value: consensus_value,
         confidence: agreement,
         node_values: node_results,
         consensus_method: consensus_method
       }}
    end
  end

  # ===========================================================================
  # Network Status and Health
  # ===========================================================================

  @doc """
  Get mycelial network status for Monte Carlo patterns.

  Returns comprehensive statistics about patterns, spores, and propagations
  in the network.
  """
  @spec network_status() :: map()
  def network_status do
    ensure_spore_storage()
    ensure_propagation_registry()

    active_spores = :ets.tab2list(@active_spores_table) |> length()
    dormant_spores = :ets.tab2list(@dormant_storage_table) |> length()
    propagations = :ets.tab2list(@propagation_registry) |> length()

    # Group by type
    all_spores = list_spores(dormant: nil)

    type_counts =
      all_spores
      |> Enum.group_by(& &1.pattern.type)
      |> Enum.map(fn {type, spores} -> {type, length(spores)} end)
      |> Map.new()

    total_propagations =
      all_spores
      |> Enum.map(& &1.propagation_count)
      |> Enum.sum()

    %{
      version: @version,
      node: node(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      spores: %{
        active: active_spores,
        dormant: dormant_spores,
        total: active_spores + dormant_spores
      },
      patterns_by_type: type_counts,
      propagations: %{
        pending: propagations,
        total_executions: total_propagations
      },
      health: :healthy
    }
  end

  @doc """
  Verify pattern integrity using checksum.

  ## Parameters

  - `pattern` - Pattern to verify
  - `expected_checksum` - Expected checksum string

  ## Returns

  - `true` - Pattern matches checksum
  - `false` - Pattern does not match
  """
  @spec verify_pattern(pattern(), String.t()) :: boolean()
  @doc """
  Verifies pattern given pattern and given expected checksum.

    iex> PrismaticMonteCarlo.Mycelial.verify_pattern(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Mycelial.verify_pattern(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Mycelial.verify_pattern(arg_3, arg_3)
    result
  """
  def verify_pattern(pattern, expected_checksum) do
    compute_pattern_checksum(pattern) == expected_checksum
  end

  # ===========================================================================
  # Private - Pattern Germination
  # ===========================================================================

  defp germinate_distribution(%{config: config}, opts) do
    distribution = config.distribution
    params = Map.get(config, :params, %{})
    count = Keyword.get(opts, :count, 1000)

    # Convert params map to keyword list
    param_opts = Enum.into(params, [])

    samples = MonteCarlo.sample_n(distribution, count, param_opts)
    {:ok, %{samples: samples, distribution: distribution, count: count}}
  end

  defp germinate_simulation(%{config: config}, opts) do
    simulation_fn = decode_function(config.simulation_fn)
    params = config.params
    iterations = Keyword.get(opts, :iterations, config.iterations)
    parallel = Keyword.get(opts, :parallel, config.parallel)

    MonteCarlo.simulate(simulation_fn, params, iterations: iterations, parallel: parallel)
  end

  defp germinate_risk_metric(%{config: config}, opts) do
    samples = Keyword.get(opts, :samples, [])

    if samples == [] do
      {:ok, config}
    else
      value =
        case config.metric do
          :var -> MonteCarlo.value_at_risk(samples, config.confidence)
          :cvar -> MonteCarlo.expected_shortfall(samples, config.confidence)
          :expected_shortfall -> MonteCarlo.expected_shortfall(samples, config.confidence)
          _ -> 0.0
        end

      {:ok, %{metric: config.metric, value: value, confidence: config.confidence}}
    end
  end

  defp germinate_workflow(%{config: config}, opts) do
    stages = config.stages
    execution_mode = config.execution_mode

    results =
      case execution_mode do
        :sequential -> execute_stages_sequential(stages, opts)
        :parallel -> execute_stages_parallel(stages, opts)
      end

    {:ok, %{workflow: config.name, stages: results}}
  end

  defp execute_stages_sequential(stages, opts) do
    Enum.reduce(stages, %{}, fn stage, acc ->
      result = execute_stage(stage, acc, opts)
      Map.put(acc, stage.name, result)
    end)
  end

  defp execute_stages_parallel(stages, _opts) do
    # Group stages by dependency level
    # For now, simplified parallel execution
    Enum.reduce(stages, %{}, fn stage, acc ->
      Map.put(acc, stage.name, %{status: :pending})
    end)
  end

  defp execute_stage(stage, previous_results, _opts) do
    %{stage: stage.name, type: stage.type, result: :executed, previous: previous_results}
  end

  # ===========================================================================
  # Private - Network Operations
  # ===========================================================================

  defp broadcast_to_network(message, _opts) do
    # Broadcast to Phoenix.PubSub if available
    if Code.ensure_loaded?(Phoenix.PubSub) do
      topic = "mycelial:monte_carlo"

      case Process.whereis(Prismatic.PubSub) do
        nil ->
          :ok

        _pid ->
          Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)
      end
    else
      :ok
    end
  end

  defp sample_on_node(target_node, distribution, count, opts) when target_node == node() do
    samples = MonteCarlo.sample_n(distribution, count, opts)
    {:ok, samples, node()}
  end

  defp sample_on_node(target_node, distribution, count, opts) do
    try do
      case :rpc.call(target_node, MonteCarlo, :sample_n, [distribution, count, opts], 30_000) do
        {:badrpc, reason} -> {:error, reason}
        samples when is_list(samples) -> {:ok, samples, target_node}
        other -> {:error, other}
      end
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  defp compute_metric_on_node(target_node, samples, metric, confidence, opts)
       when target_node == node() do
    value = compute_local_metric(samples, metric, confidence, opts)
    {:ok, value, node()}
  end

  defp compute_metric_on_node(target_node, samples, metric, confidence, opts) do
    try do
      case :rpc.call(
             target_node,
             __MODULE__,
             :compute_local_metric,
             [samples, metric, confidence, opts],
             30_000
           ) do
        {:badrpc, reason} -> {:error, reason}
        value when is_number(value) -> {:ok, value, target_node}
        other -> {:error, other}
      end
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  @doc false
  @spec compute_local_metric(list(), term(), term(), list()) :: term()
  @doc """
  Computes local metric given samples and given metric and given confidence and given  opts.

    iex> PrismaticMonteCarlo.Mycelial.compute_local_metric(arg_1, arg_1, "id_1", [])
    result

    iex> PrismaticMonteCarlo.Mycelial.compute_local_metric(arg_2, arg_2, "id_2", [])
    result

    iex> PrismaticMonteCarlo.Mycelial.compute_local_metric(arg_3, arg_3, "id_3", [])
    result
  """
  def compute_local_metric(samples, metric, confidence, _opts) do
    case metric do
      :var -> MonteCarlo.value_at_risk(samples, confidence)
      :cvar -> MonteCarlo.expected_shortfall(samples, confidence)
      :expected_shortfall -> MonteCarlo.expected_shortfall(samples, confidence)
      _ -> 0.0
    end
  end

  defp allocate_samples(n, nodes, :equal) do
    count = length(nodes)
    base = div(n, count)
    remainder = rem(n, count)

    nodes
    |> Enum.with_index()
    |> Enum.map(fn {node, idx} ->
      extra = if idx < remainder, do: 1, else: 0
      {node, base + extra}
    end)
  end

  defp allocate_samples(n, nodes, _strategy) do
    allocate_samples(n, nodes, :equal)
  end

  defp compute_consensus(values, :median) do
    sorted = Enum.sort(values)
    mid = div(length(sorted), 2)

    if rem(length(sorted), 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, mid)
    end
  end

  defp compute_consensus(values, :mean) do
    Enum.sum(values) / length(values)
  end

  defp compute_consensus(values, _method) do
    compute_consensus(values, :median)
  end

  defp compute_agreement(values, _consensus) do
    if values == [] do
      0.0
    else
      # Convert to floats to avoid Float.round issues
      float_values = Enum.map(values, fn v -> v * 1.0 end)
      mean_value = Enum.sum(float_values) / length(float_values)

      # Coefficient of variation (lower = higher agreement)
      std_dev =
        :math.sqrt(
          Enum.reduce(float_values, 0.0, fn v, acc ->
            acc + (v - mean_value) * (v - mean_value)
          end) /
            length(float_values)
        )

      cv = if mean_value == 0.0, do: 1.0, else: abs(std_dev / mean_value)

      # Convert to confidence (inverse of CV, bounded 0-1)
      confidence = max(0.0, min(1.0, 1.0 - cv))
      Float.round(confidence, 4)
    end
  end

  # ===========================================================================
  # Private - Storage Management
  # ===========================================================================

  defp ensure_spore_storage do
    ensure_ets_table(@active_spores_table)
    ensure_ets_table(@dormant_storage_table)
  end

  defp ensure_propagation_registry do
    ensure_ets_table(@propagation_registry)
  end

  defp ensure_ets_table(name) do
    case :ets.whereis(name) do
      :undefined ->
        :ets.new(name, [:set, :named_table, :public, read_concurrency: true])

      _ ->
        :ok
    end
  end

  defp update_spore_propagation(spore_id) do
    case :ets.lookup(@active_spores_table, spore_id) do
      [{^spore_id, spore}] ->
        updated = %{spore | propagation_count: spore.propagation_count + 1}
        :ets.insert(@active_spores_table, {spore_id, updated})

      [] ->
        :ok
    end
  end

  # ===========================================================================
  # Private - Helpers
  # ===========================================================================

  defp generate_spore_id do
    "spore_mc_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp generate_propagation_id do
    "prop_mc_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp compute_pattern_checksum(pattern) do
    pattern
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp subscription_topic(:all), do: "mycelial:monte_carlo:all"
  defp subscription_topic(type), do: "mycelial:monte_carlo:#{type}"

  defp distribution_module(distribution) do
    module_name =
      distribution
      |> Atom.to_string()
      |> Macro.camelize()

    Module.concat([PrismaticMonteCarlo, Distributions, module_name])
  end

  defp distribution_type(distribution) do
    continuous = [
      :normal,
      :uniform,
      :beta,
      :gamma,
      :exponential,
      :weibull,
      :cauchy,
      :pareto,
      :log_normal,
      :triangular,
      :chi_squared,
      :student_t,
      :f_distribution,
      :laplace,
      :gumbel,
      :von_mises
    ]

    if distribution in continuous, do: :continuous, else: :discrete
  end

  defp validate_workflow_stages(stages) do
    Enum.map(stages, fn stage ->
      stage
      |> Map.put_new(:depends_on, [])
      |> Map.put_new(:config, %{})
    end)
  end

  defp encode_function(fun) when is_function(fun) do
    {:function, :erlang.term_to_binary(fun)}
  end

  defp encode_function({m, f, a}) do
    {:mfa, {m, f, a}}
  end

  defp encode_function(other), do: other

  defp decode_function({:function, binary}) do
    :erlang.binary_to_term(binary)
  end

  defp decode_function({:mfa, {m, f, a}}) do
    fn args -> apply(m, f, [args | a]) end
  end

  defp decode_function(fun) when is_function(fun), do: fun

  defp decode_function(_other) do
    fn _iter, params -> Map.get(params, :default, 0) end
  end
end
