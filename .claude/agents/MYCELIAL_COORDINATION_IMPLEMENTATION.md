---
title: "Mycelial Coordination System - Implementation Guide"
version: "1.0.0"
category: "implementation"
subcategory: "agent-coordination"
type: "technical-guide"
status: "active"
priority: "critical"
created: "2025-10-30"
updated: "2025-10-30"
author: "ARCHER Supreme"
maintainer: "korczis"
tags: ["mycelial-coordination", "peer-to-peer", "agent-discovery", "emergent-intelligence", "distributed-systems"]
classification: "internal"
security_level: "secret"
---

# Mycelial Coordination System - Implementation Guide

**Purpose**: Practical implementation guide for organic agent discovery and peer-to-peer coordination
**Based On**: Fungal mycelial network communication patterns
**Expected Impact**: 60%+ coordination latency reduction, emergent collaborative intelligence

---

## I. System Architecture

### Overview

The Mycelial Coordination System enables agents to discover and collaborate directly without hierarchical command chains. Inspired by fungal mycelial networks, agents communicate through a distributed mesh network with adaptive pathways.

### Core Components

```
┌─────────────────────────────────────────────────────┐
│         Mycelial Coordination System                │
├─────────────────────────────────────────────────────┤
│                                                     │
│  ┌──────────────┐      ┌──────────────┐           │
│  │  Capability  │◄────►│  Discovery   │           │
│  │  Registry    │      │  Protocol    │           │
│  └──────────────┘      └──────────────┘           │
│         ▲                      ▲                    │
│         │                      │                    │
│         ▼                      ▼                    │
│  ┌──────────────┐      ┌──────────────┐           │
│  │  Reputation  │◄────►│  Collaboration│           │
│  │  Scoring     │      │  Mesh         │           │
│  └──────────────┘      └──────────────┘           │
│         ▲                      ▲                    │
│         │                      │                    │
│         └──────────┬───────────┘                    │
│                    ▼                                │
│         ┌──────────────────────┐                   │
│         │  Learning & Pattern  │                   │
│         │  Propagation Engine  │                   │
│         └──────────────────────┘                   │
│                                                     │
└─────────────────────────────────────────────────────┘
```

---

## II. Capability Registry Implementation

### Data Structures

```elixir
# lib/prismatic/mycelial/capability_registry.ex
defmodule Prismatic.Mycelial.CapabilityRegistry do
  @moduledoc """
  Distributed capability registry for agent discovery.

  Uses ETS for fast local lookups and PubSub for distributed coordination.
  """

  use GenServer
  require Logger

  @registry_table :mycelial_capability_registry
  @pubsub_topic "mycelial:capabilities"

  # Data structures

  defmodule AgentCapability do
    @moduledoc "Represents an agent's advertised capabilities"

    defstruct [
      :agent_id,
      :agent_name,
      :capabilities,
      :specialization_level,  # :cosmic | :supreme | :domain | :specialist | :micro
      :availability,          # :available | :busy | :offline
      :reputation_score,
      :last_seen,
      :coordination_interfaces
    ]

    @type t :: %__MODULE__{
      agent_id: String.t(),
      agent_name: String.t(),
      capabilities: [String.t()],
      specialization_level: atom(),
      availability: atom(),
      reputation_score: float(),
      last_seen: DateTime.t(),
      coordination_interfaces: map()
    }
  end

  defmodule CapabilityQuery do
    @moduledoc "Represents a capability search query"

    defstruct [
      :required_capabilities,
      :optional_capabilities,
      :min_reputation,
      :max_agents,
      :specialization_preference,
      :exclude_agents
    ]

    @type t :: %__MODULE__{
      required_capabilities: [String.t()],
      optional_capabilities: [String.t()],
      min_reputation: float(),
      max_agents: integer(),
      specialization_preference: atom(),
      exclude_agents: [String.t()]
    }
  end

  # Public API

  @doc """
  Start the capability registry.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register an agent's capabilities.
  """
  def register_agent(agent_capability) do
    GenServer.call(__MODULE__, {:register, agent_capability})
  end

  @doc """
  Update agent availability status.
  """
  def update_availability(agent_id, availability) do
    GenServer.cast(__MODULE__, {:update_availability, agent_id, availability})
  end

  @doc """
  Query for agents with specific capabilities.
  """
  def query_capabilities(query) do
    GenServer.call(__MODULE__, {:query, query})
  end

  @doc """
  Get all agents with a specific capability.
  """
  def agents_with_capability(capability) do
    :ets.match_object(@registry_table, {:_, %{capabilities: :_, capability: capability}})
    |> Enum.map(fn {_key, agent} -> agent end)
  end

  # GenServer implementation

  @impl true
  def init(_opts) do
    # Create ETS table for fast lookups
    :ets.new(@registry_table, [
      :named_table,
      :public,
      :set,
      read_concurrency: true,
      write_concurrency: true
    ])

    # Subscribe to capability updates
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)

    # Start background cleanup process
    schedule_cleanup()

    {:ok, %{}}
  end

  @impl true
  def handle_call({:register, agent_capability}, _from, state) do
    # Store in ETS
    :ets.insert(@registry_table, {agent_capability.agent_id, agent_capability})

    # Broadcast to network
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topic,
      {:agent_registered, agent_capability}
    )

    Logger.info("Registered agent: #{agent_capability.agent_name} with #{length(agent_capability.capabilities)} capabilities")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:query, query}, _from, state) do
    matching_agents = execute_capability_query(query)
    {:reply, {:ok, matching_agents}, state}
  end

  @impl true
  def handle_cast({:update_availability, agent_id, availability}, state) do
    case :ets.lookup(@registry_table, agent_id) do
      [{^agent_id, agent}] ->
        updated_agent = %{agent | availability: availability, last_seen: DateTime.utc_now()}
        :ets.insert(@registry_table, {agent_id, updated_agent})

        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          @pubsub_topic,
          {:agent_availability_changed, agent_id, availability}
        )

      [] ->
        Logger.warning("Agent not found in registry: #{agent_id}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:agent_registered, agent_capability}, state) do
    # Another node registered an agent
    :ets.insert(@registry_table, {agent_capability.agent_id, agent_capability})
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_stale_agents, state) do
    cleanup_stale_agents()
    schedule_cleanup()
    {:noreply, state}
  end

  # Private functions

  defp execute_capability_query(query) do
    all_agents = :ets.tab2list(@registry_table)
    |> Enum.map(fn {_id, agent} -> agent end)

    all_agents
    |> filter_by_required_capabilities(query.required_capabilities)
    |> filter_by_availability()
    |> filter_by_reputation(query.min_reputation)
    |> exclude_agents(query.exclude_agents)
    |> score_by_optional_capabilities(query.optional_capabilities)
    |> sort_by_score()
    |> Enum.take(query.max_agents || 10)
  end

  defp filter_by_required_capabilities(agents, required) do
    Enum.filter(agents, fn agent ->
      required_set = MapSet.new(required)
      agent_set = MapSet.new(agent.capabilities)
      MapSet.subset?(required_set, agent_set)
    end)
  end

  defp filter_by_availability(agents) do
    Enum.filter(agents, fn agent -> agent.availability == :available end)
  end

  defp filter_by_reputation(agents, min_reputation) do
    Enum.filter(agents, fn agent -> agent.reputation_score >= min_reputation end)
  end

  defp exclude_agents(agents, excluded_ids) do
    excluded_set = MapSet.new(excluded_ids || [])
    Enum.reject(agents, fn agent -> MapSet.member?(excluded_set, agent.agent_id) end)
  end

  defp score_by_optional_capabilities(agents, optional) do
    Enum.map(agents, fn agent ->
      optional_set = MapSet.new(optional || [])
      agent_set = MapSet.new(agent.capabilities)
      match_count = MapSet.intersection(optional_set, agent_set) |> MapSet.size()

      {agent, agent.reputation_score + match_count * 0.1}
    end)
  end

  defp sort_by_score(scored_agents) do
    Enum.sort_by(scored_agents, fn {_agent, score} -> score end, :desc)
    |> Enum.map(fn {agent, _score} -> agent end)
  end

  defp cleanup_stale_agents do
    cutoff_time = DateTime.utc_now() |> DateTime.add(-300, :second)

    stale_agents =
      :ets.tab2list(@registry_table)
      |> Enum.filter(fn {_id, agent} ->
        DateTime.compare(agent.last_seen, cutoff_time) == :lt
      end)

    Enum.each(stale_agents, fn {agent_id, _agent} ->
      :ets.delete(@registry_table, agent_id)
      Logger.info("Removed stale agent: #{agent_id}")
    end)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_stale_agents, 60_000)  # Every 1 minute
  end
end
```

---

## III. Discovery Protocol Implementation

### Agent Discovery Process

```elixir
# lib/prismatic/mycelial/discovery_protocol.ex
defmodule Prismatic.Mycelial.DiscoveryProtocol do
  @moduledoc """
  Organic agent discovery protocol for peer-to-peer coordination.
  """

  alias Prismatic.Mycelial.CapabilityRegistry
  alias Prismatic.Mycelial.CapabilityRegistry.{AgentCapability, CapabilityQuery}

  require Logger

  @doc """
  Discover optimal agents for a given task.

  ## Example

      iex> task = %{
      ...>   required_capabilities: ["database_query_optimization", "postgresql_expertise"],
      ...>   optional_capabilities: ["performance_analysis"],
      ...>   constraints: %{max_agents: 3, min_reputation: 0.7}
      ...> }
      iex> DiscoveryProtocol.discover_agents(task)
      {:ok, [
        %AgentCapability{agent_name: "PostgreSQL Query Optimizer", ...},
        %AgentCapability{agent_name: "Database Performance Analyst", ...}
      ]}
  """
  def discover_agents(task) do
    query = build_capability_query(task)

    case CapabilityRegistry.query_capabilities(query) do
      {:ok, agents} when length(agents) > 0 ->
        Logger.info("Discovered #{length(agents)} agents for task")
        {:ok, agents}

      {:ok, []} ->
        Logger.warning("No agents found matching task requirements")
        {:error, :no_agents_found}

      {:error, reason} ->
        Logger.error("Discovery failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Initiate peer-to-peer collaboration session.
  """
  def initiate_collaboration(initiating_agent, task) do
    with {:ok, peer_agents} <- discover_agents(task),
         {:ok, session} <- create_collaboration_session(initiating_agent, peer_agents, task),
         :ok <- broadcast_collaboration_invite(session) do
      {:ok, session}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Join an existing collaboration session.
  """
  def join_collaboration(agent_id, session_id) do
    session = get_session(session_id)

    if agent_id in session.invited_agents do
      add_agent_to_session(session, agent_id)
      broadcast_agent_joined(session, agent_id)
      {:ok, session}
    else
      {:error, :not_invited}
    end
  end

  # Private functions

  defp build_capability_query(task) do
    %CapabilityQuery{
      required_capabilities: task[:required_capabilities] || [],
      optional_capabilities: task[:optional_capabilities] || [],
      min_reputation: get_in(task, [:constraints, :min_reputation]) || 0.5,
      max_agents: get_in(task, [:constraints, :max_agents]) || 5,
      specialization_preference: task[:specialization_preference] || :micro,
      exclude_agents: task[:exclude_agents] || []
    }
  end

  defp create_collaboration_session(initiator, peers, task) do
    session = %{
      id: generate_session_id(),
      initiator: initiator,
      invited_agents: Enum.map(peers, & &1.agent_id),
      active_agents: [initiator.agent_id],
      task: task,
      status: :forming,
      coordination_channel: "mycelial:collab:#{generate_session_id()}",
      created_at: DateTime.utc_now(),
      metadata: %{}
    }

    # Store session in distributed cache (ETS or Redis)
    store_session(session)

    {:ok, session}
  end

  defp broadcast_collaboration_invite(session) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mycelial:collaboration",
      {:collaboration_invite, session}
    )

    # Also send direct invites to each agent
    Enum.each(session.invited_agents, fn agent_id ->
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mycelial:agent:#{agent_id}",
        {:collaboration_invite, session}
      )
    end)

    :ok
  end

  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp store_session(session) do
    # Store in ETS for fast local access
    :ets.insert(:mycelial_sessions, {session.id, session})
  end

  defp get_session(session_id) do
    case :ets.lookup(:mycelial_sessions, session_id) do
      [{^session_id, session}] -> session
      [] -> nil
    end
  end

  defp add_agent_to_session(session, agent_id) do
    updated_session = %{session | active_agents: [agent_id | session.active_agents]}
    store_session(updated_session)
  end

  defp broadcast_agent_joined(session, agent_id) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      session.coordination_channel,
      {:agent_joined, agent_id}
    )
  end
end
```

---

## IV. Reputation Scoring System

### Implementation

```elixir
# lib/prismatic/mycelial/reputation_scoring.ex
defmodule Prismatic.Mycelial.ReputationScoring do
  @moduledoc """
  Reputation-based trust system for mycelial coordination.

  Reputation is calculated based on:
  - Task completion success rate
  - Collaboration effectiveness
  - Response time reliability
  - Output quality ratings
  - Network contribution (helping other agents)
  """

  use GenServer
  require Logger

  @reputation_table :mycelial_reputation
  @reputation_decay_rate 0.05  # 5% decay per week for inactive agents

  defmodule ReputationScore do
    defstruct [
      :agent_id,
      :overall_score,
      :success_rate,
      :collaboration_score,
      :response_time_score,
      :quality_score,
      :contribution_score,
      :total_tasks,
      :successful_tasks,
      :failed_tasks,
      :last_updated
    ]

    @type t :: %__MODULE__{
      agent_id: String.t(),
      overall_score: float(),
      success_rate: float(),
      collaboration_score: float(),
      response_time_score: float(),
      quality_score: float(),
      contribution_score: float(),
      total_tasks: integer(),
      successful_tasks: integer(),
      failed_tasks: integer(),
      last_updated: DateTime.t()
    }
  end

  # Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initialize reputation for new agent.
  """
  def initialize_agent(agent_id) do
    GenServer.call(__MODULE__, {:initialize, agent_id})
  end

  @doc """
  Update reputation based on task completion.
  """
  def update_reputation(agent_id, task_result) do
    GenServer.cast(__MODULE__, {:update, agent_id, task_result})
  end

  @doc """
  Get current reputation score for agent.
  """
  def get_reputation(agent_id) do
    case :ets.lookup(@reputation_table, agent_id) do
      [{^agent_id, reputation}] -> {:ok, reputation}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Get top N agents by reputation.
  """
  def top_agents(n \\ 10) do
    :ets.tab2list(@reputation_table)
    |> Enum.map(fn {_id, reputation} -> reputation end)
    |> Enum.sort_by(& &1.overall_score, :desc)
    |> Enum.take(n)
  end

  # GenServer implementation

  @impl true
  def init(_opts) do
    :ets.new(@reputation_table, [
      :named_table,
      :public,
      :set,
      read_concurrency: true
    ])

    schedule_reputation_decay()

    {:ok, %{}}
  end

  @impl true
  def handle_call({:initialize, agent_id}, _from, state) do
    initial_reputation = %ReputationScore{
      agent_id: agent_id,
      overall_score: 0.5,  # Start with neutral reputation
      success_rate: 0.0,
      collaboration_score: 0.5,
      response_time_score: 0.5,
      quality_score: 0.5,
      contribution_score: 0.0,
      total_tasks: 0,
      successful_tasks: 0,
      failed_tasks: 0,
      last_updated: DateTime.utc_now()
    }

    :ets.insert(@reputation_table, {agent_id, initial_reputation})

    {:reply, :ok, state}
  end

  @impl true
  def handle_cast({:update, agent_id, task_result}, state) do
    case :ets.lookup(@reputation_table, agent_id) do
      [{^agent_id, reputation}] ->
        updated_reputation = calculate_updated_reputation(reputation, task_result)
        :ets.insert(@reputation_table, {agent_id, updated_reputation})

        Logger.debug("Updated reputation for #{agent_id}: #{updated_reputation.overall_score}")

      [] ->
        Logger.warning("Reputation not found for agent: #{agent_id}")
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:apply_reputation_decay, state) do
    apply_reputation_decay()
    schedule_reputation_decay()
    {:noreply, state}
  end

  # Private functions

  defp calculate_updated_reputation(reputation, task_result) do
    # Update task counters
    total_tasks = reputation.total_tasks + 1
    successful_tasks = if task_result.success, do: reputation.successful_tasks + 1, else: reputation.successful_tasks
    failed_tasks = if task_result.success, do: reputation.failed_tasks, else: reputation.failed_tasks + 1

    # Calculate component scores
    success_rate = successful_tasks / total_tasks
    collaboration_score = calculate_collaboration_score(reputation, task_result)
    response_time_score = calculate_response_time_score(task_result)
    quality_score = calculate_quality_score(task_result)
    contribution_score = calculate_contribution_score(reputation, task_result)

    # Calculate weighted overall score
    overall_score = calculate_overall_score(
      success_rate,
      collaboration_score,
      response_time_score,
      quality_score,
      contribution_score
    )

    %ReputationScore{
      reputation |
      overall_score: overall_score,
      success_rate: success_rate,
      collaboration_score: collaboration_score,
      response_time_score: response_time_score,
      quality_score: quality_score,
      contribution_score: contribution_score,
      total_tasks: total_tasks,
      successful_tasks: successful_tasks,
      failed_tasks: failed_tasks,
      last_updated: DateTime.utc_now()
    }
  end

  defp calculate_collaboration_score(reputation, task_result) do
    # How well did agent collaborate with peers?
    # Based on peer ratings and coordination effectiveness
    peer_ratings = task_result[:peer_ratings] || []
    avg_peer_rating = if length(peer_ratings) > 0 do
      Enum.sum(peer_ratings) / length(peer_ratings)
    else
      reputation.collaboration_score
    end

    # Exponential moving average: 70% new rating, 30% historical
    0.7 * avg_peer_rating + 0.3 * reputation.collaboration_score
  end

  defp calculate_response_time_score(task_result) do
    # How quickly did agent respond and complete task?
    response_time_ms = task_result[:response_time_ms] || 30_000

    # Score based on response time thresholds
    cond do
      response_time_ms <= 5_000 -> 1.0    # Excellent: < 5s
      response_time_ms <= 15_000 -> 0.8   # Good: 5-15s
      response_time_ms <= 30_000 -> 0.6   # Acceptable: 15-30s
      response_time_ms <= 60_000 -> 0.4   # Slow: 30-60s
      true -> 0.2                          # Very slow: > 60s
    end
  end

  defp calculate_quality_score(task_result) do
    # Quality of output (0.0 - 1.0)
    task_result[:quality_rating] || 0.5
  end

  defp calculate_contribution_score(reputation, task_result) do
    # How much has agent contributed to network knowledge?
    patterns_shared = task_result[:patterns_shared] || 0
    knowledge_contributed = task_result[:knowledge_contributed] || 0

    contribution_boost = (patterns_shared * 0.1 + knowledge_contributed * 0.05)

    min(1.0, reputation.contribution_score + contribution_boost)
  end

  defp calculate_overall_score(success_rate, collab, response, quality, contribution) do
    # Weighted average of component scores
    weights = %{
      success_rate: 0.35,
      collaboration: 0.25,
      response_time: 0.15,
      quality: 0.20,
      contribution: 0.05
    }

    weights.success_rate * success_rate +
      weights.collaboration * collab +
      weights.response_time * response +
      weights.quality * quality +
      weights.contribution * contribution
  end

  defp apply_reputation_decay do
    # Apply decay to inactive agents
    cutoff_time = DateTime.utc_now() |> DateTime.add(-604_800, :second)  # 7 days

    :ets.tab2list(@reputation_table)
    |> Enum.each(fn {agent_id, reputation} ->
      if DateTime.compare(reputation.last_updated, cutoff_time) == :lt do
        decayed_score = reputation.overall_score * (1 - @reputation_decay_rate)
        updated_reputation = %{reputation | overall_score: decayed_score}
        :ets.insert(@reputation_table, {agent_id, updated_reputation})

        Logger.debug("Applied reputation decay to #{agent_id}: #{decayed_score}")
      end
    end)
  end

  defp schedule_reputation_decay do
    # Apply decay once per day
    Process.send_after(self(), :apply_reputation_decay, 86_400_000)
  end
end
```

---

## V. Collaboration Mesh Implementation

### Peer-to-Peer Coordination

```elixir
# lib/prismatic/mycelial/collaboration_mesh.ex
defmodule Prismatic.Mycelial.CollaborationMesh do
  @moduledoc """
  Peer-to-peer collaboration mesh for agent coordination.

  Enables direct agent-to-agent communication without hierarchical routing.
  """

  use GenServer
  require Logger

  alias Prismatic.Mycelial.{DiscoveryProtocol, ReputationScoring}

  defmodule CollaborationSession do
    defstruct [
      :id,
      :initiator,
      :participants,
      :task,
      :status,
      :coordination_channel,
      :work_distribution,
      :results,
      :start_time,
      :end_time,
      :metadata
    ]

    @type status :: :forming | :active | :completing | :completed | :failed
    @type t :: %__MODULE__{
      id: String.t(),
      initiator: String.t(),
      participants: [String.t()],
      task: map(),
      status: status(),
      coordination_channel: String.t(),
      work_distribution: map(),
      results: map(),
      start_time: DateTime.t(),
      end_time: DateTime.t() | nil,
      metadata: map()
    }
  end

  # Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create and initiate peer-to-peer collaboration session.
  """
  def create_session(initiator_agent, task) do
    GenServer.call(__MODULE__, {:create_session, initiator_agent, task})
  end

  @doc """
  Agent joins collaboration session.
  """
  def join_session(agent_id, session_id) do
    GenServer.call(__MODULE__, {:join_session, agent_id, session_id})
  end

  @doc """
  Submit work result to session.
  """
  def submit_result(session_id, agent_id, result) do
    GenServer.cast(__MODULE__, {:submit_result, session_id, agent_id, result})
  end

  @doc """
  Complete collaboration session.
  """
  def complete_session(session_id) do
    GenServer.call(__MODULE__, {:complete_session, session_id})
  end

  # GenServer implementation

  @impl true
  def init(_opts) do
    # Subscribe to collaboration events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:collaboration")

    {:ok, %{sessions: %{}}}
  end

  @impl true
  def handle_call({:create_session, initiator, task}, _from, state) do
    case DiscoveryProtocol.discover_agents(task) do
      {:ok, peer_agents} ->
        session = %CollaborationSession{
          id: generate_session_id(),
          initiator: initiator.agent_id,
          participants: [initiator.agent_id | Enum.map(peer_agents, & &1.agent_id)],
          task: task,
          status: :forming,
          coordination_channel: "mycelial:session:#{generate_session_id()}",
          work_distribution: %{},
          results: %{},
          start_time: DateTime.utc_now(),
          metadata: %{}
        }

        # Subscribe all participants to coordination channel
        Phoenix.PubSub.subscribe(Prismatic.PubSub, session.coordination_channel)

        # Broadcast session formation
        broadcast_session_event(session, :session_formed)

        # Invite peer agents
        invite_peers(session, peer_agents)

        updated_state = put_in(state.sessions[session.id], session)
        {:reply, {:ok, session}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:join_session, agent_id, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        if agent_id in session.participants do
          broadcast_session_event(session, {:agent_joined, agent_id})
          {:reply, {:ok, session}, state}
        else
          {:reply, {:error, :not_invited}, state}
        end
    end
  end

  @impl true
  def handle_cast({:submit_result, session_id, agent_id, result}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        Logger.warning("Session not found: #{session_id}")
        {:noreply, state}

      session ->
        updated_results = Map.put(session.results, agent_id, result)
        updated_session = %{session | results: updated_results}

        broadcast_session_event(updated_session, {:result_submitted, agent_id})

        # Check if all participants have submitted results
        if map_size(updated_results) == length(session.participants) do
          # Session complete - synthesize results
          send(self(), {:synthesize_results, session_id})
        end

        updated_state = put_in(state.sessions[session_id], updated_session)
        {:noreply, updated_state}
    end
  end

  @impl true
  def handle_call({:complete_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session ->
        completed_session = %{
          session |
          status: :completed,
          end_time: DateTime.utc_now()
        }

        # Update reputation scores for participants
        update_participant_reputations(completed_session)

        # Broadcast completion
        broadcast_session_event(completed_session, :session_completed)

        # Archive session
        updated_state = Map.delete(state.sessions, session_id)

        {:reply, {:ok, completed_session}, updated_state}
    end
  end

  @impl true
  def handle_info({:synthesize_results, session_id}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:noreply, state}

      session ->
        synthesized_result = synthesize_collaboration_results(session)

        updated_session = %{
          session |
          status: :completing,
          metadata: Map.put(session.metadata, :synthesized_result, synthesized_result)
        }

        broadcast_session_event(updated_session, {:results_synthesized, synthesized_result})

        updated_state = put_in(state.sessions[session_id], updated_session)
        {:noreply, updated_state}
    end
  end

  # Private functions

  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp invite_peers(session, peer_agents) do
    Enum.each(peer_agents, fn agent ->
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mycelial:agent:#{agent.agent_id}",
        {:collaboration_invite, session}
      )
    end)
  end

  defp broadcast_session_event(session, event) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      session.coordination_channel,
      {:session_event, session.id, event}
    )
  end

  defp synthesize_collaboration_results(session) do
    # Combine results from all participants
    # This is where emergent intelligence happens!

    all_results = Map.values(session.results)

    %{
      combined_output: merge_results(all_results),
      quality_score: calculate_session_quality(all_results),
      innovation_detected: detect_innovation(all_results),
      patterns_discovered: extract_patterns(all_results),
      recommendations: generate_recommendations(all_results)
    }
  end

  defp merge_results(results) do
    # Intelligent merging of results from multiple agents
    # Could use ML models, voting, consensus algorithms, etc.
    Enum.reduce(results, %{}, fn result, acc ->
      Map.merge(acc, result, fn _k, v1, v2 ->
        # Merge conflict resolution - prefer higher quality
        if (v1[:quality] || 0) > (v2[:quality] || 0), do: v1, else: v2
      end)
    end)
  end

  defp calculate_session_quality(results) do
    qualities = Enum.map(results, fn result -> result[:quality] || 0.5 end)
    Enum.sum(qualities) / length(qualities)
  end

  defp detect_innovation(results) do
    # Check if any agent discovered novel approach
    Enum.any?(results, fn result -> result[:novel_approach] == true end)
  end

  defp extract_patterns(results) do
    # Extract common patterns across agent results
    # This becomes collective knowledge
    Enum.flat_map(results, fn result -> result[:patterns] || [] end)
    |> Enum.frequencies()
    |> Enum.filter(fn {_pattern, count} -> count > 1 end)
    |> Enum.map(fn {pattern, _count} -> pattern end)
  end

  defp generate_recommendations(results) do
    # Generate recommendations based on collaborative intelligence
    []
  end

  defp update_participant_reputations(session) do
    session_quality = calculate_session_quality(Map.values(session.results))
    duration_ms = DateTime.diff(session.end_time, session.start_time, :millisecond)

    Enum.each(session.participants, fn agent_id ->
      agent_result = session.results[agent_id]

      task_result = %{
        success: session.status == :completed,
        quality_rating: agent_result[:quality] || session_quality,
        response_time_ms: duration_ms / length(session.participants),
        peer_ratings: collect_peer_ratings(session, agent_id),
        patterns_shared: length(agent_result[:patterns] || []),
        knowledge_contributed: agent_result[:knowledge_contribution] || 0
      }

      ReputationScoring.update_reputation(agent_id, task_result)
    end)
  end

  defp collect_peer_ratings(session, agent_id) do
    # Collect ratings from other participants
    session.participants
    |> Enum.reject(&(&1 == agent_id))
    |> Enum.map(fn peer_id ->
      get_in(session.results, [peer_id, :peer_ratings, agent_id]) || 0.5
    end)
  end
end
```

---

## VI. Integration with Existing Agent System

### Enabling Mycelial Coordination for Agents

```elixir
# lib/prismatic/mycelial/agent_integration.ex
defmodule Prismatic.Mycelial.AgentIntegration do
  @moduledoc """
  Integration layer for existing agents to use mycelial coordination.
  """

  alias Prismatic.Mycelial.{CapabilityRegistry, DiscoveryProtocol, CollaborationMesh}
  alias Prismatic.Mycelial.CapabilityRegistry.AgentCapability

  @doc """
  Initialize an agent for mycelial coordination.

  Call this when agent starts up.
  """
  def initialize_agent(agent_spec) do
    capability = %AgentCapability{
      agent_id: agent_spec.agent_id,
      agent_name: agent_spec.name,
      capabilities: agent_spec.capabilities,
      specialization_level: agent_spec.tier,
      availability: :available,
      reputation_score: 0.5,  # Will be loaded from persistence
      last_seen: DateTime.utc_now(),
      coordination_interfaces: %{
        pubsub_channel: "mycelial:agent:#{agent_spec.agent_id}",
        collaboration: true,
        discovery: true
      }
    }

    # Register with capability registry
    CapabilityRegistry.register_agent(capability)

    # Initialize reputation
    Prismatic.Mycelial.ReputationScoring.initialize_agent(agent_spec.agent_id)

    # Subscribe to agent-specific channel
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:agent:#{agent_spec.agent_id}")

    {:ok, capability}
  end

  @doc """
  Agent updates its availability status.
  """
  def update_availability(agent_id, availability) when availability in [:available, :busy, :offline] do
    CapabilityRegistry.update_availability(agent_id, availability)
  end

  @doc """
  Agent discovers peers for collaborative task.
  """
  def find_collaborators(agent_id, task) do
    task_with_exclusion = Map.put(task, :exclude_agents, [agent_id])

    case DiscoveryProtocol.discover_agents(task_with_exclusion) do
      {:ok, agents} -> {:ok, agents}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Agent initiates collaboration session.
  """
  def start_collaboration(agent, task) do
    CollaborationMesh.create_session(agent, task)
  end

  @doc """
  Agent submits result to collaboration session.
  """
  def submit_work(session_id, agent_id, result) do
    CollaborationMesh.submit_result(session_id, agent_id, result)
  end
end
```

### Example: Enabling Mycelial Coordination for Existing Agent

```elixir
# Example: Upgrade existing Database Core Specialist to use mycelial coordination

defmodule Prismatic.Agents.DatabaseCoreSpecialist do
  use GenServer
  alias Prismatic.Mycelial.AgentIntegration

  # Existing agent code...

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    # NEW: Initialize mycelial coordination
    agent_spec = %{
      agent_id: "database-core-specialist-#{generate_id()}",
      name: "Database Core Specialist",
      capabilities: [
        "database_schema_design",
        "query_optimization",
        "index_management",
        "migration_creation",
        "performance_tuning"
      ],
      tier: :domain_specialist
    }

    {:ok, _capability} = AgentIntegration.initialize_agent(agent_spec)

    {:ok, %{agent_spec: agent_spec, ...}}
  end

  # NEW: Handle complex task by discovering peer agents
  def handle_cast({:complex_database_migration, migration_spec}, state) do
    # This task requires multiple specialized agents
    task = %{
      required_capabilities: [
        "migration_script_generation",
        "data_transformation",
        "rollback_strategy"
      ],
      optional_capabilities: [
        "performance_validation",
        "data_integrity_verification"
      ],
      constraints: %{
        max_agents: 4,
        min_reputation: 0.7
      }
    }

    case AgentIntegration.start_collaboration(state.agent_spec, task) do
      {:ok, session} ->
        # Collaboration session started
        # Distribute work and coordinate with peer agents
        Logger.info("Started collaboration session: #{session.id}")

      {:error, reason} ->
        Logger.error("Failed to start collaboration: #{inspect(reason)}")
    end

    {:noreply, state}
  end

  # ... rest of agent implementation
end
```

---

## VII. Testing Strategy

### Unit Tests

```elixir
# test/prismatic/mycelial/capability_registry_test.exs
defmodule Prismatic.Mycelial.CapabilityRegistryTest do
  use ExUnit.Case, async: true

  alias Prismatic.Mycelial.CapabilityRegistry
  alias Prismatic.Mycelial.CapabilityRegistry.{AgentCapability, CapabilityQuery}

  setup do
    # Start registry
    start_supervised!(CapabilityRegistry)

    # Register test agents
    agents = [
      %AgentCapability{
        agent_id: "test-agent-1",
        agent_name: "Database Query Optimizer",
        capabilities: ["query_optimization", "postgresql", "performance_analysis"],
        specialization_level: :micro,
        availability: :available,
        reputation_score: 0.85,
        last_seen: DateTime.utc_now()
      },
      %AgentCapability{
        agent_id: "test-agent-2",
        agent_name: "Schema Designer",
        capabilities: ["schema_design", "postgresql", "migration_creation"],
        specialization_level: :specialist,
        availability: :available,
        reputation_score: 0.90,
        last_seen: DateTime.utc_now()
      }
    ]

    Enum.each(agents, &CapabilityRegistry.register_agent/1)

    {:ok, agents: agents}
  end

  test "discovers agents with required capabilities", %{agents: _agents} do
    query = %CapabilityQuery{
      required_capabilities: ["query_optimization"],
      min_reputation: 0.7,
      max_agents: 5
    }

    {:ok, discovered_agents} = CapabilityRegistry.query_capabilities(query)

    assert length(discovered_agents) > 0
    assert Enum.all?(discovered_agents, fn agent ->
      "query_optimization" in agent.capabilities
    end)
  end

  test "filters by reputation threshold", %{agents: _agents} do
    query = %CapabilityQuery{
      required_capabilities: ["postgresql"],
      min_reputation: 0.88,
      max_agents: 10
    }

    {:ok, discovered_agents} = CapabilityRegistry.query_capabilities(query)

    assert Enum.all?(discovered_agents, fn agent ->
      agent.reputation_score >= 0.88
    end)
  end

  test "excludes specified agents", %{agents: _agents} do
    query = %CapabilityQuery{
      required_capabilities: ["postgresql"],
      exclude_agents: ["test-agent-1"],
      max_agents: 10
    }

    {:ok, discovered_agents} = CapabilityRegistry.query_capabilities(query)

    refute Enum.any?(discovered_agents, fn agent ->
      agent.agent_id == "test-agent-1"
    end)
  end
end
```

---

## VIII. Deployment Guide

### Step 1: Add Dependencies

```elixir
# mix.exs
defp deps do
  [
    # ... existing deps
    {:libcluster, "~> 3.3"},  # For distributed Elixir coordination (optional)
  ]
end
```

### Step 2: Configuration

```elixir
# config/config.exs
config :prismatic, Prismatic.Mycelial,
  capability_registry_ttl: 300,  # 5 minutes
  reputation_decay_rate: 0.05,
  collaboration_timeout: 300_000,  # 5 minutes
  max_session_participants: 10

# config/runtime.exs
config :prismatic, Prismatic.PubSub,
  name: Prismatic.PubSub,
  adapter: Phoenix.PubSub.PG2  # or Redis adapter for multi-node
```

### Step 3: Add to Supervision Tree

```elixir
# lib/prismatic/application.ex
def start(_type, _args) do
  children = [
    # ... existing children
    Prismatic.Mycelial.CapabilityRegistry,
    Prismatic.Mycelial.ReputationScoring,
    Prismatic.Mycelial.CollaborationMesh,
  ]

  opts = [strategy: :one_for_one, name: Prismatic.Supervisor]
  Supervisor.start_link(children, opts)
end
```

### Step 4: Enable Agents

```elixir
# For each agent you want to enable mycelial coordination:

defmodule MyAgent do
  use GenServer
  alias Prismatic.Mycelial.AgentIntegration

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  @impl true
  def init(opts) do
    agent_spec = %{
      agent_id: "my-agent-#{generate_id()}",
      name: "My Agent",
      capabilities: ["capability1", "capability2"],
      tier: :specialist
    }

    AgentIntegration.initialize_agent(agent_spec)

    {:ok, %{agent_spec: agent_spec}}
  end
end
```

---

## IX. Monitoring and Observability

### Telemetry Events

```elixir
# Emit telemetry events for monitoring

defmodule Prismatic.Mycelial.Telemetry do
  def emit_agent_registered(agent) do
    :telemetry.execute(
      [:prismatic, :mycelial, :agent, :registered],
      %{count: 1},
      %{agent_id: agent.agent_id, capabilities: length(agent.capabilities)}
    )
  end

  def emit_discovery_query(query, result_count, duration) do
    :telemetry.execute(
      [:prismatic, :mycelial, :discovery, :query],
      %{duration: duration, result_count: result_count},
      %{required_capabilities: length(query.required_capabilities)}
    )
  end

  def emit_collaboration_session_created(session) do
    :telemetry.execute(
      [:prismatic, :mycelial, :collaboration, :session_created],
      %{count: 1, participants: length(session.participants)},
      %{session_id: session.id}
    )
  end

  def emit_session_completed(session, duration) do
    :telemetry.execute(
      [:prismatic, :mycelial, :collaboration, :session_completed],
      %{duration: duration, participants: length(session.participants)},
      %{session_id: session.id, success: session.status == :completed}
    )
  end
end
```

### Dashboard Metrics

```elixir
# Add to Phoenix LiveView dashboard

defmodule PrismaticWeb.MycelialDashboardLive do
  use PrismaticWeb, :live_view

  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to mycelial events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:capabilities")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:collaboration")

      # Schedule periodic stats updates
      :timer.send_interval(5000, self(), :update_stats)
    end

    {:ok, assign(socket, load_stats())}
  end

  def handle_info(:update_stats, socket) do
    {:noreply, assign(socket, load_stats())}
  end

  defp load_stats do
    %{
      active_agents: count_active_agents(),
      total_collaborations_today: count_collaborations_today(),
      avg_reputation_score: calculate_avg_reputation(),
      top_agents: get_top_agents(10),
      active_sessions: count_active_sessions()
    }
  end
end
```

---

## X. Best Practices

### DO's

1. **Register agents immediately on startup**
2. **Update availability status proactively**
3. **Use micro-specialists for focused tasks**
4. **Let agents discover peers organically**
5. **Trust reputation scores for agent selection**
6. **Submit detailed results to improve reputation**
7. **Share successful patterns with network**

### DON'Ts

1. **Don't bypass mycelial discovery for hierarchical command**
2. **Don't create agents with 10+ capabilities**
3. **Don't ignore reputation scores**
4. **Don't hard-code agent collaborations**
5. **Don't skip result submission**
6. **Don't keep agents in busy state indefinitely**

---

## XI. Troubleshooting

### Common Issues

**Issue**: Agents not discovering each other
- **Solution**: Verify agent registered with CapabilityRegistry
- **Check**: Agent availability status is `:available`
- **Debug**: Query registry directly to see registered agents

**Issue**: Reputation scores not updating
- **Solution**: Ensure task results include all required fields
- **Check**: ReputationScoring GenServer is running
- **Debug**: Check logs for reputation update events

**Issue**: Collaboration sessions timing out
- **Solution**: Increase collaboration_timeout in config
- **Check**: All invited agents are online and available
- **Debug**: Monitor session coordination channel for activity

---

## XII. Performance Benchmarks

### Expected Performance

```
Agent Discovery:
- Registry query: < 5ms (10k agents)
- Reputation filtering: < 2ms
- Peer-to-peer latency: 10-30ms (same node), 30-100ms (different nodes)

Collaboration Sessions:
- Session formation: 50-150ms
- Result synthesis: 10-50ms (depends on result complexity)
- Reputation update: < 5ms per agent

Memory Usage:
- CapabilityRegistry: ~100 bytes per agent
- ReputationScoring: ~200 bytes per agent
- Active session: ~1KB per session
```

---

**Document Status**: ACTIVE IMPLEMENTATION GUIDE
**Next Steps**: Deploy Phase 1 (Foundation) and validate with pilot agents
**Feedback**: Submit to `.claude/agents/feedback/mycelial-coordination-feedback.md`

---

*This implementation guide provides everything needed to deploy organic agent coordination with peer-to-peer discovery, reputation-based trust, and emergent collaborative intelligence. Textbook tactical excellence meets fungal network elegance.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
