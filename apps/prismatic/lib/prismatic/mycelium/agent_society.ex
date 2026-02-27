defmodule Prismatic.Mycelium.AgentSociety do
  @moduledoc """
  Agent Society Integration for the Mycelial Network.

  This module manages the registration, coordination, and health monitoring of the
  platform's 192 agents, enabling them to function as specialized organisms within
  the mycelial network.

  ## Features

  ### Agent Management
  - **Registration**: Register agents with their capabilities and metadata
  - **Discovery**: Find agents by capability, domain, or availability
  - **Health Monitoring**: Track agent status, performance, and availability
  - **Load Balancing**: Distribute work across available agents

  ### Capability Matching
  - **Skill-Based Routing**: Match tasks to agents with required capabilities
  - **Multi-Agent Coordination**: Assemble teams for complex tasks
  - **Fallback Strategies**: Handle agent unavailability gracefully
  - **Priority Queuing**: Route critical tasks to optimal agents

  ### Investigation Support
  - **OSINT Agents**: Email intelligence, OSINT engines, Czech business intel
  - **Analysis Agents**: Risk assessment, identity verification, correlation
  - **Report Agents**: Synthesis, aggregation, export
  - **Coordination**: Multi-phase investigation orchestration

  ## Agent Registry Schema

  Each agent registration includes:
  - `agent_id` - Unique identifier (String)
  - `name` - Human-readable name
  - `capabilities` - List of capability atoms ([:email, :social_media, :domain_intel, etc.])
  - `domain` - Agent domain (:osint, :analysis, :coordination, :development)
  - `status` - Current status (:available, :busy, :offline, :error)
  - `load` - Current load (0.0-1.0 float)
  - `health` - Health score (0.0-1.0 float)
  - `registered_at` - Registration timestamp
  - `last_seen_at` - Last activity timestamp
  - `metadata` - Additional agent metadata (map)

  ## Usage

      # Register agent
      :ok = AgentSociety.register_agent("email-osint", %{
        name: "Email Intelligence Specialist",
        capabilities: [:email, :breach_check, :reputation, :whois],
        domain: :osint
      })

      # Find agents by capability
      {:ok, agents} = AgentSociety.agents_for_capability(:email)
      # => ["email-osint", "identity-intel-commander"]

      # Get agent status
      {:ok, status} = AgentSociety.agent_status("email-osint")
      # => %{status: :available, load: 0.3, health: 0.95}

      # Match task to best agent
      {:ok, agent_id} = AgentSociety.match_agent_for_task(%{
        capabilities: [:email, :breach_check],
        priority: :high
      })
      # => "email-osint"

      # Claim agent for work
      {:ok, _agent} = AgentSociety.claim_agent("email-osint", "run-123")

      # Release agent after work
      :ok = AgentSociety.release_agent("email-osint", "run-123")

      # Handle agent failure
      :ok = AgentSociety.report_failure("email-osint", "timeout")
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelium.Signals

  @type agent_id :: String.t()
  @type capability :: atom()
  @type domain :: :osint | :analysis | :coordination | :development | :reporting
  @type status :: :available | :busy | :offline | :error
  @type agent_registration :: %{
          agent_id: agent_id(),
          name: String.t(),
          capabilities: [capability()],
          domain: domain(),
          status: status(),
          load: float(),
          health: float(),
          registered_at: DateTime.t(),
          last_seen_at: DateTime.t(),
          metadata: map()
        }

  ## Client API

  @doc "Start the agent society manager"
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register an agent with the society.

  ## Parameters
    * `agent_id` - Unique agent identifier
    * `opts` - Agent configuration
      * `:name` - Human-readable name (required)
      * `:capabilities` - List of capability atoms (required)
      * `:domain` - Agent domain (required)
      * `:metadata` - Additional metadata (optional)

  ## Examples

      iex> AgentSociety.register_agent("email-osint", %{
      ...>   name: "Email Intelligence Specialist",
      ...>   capabilities: [:email, :breach_check, :reputation],
      ...>   domain: :osint
      ...> })
      :ok
  """
  @spec register_agent(agent_id(), map()) :: :ok | {:error, term()}
  def register_agent(agent_id, opts) when is_binary(agent_id) and is_map(opts) do
    GenServer.call(__MODULE__, {:register_agent, agent_id, opts}, 10_000)
  end

  @doc """
  Unregister an agent from the society.

  ## Examples

      iex> AgentSociety.unregister_agent("email-osint")
      :ok
  """
  @spec unregister_agent(agent_id()) :: :ok | {:error, :not_found}
  def unregister_agent(agent_id) when is_binary(agent_id) do
    GenServer.call(__MODULE__, {:unregister_agent, agent_id}, 10_000)
  end

  @doc """
  Find agents with specific capability.

  ## Examples

      iex> AgentSociety.agents_for_capability(:email)
      {:ok, ["email-osint", "identity-intel-commander"]}
  """
  @spec agents_for_capability(capability()) :: {:ok, [agent_id()]} | {:error, term()}
  def agents_for_capability(capability) when is_atom(capability) do
    GenServer.call(__MODULE__, {:agents_for_capability, capability}, 1_000)
  end

  @doc """
  Get agent status and health information.

  ## Examples

      iex> AgentSociety.agent_status("email-osint")
      {:ok, %{status: :available, load: 0.3, health: 0.95}}
  """
  @spec agent_status(agent_id()) :: {:ok, map()} | {:error, :not_found}
  def agent_status(agent_id) when is_binary(agent_id) do
    GenServer.call(__MODULE__, {:agent_status, agent_id}, 1_000)
  end

  @doc """
  Match best agent for task based on capabilities and current load.

  ## Parameters
    * `task_spec` - Task specification map
      * `:capabilities` - Required capabilities (list of atoms)
      * `:priority` - Task priority (:low, :normal, :high, :critical)
      * `:preferred_agents` - Preferred agent IDs (optional)
      * `:exclude_agents` - Agents to exclude (optional)

  ## Examples

      iex> AgentSociety.match_agent_for_task(%{
      ...>   capabilities: [:email, :breach_check],
      ...>   priority: :high
      ...> })
      {:ok, "email-osint"}
  """
  @spec match_agent_for_task(map()) :: {:ok, agent_id()} | {:error, :no_agents_available}
  def match_agent_for_task(task_spec) when is_map(task_spec) do
    GenServer.call(__MODULE__, {:match_agent_for_task, task_spec}, 5_000)
  end

  @doc """
  Claim agent for work (marks as busy).

  ## Examples

      iex> AgentSociety.claim_agent("email-osint", "run-123")
      {:ok, %{agent_id: "email-osint", claimed_by: "run-123"}}
  """
  @spec claim_agent(agent_id(), String.t()) :: {:ok, map()} | {:error, term()}
  def claim_agent(agent_id, run_id) when is_binary(agent_id) and is_binary(run_id) do
    GenServer.call(__MODULE__, {:claim_agent, agent_id, run_id}, 5_000)
  end

  @doc """
  Release agent after work completion (marks as available).

  ## Examples

      iex> AgentSociety.release_agent("email-osint", "run-123")
      :ok
  """
  @spec release_agent(agent_id(), String.t()) :: :ok | {:error, term()}
  def release_agent(agent_id, run_id) when is_binary(agent_id) and is_binary(run_id) do
    GenServer.call(__MODULE__, {:release_agent, agent_id, run_id}, 5_000)
  end

  @doc """
  Report agent failure for health tracking.

  ## Examples

      iex> AgentSociety.report_failure("email-osint", "timeout")
      :ok
  """
  @spec report_failure(agent_id(), String.t()) :: :ok
  def report_failure(agent_id, reason) when is_binary(agent_id) and is_binary(reason) do
    GenServer.cast(__MODULE__, {:report_failure, agent_id, reason})
  end

  @doc """
  Report successful agent execution.

  ## Examples

      iex> AgentSociety.report_success("email-osint", 1250)
      :ok
  """
  @spec report_success(agent_id(), integer()) :: :ok
  def report_success(agent_id, duration_ms)
      when is_binary(agent_id) and is_integer(duration_ms) do
    GenServer.cast(__MODULE__, {:report_success, agent_id, duration_ms})
  end

  @doc """
  List all registered agents with optional filters.

  ## Options
    * `:domain` - Filter by domain
    * `:status` - Filter by status
    * `:capability` - Filter by capability

  ## Examples

      iex> AgentSociety.list_agents()
      {:ok, [%{agent_id: "email-osint", ...}, ...]}

      iex> AgentSociety.list_agents(domain: :osint, status: :available)
      {:ok, [%{agent_id: "email-osint", ...}]}
  """
  @spec list_agents(keyword()) :: {:ok, [agent_registration()]}
  def list_agents(opts \\ []) do
    GenServer.call(__MODULE__, {:list_agents, opts}, 5_000)
  end

  @doc """
  Get comprehensive society metrics.

  ## Examples

      iex> AgentSociety.society_metrics()
      {:ok, %{
        total_agents: 192,
        available: 150,
        busy: 35,
        offline: 5,
        error: 2,
        average_load: 0.23,
        average_health: 0.91
      }}
  """
  @spec society_metrics() :: {:ok, map()}
  def society_metrics do
    GenServer.call(__MODULE__, :society_metrics, 1_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    society_id = "society_#{:rand.uniform(100_000)}"

    state = %{
      society_id: society_id,
      # agent_id => agent_registration
      agents: %{},
      # capability => [agent_id]
      capability_index: %{},
      # domain => [agent_id]
      domain_index: %{},
      # agent_id => run_id
      claimed_agents: %{},
      health_monitor: nil,
      metrics: %{
        registrations: 0,
        claims: 0,
        releases: 0,
        failures: 0,
        successes: 0
      }
    }

    # Start health monitoring
    {:ok, health_timer} = :timer.send_interval(30_000, self(), :health_check)

    Logger.info("👥 Agent Society initialized: #{society_id}")

    {:ok, %{state | health_monitor: health_timer}}
  end

  @impl true
  def handle_call({:register_agent, agent_id, opts}, _from, state) do
    case validate_registration(opts) do
      :ok ->
        agent = create_agent_registration(agent_id, opts)
        new_state = add_agent_to_society(state, agent)

        # Emit registration signal
        Signals.emit(:growth_opportunity, :moderate, %{
          agent_id: agent_id,
          domain: agent.domain,
          capabilities: agent.capabilities
        })

        Logger.info("👥 Agent registered: #{agent_id} (#{agent.domain})")
        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.warning("👥 Failed to register agent #{agent_id}: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:unregister_agent, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      _agent ->
        new_state = remove_agent_from_society(state, agent_id)
        Logger.info("👥 Agent unregistered: #{agent_id}")
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:agents_for_capability, capability}, _from, state) do
    agents = Map.get(state.capability_index, capability, [])
    {:reply, {:ok, agents}, state}
  end

  @impl true
  def handle_call({:agent_status, agent_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        status = %{
          agent_id: agent.agent_id,
          name: agent.name,
          status: agent.status,
          load: agent.load,
          health: agent.health,
          domain: agent.domain,
          capabilities: agent.capabilities,
          last_seen_at: agent.last_seen_at
        }

        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call({:match_agent_for_task, task_spec}, _from, state) do
    required_capabilities = Map.get(task_spec, :capabilities, [])
    priority = Map.get(task_spec, :priority, :normal)
    preferred_agents = Map.get(task_spec, :preferred_agents, [])
    exclude_agents = Map.get(task_spec, :exclude_agents, [])

    case find_best_agent(state, required_capabilities, priority, preferred_agents, exclude_agents) do
      nil ->
        # Emit signal for agent requirement
        Signals.emit(:agent_required, :strong, %{
          capabilities: required_capabilities,
          priority: priority
        })

        {:reply, {:error, :no_agents_available}, state}

      agent_id ->
        {:reply, {:ok, agent_id}, state}
    end
  end

  @impl true
  def handle_call({:claim_agent, agent_id, run_id}, _from, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      agent ->
        if agent.status == :available do
          # Update agent status to busy
          updated_agent = %{
            agent
            | status: :busy,
              load: min(1.0, agent.load + 0.3),
              last_seen_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }

          new_agents = Map.put(state.agents, agent_id, updated_agent)
          new_claimed = Map.put(state.claimed_agents, agent_id, run_id)
          new_metrics = Map.update!(state.metrics, :claims, &(&1 + 1))

          new_state = %{
            state
            | agents: new_agents,
              claimed_agents: new_claimed,
              metrics: new_metrics
          }

          result = %{agent_id: agent_id, claimed_by: run_id, status: :busy}
          {:reply, {:ok, result}, new_state}
        else
          {:reply, {:error, :agent_busy}, state}
        end
    end
  end

  @impl true
  def handle_call({:release_agent, agent_id, run_id}, _from, state) do
    case Map.get(state.claimed_agents, agent_id) do
      ^run_id ->
        # Update agent status to available
        agent = Map.get(state.agents, agent_id)

        updated_agent = %{
          agent
          | status: :available,
            load: max(0.0, agent.load - 0.3),
            last_seen_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_agents = Map.put(state.agents, agent_id, updated_agent)
        new_claimed = Map.delete(state.claimed_agents, agent_id)
        new_metrics = Map.update!(state.metrics, :releases, &(&1 + 1))

        new_state = %{
          state
          | agents: new_agents,
            claimed_agents: new_claimed,
            metrics: new_metrics
        }

        {:reply, :ok, new_state}

      _ ->
        {:reply, {:error, :not_claimed}, state}
    end
  end

  @impl true
  def handle_call({:list_agents, opts}, _from, state) do
    agents = filter_agents(state.agents, opts)
    {:reply, {:ok, Map.values(agents)}, state}
  end

  @impl true
  def handle_call(:society_metrics, _from, state) do
    metrics = calculate_society_metrics(state)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_cast({:report_failure, agent_id, reason}, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:noreply, state}

      agent ->
        # Degrade health score
        updated_agent = %{
          agent
          | health: max(0.0, agent.health - 0.1),
            status: if(agent.health < 0.3, do: :error, else: agent.status),
            metadata: Map.put(agent.metadata, :last_error, reason),
            last_seen_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_agents = Map.put(state.agents, agent_id, updated_agent)
        new_metrics = Map.update!(state.metrics, :failures, &(&1 + 1))

        # Emit network stress signal if health is critical
        if updated_agent.health < 0.3 do
          Signals.emit(:network_stress, :critical, %{
            agent_id: agent_id,
            health: updated_agent.health,
            reason: reason
          })
        end

        Logger.warning(
          "👥 Agent failure: #{agent_id} - #{reason} (health: #{updated_agent.health})"
        )

        {:noreply, %{state | agents: new_agents, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_cast({:report_success, agent_id, duration_ms}, state) do
    case Map.get(state.agents, agent_id) do
      nil ->
        {:noreply, state}

      agent ->
        # Improve health score
        updated_agent = %{
          agent
          | health: min(1.0, agent.health + 0.05),
            status: :available,
            metadata: Map.put(agent.metadata, :last_success_duration, duration_ms),
            last_seen_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_agents = Map.put(state.agents, agent_id, updated_agent)
        new_metrics = Map.update!(state.metrics, :successes, &(&1 + 1))

        {:noreply, %{state | agents: new_agents, metrics: new_metrics}}
    end
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    {:noreply, new_state}
  end

  @impl true
  def terminate(_reason, state) do
    if state.health_monitor do
      :timer.cancel(state.health_monitor)
    end

    :ok
  end

  ## Private Helper Functions

  defp validate_registration(opts) do
    required_fields = [:name, :capabilities, :domain]

    missing =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(opts, field)
      end)

    if missing != [] do
      {:error, {:missing_fields, missing}}
    else
      :ok
    end
  end

  defp create_agent_registration(agent_id, opts) do
    %{
      agent_id: agent_id,
      name: Map.get(opts, :name),
      capabilities: Map.get(opts, :capabilities, []),
      domain: Map.get(opts, :domain),
      status: :available,
      load: 0.0,
      health: 1.0,
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_seen_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: Map.get(opts, :metadata, %{})
    }
  end

  defp add_agent_to_society(state, agent) do
    # Add to agents map
    new_agents = Map.put(state.agents, agent.agent_id, agent)

    # Update capability index
    new_capability_index =
      Enum.reduce(agent.capabilities, state.capability_index, fn capability, acc ->
        Map.update(acc, capability, [agent.agent_id], fn existing ->
          [agent.agent_id | existing] |> Enum.uniq()
        end)
      end)

    # Update domain index
    new_domain_index =
      Map.update(state.domain_index, agent.domain, [agent.agent_id], fn existing ->
        [agent.agent_id | existing] |> Enum.uniq()
      end)

    # Update metrics
    new_metrics = Map.update!(state.metrics, :registrations, &(&1 + 1))

    %{
      state
      | agents: new_agents,
        capability_index: new_capability_index,
        domain_index: new_domain_index,
        metrics: new_metrics
    }
  end

  defp remove_agent_from_society(state, agent_id) do
    agent = Map.get(state.agents, agent_id)

    # Remove from agents map
    new_agents = Map.delete(state.agents, agent_id)

    # Remove from capability index
    new_capability_index =
      Enum.reduce(agent.capabilities, state.capability_index, fn capability, acc ->
        Map.update(acc, capability, [], fn existing ->
          List.delete(existing, agent_id)
        end)
      end)

    # Remove from domain index
    new_domain_index =
      Map.update(state.domain_index, agent.domain, [], fn existing ->
        List.delete(existing, agent_id)
      end)

    # Remove from claimed agents
    new_claimed = Map.delete(state.claimed_agents, agent_id)

    %{
      state
      | agents: new_agents,
        capability_index: new_capability_index,
        domain_index: new_domain_index,
        claimed_agents: new_claimed
    }
  end

  defp find_best_agent(state, required_capabilities, priority, preferred_agents, exclude_agents) do
    # Find all agents with required capabilities
    candidate_agents =
      state.agents
      |> Map.values()
      |> Enum.filter(fn agent ->
        agent.status == :available and
          has_all_capabilities?(agent, required_capabilities) and
          agent.agent_id not in exclude_agents
      end)

    # Prioritize preferred agents
    candidate_agents =
      if preferred_agents != [] do
        preferred =
          Enum.filter(candidate_agents, fn agent ->
            agent.agent_id in preferred_agents
          end)

        if preferred != [], do: preferred, else: candidate_agents
      else
        candidate_agents
      end

    # Score agents based on load, health, and priority
    scored_agents =
      Enum.map(candidate_agents, fn agent ->
        score = calculate_agent_score(agent, priority)
        {agent.agent_id, score}
      end)
      |> Enum.sort_by(fn {_id, score} -> score end, :desc)

    case scored_agents do
      [{agent_id, _score} | _rest] -> agent_id
      [] -> nil
    end
  end

  defp has_all_capabilities?(agent, required_capabilities) do
    Enum.all?(required_capabilities, fn capability ->
      capability in agent.capabilities
    end)
  end

  defp calculate_agent_score(agent, priority) do
    # Base score from health and inverse of load
    base_score = agent.health * 0.6 + (1.0 - agent.load) * 0.4

    # Boost score for high priority tasks
    priority_boost =
      case priority do
        :critical -> 0.3
        :high -> 0.2
        :normal -> 0.1
        :low -> 0.0
        _ -> 0.1
      end

    base_score + priority_boost
  end

  defp filter_agents(agents, opts) do
    agents
    |> Enum.filter(fn {_id, agent} ->
      matches_domain?(agent, Map.get(opts, :domain)) and
        matches_status?(agent, Map.get(opts, :status)) and
        matches_capability?(agent, Map.get(opts, :capability))
    end)
    |> Map.new()
  end

  defp matches_domain?(_agent, nil), do: true
  defp matches_domain?(agent, domain), do: agent.domain == domain

  defp matches_status?(_agent, nil), do: true
  defp matches_status?(agent, status), do: agent.status == status

  defp matches_capability?(_agent, nil), do: true
  defp matches_capability?(agent, capability), do: capability in agent.capabilities

  defp calculate_society_metrics(state) do
    agents = Map.values(state.agents)

    status_counts =
      agents
      |> Enum.group_by(& &1.status)
      |> Enum.map(fn {status, status_agents} -> {status, Enum.count(status_agents)} end)
      |> Map.new()

    agent_count = Enum.count(agents)

    average_load =
      if agent_count > 0 do
        Enum.sum(Enum.map(agents, & &1.load)) / agent_count
      else
        0.0
      end

    average_health =
      if agent_count > 0 do
        Enum.sum(Enum.map(agents, & &1.health)) / agent_count
      else
        0.0
      end

    %{
      total_agents: agent_count,
      available: Map.get(status_counts, :available, 0),
      busy: Map.get(status_counts, :busy, 0),
      offline: Map.get(status_counts, :offline, 0),
      error: Map.get(status_counts, :error, 0),
      average_load: Float.round(average_load, 2),
      average_health: Float.round(average_health, 2),
      claimed_count: map_size(state.claimed_agents),
      capabilities_tracked: map_size(state.capability_index),
      domains_active: map_size(state.domain_index)
    }
  end

  defp perform_health_check(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Check for stale agents (no activity in 5 minutes)
    updated_agents =
      state.agents
      |> Enum.map(fn {agent_id, agent} ->
        age_seconds = DateTime.diff(now, agent.last_seen_at, :second)

        updated_agent =
          cond do
            age_seconds > 300 ->
              # Mark as offline if no activity in 5 minutes
              %{agent | status: :offline, health: max(0.0, agent.health - 0.2)}

            agent.status == :offline and age_seconds < 60 ->
              # Restore if recently active
              %{agent | status: :available}

            true ->
              agent
          end

        {agent_id, updated_agent}
      end)
      |> Map.new()

    # Emit network stress if too many offline/error agents
    offline_count =
      Enum.count(updated_agents, fn {_id, agent} ->
        agent.status in [:offline, :error]
      end)

    total_count = map_size(updated_agents)

    if total_count > 0 and offline_count / total_count > 0.2 do
      Signals.emit(:network_stress, :strong, %{
        component: "agent_society",
        offline_count: offline_count,
        total_count: total_count,
        offline_percentage: Float.round(offline_count / total_count * 100, 1)
      })
    end

    %{state | agents: updated_agents}
  end
end
