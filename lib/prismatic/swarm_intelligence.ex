defmodule Prismatic.SwarmIntelligence do
  @moduledoc """
  Agent Swarm Intelligence - Biological Coordination Framework

  **Classification**: ARCHER SUPREME REVOLUTIONARY TRANSFORMATION
  **Purpose**: Transform hierarchical agent orchestration into self-organizing swarm
  **Innovation**: From command-based routing to stigmergy-based emergence

  ## Revolutionary Architecture

  Replaces centralized Supreme Coordinator with biological swarm patterns:

  BEFORE (Hierarchical):          AFTER (Swarm):
  ┌─────────────────────┐         ┌─────────────────────┐
  │  Supreme Coordinator │         │  Stigmergy Space    │
  │   (Central Router)   │         │  (Shared Signals)   │
  └──────────┬───────────┘         └──────────┬──────────┘
             │                              │
       ┌─────┴──────┐                  ┌────┴────────────┐
       │             │                  │     │        │  │
     Agent1        Agent2            Agent1 Agent2 Agent3
     (Waiting)    (Waiting)          (Self-activated based
                                      on capabilities)

  ## Biological Principles

  1. **Stigmergy** - Agents coordinate through environmental signals
  2. **Emergence** - Complex behaviors arise from simple rules
  3. **Self-Organization** - No central controller needed
  4. **Adaptive Capability** - Swarm adapts to changing conditions
  5. **Fault Tolerance** - Individual agent failures don't break swarm

  ## Usage

      # Start swarm intelligence system
      SwarmIntelligence.start_swarm()

      # Broadcast problem signal (replaces /orchestrate)
      SwarmIntelligence.broadcast_signal(:investigation_needed, %{
        entity: "company:12345",
        urgency: :high,
        capabilities_needed: [:legal_analysis, :risk_assessment, :osint]
      })

      # Agents automatically self-activate and form micro-teams
      # No explicit coordination required

  """
  use GenServer

  alias Prismatic.Blackboard
  alias Prismatic.Agents.Registry
  alias Prismatic.Telemetry

  require Logger

  @swarm_name __MODULE__

  # Signal types for stigmergy communication
  @signal_types [
    :investigation_needed,
    :capability_request,
    :problem_discovered,
    :solution_available,
    :consensus_request,
    :resource_shortage,
    :quality_issue_detected,
    :performance_optimization_needed
  ]

  # Swarm configuration
  @config %{
    max_agents_per_signal: 5,
    signal_decay_time: :timer.minutes(30),
    consensus_threshold: 0.75,
    reputation_weight: 0.6,
    capability_match_threshold: 0.8,
    swarm_formation_timeout: :timer.seconds(30)
  }

  defstruct [
    :swarm_id,
    :active_signals,
    :agent_reputations,
    :capability_matrix,
    :consensus_history,
    :performance_metrics
  ]

  ## Public API

  def start_swarm(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @swarm_name)
  end

  def broadcast_signal(signal_type, signal_data) when signal_type in @signal_types do
    GenServer.cast(@swarm_name, {:broadcast_signal, signal_type, signal_data})
  end

  def join_swarm(agent_id, capabilities, reputation \\ 1.0) do
    GenServer.call(@swarm_name, {:join_swarm, agent_id, capabilities, reputation})
  end

  def leave_swarm(agent_id) do
    GenServer.call(@swarm_name, {:leave_swarm, agent_id})
  end

  def get_swarm_status do
    GenServer.call(@swarm_name, :get_status)
  end

  def get_active_signals do
    GenServer.call(@swarm_name, :get_active_signals)
  end

  def submit_solution(agent_id, signal_id, solution) do
    GenServer.cast(@swarm_name, {:submit_solution, agent_id, signal_id, solution})
  end

  def vote_on_solution(agent_id, signal_id, solution_id, vote) do
    GenServer.cast(@swarm_name, {:vote_solution, agent_id, signal_id, solution_id, vote})
  end

  ## GenServer Implementation

  def init(opts) do
    Logger.info("🐝 Starting Swarm Intelligence System...")

    # Initialize ETS tables for swarm coordination
    :ets.new(:swarm_signals, [:set, :named_table, :public])
    :ets.new(:agent_capabilities, [:set, :named_table, :public])
    :ets.new(:solution_consensus, [:set, :named_table, :public])

    state = %__MODULE__{
      swarm_id: generate_swarm_id(),
      active_signals: %{},
      agent_reputations: %{},
      capability_matrix: %{},
      consensus_history: [],
      performance_metrics: init_metrics()
    }

    # Setup signal decay timer
    Process.send_after(self(), :decay_signals, :timer.seconds(60))

    # Setup performance monitoring
    :telemetry.execute([:swarm, :started], %{swarm_id: state.swarm_id})

    Logger.info("✅ Swarm Intelligence System active (ID: #{state.swarm_id})")
    {:ok, state}
  end

  def handle_cast({:broadcast_signal, signal_type, signal_data}, state) do
    signal_id = generate_signal_id()
    timestamp = System.system_time(:millisecond)

    signal = %{
      id: signal_id,
      type: signal_type,
      data: signal_data,
      timestamp: timestamp,
      urgency: Map.get(signal_data, :urgency, :normal),
      capabilities_needed: Map.get(signal_data, :capabilities_needed, []),
      responding_agents: [],
      solutions: [],
      status: :active
    }

    # Store signal in ETS for agent access
    :ets.insert(:swarm_signals, {signal_id, signal})

    # Update state
    new_state = %{state | active_signals: Map.put(state.active_signals, signal_id, signal)}

    # Trigger agent self-activation through stigmergy
    trigger_agent_self_activation(signal)

    # Log swarm activity
    Logger.info("🔥 Signal broadcast: #{signal_type} (#{signal_id}) - #{length(signal.capabilities_needed)} capabilities needed")

    :telemetry.execute([:swarm, :signal_broadcast], %{
      signal_type: signal_type,
      signal_id: signal_id,
      capabilities_count: length(signal.capabilities_needed)
    })

    {:noreply, new_state}
  end

  def handle_cast({:submit_solution, agent_id, signal_id, solution}, state) do
    case Map.get(state.active_signals, signal_id) do
      nil ->
        Logger.warn("⚠️  Agent #{agent_id} submitted solution for unknown signal #{signal_id}")
        {:noreply, state}

      signal ->
        solution_with_meta = %{
          id: generate_solution_id(),
          agent_id: agent_id,
          solution: solution,
          timestamp: System.system_time(:millisecond),
          votes: %{},
          confidence: calculate_agent_confidence(agent_id, state)
        }

        updated_signal = %{signal | solutions: [solution_with_meta | signal.solutions]}
        updated_signals = Map.put(state.active_signals, signal_id, updated_signal)

        # Update ETS
        :ets.insert(:swarm_signals, {signal_id, updated_signal})

        Logger.info("💡 Solution submitted by #{agent_id} for signal #{signal_id}")

        # Check if consensus reached
        if consensus_reached?(updated_signal) do
          finalize_consensus(signal_id, updated_signal, state)
        end

        {:noreply, %{state | active_signals: updated_signals}}
    end
  end

  def handle_cast({:vote_solution, agent_id, signal_id, solution_id, vote}, state) do
    case get_signal_and_solution(signal_id, solution_id, state) do
      {signal, solution} ->
        updated_solution = update_solution_vote(solution, agent_id, vote, state)
        updated_signal = update_signal_solution(signal, updated_solution)
        updated_signals = Map.put(state.active_signals, signal_id, updated_signal)

        Logger.debug("🗳️  #{agent_id} voted #{vote} on solution #{solution_id}")

        # Check consensus after vote
        if consensus_reached?(updated_signal) do
          finalize_consensus(signal_id, updated_signal, state)
        end

        {:noreply, %{state | active_signals: updated_signals}}

      nil ->
        Logger.warn("⚠️  Vote on unknown signal/solution: #{signal_id}/#{solution_id}")
        {:noreply, state}
    end
  end

  def handle_call({:join_swarm, agent_id, capabilities, reputation}, _from, state) do
    # Register agent capabilities
    :ets.insert(:agent_capabilities, {agent_id, capabilities})

    # Update reputation tracking
    updated_reputations = Map.put(state.agent_reputations, agent_id, reputation)

    # Update capability matrix for fast matching
    updated_matrix = update_capability_matrix(state.capability_matrix, agent_id, capabilities)

    new_state = %{state |
      agent_reputations: updated_reputations,
      capability_matrix: updated_matrix
    }

    Logger.info("🤝 Agent #{agent_id} joined swarm with capabilities: #{inspect(capabilities)}")

    :telemetry.execute([:swarm, :agent_joined], %{
      agent_id: agent_id,
      capabilities_count: length(capabilities),
      reputation: reputation
    })

    {:reply, :ok, new_state}
  end

  def handle_call({:leave_swarm, agent_id}, _from, state) do
    # Remove from ETS
    :ets.delete(:agent_capabilities, agent_id)

    # Update state
    updated_reputations = Map.delete(state.agent_reputations, agent_id)
    updated_matrix = remove_from_capability_matrix(state.capability_matrix, agent_id)

    new_state = %{state |
      agent_reputations: updated_reputations,
      capability_matrix: updated_matrix
    }

    Logger.info("👋 Agent #{agent_id} left swarm")

    {:reply, :ok, new_state}
  end

  def handle_call(:get_status, _from, state) do
    status = %{
      swarm_id: state.swarm_id,
      active_signals_count: map_size(state.active_signals),
      registered_agents_count: map_size(state.agent_reputations),
      total_capabilities: count_total_capabilities(state.capability_matrix),
      consensus_success_rate: calculate_consensus_success_rate(state.consensus_history),
      performance_metrics: state.performance_metrics
    }

    {:reply, status, state}
  end

  def handle_call(:get_active_signals, _from, state) do
    signals = Enum.map(state.active_signals, fn {id, signal} ->
      %{
        id: id,
        type: signal.type,
        urgency: signal.urgency,
        capabilities_needed: signal.capabilities_needed,
        responding_agents_count: length(signal.responding_agents),
        solutions_count: length(signal.solutions),
        status: signal.status
      }
    end)

    {:reply, signals, state}
  end

  def handle_info(:decay_signals, state) do
    # Remove expired signals
    current_time = System.system_time(:millisecond)
    decay_threshold = current_time - @config.signal_decay_time

    {expired_signals, active_signals} =
      Enum.split_with(state.active_signals, fn {_id, signal} ->
        signal.timestamp < decay_threshold
      end)

    # Clean up ETS for expired signals
    Enum.each(expired_signals, fn {signal_id, _signal} ->
      :ets.delete(:swarm_signals, signal_id)
    end)

    if not Enum.empty?(expired_signals) do
      Logger.info("🧹 Decayed #{length(expired_signals)} expired signals")
    end

    # Schedule next decay cycle
    Process.send_after(self(), :decay_signals, :timer.seconds(60))

    {:noreply, %{state | active_signals: Map.new(active_signals)}}
  end

  ## Swarm Intelligence Logic

  defp trigger_agent_self_activation(signal) do
    # Instead of routing to specific agents, broadcast stigmergy signal
    # Agents with matching capabilities will self-activate

    stigmergy_data = %{
      signal_id: signal.id,
      signal_type: signal.type,
      urgency_level: urgency_to_pheromone_strength(signal.urgency),
      capabilities_needed: signal.capabilities_needed,
      reward_potential: calculate_reward_potential(signal),
      competition_level: estimate_competition_level(signal)
    }

    # Broadcast through Blackboard for all agents to detect
    Blackboard.broadcast(:stigmergy_signal, stigmergy_data)

    Logger.debug("📡 Stigmergy signal broadcast for #{signal.type} - pheromone strength: #{stigmergy_data.urgency_level}")
  end

  defp urgency_to_pheromone_strength(urgency) do
    case urgency do
      :critical -> 1.0
      :high -> 0.8
      :normal -> 0.5
      :low -> 0.3
      _ -> 0.5
    end
  end

  defp calculate_reward_potential(signal) do
    # Calculate potential reward for solving this signal
    base_reward = case signal.urgency do
      :critical -> 100
      :high -> 75
      :normal -> 50
      :low -> 25
      _ -> 50
    end

    # Adjust for complexity (more capabilities needed = higher reward)
    complexity_multiplier = 1 + (length(signal.capabilities_needed) * 0.2)

    base_reward * complexity_multiplier
  end

  defp estimate_competition_level(signal) do
    # Estimate how many agents might compete for this signal
    # Based on capabilities needed and agent population
    total_agents = :ets.info(:agent_capabilities, :size) || 1
    capable_agents = count_capable_agents(signal.capabilities_needed)

    case capable_agents / total_agents do
      ratio when ratio > 0.5 -> :high      # Many agents can handle this
      ratio when ratio > 0.2 -> :medium    # Some agents can handle this
      _ -> :low                             # Few agents can handle this
    end
  end

  defp count_capable_agents(needed_capabilities) do
    # Count agents that have at least one needed capability
    :ets.foldl(fn {_agent_id, agent_capabilities}, acc ->
      has_capability = Enum.any?(needed_capabilities, fn needed ->
        needed in agent_capabilities
      end)

      if has_capability, do: acc + 1, else: acc
    end, 0, :agent_capabilities)
  end

  defp consensus_reached?(signal) do
    if Enum.empty?(signal.solutions) do
      false
    else
      # Check if top solution has enough votes
      top_solution = Enum.max_by(signal.solutions, &calculate_solution_score(&1))
      vote_count = map_size(top_solution.votes)
      total_responding = length(signal.responding_agents)

      if total_responding == 0 do
        false
      else
        vote_ratio = vote_count / total_responding
        vote_ratio >= @config.consensus_threshold
      end
    end
  end

  defp calculate_solution_score(solution) do
    # Score solution based on votes, agent reputation, and confidence
    positive_votes = Enum.count(solution.votes, fn {_agent, vote} -> vote == :approve end)
    negative_votes = Enum.count(solution.votes, fn {_agent, vote} -> vote == :reject end)

    base_score = positive_votes - negative_votes
    confidence_bonus = solution.confidence * 10

    base_score + confidence_bonus
  end

  defp finalize_consensus(signal_id, signal, state) do
    winning_solution = Enum.max_by(signal.solutions, &calculate_solution_score(&1))

    Logger.info("🏆 Consensus reached for signal #{signal_id} - Solution by #{winning_solution.agent_id}")

    # Update agent reputation
    update_agent_reputation(winning_solution.agent_id, :success, state)

    # Record consensus in history
    consensus_record = %{
      signal_id: signal_id,
      signal_type: signal.type,
      winning_agent: winning_solution.agent_id,
      solution_score: calculate_solution_score(winning_solution),
      consensus_time: System.system_time(:millisecond) - signal.timestamp,
      participants: length(signal.responding_agents)
    }

    # Execute the winning solution
    execute_solution(winning_solution, signal)

    # Clean up signal
    :ets.delete(:swarm_signals, signal_id)

    :telemetry.execute([:swarm, :consensus_reached], %{
      signal_id: signal_id,
      consensus_time: consensus_record.consensus_time,
      participants: consensus_record.participants
    })
  end

  defp execute_solution(solution, signal) do
    # Execute the winning solution
    # This would typically involve calling the appropriate agent or service

    Logger.info("🚀 Executing solution for #{signal.type}: #{inspect(solution.solution)}")

    # TODO(PLAT-1000): Implement actual solution execution [priority:medium]
    # This would integrate with the existing agent system
  end

  ## Agent Capability Matching

  defp update_capability_matrix(matrix, agent_id, capabilities) do
    # Build reverse index: capability -> [agents]
    Enum.reduce(capabilities, matrix, fn capability, acc ->
      agents = Map.get(acc, capability, [])
      Map.put(acc, capability, [agent_id | agents])
    end)
  end

  defp remove_from_capability_matrix(matrix, agent_id) do
    # Remove agent from all capability lists
    Enum.reduce(matrix, %{}, fn {capability, agents}, acc ->
      updated_agents = List.delete(agents, agent_id)
      if not Enum.empty?(updated_agents) do
        Map.put(acc, capability, updated_agents)
      else
        acc
      end
    end)
  end

  ## Reputation System

  defp calculate_agent_confidence(agent_id, state) do
    # Calculate agent confidence based on reputation and recent performance
    base_reputation = Map.get(state.agent_reputations, agent_id, 1.0)

    # Recent success rate affects confidence
    recent_performance = calculate_recent_performance(agent_id, state.consensus_history)

    base_confidence = base_reputation * 0.7 + recent_performance * 0.3
    min(base_confidence, 1.0)
  end

  defp calculate_recent_performance(agent_id, consensus_history) do
    # Look at last 10 consensus events for this agent
    recent_events =
      consensus_history
      |> Enum.filter(fn record -> record.winning_agent == agent_id end)
      |> Enum.take(10)

    if Enum.empty?(recent_events) do
      0.5  # Neutral for new agents
    else
      # Performance based on solution scores
      avg_score = Enum.sum(Enum.map(recent_events, & &1.solution_score)) / length(recent_events)
      min(avg_score / 100, 1.0)  # Normalize to 0-1
    end
  end

  defp update_agent_reputation(agent_id, outcome, state) do
    current_reputation = Map.get(state.agent_reputations, agent_id, 1.0)

    adjustment = case outcome do
      :success -> 0.1
      :failure -> -0.05
      _ -> 0
    end

    new_reputation = max(0.1, min(2.0, current_reputation + adjustment))

    Logger.debug("📈 Agent #{agent_id} reputation: #{current_reputation} -> #{new_reputation}")
  end

  ## Helper Functions

  defp get_signal_and_solution(signal_id, solution_id, state) do
    case Map.get(state.active_signals, signal_id) do
      nil -> nil
      signal ->
        solution = Enum.find(signal.solutions, fn s -> s.id == solution_id end)
        if solution, do: {signal, solution}, else: nil
    end
  end

  defp update_solution_vote(solution, agent_id, vote, state) do
    agent_reputation = Map.get(state.agent_reputations, agent_id, 1.0)
    weighted_vote = %{vote: vote, weight: agent_reputation}

    %{solution | votes: Map.put(solution.votes, agent_id, weighted_vote)}
  end

  defp update_signal_solution(signal, updated_solution) do
    updated_solutions = Enum.map(signal.solutions, fn s ->
      if s.id == updated_solution.id, do: updated_solution, else: s
    end)

    %{signal | solutions: updated_solutions}
  end

  defp count_total_capabilities(capability_matrix) do
    map_size(capability_matrix)
  end

  defp calculate_consensus_success_rate(consensus_history) do
    if Enum.empty?(consensus_history) do
      0.0
    else
      successful = Enum.count(consensus_history, fn record ->
        record.solution_score > 0
      end)
      successful / length(consensus_history)
    end
  end

  defp init_metrics do
    %{
      signals_broadcast: 0,
      consensus_reached: 0,
      average_consensus_time: 0,
      swarm_efficiency: 0.0
    }
  end

  defp generate_swarm_id do
    "swarm_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp generate_signal_id do
    "signal_" <> Base.encode16(:crypto.strong_rand_bytes(6), case: :lower)
  end

  defp generate_solution_id do
    "solution_" <> Base.encode16(:crypto.strong_rand_bytes(4), case: :lower)
  end
end
