defmodule Prismatic.LLM.RouterV2.DistributedGeneticCoordinator do
  @moduledoc """
  Mycelial Network Coordinator for Distributed LLM Router Genetic Optimization

  Implements distributed genetic algorithm coordination across multiple RouterV2 instances
  using mycelial network principles for collective intelligence and cost optimization.

  ## Architecture

  ```
  ┌──────────────────────────────────────────────────────────────────────────────────┐
  │                    MYCELIAL GENETIC COORDINATION NETWORK                          │
  ├──────────────────────────────────────────────────────────────────────────────────┤
  │                                                                                    │
  │    ┌─────────────┐     ┌─────────────┐     ┌─────────────┐                       │
  │    │  RouterV2   │     │  RouterV2   │     │  RouterV2   │                       │
  │    │  Instance A │     │  Instance B │     │  Instance C │                       │
  │    │  (Gen 15)   │────▶│  (Gen 14)   │────▶│  (Gen 16)   │                       │
  │    │  Fit: 0.92  │     │  Fit: 0.87  │     │  Fit: 0.95  │                       │
  │    └──────┬──────┘     └──────┬──────┘     └──────┬──────┘                       │
  │           │                   │                   │                               │
  │           ▼                   ▼                   ▼                               │
  │    ┌────────────────────────────────────────────────────────────────────────┐   │
  │    │              STIGMERGY LAYER (Indirect Coordination)                    │   │
  │    │  - Pheromone trails for successful configurations                       │   │
  │    │  - Gradient descent toward optimal parameters                           │   │
  │    │  - Collective memory in distributed blackboard                          │   │
  │    └────────────────────────────────────────────────────────────────────────┘   │
  │           │                   │                   │                               │
  │           ▼                   ▼                   ▼                               │
  │    ┌────────────────────────────────────────────────────────────────────────┐   │
  │    │               CROSSOVER EXCHANGE PROTOCOL                               │   │
  │    │  - Genetic material sharing via PubSub                                  │   │
  │    │  - Fitness-weighted parameter selection                                 │   │
  │    │  - Conflict resolution via tournament selection                         │   │
  │    └────────────────────────────────────────────────────────────────────────┘   │
  │           │                   │                   │                               │
  │           ▼                   ▼                   ▼                               │
  │    ┌────────────────────────────────────────────────────────────────────────┐   │
  │    │              CONSENSUS MECHANISM                                        │   │
  │    │  - Distributed A/B testing coordination                                 │   │
  │    │  - Network-wide parameter voting                                        │   │
  │    │  - Quorum-based configuration adoption                                  │   │
  │    └────────────────────────────────────────────────────────────────────────┘   │
  │                                                                                    │
  └──────────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Key Concepts

  ### 1. Stigmergy-Based Coordination
  Indirect coordination through environmental modifications:
  - High-fitness configurations leave "pheromone trails"
  - Other instances follow gradients toward successful parameters
  - Trails decay over time, allowing adaptation to changing conditions

  ### 2. Distributed Crossover
  Cross-instance genetic material exchange:
  - Broadcast elite chromosomes (top 10% configurations)
  - Receive and integrate foreign genetic material
  - Maintain genetic diversity through controlled immigration

  ### 3. Collective Fitness Evaluation
  Network-wide performance aggregation:
  - Share performance metrics via mycelial signals
  - Calculate global fitness landscapes
  - Identify network-wide optimal configurations

  ### 4. Consensus-Based Adoption
  Distributed agreement on configuration changes:
  - Propose mutations with evidence (performance data)
  - Network votes on adoption
  - Quorum-based rollout with automatic rollback

  ## Protocol Messages

  ### Genetic Exchange
  - `:genetic_broadcast` - Share elite genetic material
  - `:genetic_request` - Request specific genetic material
  - `:genetic_crossover` - Propose crossover operation
  - `:genetic_acknowledgment` - Confirm genetic exchange

  ### Performance Sharing
  - `:fitness_report` - Share instance fitness metrics
  - `:performance_window` - Share rolling performance data
  - `:learning_propagation` - Share learned patterns

  ### Coordination
  - `:evolution_sync` - Synchronize generation counters
  - `:consensus_proposal` - Propose parameter adoption
  - `:consensus_vote` - Vote on proposals
  - `:rollback_signal` - Trigger configuration rollback

  ## Configuration

      config :prismatic, Prismatic.LLM.RouterV2.DistributedGeneticCoordinator,
        enabled: true,
        sync_interval_ms: 30_000,
        crossover_interval_ms: 60_000,
        elite_percentage: 0.10,
        immigration_rate: 0.05,
        consensus_quorum: 0.67,
        pheromone_decay_rate: 0.95,
        max_generation_lag: 5,
        network_partition_timeout_ms: 30_000

  ## Usage

      # Start coordinator
      {:ok, _pid} = DistributedGeneticCoordinator.start_link()

      # Join network
      :ok = DistributedGeneticCoordinator.join_network()

      # Broadcast genetic material
      :ok = DistributedGeneticCoordinator.broadcast_elite_genetics()

      # Request crossover
      {:ok, child_config} = DistributedGeneticCoordinator.request_crossover()

      # Check network consensus
      {:ok, consensus} = DistributedGeneticCoordinator.get_network_consensus()

  Authority: ARCHER SUPREME | Classification: DISTRIBUTED GENETIC OPTIMIZATION
  Version: 1.0.0
  Issue: #212
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.Signals
  alias Prismatic.SessionContext.MycelialCoordinator
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @vsn "1.0.0"

  # Configuration defaults
  @default_sync_interval_ms 30_000
  @default_crossover_interval_ms 60_000
  @default_elite_percentage 0.10
  @default_immigration_rate 0.05
  @default_consensus_quorum 0.67
  @default_pheromone_decay_rate 0.95
  @default_max_generation_lag 5
  @default_network_partition_timeout_ms 30_000
  @default_fitness_history_size 100
  @default_genetic_pool_size 50

  # PubSub topics
  @genetic_exchange_topic "mycelial:genetic:exchange"
  @fitness_broadcast_topic "mycelial:genetic:fitness"
  @consensus_topic "mycelial:genetic:consensus"
  @coordination_topic "mycelial:genetic:coordination"

  # Blackboard prefixes
  # Note: @pheromone_prefix reserved for future distributed pheromone storage
  # @pheromone_prefix "genetic:pheromones"
  @consensus_prefix "genetic:consensus"
  @genetic_pool_prefix "genetic:pool"

  defstruct [
    :instance_id,
    :node_id,
    :started_at,
    :config,
    :local_genetics,
    :network_genetics,
    :pheromone_trails,
    :fitness_landscape,
    :consensus_state,
    :network_peers,
    :metrics,
    :schedulers,
    :health
  ]

  @type chromosome :: %{
          config: map(),
          fitness: float(),
          generation: non_neg_integer(),
          instance_id: String.t(),
          created_at: DateTime.t(),
          performance_history: [float()]
        }

  @type pheromone_trail :: %{
          parameter: atom(),
          value: term(),
          strength: float(),
          contributors: [String.t()],
          last_reinforced: DateTime.t()
        }

  @type consensus_proposal :: %{
          id: String.t(),
          proposer: String.t(),
          parameter: atom(),
          old_value: term(),
          new_value: term(),
          evidence: map(),
          votes: %{String.t() => :accept | :reject},
          status: :pending | :accepted | :rejected | :expired,
          created_at: DateTime.t(),
          expires_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Distributed Genetic Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Join the mycelial genetic coordination network.

  Announces presence to other instances and begins synchronization.
  """
  @spec join_network() :: :ok | {:error, term()}
  def join_network do
    GenServer.call(__MODULE__, :join_network, 30_000)
  end

  @doc """
  Leave the genetic coordination network gracefully.
  """
  @spec leave_network() :: :ok
  def leave_network do
    GenServer.call(__MODULE__, :leave_network, 10_000)
  end

  @doc """
  Broadcast elite genetic material to the network.

  Shares top-performing configurations with other instances.
  """
  @spec broadcast_elite_genetics() :: :ok | {:error, term()}
  def broadcast_elite_genetics do
    GenServer.call(__MODULE__, :broadcast_elite_genetics, 30_000)
  end

  @doc """
  Request crossover with network genetic material.

  Returns a new configuration created by crossing local genetics
  with foreign genetic material from the network pool.
  """
  @spec request_crossover() :: {:ok, map()} | {:error, term()}
  def request_crossover do
    GenServer.call(__MODULE__, :request_crossover, 30_000)
  end

  @doc """
  Submit local fitness report to the network.

  Shares performance metrics for collective fitness evaluation.
  """
  @spec report_fitness(float(), map()) :: :ok
  def report_fitness(fitness, performance_data) do
    GenServer.cast(__MODULE__, {:report_fitness, fitness, performance_data})
  end

  @doc """
  Get current network consensus state.

  Returns active proposals and voting status.
  """
  @spec get_network_consensus() :: {:ok, map()} | {:error, term()}
  def get_network_consensus do
    GenServer.call(__MODULE__, :get_network_consensus, 10_000)
  end

  @doc """
  Propose a parameter change to the network.

  Initiates consensus voting for configuration update.
  """
  @spec propose_parameter_change(atom(), term(), term(), map()) ::
          {:ok, String.t()} | {:error, term()}
  def propose_parameter_change(parameter, old_value, new_value, evidence) do
    GenServer.call(
      __MODULE__,
      {:propose_parameter_change, parameter, old_value, new_value, evidence},
      30_000
    )
  end

  @doc """
  Vote on a consensus proposal.
  """
  @spec vote_on_proposal(String.t(), :accept | :reject) :: :ok | {:error, term()}
  def vote_on_proposal(proposal_id, vote) do
    GenServer.call(__MODULE__, {:vote_on_proposal, proposal_id, vote}, 10_000)
  end

  @doc """
  Get current coordinator status and metrics.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 10_000)
  end

  @doc """
  Register local RouterV2 genetics for coordination.
  """
  @spec register_local_genetics(map(), float(), non_neg_integer()) :: :ok
  def register_local_genetics(config, fitness, generation) do
    GenServer.cast(__MODULE__, {:register_local_genetics, config, fitness, generation})
  end

  @doc """
  Trigger manual network synchronization.
  """
  @spec sync_network() :: :ok | {:error, term()}
  def sync_network do
    GenServer.call(__MODULE__, :sync_network, 60_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    instance_id = generate_instance_id()
    node_id = Node.self() |> to_string()

    config = %{
      sync_interval_ms: Keyword.get(opts, :sync_interval_ms, @default_sync_interval_ms),
      crossover_interval_ms:
        Keyword.get(opts, :crossover_interval_ms, @default_crossover_interval_ms),
      elite_percentage: Keyword.get(opts, :elite_percentage, @default_elite_percentage),
      immigration_rate: Keyword.get(opts, :immigration_rate, @default_immigration_rate),
      consensus_quorum: Keyword.get(opts, :consensus_quorum, @default_consensus_quorum),
      pheromone_decay_rate:
        Keyword.get(opts, :pheromone_decay_rate, @default_pheromone_decay_rate),
      max_generation_lag: Keyword.get(opts, :max_generation_lag, @default_max_generation_lag),
      network_partition_timeout_ms:
        Keyword.get(opts, :network_partition_timeout_ms, @default_network_partition_timeout_ms),
      fitness_history_size:
        Keyword.get(opts, :fitness_history_size, @default_fitness_history_size),
      genetic_pool_size: Keyword.get(opts, :genetic_pool_size, @default_genetic_pool_size)
    }

    state = %__MODULE__{
      instance_id: instance_id,
      node_id: node_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: config,
      local_genetics: %{
        current_config: nil,
        current_fitness: 0.0,
        current_generation: 0,
        fitness_history: [],
        mutation_history: []
      },
      network_genetics: %{
        gene_pool: [],
        elite_chromosomes: [],
        foreign_immigrants: [],
        last_exchange: nil
      },
      pheromone_trails: %{},
      fitness_landscape: %{
        global_best_fitness: 0.0,
        global_best_config: nil,
        fitness_distribution: [],
        network_average_fitness: 0.0
      },
      consensus_state: %{
        active_proposals: %{},
        completed_proposals: [],
        last_consensus: nil
      },
      network_peers: %{},
      metrics: %{
        crossovers_performed: 0,
        mutations_shared: 0,
        consensus_rounds: 0,
        successful_adoptions: 0,
        rollbacks_triggered: 0,
        fitness_improvements: 0,
        network_syncs: 0,
        pheromone_reinforcements: 0
      },
      schedulers: %{
        sync: nil,
        crossover: nil,
        decay: nil,
        consensus: nil
      },
      health: %{
        status: :initializing,
        last_heartbeat: nil,
        network_connectivity: 0.0,
        generation_sync: true
      }
    }

    Logger.info(
      "[DistributedGeneticCoordinator] Initialized instance #{instance_id} on #{node_id}"
    )

    :telemetry.execute(
      [:prismatic, :llm, :genetic_coordinator, :started],
      %{timestamp: System.monotonic_time()},
      %{instance_id: instance_id, node_id: node_id}
    )

    {:ok, state}
  end

  @impl true
  def handle_call(:join_network, _from, state) do
    Logger.info("[DistributedGeneticCoordinator] Joining genetic coordination network")

    # Subscribe to coordination topics
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, @genetic_exchange_topic)
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, @fitness_broadcast_topic)
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, @consensus_topic)
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, @coordination_topic)

    # Announce presence
    announce_presence(state)

    # Schedule periodic tasks
    {:ok, sync_timer} = :timer.send_interval(state.config.sync_interval_ms, self(), :sync_network)

    {:ok, crossover_timer} =
      :timer.send_interval(state.config.crossover_interval_ms, self(), :crossover_cycle)

    {:ok, decay_timer} = :timer.send_interval(10_000, self(), :decay_pheromones)
    {:ok, consensus_timer} = :timer.send_interval(5_000, self(), :check_consensus)

    new_schedulers = %{
      state.schedulers
      | sync: sync_timer,
        crossover: crossover_timer,
        decay: decay_timer,
        consensus: consensus_timer
    }

    new_health = %{state.health | status: :connected, last_heartbeat: DateTime.utc_now()}

    # Emit mycelial signal
    Signals.emit(:genetic_network_joined, :moderate, %{
      instance_id: state.instance_id,
      node_id: state.node_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    {:reply, :ok, %{state | schedulers: new_schedulers, health: new_health}}
  end

  @impl true
  def handle_call(:leave_network, _from, state) do
    Logger.info("[DistributedGeneticCoordinator] Leaving genetic coordination network")

    # Cancel timers
    cancel_schedulers(state.schedulers)

    # Unsubscribe from topics
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @genetic_exchange_topic)
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @fitness_broadcast_topic)
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @consensus_topic)
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @coordination_topic)

    # Announce departure
    broadcast_coordination_message(:peer_departed, %{
      instance_id: state.instance_id,
      node_id: state.node_id
    })

    new_health = %{state.health | status: :disconnected}
    {:reply, :ok, %{state | health: new_health}}
  end

  @impl true
  def handle_call(:broadcast_elite_genetics, _from, state) do
    case do_broadcast_elite_genetics(state) do
      {:ok, count} ->
        Logger.info("[DistributedGeneticCoordinator] Broadcast #{count} elite chromosomes")
        {:reply, :ok, state}

      {:error, _reason} = error ->
        Logger.warning("[DistributedGeneticCoordinator] Failed to broadcast: #{inspect(error)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:request_crossover, _from, state) do
    case do_crossover(state) do
      {:ok, child_config, new_state} ->
        {:reply, {:ok, child_config}, new_state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_network_consensus, _from, state) do
    consensus_info = %{
      active_proposals: state.consensus_state.active_proposals,
      peer_count: map_size(state.network_peers),
      quorum_threshold: state.config.consensus_quorum,
      last_consensus: state.consensus_state.last_consensus
    }

    {:reply, {:ok, consensus_info}, state}
  end

  @impl true
  def handle_call(
        {:propose_parameter_change, parameter, old_value, new_value, evidence},
        _from,
        state
      ) do
    proposal = create_proposal(state.instance_id, parameter, old_value, new_value, evidence)

    # Store proposal
    new_consensus_state = %{
      state.consensus_state
      | active_proposals: Map.put(state.consensus_state.active_proposals, proposal.id, proposal)
    }

    # Broadcast proposal
    broadcast_consensus_message(:proposal_created, proposal)

    # Store in blackboard for persistence
    store_proposal_in_blackboard(proposal)

    Logger.info(
      "[DistributedGeneticCoordinator] Created proposal #{proposal.id} for #{parameter}"
    )

    {:reply, {:ok, proposal.id}, %{state | consensus_state: new_consensus_state}}
  end

  @impl true
  def handle_call({:vote_on_proposal, proposal_id, vote}, _from, state) do
    case Map.get(state.consensus_state.active_proposals, proposal_id) do
      nil ->
        {:reply, {:error, :proposal_not_found}, state}

      proposal ->
        updated_proposal = %{
          proposal
          | votes: Map.put(proposal.votes, state.instance_id, vote)
        }

        new_active_proposals =
          Map.put(state.consensus_state.active_proposals, proposal_id, updated_proposal)

        # Broadcast vote
        broadcast_consensus_message(:vote_cast, %{
          proposal_id: proposal_id,
          voter: state.instance_id,
          vote: vote
        })

        new_state = %{
          state
          | consensus_state: %{state.consensus_state | active_proposals: new_active_proposals}
        }

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      instance_id: state.instance_id,
      node_id: state.node_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
      health: state.health,
      network_peers: map_size(state.network_peers),
      local_genetics: %{
        fitness: state.local_genetics.current_fitness,
        generation: state.local_genetics.current_generation,
        fitness_trend: calculate_fitness_trend(state.local_genetics.fitness_history)
      },
      network_genetics: %{
        gene_pool_size: length(state.network_genetics.gene_pool),
        elite_count: length(state.network_genetics.elite_chromosomes),
        immigrants: length(state.network_genetics.foreign_immigrants)
      },
      fitness_landscape: state.fitness_landscape,
      pheromone_trails: map_size(state.pheromone_trails),
      consensus: %{
        active_proposals: map_size(state.consensus_state.active_proposals),
        completed_proposals: length(state.consensus_state.completed_proposals)
      },
      metrics: state.metrics
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:sync_network, _from, state) do
    # do_network_sync always returns {:ok, state} per type analysis
    {:ok, new_state} = do_network_sync(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_cast({:register_local_genetics, config, fitness, generation}, state) do
    new_local_genetics = %{
      state.local_genetics
      | current_config: config,
        current_fitness: fitness,
        current_generation: generation,
        fitness_history:
          [fitness | state.local_genetics.fitness_history]
          |> Enum.take(state.config.fitness_history_size)
    }

    # Reinforce pheromone trails for successful configurations
    new_pheromone_trails =
      if fitness > state.local_genetics.current_fitness do
        reinforce_pheromones(state.pheromone_trails, config, fitness, state.instance_id)
      else
        state.pheromone_trails
      end

    {:noreply,
     %{state | local_genetics: new_local_genetics, pheromone_trails: new_pheromone_trails}}
  end

  @impl true
  def handle_cast({:report_fitness, fitness, performance_data}, state) do
    # Broadcast fitness to network
    broadcast_fitness_message(:fitness_report, %{
      instance_id: state.instance_id,
      fitness: fitness,
      generation: state.local_genetics.current_generation,
      performance: performance_data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    {:noreply, state}
  end

  @impl true
  def handle_info(:sync_network, state) do
    # do_network_sync always returns {:ok, state} per type analysis
    {:ok, new_state} = do_network_sync(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:crossover_cycle, state) do
    case do_crossover_cycle(state) do
      {:ok, new_state} ->
        {:noreply, new_state}

      {:error, _reason} ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:decay_pheromones, state) do
    new_trails = decay_pheromone_trails(state.pheromone_trails, state.config.pheromone_decay_rate)
    {:noreply, %{state | pheromone_trails: new_trails}}
  end

  @impl true
  def handle_info(:check_consensus, state) do
    new_state = process_consensus_proposals(state)
    {:noreply, new_state}
  end

  # Handle incoming genetic exchange messages
  @impl true
  def handle_info({:genetic_exchange, message_type, payload}, state) do
    new_state = handle_genetic_message(message_type, payload, state)
    {:noreply, new_state}
  end

  # Handle incoming fitness broadcast messages
  @impl true
  def handle_info({:fitness_broadcast, message_type, payload}, state) do
    new_state = handle_fitness_message(message_type, payload, state)
    {:noreply, new_state}
  end

  # Handle incoming consensus messages
  @impl true
  def handle_info({:consensus, message_type, payload}, state) do
    new_state = handle_consensus_message(message_type, payload, state)
    {:noreply, new_state}
  end

  # Handle incoming coordination messages
  @impl true
  def handle_info({:coordination, message_type, payload}, state) do
    new_state = handle_coordination_message(message_type, payload, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    cancel_schedulers(state.schedulers)
    :ok
  end

  # ============================================================================
  # Hot Code Upgrade
  # ============================================================================

  @impl true
  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  # ============================================================================
  # Private Implementation - Genetic Operations
  # ============================================================================

  defp do_broadcast_elite_genetics(state) do
    if state.local_genetics.current_config == nil do
      {:error, :no_local_genetics}
    else
      chromosome = %{
        config: state.local_genetics.current_config,
        fitness: state.local_genetics.current_fitness,
        generation: state.local_genetics.current_generation,
        instance_id: state.instance_id,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        performance_history: Enum.take(state.local_genetics.fitness_history, 10)
      }

      broadcast_genetic_message(:elite_chromosome, chromosome)

      # Store in blackboard
      store_chromosome_in_blackboard(chromosome)

      {:ok, 1}
    end
  end

  defp do_crossover(state) do
    eligible_mates =
      state.network_genetics.gene_pool
      |> Enum.filter(fn chrom ->
        chrom.instance_id != state.instance_id and
          chrom.fitness >= state.local_genetics.current_fitness * 0.8
      end)
      |> Enum.sort_by(& &1.fitness, :desc)
      |> Enum.take(5)

    case eligible_mates do
      [] ->
        {:error, :no_eligible_mates}

      mates ->
        # Tournament selection
        mate = Enum.random(mates)

        # Perform crossover
        child_config = crossover_configs(state.local_genetics.current_config, mate.config)

        # Apply mutation
        mutated_config = apply_mutation(child_config, state.config.immigration_rate)

        new_metrics = %{
          state.metrics
          | crossovers_performed: state.metrics.crossovers_performed + 1
        }

        {:ok, mutated_config, %{state | metrics: new_metrics}}
    end
  end

  defp do_crossover_cycle(state) do
    # Only perform if we have local genetics
    if state.local_genetics.current_config != nil do
      # Check if we should import foreign genetics
      if :rand.uniform() < state.config.immigration_rate do
        case do_crossover(state) do
          {:ok, _child_config, new_state} ->
            # Emit signal for crossover event
            Signals.emit(:genetic_crossover_performed, :moderate, %{
              instance_id: state.instance_id,
              generation: state.local_genetics.current_generation
            })

            {:ok, new_state}

          {:error, reason} ->
            {:error, reason}
        end
      else
        {:ok, state}
      end
    else
      {:ok, state}
    end
  end

  defp crossover_configs(config_a, config_b) do
    # Uniform crossover - randomly select each parameter from either parent
    Enum.reduce(Map.keys(config_a), %{}, fn key, acc ->
      value =
        if :rand.uniform() < 0.5 do
          Map.get(config_a, key)
        else
          Map.get(config_b, key, Map.get(config_a, key))
        end

      Map.put(acc, key, value)
    end)
  end

  defp apply_mutation(config, mutation_rate) do
    Enum.reduce(config, %{}, fn {key, value}, acc ->
      mutated_value =
        if :rand.uniform() < mutation_rate do
          mutate_value(key, value)
        else
          value
        end

      Map.put(acc, key, mutated_value)
    end)
  end

  defp mutate_value(key, value) when is_float(value) do
    # Gaussian mutation for floats
    mutation_amount = :rand.normal() * value * 0.1
    new_value = value + mutation_amount

    # Apply bounds based on parameter
    apply_bounds(key, new_value)
  end

  defp mutate_value(_key, value) when is_integer(value) do
    # Random step mutation for integers
    value + Enum.random([-1, 0, 1])
  end

  defp mutate_value(_key, value), do: value

  defp apply_bounds(:threshold, value), do: max(0.05, min(0.20, value))
  defp apply_bounds(:cooldown_min, value), do: max(100, min(500, round(value)))
  defp apply_bounds(:cooldown_max, value), do: max(500, min(1500, round(value)))
  defp apply_bounds(:max_backoff, value), do: max(3000, min(10_000, round(value)))
  defp apply_bounds(:backoff_multiplier, value), do: max(1.5, min(3.0, value))
  defp apply_bounds(:mutation_rate, value), do: max(0.05, min(0.30, value))
  defp apply_bounds(_key, value), do: value

  # ============================================================================
  # Private Implementation - Pheromone System (Stigmergy)
  # ============================================================================

  defp reinforce_pheromones(trails, config, fitness, instance_id) do
    Enum.reduce(config, trails, fn {param, value}, acc ->
      trail_key = "#{param}:#{value}"

      existing_trail =
        Map.get(acc, trail_key, %{
          parameter: param,
          value: value,
          strength: 0.0,
          contributors: [],
          last_reinforced: nil
        })

      reinforcement = fitness * 0.1

      updated_trail = %{
        existing_trail
        | strength: min(1.0, existing_trail.strength + reinforcement),
          contributors: Enum.uniq([instance_id | existing_trail.contributors]),
          last_reinforced: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      Map.put(acc, trail_key, updated_trail)
    end)
  end

  defp decay_pheromone_trails(trails, decay_rate) do
    trails
    |> Enum.map(fn {key, trail} ->
      decayed_strength = trail.strength * decay_rate
      {key, %{trail | strength: decayed_strength}}
    end)
    |> Enum.filter(fn {_key, trail} -> trail.strength > 0.01 end)
    |> Map.new()
  end

  # ============================================================================
  # Private Implementation - Network Synchronization
  # ============================================================================

  defp do_network_sync(state) do
    # Broadcast current state
    broadcast_coordination_message(:sync_request, %{
      instance_id: state.instance_id,
      generation: state.local_genetics.current_generation,
      fitness: state.local_genetics.current_fitness,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Load shared state from blackboard
    gene_pool = load_gene_pool_from_blackboard(state.config.genetic_pool_size)

    # Update fitness landscape
    new_fitness_landscape = calculate_fitness_landscape(gene_pool, state)

    new_network_genetics = %{
      state.network_genetics
      | gene_pool: gene_pool,
        last_exchange: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_metrics = %{state.metrics | network_syncs: state.metrics.network_syncs + 1}

    new_health = %{
      state.health
      | last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second),
        network_connectivity: calculate_network_connectivity(state.network_peers)
    }

    {:ok,
     %{
       state
       | network_genetics: new_network_genetics,
         fitness_landscape: new_fitness_landscape,
         metrics: new_metrics,
         health: new_health
     }}
  end

  defp calculate_fitness_landscape(gene_pool, state) do
    if Enum.empty?(gene_pool) do
      state.fitness_landscape
    else
      fitnesses = Enum.map(gene_pool, & &1.fitness)

      %{
        global_best_fitness: Enum.max(fitnesses),
        global_best_config: Enum.max_by(gene_pool, & &1.fitness).config,
        fitness_distribution: fitnesses,
        network_average_fitness: Enum.sum(fitnesses) / Enum.count(fitnesses)
      }
    end
  end

  defp calculate_network_connectivity(peers) do
    peer_count = map_size(peers)

    if peer_count > 0 do
      active_peers =
        peers
        |> Enum.count(fn {_id, peer} ->
          DateTime.diff(
            DateTime.utc_now() |> DateTime.truncate(:second),
            peer.last_seen,
            :second
          ) < 60
        end)

      active_peers / peer_count
    else
      0.0
    end
  end

  # ============================================================================
  # Private Implementation - Consensus Mechanism
  # ============================================================================

  defp create_proposal(proposer, parameter, old_value, new_value, evidence) do
    %{
      id: "proposal_#{System.unique_integer([:positive])}_#{:rand.uniform(10000)}",
      proposer: proposer,
      parameter: parameter,
      old_value: old_value,
      new_value: new_value,
      evidence: evidence,
      votes: %{proposer => :accept},
      status: :pending,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      expires_at: DateTime.add(DateTime.utc_now(), 300, :second) |> DateTime.truncate(:second)
    }
  end

  defp process_consensus_proposals(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    peer_count = max(1, map_size(state.network_peers) + 1)
    quorum_needed = ceil(peer_count * state.config.consensus_quorum)

    {active, completed} =
      state.consensus_state.active_proposals
      |> Enum.reduce({%{}, state.consensus_state.completed_proposals}, fn {id, proposal},
                                                                          {active_acc,
                                                                           completed_acc} ->
        cond do
          # Expired
          DateTime.compare(now, proposal.expires_at) == :gt ->
            expired_proposal = %{proposal | status: :expired}
            {active_acc, [expired_proposal | completed_acc]}

          # Check for consensus
          true ->
            accept_votes = Enum.count(proposal.votes, fn {_id, vote} -> vote == :accept end)
            reject_votes = Enum.count(proposal.votes, fn {_id, vote} -> vote == :reject end)

            cond do
              accept_votes >= quorum_needed ->
                accepted_proposal = %{proposal | status: :accepted}
                apply_consensus_decision(accepted_proposal)
                {active_acc, [accepted_proposal | completed_acc]}

              reject_votes > peer_count - quorum_needed ->
                rejected_proposal = %{proposal | status: :rejected}
                {active_acc, [rejected_proposal | completed_acc]}

              true ->
                {Map.put(active_acc, id, proposal), completed_acc}
            end
        end
      end)

    %{
      state
      | consensus_state: %{
          state.consensus_state
          | active_proposals: active,
            completed_proposals: completed
        }
    }
  end

  defp apply_consensus_decision(proposal) do
    Logger.info(
      "[DistributedGeneticCoordinator] Applying consensus decision: #{proposal.parameter} = #{inspect(proposal.new_value)}"
    )

    # Emit signal for consensus reached
    Signals.emit(:genetic_consensus_reached, :strong, %{
      proposal_id: proposal.id,
      parameter: proposal.parameter,
      new_value: proposal.new_value,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Propagate through mycelial network
    MycelialCoordinator.propagate_llm_learning(%{
      pattern_type: :network_consensus_parameter,
      learning: %{
        parameter: proposal.parameter,
        value: proposal.new_value,
        evidence: proposal.evidence,
        voters: map_size(proposal.votes)
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  # ============================================================================
  # Private Implementation - Message Handling
  # ============================================================================

  defp handle_genetic_message(:elite_chromosome, chromosome, state) do
    if chromosome.instance_id != state.instance_id do
      new_gene_pool =
        [chromosome | state.network_genetics.gene_pool]
        |> Enum.uniq_by(& &1.instance_id)
        |> Enum.sort_by(& &1.fitness, :desc)
        |> Enum.take(state.config.genetic_pool_size)

      elite_chromosomes =
        new_gene_pool
        |> Enum.take(ceil(length(new_gene_pool) * state.config.elite_percentage))

      new_network_genetics = %{
        state.network_genetics
        | gene_pool: new_gene_pool,
          elite_chromosomes: elite_chromosomes
      }

      %{state | network_genetics: new_network_genetics}
    else
      state
    end
  end

  defp handle_genetic_message(_type, _payload, state), do: state

  defp handle_fitness_message(:fitness_report, payload, state) do
    if payload.instance_id != state.instance_id do
      # Update peer tracking
      peer_info = %{
        instance_id: payload.instance_id,
        fitness: payload.fitness,
        generation: payload.generation,
        last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      new_peers = Map.put(state.network_peers, payload.instance_id, peer_info)

      # Check generation sync
      generation_lag = abs(state.local_genetics.current_generation - payload.generation)
      generation_sync = generation_lag <= state.config.max_generation_lag

      new_health = %{state.health | generation_sync: generation_sync}

      %{state | network_peers: new_peers, health: new_health}
    else
      state
    end
  end

  defp handle_fitness_message(_type, _payload, state), do: state

  defp handle_consensus_message(:proposal_created, proposal, state) do
    if proposal.proposer != state.instance_id do
      new_proposals =
        Map.put(state.consensus_state.active_proposals, proposal.id, proposal)

      %{state | consensus_state: %{state.consensus_state | active_proposals: new_proposals}}
    else
      state
    end
  end

  defp handle_consensus_message(:vote_cast, %{proposal_id: id, voter: voter, vote: vote}, state) do
    if voter != state.instance_id do
      case Map.get(state.consensus_state.active_proposals, id) do
        nil ->
          state

        proposal ->
          updated_proposal = %{proposal | votes: Map.put(proposal.votes, voter, vote)}
          new_proposals = Map.put(state.consensus_state.active_proposals, id, updated_proposal)
          %{state | consensus_state: %{state.consensus_state | active_proposals: new_proposals}}
      end
    else
      state
    end
  end

  defp handle_consensus_message(_type, _payload, state), do: state

  defp handle_coordination_message(:peer_joined, payload, state) do
    peer_info = %{
      instance_id: payload.instance_id,
      node_id: payload.node_id,
      fitness: 0.0,
      generation: 0,
      last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_peers = Map.put(state.network_peers, payload.instance_id, peer_info)
    %{state | network_peers: new_peers}
  end

  defp handle_coordination_message(:peer_departed, payload, state) do
    new_peers = Map.delete(state.network_peers, payload.instance_id)
    %{state | network_peers: new_peers}
  end

  defp handle_coordination_message(:sync_request, payload, state) do
    if payload.instance_id != state.instance_id do
      peer_info = %{
        instance_id: payload.instance_id,
        fitness: payload.fitness,
        generation: payload.generation,
        last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      new_peers = Map.put(state.network_peers, payload.instance_id, peer_info)
      %{state | network_peers: new_peers}
    else
      state
    end
  end

  defp handle_coordination_message(_type, _payload, state), do: state

  # ============================================================================
  # Private Implementation - Broadcasting
  # ============================================================================

  defp announce_presence(state) do
    broadcast_coordination_message(:peer_joined, %{
      instance_id: state.instance_id,
      node_id: state.node_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  defp broadcast_genetic_message(type, payload) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @genetic_exchange_topic,
      {:genetic_exchange, type, payload}
    )
  end

  defp broadcast_fitness_message(type, payload) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @fitness_broadcast_topic,
      {:fitness_broadcast, type, payload}
    )
  end

  defp broadcast_consensus_message(type, payload) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @consensus_topic,
      {:consensus, type, payload}
    )
  end

  defp broadcast_coordination_message(type, payload) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @coordination_topic,
      {:coordination, type, payload}
    )
  end

  # ============================================================================
  # Private Implementation - Blackboard Storage
  # ============================================================================

  defp store_chromosome_in_blackboard(chromosome) do
    key = "#{@genetic_pool_prefix}:#{chromosome.instance_id}"

    try do
      MCPClient.store(key, %{
        chromosome: chromosome,
        stored_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    rescue
      error ->
        Logger.error(
          "CRITICAL: Failed to store genetic chromosome - genetic coordination compromised",
          error: inspect(error),
          instance_id: chromosome.instance_id,
          key: key
        )

        # Emit telemetry for monitoring
        :telemetry.execute([:prismatic, :genetic, :storage, :failure], %{}, %{
          type: :chromosome,
          key: key,
          instance_id: chromosome.instance_id
        })

        {:error, {:chromosome_storage_failed, error}}
    end
  end

  defp store_proposal_in_blackboard(proposal) do
    key = "#{@consensus_prefix}:#{proposal.id}"

    try do
      MCPClient.store(key, %{
        proposal: proposal,
        stored_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    rescue
      error ->
        Logger.error(
          "CRITICAL: Failed to store genetic proposal - consensus coordination compromised",
          error: inspect(error),
          proposal_id: proposal.id,
          key: key
        )

        # Emit telemetry for monitoring
        :telemetry.execute([:prismatic, :genetic, :storage, :failure], %{}, %{
          type: :proposal,
          key: key,
          proposal_id: proposal.id
        })

        {:error, {:proposal_storage_failed, error}}
    end
  end

  defp load_gene_pool_from_blackboard(max_size) do
    # Query blackboard for recent chromosomes
    case MCPClient.query(@genetic_pool_prefix, %{limit: max_size}) do
      {:ok, results} ->
        results
        |> Enum.map(fn %{"chromosome" => chrom} -> chrom end)
        |> Enum.sort_by(& &1.fitness, :desc)

      {:error, _} ->
        []
    end
  rescue
    _ -> []
  end

  # ============================================================================
  # Private Implementation - Helpers
  # ============================================================================

  defp generate_instance_id do
    "genetic_#{Node.self()}_#{System.unique_integer([:positive])}"
  end

  defp cancel_schedulers(schedulers) do
    Enum.each(schedulers, fn {_name, timer} ->
      if timer, do: :timer.cancel(timer)
    end)
  end

  defp calculate_fitness_trend(history) do
    if Enum.count(history) < 3 do
      :stable
    else
      recent = Enum.take(history, 5)
      older = Enum.slice(history, 5, 5)

      if Enum.empty?(older) do
        :stable
      else
        recent_avg = Enum.sum(recent) / Enum.count(recent)
        older_avg = Enum.sum(older) / Enum.count(older)

        cond do
          recent_avg > older_avg * 1.05 -> :improving
          recent_avg < older_avg * 0.95 -> :declining
          true -> :stable
        end
      end
    end
  end
end
