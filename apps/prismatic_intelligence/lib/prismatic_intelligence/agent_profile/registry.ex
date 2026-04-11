defmodule PrismaticIntelligence.AgentProfile.Registry do
  @moduledoc """
  ETS-backed registry of agent performance profiles.

  Tracks each agent's decision history, accuracy metrics, confidence
  calibration, and specialization scores. This data drives the feedback
  loop's adaptation decisions.

  ## Agent Profile Structure

  Each agent profile contains:
  - `agent_id` - Unique agent identifier
  - `decision_count` - Total decisions this agent participated in
  - `pass_count` - Decisions that passed evaluation
  - `fail_count` - Decisions that failed evaluation
  - `accuracy` - Rolling accuracy (pass_count / decision_count)
  - `avg_confidence` - Average confidence across decisions
  - `confidence_calibration` - How well-calibrated the agent's confidence is
  - `specialization_scores` - Per-domain performance scores
  - `strategy_performance` - Per-strategy accuracy
  - `feedback_history` - Recent feedback items (bounded)
  - `updated_at` - Last update timestamp

  ## Examples

      alias PrismaticIntelligence.AgentProfile.Registry

      # Get agent profile
      {:ok, profile} = Registry.get_profile("osint-agent-1")
      profile.accuracy  # => 0.85

      # Update with feedback
      :ok = Registry.apply_feedback(feedback)

      # Get best agents for a domain
      top = Registry.top_agents_for(:osint, limit: 5)

  """

  use GenServer

  alias PrismaticIntelligence.Types.Feedback

  require Logger

  @ets_table :intelligence_agent_profiles
  @max_feedback_history 100

  # Client API

  @doc """
  Starts the Agent Profile Registry.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the profile for an agent. Creates a default profile if none exists.

  ## Examples

      {:ok, profile} = Registry.get_profile("agent-osint-1")
      profile.accuracy  # => 0.0 (new agent)

  """
  @spec get_profile(String.t()) :: {:ok, map()}
  def get_profile(agent_id) when is_binary(agent_id) do
    case :ets.lookup(@ets_table, agent_id) do
      [{^agent_id, profile}] -> {:ok, profile}
      [] -> {:ok, create_default_profile(agent_id)}
    end
  end

  @doc """
  Applies a feedback item to the agent's profile, updating accuracy,
  confidence calibration, and strategy performance.

  ## Examples

      :ok = Registry.apply_feedback(feedback)

  """
  @spec apply_feedback(Feedback.t()) :: :ok
  def apply_feedback(%Feedback{} = feedback) do
    GenServer.call(__MODULE__, {:apply_feedback, feedback}, 15_000)
  end

  @doc """
  Records a decision participation for an agent.

  ## Arguments

  - `agent_id` - The agent that participated
  - `strategy` - The strategy used
  - `confidence` - The decision's confidence
  - `domain` - The decision domain (optional)

  """
  @spec record_participation(String.t(), atom(), float(), atom() | nil) :: :ok
  def record_participation(agent_id, strategy, confidence, domain \\ nil) do
    GenServer.call(__MODULE__, {:record_participation, agent_id, strategy, confidence, domain}, 15_000)
  end

  @doc """
  Returns the top agents for a given domain, sorted by accuracy.

  ## Examples

      top = Registry.top_agents_for(:osint, limit: 5)
      # => [%{agent_id: "agent-1", accuracy: 0.92}, ...]

  """
  @spec top_agents_for(atom(), keyword()) :: [map()]
  def top_agents_for(domain, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)

    @ets_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, profile} -> profile end)
    |> Enum.filter(fn profile ->
      Map.get(profile.specialization_scores, domain, 0.0) > 0.0
    end)
    |> Enum.sort_by(&(&1.accuracy * Map.get(&1.specialization_scores, domain, 0.0)), :desc)
    |> Enum.take(limit)
  end

  @doc """
  Returns all agent profiles.
  """
  @spec all_profiles() :: [map()]
  def all_profiles do
    @ets_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, profile} -> profile end)
    |> Enum.sort_by(& &1.decision_count, :desc)
  end

  @doc """
  Returns the confidence calibration error for an agent.

  A well-calibrated agent has a calibration error near 0.0.
  Positive values mean overconfident, negative means underconfident.
  """
  @spec calibration_error(String.t()) :: float()
  def calibration_error(agent_id) do
    case get_profile(agent_id) do
      {:ok, profile} -> profile.confidence_calibration
      _ -> 0.0
    end
  end

  # Server Callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table = :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    Logger.info("[Intelligence.AgentProfile.Registry] Started")

    :telemetry.execute(
      [:prismatic_intelligence, :agent_profile, :started],
      %{},
      %{module: __MODULE__}
    )

    {:ok, %{table: table}}
  end

  @impl true
  def handle_call({:apply_feedback, feedback}, _from, state) do
    agent_id = feedback.agent_id
    {:ok, profile} = get_profile(agent_id)

    updated = apply_feedback_to_profile(profile, feedback)
    :ets.insert(@ets_table, {agent_id, updated})

    :telemetry.execute(
      [:prismatic_intelligence, :agent_profile, :feedback_applied],
      %{adjustment: feedback.adjustment, accuracy: updated.accuracy},
      %{agent_id: agent_id, failure_class: feedback.failure_class}
    )

    Logger.debug(
      "[Intelligence.AgentProfile] Updated #{agent_id}: " <>
        "accuracy=#{Float.round(updated.accuracy, 3)}, " <>
        "calibration=#{Float.round(updated.confidence_calibration, 3)}"
    )

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:record_participation, agent_id, strategy, confidence, domain}, _from, state) do
    {:ok, profile} = get_profile(agent_id)

    updated = %{
      profile
      | decision_count: profile.decision_count + 1,
        avg_confidence:
          update_running_average(
            profile.avg_confidence,
            confidence,
            profile.decision_count + 1
          ),
        strategy_performance:
          Map.update(
            profile.strategy_performance,
            strategy,
            %{count: 1, total_confidence: confidence},
            fn prev -> %{prev | count: prev.count + 1, total_confidence: prev.total_confidence + confidence} end
          ),
        specialization_scores:
          if domain do
            Map.update(profile.specialization_scores, domain, 0.1, &min(1.0, &1 + 0.01))
          else
            profile.specialization_scores
          end,
        updated_at: DateTime.utc_now()
    }

    :ets.insert(@ets_table, {agent_id, updated})
    {:reply, :ok, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[Intelligence.AgentProfile.Registry] Unexpected: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private

  @spec create_default_profile(String.t()) :: map()
  defp create_default_profile(agent_id) do
    %{
      agent_id: agent_id,
      decision_count: 0,
      pass_count: 0,
      fail_count: 0,
      accuracy: 0.0,
      avg_confidence: 0.0,
      confidence_calibration: 0.0,
      specialization_scores: %{},
      strategy_performance: %{},
      feedback_history: [],
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  @spec apply_feedback_to_profile(map(), Feedback.t()) :: map()
  defp apply_feedback_to_profile(profile, feedback) do
    is_pass = feedback.adjustment >= 0.0

    new_pass = profile.pass_count + if is_pass, do: 1, else: 0
    new_fail = profile.fail_count + if is_pass, do: 0, else: 1
    new_total = new_pass + new_fail

    # Update accuracy
    accuracy = if new_total > 0, do: new_pass / new_total, else: 0.0

    # Update confidence calibration
    # calibration = avg_confidence - accuracy
    # Positive = overconfident, negative = underconfident
    calibration = profile.avg_confidence - accuracy

    # Bound feedback history
    history =
      [feedback | profile.feedback_history]
      |> Enum.take(@max_feedback_history)

    %{
      profile
      | pass_count: new_pass,
        fail_count: new_fail,
        accuracy: accuracy,
        confidence_calibration: calibration,
        feedback_history: history,
        updated_at: DateTime.utc_now()
    }
  end

  @spec update_running_average(float(), float(), non_neg_integer()) :: float()
  defp update_running_average(current_avg, new_value, new_count) do
    if new_count <= 1 do
      new_value
    else
      current_avg + (new_value - current_avg) / new_count
    end
  end
end
