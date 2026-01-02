defmodule PrismaticCore.MonteCarlo.SocietiesIntegration do
  @moduledoc """
  Societies Consensus Integration for Monte Carlo Simulations.

  Provides multi-agent consensus-based decision making for Monte Carlo simulations,
  enabling collective intelligence through voting, deliberation, and agreement protocols.

  ## Overview

  This module bridges Monte Carlo simulations with Societies consensus:
  - **Multi-Agent Simulation** - Multiple agents run independent simulations
  - **Voting Mechanisms** - Weighted and democratic voting on outcomes
  - **Consensus Formation** - Agreement protocols for collective decisions
  - **Deliberation Support** - Structured discussion of simulation results

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │              Societies + Monte Carlo Integration                │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐  │
  │  │   Agent Pool    │  │   Voting        │  │   Consensus    │  │
  │  │  - Selection    │  │  - Weighted     │  │  - Quorum      │  │
  │  │  - Assignment   │  │  - Democratic   │  │  - Threshold   │  │
  │  └─────────────────┘  └─────────────────┘  └────────────────┘  │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌────────────────┐  │
  │  │   Deliberation  │  │   Decision      │  │   Reporting    │  │
  │  │  - Discussion   │  │  - Outcome      │  │  - Summary     │  │
  │  │  - Arguments    │  │  - Confidence   │  │  - Audit       │  │
  │  └─────────────────┘  └─────────────────┘  └────────────────┘  │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage Examples

  ```elixir
  alias PrismaticCore.MonteCarlo.SocietiesIntegration

  # Run society-based simulation with consensus
  {:ok, result} = SocietiesIntegration.society_simulate(
    %{simulation_fn: &investment_simulation/2, params: %{amount: 1_000_000}},
    "investment-committee",
    voting: :weighted,
    quorum: 0.6,
    decision_threshold: 1.08  # Expected return threshold
  )

  # Access consensus decision
  result.decision            # :approve or :reject
  result.confidence          # 0.85
  result.votes               # %{approve: 4, reject: 1}
  result.deliberation_notes  # Agent reasoning
  ```

  ## AIAD Integration

  Fully compatible with AIAD agent coordination:
  - Works with Society agent definitions
  - PubSub broadcasts for deliberation events
  - Blackboard storage for voting records
  """

  require Logger

  alias PrismaticCore.MonteCarlo

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Society simulation specification"
  @type simulation_spec :: %{
          simulation_fn: (non_neg_integer(), map() -> number()),
          params: map(),
          iterations: non_neg_integer()
        }

  @typedoc "Agent vote"
  @type agent_vote :: %{
          agent_id: String.t(),
          vote: :approve | :reject | :abstain,
          confidence: float(),
          reasoning: String.t(),
          simulation_result: MonteCarlo.simulation_result()
        }

  @typedoc "Society simulation result"
  @type society_result :: %{
          decision: :approve | :reject | :no_consensus,
          confidence: float(),
          votes: %{approve: non_neg_integer(), reject: non_neg_integer(), abstain: non_neg_integer()},
          quorum_met: boolean(),
          threshold_met: boolean(),
          agent_votes: [agent_vote()],
          aggregated_statistics: MonteCarlo.statistics(),
          deliberation_notes: [String.t()],
          execution_time_ms: non_neg_integer()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_voting :weighted
  @default_quorum 0.6
  @default_iterations 5000
  @default_agents 5

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Runs a society-based Monte Carlo simulation with consensus voting.

  ## Parameters

  - `simulation_spec` - Specification including simulation function and params
  - `society_id` - Identifier for the society (used for agent selection)
  - `opts` - Options:
    - `:voting` - Voting mechanism (:weighted, :democratic, :unanimous)
    - `:quorum` - Required participation ratio (default: 0.6)
    - `:decision_threshold` - Threshold for approval decision
    - `:agents` - Number of agents or list of agent IDs
    - `:iterations` - Iterations per agent (default: 5000)

  ## Returns

  - `{:ok, society_result}` - Simulation and voting completed
  - `{:error, reason}` - Process failed
  """
  @spec society_simulate(simulation_spec(), String.t(), keyword()) ::
          {:ok, society_result()} | {:error, term()}
  def society_simulate(simulation_spec, society_id, opts \\ []) do
    voting_mechanism = Keyword.get(opts, :voting, @default_voting)
    quorum = Keyword.get(opts, :quorum, @default_quorum)
    decision_threshold = Keyword.get(opts, :decision_threshold)
    iterations = Keyword.get(opts, :iterations, @default_iterations)

    agents = case Keyword.get(opts, :agents, @default_agents) do
      n when is_integer(n) -> generate_agent_ids(society_id, n)
      list when is_list(list) -> list
    end

    start_time = System.monotonic_time(:millisecond)

    simulation_fn = Map.get(simulation_spec, :simulation_fn)
    params = Map.get(simulation_spec, :params, %{})

    if is_nil(simulation_fn) do
      {:error, :simulation_fn_required}
    else
      do_society_simulate(
        simulation_fn,
        params,
        agents,
        iterations,
        decision_threshold,
        voting_mechanism,
        quorum,
        start_time,
        society_id
      )
    end
  end

  defp do_society_simulate(
         simulation_fn,
         params,
         agents,
         iterations,
         decision_threshold,
         voting_mechanism,
         quorum,
         start_time,
         society_id
       ) do
    # Each agent runs simulation and votes
    agent_tasks = for agent_id <- agents do
      Task.async(fn ->
        run_agent_simulation(agent_id, simulation_fn, params, iterations, decision_threshold)
      end)
    end

    # Collect votes
    agent_votes = Task.yield_many(agent_tasks, 60_000)
    |> Enum.map(fn
      {_task, {:ok, vote}} -> vote
      {task, nil} ->
        Task.shutdown(task, :brutal_kill)
        nil
    end)
    |> Enum.reject(&is_nil/1)

    end_time = System.monotonic_time(:millisecond)

    if agent_votes == [] do
      {:error, :no_agents_responded}
    else
      # Compute consensus
      result = compute_consensus(
        agent_votes,
        voting_mechanism,
        quorum,
        decision_threshold,
        length(agents),
        end_time - start_time
      )

      Logger.info("Society #{society_id} simulation complete: #{result.decision}, confidence=#{result.confidence}")

      {:ok, result}
    end
  rescue
    e -> {:error, {:society_simulation_failed, Exception.message(e)}}
  end

  @doc """
  Creates a deliberation session for discussing simulation results.
  """
  @spec create_deliberation(String.t(), [agent_vote()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Creates deliberation given society id and given agent votes.

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.create_deliberation("id_1", arg_1, arg_1)
    {:ok, struct}

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.create_deliberation("id_2", arg_2, arg_2)
    {:ok, struct}

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.create_deliberation("id_3", arg_3, arg_3)
    {:ok, struct}
  """
  def create_deliberation(society_id, agent_votes, opts \\ []) do
    deliberation = %{
      id: generate_deliberation_id(),
      society_id: society_id,
      agent_votes: agent_votes,
      status: :open,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      discussion_points: extract_discussion_points(agent_votes),
      options: opts
    }

    # Broadcast deliberation event
    broadcast_event(:deliberation_created, deliberation)

    {:ok, deliberation}
  end

  @doc """
  Adds a discussion point to an ongoing deliberation.
  """
  @spec add_discussion_point(map(), String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Adds discussion point given deliberation and given agent id and given point.

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.add_discussion_point(arg_1, "id_1", arg_1)
    result

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.add_discussion_point(arg_2, "id_2", arg_2)
    result

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.add_discussion_point(arg_3, "id_3", arg_3)
    result
  """
  def add_discussion_point(deliberation, agent_id, point) do
    discussion_point = %{
      agent_id: agent_id,
      point: point,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated = %{deliberation |
      discussion_points: deliberation.discussion_points ++ [discussion_point]
    }

    {:ok, updated}
  end

  @doc """
  Finalizes a deliberation and produces a summary.
  """
  @spec finalize_deliberation(map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes finalize deliberation.

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.finalize_deliberation(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.finalize_deliberation(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.finalize_deliberation(arg_3)
    result
  """
  def finalize_deliberation(deliberation) do
    summary = %{
      total_votes: length(deliberation.agent_votes),
      approval_rate: compute_approval_rate(deliberation.agent_votes),
      key_arguments: summarize_arguments(deliberation),
      final_recommendation: determine_recommendation(deliberation),
      finalized_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated = %{deliberation |
      status: :finalized,
      summary: summary
    }

    broadcast_event(:deliberation_finalized, updated)

    {:ok, updated}
  end

  @doc """
  Gets society configuration for Monte Carlo simulations.
  """
  @spec get_society_config(String.t()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets society config given society id.

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.get_society_config("id_1")
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.get_society_config("id_2")
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.SocietiesIntegration.get_society_config("id_3")
    {:ok, result}
  """
  def get_society_config(society_id) do
    # Default configurations for common society types
    configs = %{
      "investment-committee" => %{
        default_quorum: 0.7,
        default_voting: :weighted,
        agent_weights: %{
          "risk-analyst" => 1.5,
          "portfolio-manager" => 1.3,
          "compliance-officer" => 1.0
        },
        decision_criteria: :threshold
      },
      "risk-assessment-board" => %{
        default_quorum: 0.8,
        default_voting: :unanimous,
        decision_criteria: :consensus
      },
      "osint-analysis-team" => %{
        default_quorum: 0.6,
        default_voting: :democratic,
        decision_criteria: :majority
      }
    }

    case Map.get(configs, society_id) do
      nil -> {:error, :not_found}
      config -> {:ok, config}
    end
  end

  # ===========================================================================
  # Private - Agent Simulation
  # ===========================================================================

  defp run_agent_simulation(agent_id, simulation_fn, params, iterations, decision_threshold) do
    # Run Monte Carlo simulation
    {:ok, mc_result} = MonteCarlo.simulate(
      simulation_fn,
      params,
      iterations: iterations,
      seed: :rand.uniform(1_000_000_000)
    )

    # Agent decides based on simulation results
    {vote, confidence, reasoning} = agent_decide(mc_result, decision_threshold, agent_id)

    %{
      agent_id: agent_id,
      vote: vote,
      confidence: confidence,
      reasoning: reasoning,
      simulation_result: mc_result
    }
  end

  defp agent_decide(mc_result, nil, agent_id) do
    # No threshold - vote based on risk assessment
    _var_95 = MonteCarlo.value_at_risk(mc_result.samples, 0.95)
    cvar_95 = MonteCarlo.expected_shortfall(mc_result.samples, 0.95)

    risk_ratio = abs(cvar_95) / max(mc_result.statistics.mean, 0.0001)

    cond do
      risk_ratio > 0.5 ->
        {:reject, 0.8, "Agent #{agent_id}: High risk-to-return ratio (#{Float.round(risk_ratio, 2)})"}
      risk_ratio > 0.3 ->
        {:abstain, 0.5, "Agent #{agent_id}: Moderate risk, uncertain decision"}
      true ->
        {:approve, 0.7, "Agent #{agent_id}: Acceptable risk profile"}
    end
  end

  defp agent_decide(mc_result, threshold, agent_id) when is_number(threshold) do
    mean = mc_result.statistics.mean
    ci_lower = elem(mc_result.statistics.confidence_interval_95, 0)

    cond do
      ci_lower >= threshold ->
        {:approve, 0.9, "Agent #{agent_id}: 95% CI lower bound (#{Float.round(ci_lower, 4)}) exceeds threshold"}
      mean >= threshold ->
        {:approve, 0.7, "Agent #{agent_id}: Mean (#{Float.round(mean, 4)}) exceeds threshold, but with uncertainty"}
      mean >= threshold * 0.95 ->
        {:abstain, 0.5, "Agent #{agent_id}: Close to threshold, uncertain"}
      true ->
        {:reject, 0.8, "Agent #{agent_id}: Mean (#{Float.round(mean, 4)}) below threshold"}
    end
  end

  # ===========================================================================
  # Private - Consensus Computation
  # ===========================================================================

  defp compute_consensus(agent_votes, voting_mechanism, quorum, decision_threshold, total_agents, execution_time) do
    # Count votes
    vote_counts = Enum.reduce(agent_votes, %{approve: 0, reject: 0, abstain: 0}, fn vote, acc ->
      Map.update!(acc, vote.vote, &(&1 + 1))
    end)

    # Check quorum
    participation = length(agent_votes) / total_agents
    quorum_met = participation >= quorum

    # Compute decision based on voting mechanism
    {decision, confidence} = case voting_mechanism do
      :weighted -> weighted_decision(agent_votes, vote_counts)
      :democratic -> democratic_decision(vote_counts)
      :unanimous -> unanimous_decision(vote_counts)
    end

    # Check threshold if applicable
    threshold_met = case decision_threshold do
      nil -> true
      _ ->
        avg_mean = Enum.map(agent_votes, & &1.simulation_result.statistics.mean)
                   |> Enum.sum()
                   |> Kernel./(max(length(agent_votes), 1))
        avg_mean >= decision_threshold
    end

    # Aggregate statistics from all agents
    all_samples = Enum.flat_map(agent_votes, & &1.simulation_result.samples)
    aggregated_stats = MonteCarlo.compute_statistics(all_samples)

    # Generate deliberation notes
    deliberation_notes = Enum.map(agent_votes, & &1.reasoning)

    # Final decision considers quorum and threshold
    final_decision = cond do
      not quorum_met -> :no_consensus
      not threshold_met and decision == :approve -> :reject
      true -> decision
    end

    %{
      decision: final_decision,
      confidence: Float.round(confidence, 4),
      votes: vote_counts,
      quorum_met: quorum_met,
      threshold_met: threshold_met,
      agent_votes: agent_votes,
      aggregated_statistics: aggregated_stats,
      deliberation_notes: deliberation_notes,
      execution_time_ms: execution_time
    }
  end

  defp weighted_decision(agent_votes, _vote_counts) do
    # Weight votes by agent confidence
    weighted_approve = agent_votes
    |> Enum.filter(& &1.vote == :approve)
    |> Enum.map(& &1.confidence)
    |> Enum.sum()

    weighted_reject = agent_votes
    |> Enum.filter(& &1.vote == :reject)
    |> Enum.map(& &1.confidence)
    |> Enum.sum()

    total_weight = weighted_approve + weighted_reject

    if total_weight == 0 do
      {:no_consensus, 0.5}
    else
      if weighted_approve > weighted_reject do
        {:approve, weighted_approve / total_weight}
      else
        {:reject, weighted_reject / total_weight}
      end
    end
  end

  defp democratic_decision(vote_counts) do
    total_decisive = vote_counts.approve + vote_counts.reject

    if total_decisive == 0 do
      {:no_consensus, 0.5}
    else
      if vote_counts.approve > vote_counts.reject do
        {:approve, vote_counts.approve / total_decisive}
      else
        {:reject, vote_counts.reject / total_decisive}
      end
    end
  end

  defp unanimous_decision(vote_counts) do
    cond do
      vote_counts.reject > 0 -> {:reject, 1.0}
      vote_counts.approve > 0 and vote_counts.abstain == 0 -> {:approve, 1.0}
      true -> {:no_consensus, 0.0}
    end
  end

  # ===========================================================================
  # Private - Deliberation Support
  # ===========================================================================

  defp generate_agent_ids(society_id, count) do
    for i <- 1..count, do: "#{society_id}_agent_#{i}"
  end

  defp generate_deliberation_id do
    "deliberation_#{:rand.uniform(1_000_000_000)}_#{System.system_time(:millisecond)}"
  end

  defp extract_discussion_points(agent_votes) do
    agent_votes
    |> Enum.map(fn vote ->
      %{
        agent_id: vote.agent_id,
        point: vote.reasoning,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp compute_approval_rate(agent_votes) do
    approvals = Enum.count(agent_votes, & &1.vote == :approve)
    total = length(agent_votes)
    if total > 0, do: approvals / total, else: 0
  end

  defp summarize_arguments(deliberation) do
    deliberation.discussion_points
    |> Enum.take(5)
    |> Enum.map(& &1.point)
  end

  defp determine_recommendation(deliberation) do
    approval_rate = compute_approval_rate(deliberation.agent_votes)
    cond do
      approval_rate >= 0.7 -> :strong_approve
      approval_rate >= 0.5 -> :approve
      approval_rate >= 0.3 -> :further_review
      true -> :reject
    end
  end

  defp broadcast_event(event_type, data) do
    if Code.ensure_loaded?(Phoenix.PubSub) do
      topic = "societies:monte_carlo"
      message = %{event: event_type, data: data, timestamp: DateTime.utc_now()}

      case Process.whereis(Prismatic.PubSub) do
        nil -> :ok
        _pid -> Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)
      end
    end
  rescue
    _ -> :ok
  end

end
