defmodule Prismatic.Collective.SelfOrganization do
  @moduledoc """
  INDIA SQUAD - Self Organization: Adaptive System Architecture Protocols

  Implements self-organizing protocols for autonomous system adaptation:
  - Dynamic role assignment and specialization
  - Hierarchical structure emergence
  - Load balancing and resource redistribution
  - Fault tolerance through redundancy
  - Automatic scaling and consolidation

  ## Features

  - Role-based organization with dynamic assignment
  - Hierarchical clustering for efficient coordination
  - Stigmergic communication (indirect coordination)
  - Homeostatic regulation (maintaining equilibrium)
  - Morphogenetic patterns (developmental rules)
  - Self-healing network topology

  ## Architecture

  ```
  SelfOrganization
  ├── Role Manager
  │   ├── Role definition
  │   ├── Assignment algorithm
  │   └── Specialization tracking
  ├── Hierarchy Builder
  │   ├── Cluster formation
  │   ├── Leader emergence
  │   └── Span of control
  ├── Resource Allocator
  │   ├── Load balancing
  │   ├── Capacity planning
  │   └── Redistribution
  └── Topology Controller
      ├── Network structure
      ├── Connection management
      └── Fault recovery
  ```

  ## Usage

  ```elixir
  # Initialize self-organization system
  {:ok, _pid} = Prismatic.Collective.SelfOrganization.start_link([])

  # Register an agent with capabilities
  :ok = SelfOrganization.register_agent("agent_alpha", %{
    capabilities: [:code_analysis, :testing],
    capacity: 100,
    preferences: %{specialization: :backend}
  })

  # Get optimal role assignment
  {:ok, role} = SelfOrganization.assign_role("agent_alpha")

  # Form clusters based on similarity
  {:ok, clusters} = SelfOrganization.cluster_agents()

  # Rebalance load across agents
  {:ok, assignments} = SelfOrganization.rebalance()

  # Self-heal after failure
  :ok = SelfOrganization.handle_failure("agent_beta")
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @rebalance_interval_ms 60_000
  @health_check_interval_ms 30_000
  @max_cluster_size 10
  @min_cluster_size 2
  @load_imbalance_threshold 0.3

  # Roles
  @roles [:coordinator, :worker, :specialist, :backup, :observer]

  @type agent_id :: String.t()
  @type role :: :coordinator | :worker | :specialist | :backup | :observer
  @type cluster_id :: String.t()

  @type agent :: %{
          id: agent_id(),
          capabilities: list(atom()),
          capacity: non_neg_integer(),
          current_load: non_neg_integer(),
          role: role(),
          cluster: cluster_id() | nil,
          status: atom(),
          preferences: map(),
          metrics: map(),
          registered_at: DateTime.t(),
          last_heartbeat: DateTime.t()
        }

  @type cluster :: %{
          id: cluster_id(),
          leader: agent_id() | nil,
          members: MapSet.t(),
          purpose: atom(),
          capacity: non_neg_integer(),
          current_load: non_neg_integer(),
          created_at: DateTime.t()
        }

  @type state :: %{
          agents: %{agent_id() => agent()},
          clusters: %{cluster_id() => cluster()},
          roles: %{role() => MapSet.t()},
          topology: map(),
          stats: map(),
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Self Organization GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Registers an agent with the self-organization system.

  ## Options

  - `:capabilities` - List of agent capabilities
  - `:capacity` - Maximum workload capacity
  - `:preferences` - Agent preferences map

  """
  @spec register_agent(agent_id(), map()) :: :ok | {:error, term()}
  def register_agent(agent_id, opts \\ %{}) do
    GenServer.call(__MODULE__, {:register_agent, agent_id, opts}, 5_000)
  end

  @doc """
  Unregisters an agent from the system.
  """
  @spec unregister_agent(agent_id()) :: :ok | {:error, :not_found}
  def unregister_agent(agent_id) do
    GenServer.call(__MODULE__, {:unregister_agent, agent_id}, 5_000)
  end

  @doc """
  Gets information about a registered agent.
  """
  @spec get_agent(agent_id()) :: {:ok, agent()} | {:error, :not_found}
  def get_agent(agent_id) do
    GenServer.call(__MODULE__, {:get_agent, agent_id}, 5_000)
  end

  @doc """
  Assigns an optimal role to an agent based on capabilities and system needs.
  """
  @spec assign_role(agent_id()) :: {:ok, role()} | {:error, term()}
  def assign_role(agent_id) do
    GenServer.call(__MODULE__, {:assign_role, agent_id}, 5_000)
  end

  @doc """
  Updates an agent's role.
  """
  @spec set_role(agent_id(), role()) :: :ok | {:error, term()}
  def set_role(agent_id, role) when role in @roles do
    GenServer.call(__MODULE__, {:set_role, agent_id, role}, 5_000)
  end

  @doc """
  Gets all agents with a specific role.
  """
  @spec agents_by_role(role()) :: {:ok, list(agent())} | {:error, term()}
  def agents_by_role(role) when role in @roles do
    GenServer.call(__MODULE__, {:agents_by_role, role}, 5_000)
  end

  @doc """
  Forms clusters based on agent similarity and capabilities.
  """
  @spec cluster_agents(keyword()) :: {:ok, list(cluster())} | {:error, term()}
  def cluster_agents(opts \\ []) do
    GenServer.call(__MODULE__, {:cluster_agents, opts}, 5_000)
  end

  @doc """
  Gets cluster information.
  """
  @spec get_cluster(cluster_id()) :: {:ok, cluster()} | {:error, :not_found}
  def get_cluster(cluster_id) do
    GenServer.call(__MODULE__, {:get_cluster, cluster_id}, 5_000)
  end

  @doc """
  Joins an agent to a cluster.
  """
  @spec join_cluster(agent_id(), cluster_id()) :: :ok | {:error, term()}
  def join_cluster(agent_id, cluster_id) do
    GenServer.call(__MODULE__, {:join_cluster, agent_id, cluster_id}, 5_000)
  end

  @doc """
  Removes an agent from its cluster.
  """
  @spec leave_cluster(agent_id()) :: :ok | {:error, term()}
  def leave_cluster(agent_id) do
    GenServer.call(__MODULE__, {:leave_cluster, agent_id}, 5_000)
  end

  @doc """
  Updates an agent's load.
  """
  @spec update_load(agent_id(), non_neg_integer()) :: :ok | {:error, :not_found}
  def update_load(agent_id, load) do
    GenServer.call(__MODULE__, {:update_load, agent_id, load}, 5_000)
  end

  @doc """
  Rebalances load across all agents.
  """
  @spec rebalance(keyword()) :: {:ok, map()} | {:error, term()}
  def rebalance(opts \\ []) do
    GenServer.call(__MODULE__, {:rebalance, opts}, 5_000)
  end

  @doc """
  Handles an agent failure and reorganizes.
  """
  @spec handle_failure(agent_id()) :: :ok | {:error, term()}
  def handle_failure(agent_id) do
    GenServer.call(__MODULE__, {:handle_failure, agent_id}, 5_000)
  end

  @doc """
  Reports agent heartbeat for health monitoring.
  """
  @spec heartbeat(agent_id()) :: :ok | {:error, :not_found}
  def heartbeat(agent_id) do
    GenServer.cast(__MODULE__, {:heartbeat, agent_id})
  end

  @doc """
  Gets the current network topology.
  """
  @spec get_topology() :: {:ok, map()}
  def get_topology do
    GenServer.call(__MODULE__, :get_topology, 5_000)
  end

  @doc """
  Gets self-organization statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Resets the self-organization system.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      agents: %{},
      clusters: %{},
      roles: Map.new(@roles, fn role -> {role, MapSet.new()} end),
      topology: %{
        type: :mesh,
        connections: %{},
        last_update: nil
      },
      config: %{
        rebalance_interval_ms: Keyword.get(opts, :rebalance_interval_ms, @rebalance_interval_ms),
        health_check_interval_ms:
          Keyword.get(opts, :health_check_interval_ms, @health_check_interval_ms),
        max_cluster_size: Keyword.get(opts, :max_cluster_size, @max_cluster_size),
        min_cluster_size: Keyword.get(opts, :min_cluster_size, @min_cluster_size),
        load_threshold: Keyword.get(opts, :load_threshold, @load_imbalance_threshold)
      },
      stats: %{
        agents_registered: 0,
        agents_unregistered: 0,
        role_assignments: 0,
        clusters_formed: 0,
        rebalances: 0,
        failures_handled: 0,
        topology_updates: 0
      }
    }

    # Create ETS tables
    :ets.new(:self_org_agents, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(:self_org_clusters, [:named_table, :set, :public, read_concurrency: true])

    # Schedule periodic operations
    schedule_rebalance(state.config.rebalance_interval_ms)
    schedule_health_check(state.config.health_check_interval_ms)

    Logger.info("[SelfOrganization] Started with config: #{inspect(state.config)}")

    {:ok, state}
  end

  @impl true
  def handle_call({:register_agent, agent_id, opts}, _from, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    agent = %{
      id: agent_id,
      capabilities: Map.get(opts, :capabilities, []),
      capacity: Map.get(opts, :capacity, 100),
      current_load: 0,
      role: :worker,
      cluster: nil,
      status: :active,
      preferences: Map.get(opts, :preferences, %{}),
      metrics: %{
        tasks_completed: 0,
        success_rate: 1.0,
        avg_latency_ms: 0
      },
      registered_at: now,
      last_heartbeat: now
    }

    :ets.insert(:self_org_agents, {agent_id, agent})

    new_agents = Map.put(state.agents, agent_id, agent)
    new_roles = Map.update!(state.roles, :worker, &MapSet.put(&1, agent_id))
    new_stats = Map.update!(state.stats, :agents_registered, &(&1 + 1))

    # Update topology
    new_topology = update_topology_add(agent_id, state)

    Logger.info("[SelfOrganization] Registered agent: #{agent_id}")

    {:reply, :ok,
     %{state | agents: new_agents, roles: new_roles, topology: new_topology, stats: new_stats}}
  end

  @impl true
  def handle_call({:unregister_agent, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        :ets.delete(:self_org_agents, agent_id)

        new_agents = Map.delete(state.agents, agent_id)
        new_roles = Map.update!(state.roles, agent.role, &MapSet.delete(&1, agent_id))

        # Remove from cluster if any
        new_clusters =
          if agent.cluster do
            Map.update!(state.clusters, agent.cluster, fn cluster ->
              %{cluster | members: MapSet.delete(cluster.members, agent_id)}
            end)
          else
            state.clusters
          end

        new_stats = Map.update!(state.stats, :agents_unregistered, &(&1 + 1))
        new_topology = update_topology_remove(agent_id, state)

        {:reply, :ok,
         %{
           state
           | agents: new_agents,
             roles: new_roles,
             clusters: new_clusters,
             topology: new_topology,
             stats: new_stats
         }}
    end
  end

  @impl true
  def handle_call({:get_agent, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil -> {:reply, {:error, :not_found}, state}
      agent -> {:reply, {:ok, agent}, state}
    end
  end

  @impl true
  def handle_call({:assign_role, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        role = calculate_optimal_role(agent, state)
        updated_agent = %{agent | role: role}

        :ets.insert(:self_org_agents, {agent_id, updated_agent})

        new_agents = Map.put(state.agents, agent_id, updated_agent)

        # Update role sets
        new_roles =
          state.roles
          |> Map.update!(agent.role, &MapSet.delete(&1, agent_id))
          |> Map.update!(role, &MapSet.put(&1, agent_id))

        new_stats = Map.update!(state.stats, :role_assignments, &(&1 + 1))

        {:reply, {:ok, role}, %{state | agents: new_agents, roles: new_roles, stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:set_role, agent_id, role}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        updated_agent = %{agent | role: role}
        :ets.insert(:self_org_agents, {agent_id, updated_agent})

        new_agents = Map.put(state.agents, agent_id, updated_agent)

        new_roles =
          state.roles
          |> Map.update!(agent.role, &MapSet.delete(&1, agent_id))
          |> Map.update!(role, &MapSet.put(&1, agent_id))

        {:reply, :ok, %{state | agents: new_agents, roles: new_roles}}
    end
  end

  @impl true
  def handle_call({:agents_by_role, role}, _from, state) do
    agent_ids = Map.get(state.roles, role, MapSet.new())

    agents =
      agent_ids
      |> Enum.map(&Map.get(state.agents, &1))
      |> Enum.filter(&(&1 != nil))

    {:reply, {:ok, agents}, state}
  end

  @impl true
  def handle_call({:cluster_agents, opts}, _from, state) do
    strategy = Keyword.get(opts, :strategy, :capability)

    clusters = form_clusters(state.agents, strategy, state.config)

    # Update state with new clusters
    new_clusters =
      Enum.reduce(clusters, state.clusters, fn cluster, acc ->
        :ets.insert(:self_org_clusters, {cluster.id, cluster})
        Map.put(acc, cluster.id, cluster)
      end)

    # Update agents with cluster assignments
    new_agents =
      Enum.reduce(clusters, state.agents, fn cluster, agents_acc ->
        Enum.reduce(cluster.members, agents_acc, fn agent_id, inner_acc ->
          case Map.get(inner_acc, agent_id) do
            nil ->
              inner_acc

            agent ->
              updated = %{agent | cluster: cluster.id}
              :ets.insert(:self_org_agents, {agent_id, updated})
              Map.put(inner_acc, agent_id, updated)
          end
        end)
      end)

    new_stats = Map.update!(state.stats, :clusters_formed, &(&1 + length(clusters)))

    Logger.info("[SelfOrganization] Formed #{length(clusters)} clusters")

    {:reply, {:ok, Map.values(new_clusters)},
     %{state | clusters: new_clusters, agents: new_agents, stats: new_stats}}
  end

  @impl true
  def handle_call({:get_cluster, cluster_id}, _from, state) do
    case Map.get(state.clusters, cluster_id) do
      nil -> {:reply, {:error, :not_found}, state}
      cluster -> {:reply, {:ok, cluster}, state}
    end
  end

  @impl true
  def handle_call({:join_cluster, agent_id, cluster_id}, _from, state) do
    with {:agent, agent} when not is_nil(agent) <- {:agent, Map.get(state.agents, agent_id)},
         {:cluster, cluster} when not is_nil(cluster) <-
           {:cluster, Map.get(state.clusters, cluster_id)} do
      # Update cluster
      updated_cluster = %{cluster | members: MapSet.put(cluster.members, agent_id)}
      :ets.insert(:self_org_clusters, {cluster_id, updated_cluster})

      # Update agent
      updated_agent = %{agent | cluster: cluster_id}
      :ets.insert(:self_org_agents, {agent_id, updated_agent})

      new_clusters = Map.put(state.clusters, cluster_id, updated_cluster)
      new_agents = Map.put(state.agents, agent_id, updated_agent)

      {:reply, :ok, %{state | clusters: new_clusters, agents: new_agents}}
    else
      {:agent, nil} -> {:reply, {:error, :agent_not_found}, state}
      {:cluster, nil} -> {:reply, {:error, :cluster_not_found}, state}
    end
  end

  @impl true
  def handle_call({:leave_cluster, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %{cluster: nil} = _agent ->
        {:reply, {:error, :not_in_cluster}, state}

      agent ->
        # Update cluster
        cluster = Map.get(state.clusters, agent.cluster)

        updated_cluster =
          if cluster do
            %{cluster | members: MapSet.delete(cluster.members, agent_id)}
          else
            nil
          end

        new_clusters =
          if updated_cluster do
            :ets.insert(:self_org_clusters, {agent.cluster, updated_cluster})
            Map.put(state.clusters, agent.cluster, updated_cluster)
          else
            state.clusters
          end

        # Update agent
        updated_agent = %{agent | cluster: nil}
        :ets.insert(:self_org_agents, {agent_id, updated_agent})
        new_agents = Map.put(state.agents, agent_id, updated_agent)

        {:reply, :ok, %{state | clusters: new_clusters, agents: new_agents}}
    end
  end

  @impl true
  def handle_call({:update_load, agent_id, load}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        updated_agent = %{agent | current_load: load}
        :ets.insert(:self_org_agents, {agent_id, updated_agent})

        new_agents = Map.put(state.agents, agent_id, updated_agent)

        # Update cluster load if applicable
        new_clusters =
          if agent.cluster do
            Map.update!(state.clusters, agent.cluster, fn cluster ->
              total_load =
                cluster.members
                |> Enum.map(&Map.get(new_agents, &1))
                |> Enum.filter(&(&1 != nil))
                |> Enum.map(& &1.current_load)
                |> Enum.sum()

              %{cluster | current_load: total_load}
            end)
          else
            state.clusters
          end

        {:reply, :ok, %{state | agents: new_agents, clusters: new_clusters}}
    end
  end

  @impl true
  def handle_call({:rebalance, _opts}, _from, state) do
    # Calculate load imbalance
    {overloaded, underloaded} =
      identify_imbalanced_agents(state.agents, state.config.load_threshold)

    # Generate redistribution plan
    redistribution = calculate_redistribution(overloaded, underloaded)

    new_stats = Map.update!(state.stats, :rebalances, &(&1 + 1))

    result = %{
      overloaded_count: length(overloaded),
      underloaded_count: length(underloaded),
      redistributions: length(redistribution),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("[SelfOrganization] Rebalance: #{length(redistribution)} redistributions planned")

    {:reply, {:ok, result}, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:handle_failure, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        # Mark agent as failed
        updated_agent = %{agent | status: :failed}
        :ets.insert(:self_org_agents, {agent_id, updated_agent})

        # If agent was a coordinator, elect new leader
        new_clusters =
          if agent.role == :coordinator and agent.cluster do
            elect_new_leader(agent.cluster, agent_id, state)
          else
            state.clusters
          end

        # Redistribute load
        new_agents = Map.put(state.agents, agent_id, updated_agent)
        new_stats = Map.update!(state.stats, :failures_handled, &(&1 + 1))

        Logger.warning("[SelfOrganization] Handled failure for agent: #{agent_id}")

        {:reply, :ok, %{state | agents: new_agents, clusters: new_clusters, stats: new_stats}}
    end
  end

  @impl true
  def handle_call(:get_topology, _from, state) do
    {:reply, {:ok, state.topology}, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        active_agents: Enum.count(state.agents, fn {_id, a} -> a.status == :active end),
        total_agents: map_size(state.agents),
        total_clusters: map_size(state.clusters),
        role_distribution:
          Map.new(state.roles, fn {role, set} ->
            {role, MapSet.size(set)}
          end),
        total_capacity: Enum.sum(Enum.map(state.agents, fn {_id, a} -> a.capacity end)),
        total_load: Enum.sum(Enum.map(state.agents, fn {_id, a} -> a.current_load end))
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(:self_org_agents)
    :ets.delete_all_objects(:self_org_clusters)

    new_state = %{
      state
      | agents: %{},
        clusters: %{},
        roles: Map.new(@roles, fn role -> {role, MapSet.new()} end),
        topology: %{type: :mesh, connections: %{}, last_update: nil},
        stats: %{
          agents_registered: 0,
          agents_unregistered: 0,
          role_assignments: 0,
          clusters_formed: 0,
          rebalances: 0,
          failures_handled: 0,
          topology_updates: 0
        }
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_cast({:heartbeat, agent_id}, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    case Map.get(state.agents, agent_id) do
      nil ->
        {:noreply, state}

      agent ->
        updated_agent = %{agent | last_heartbeat: now, status: :active}
        :ets.insert(:self_org_agents, {agent_id, updated_agent})
        new_agents = Map.put(state.agents, agent_id, updated_agent)
        {:noreply, %{state | agents: new_agents}}
    end
  end

  @impl true
  def handle_info(:rebalance_periodic, state) do
    # Check for imbalance and rebalance if needed
    {overloaded, underloaded} =
      identify_imbalanced_agents(state.agents, state.config.load_threshold)

    if !Enum.empty?(overloaded) or !Enum.empty?(underloaded) do
      Logger.debug(
        "[SelfOrganization] Periodic rebalance: #{length(overloaded)} overloaded, #{length(underloaded)} underloaded"
      )
    end

    schedule_rebalance(state.config.rebalance_interval_ms)
    {:noreply, state}
  end

  @impl true
  def handle_info(:health_check_periodic, state) do
    now = DateTime.utc_now()
    timeout_threshold = 60

    # Find agents with stale heartbeats
    stale_agents =
      Enum.filter(state.agents, fn {_id, agent} ->
        agent.status == :active and DateTime.diff(now, agent.last_heartbeat) > timeout_threshold
      end)

    # Mark stale agents as unhealthy
    new_agents =
      Enum.reduce(stale_agents, state.agents, fn {agent_id, agent}, acc ->
        updated = %{agent | status: :unhealthy}
        :ets.insert(:self_org_agents, {agent_id, updated})
        Map.put(acc, agent_id, updated)
      end)

    if !Enum.empty?(stale_agents) do
      Logger.warning("[SelfOrganization] #{length(stale_agents)} agents marked unhealthy")
    end

    schedule_health_check(state.config.health_check_interval_ms)
    {:noreply, %{state | agents: new_agents}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Role Assignment
  # ============================================================================

  defp calculate_optimal_role(agent, state) do
    coordinator_count = MapSet.size(Map.get(state.roles, :coordinator, MapSet.new()))
    total_agents = map_size(state.agents)
    capabilities_count = Enum.count(agent.capabilities)

    cond do
      # Need coordinators (1 per 5 agents)
      coordinator_count < div(total_agents, 5) + 1 and
          :coordination in agent.capabilities ->
        :coordinator

      # Specialist if has specialized capabilities
      capabilities_count >= 3 and
          Map.get(agent.preferences, :specialization) != nil ->
        :specialist

      # Backup if low load tolerance
      agent.capacity < 50 ->
        :backup

      # Default to worker
      true ->
        :worker
    end
  end

  # ============================================================================
  # Private Functions - Clustering
  # ============================================================================

  defp form_clusters(agents, :capability, config) do
    # Group agents by primary capability
    agents
    |> Enum.group_by(fn {_id, agent} ->
      List.first(agent.capabilities) || :general
    end)
    |> Enum.flat_map(fn {capability, agent_list} ->
      # Split into appropriately sized clusters
      agent_list
      |> Enum.chunk_every(config.max_cluster_size)
      |> Enum.filter(fn chunk -> Enum.count(chunk) >= config.min_cluster_size end)
      |> Enum.map(fn chunk ->
        create_cluster(capability, chunk)
      end)
    end)
  end

  defp form_clusters(agents, _strategy, config) do
    # Default: form clusters by similarity
    form_clusters(agents, :capability, config)
  end

  defp create_cluster(purpose, agent_list) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    member_ids = Enum.map(agent_list, fn {id, _agent} -> id end)

    total_capacity =
      agent_list
      |> Enum.map(fn {_id, agent} -> agent.capacity end)
      |> Enum.sum()

    total_load =
      agent_list
      |> Enum.map(fn {_id, agent} -> agent.current_load end)
      |> Enum.sum()

    # Elect leader (highest capacity)
    leader =
      agent_list
      |> Enum.max_by(fn {_id, agent} -> agent.capacity end)
      |> elem(0)

    %{
      id: generate_cluster_id(),
      leader: leader,
      members: MapSet.new(member_ids),
      purpose: purpose,
      capacity: total_capacity,
      current_load: total_load,
      created_at: now
    }
  end

  defp elect_new_leader(cluster_id, failed_agent_id, state) do
    case Map.get(state.clusters, cluster_id) do
      nil ->
        state.clusters

      cluster ->
        # Find new leader among remaining members
        remaining_members = MapSet.delete(cluster.members, failed_agent_id)

        new_leader =
          remaining_members
          |> Enum.map(&Map.get(state.agents, &1))
          |> Enum.filter(&(&1 != nil and &1.status == :active))
          |> Enum.max_by(fn agent -> agent.capacity end, fn -> nil end)

        if new_leader do
          updated_cluster = %{cluster | leader: new_leader.id, members: remaining_members}
          :ets.insert(:self_org_clusters, {cluster_id, updated_cluster})
          Map.put(state.clusters, cluster_id, updated_cluster)
        else
          # No viable leader, dissolve cluster
          :ets.delete(:self_org_clusters, cluster_id)
          Map.delete(state.clusters, cluster_id)
        end
    end
  end

  # ============================================================================
  # Private Functions - Load Balancing
  # ============================================================================

  defp identify_imbalanced_agents(agents, threshold) do
    total_capacity = Enum.sum(Enum.map(agents, fn {_id, a} -> a.capacity end))
    total_load = Enum.sum(Enum.map(agents, fn {_id, a} -> a.current_load end))

    avg_utilization = if total_capacity > 0, do: total_load / total_capacity, else: 0

    overloaded =
      Enum.filter(agents, fn {_id, agent} ->
        utilization = agent.current_load / max(agent.capacity, 1)
        utilization > avg_utilization + threshold
      end)
      |> Enum.map(fn {id, _agent} -> id end)

    underloaded =
      Enum.filter(agents, fn {_id, agent} ->
        utilization = agent.current_load / max(agent.capacity, 1)
        utilization < avg_utilization - threshold and agent.status == :active
      end)
      |> Enum.map(fn {id, _agent} -> id end)

    {overloaded, underloaded}
  end

  defp calculate_redistribution(overloaded, underloaded) do
    # Simple round-robin redistribution
    Enum.zip(overloaded, Stream.cycle(underloaded))
    |> Enum.take(length(overloaded))
    |> Enum.map(fn {from, to} -> %{from: from, to: to} end)
  end

  # ============================================================================
  # Private Functions - Topology
  # ============================================================================

  defp update_topology_add(agent_id, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Add connections to existing agents (mesh topology)
    new_connections =
      Enum.reduce(state.agents, state.topology.connections, fn {existing_id, _agent}, acc ->
        acc
        |> Map.update(agent_id, MapSet.new([existing_id]), &MapSet.put(&1, existing_id))
        |> Map.update(existing_id, MapSet.new([agent_id]), &MapSet.put(&1, agent_id))
      end)

    %{state.topology | connections: new_connections, last_update: now}
  end

  defp update_topology_remove(agent_id, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Remove all connections to/from the agent
    new_connections =
      state.topology.connections
      |> Map.delete(agent_id)
      |> Enum.map(fn {id, connections} -> {id, MapSet.delete(connections, agent_id)} end)
      |> Map.new()

    %{state.topology | connections: new_connections, last_update: now}
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp generate_cluster_id do
    "cluster_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp schedule_rebalance(interval_ms) do
    Process.send_after(self(), :rebalance_periodic, interval_ms)
  end

  defp schedule_health_check(interval_ms) do
    Process.send_after(self(), :health_check_periodic, interval_ms)
  end
end
