defmodule PrismaticCrisis.BadgeSystem do
  @moduledoc """
  Achievement and badge system for crisis simulation training.

  Manages user badge awards using an ETS-backed store (`:crisis_badges`).
  Badges are earned by meeting specific criteria during crisis simulations,
  such as completing scenarios, achieving high scores, or exhibiting
  particular decision patterns.

  ## Badge Types

    - `:first_responder` - Complete any scenario
    - `:crisis_veteran` - Complete 5 scenarios
    - `:perfect_score` - Achieve score >= 95
    - `:speed_demon` - Complete a scenario in under 30 seconds
    - `:risk_taker` - Choose all high risk options in a scenario
    - `:cautious_commander` - Choose all low risk options in a scenario
    - `:multi_domain` - Complete scenarios in 3+ different types
  """

  @ets_table :crisis_badges

  @badge_definitions %{
    first_responder: %{
      name: "First Responder",
      description: "Complete your first crisis scenario",
      icon: "badge-check",
      points: 100
    },
    crisis_veteran: %{
      name: "Crisis Veteran",
      description: "Complete 5 crisis simulations",
      icon: "shield-check",
      points: 500
    },
    perfect_score: %{
      name: "Perfect Score",
      description: "Achieve a score of 95 or higher",
      icon: "star",
      points: 750
    },
    speed_demon: %{
      name: "Speed Demon",
      description: "Complete a simulation in under 30 seconds",
      icon: "lightning-bolt",
      points: 300
    },
    risk_taker: %{
      name: "Risk Taker",
      description: "Choose all high risk options in a scenario",
      icon: "fire",
      points: 400
    },
    cautious_commander: %{
      name: "Cautious Commander",
      description: "Choose all low risk options in a scenario",
      icon: "shield-exclamation",
      points: 400
    },
    multi_domain: %{
      name: "Multi-Domain Specialist",
      description: "Complete scenarios in 3 or more different types",
      icon: "globe-alt",
      points: 600
    }
  }

  @doc """
  Returns all badges earned by a user.

  Reads from the `:crisis_badges` ETS table. Returns an empty list if the
  user has no badges or the table has not been initialized yet.

  ## Parameters
    - `user_id` - Term identifying the user

  ## Returns
    - List of badge maps, each containing `:id`, `:name`, `:description`,
      `:icon`, `:points`, and `:earned_at`
  """
  @spec get_user_badges(term()) :: [map()]
  def get_user_badges(user_id) do
    ensure_ets_table()

    case :ets.lookup(@ets_table, user_id) do
      [] -> []
      [{^user_id, badges}] -> badges
    end
  end

  @doc """
  Evaluates achievement criteria against a completed scenario and awards
  any newly earned badges.

  Checks all badge criteria using the scenario type, score, and decision
  list. Only returns badges that the user has not previously earned.
  Newly earned badges are persisted to ETS immediately.

  ## Parameters
    - `user_id` - Term identifying the user
    - `scenario_type` - Atom of the completed scenario type
    - `score` - Numeric performance score (0-100)
    - `decisions` - List of decision maps from the simulation

  ## Returns
    - List of newly earned badge maps (empty if no new badges earned)
  """
  @spec check_achievements(term(), atom(), number(), list()) :: [map()]
  def check_achievements(user_id, scenario_type, score, decisions) do
    ensure_ets_table()

    existing_badges = get_user_badges(user_id)
    existing_ids = MapSet.new(existing_badges, & &1.id)
    progress = PrismaticCrisis.ProgressTracker.get_user_progress(user_id)

    candidates = evaluate_criteria(progress, scenario_type, score, decisions)

    newly_earned =
      candidates
      |> Enum.reject(fn badge_id -> MapSet.member?(existing_ids, badge_id) end)
      |> Enum.map(fn badge_id -> build_badge(badge_id) end)

    if newly_earned != [] do
      updated_badges = existing_badges ++ newly_earned
      :ets.insert(@ets_table, {user_id, updated_badges})
    end

    newly_earned
  end

  @doc """
  Awards badges based on cumulative progress milestones without requiring
  a specific scenario completion event.

  Evaluates milestone-based badges (veteran status, multi-domain expertise)
  from the progress map. Only awards badges not already earned.

  ## Parameters
    - `user_id` - Term identifying the user
    - `progress` - Progress map from `ProgressTracker.get_user_progress/1`

  ## Returns
    - List of newly awarded badge maps
  """
  @spec auto_award(term(), map()) :: [map()]
  def auto_award(user_id, progress) do
    ensure_ets_table()

    existing_badges = get_user_badges(user_id)
    existing_ids = MapSet.new(existing_badges, & &1.id)

    candidates = evaluate_milestone_criteria(progress)

    newly_earned =
      candidates
      |> Enum.reject(fn badge_id -> MapSet.member?(existing_ids, badge_id) end)
      |> Enum.map(fn badge_id -> build_badge(badge_id) end)

    if newly_earned != [] do
      updated_badges = existing_badges ++ newly_earned
      :ets.insert(@ets_table, {user_id, updated_badges})
    end

    newly_earned
  end

  # -- Private Functions --

  @spec evaluate_criteria(map(), atom(), number(), list()) :: [atom()]
  defp evaluate_criteria(progress, scenario_type, score, decisions) do
    completed = Map.get(progress, :completed_scenarios, 0)

    criteria = []

    # :first_responder - the current completion makes it at least 1
    criteria = if completed >= 1, do: [:first_responder | criteria], else: criteria

    # :crisis_veteran - completed 5+ scenarios total
    criteria = if completed >= 5, do: [:crisis_veteran | criteria], else: criteria

    # :perfect_score - score >= 95
    criteria = if score >= 95, do: [:perfect_score | criteria], else: criteria

    # :speed_demon - completed in under 30 seconds (check decision timestamps)
    criteria =
      if speed_demon_eligible?(decisions),
        do: [:speed_demon | criteria],
        else: criteria

    # :risk_taker - all decisions were high risk
    criteria =
      if decisions != [] and Enum.all?(decisions, &(Map.get(&1, :risk_level) == :high)),
        do: [:risk_taker | criteria],
        else: criteria

    # :cautious_commander - all decisions were low risk
    criteria =
      if decisions != [] and Enum.all?(decisions, &(Map.get(&1, :risk_level) == :low)),
        do: [:cautious_commander | criteria],
        else: criteria

    # :multi_domain - completed scenarios in 3+ distinct types
    scenario_scores = Map.get(progress, :scenario_scores, %{})
    types_with_current = Map.put(scenario_scores, scenario_type, score)

    criteria =
      if map_size(types_with_current) >= 3,
        do: [:multi_domain | criteria],
        else: criteria

    criteria
  end

  @spec evaluate_milestone_criteria(map()) :: [atom()]
  defp evaluate_milestone_criteria(progress) do
    completed = Map.get(progress, :completed_scenarios, 0)
    scenario_scores = Map.get(progress, :scenario_scores, %{})

    criteria = []

    criteria = if completed >= 1, do: [:first_responder | criteria], else: criteria
    criteria = if completed >= 5, do: [:crisis_veteran | criteria], else: criteria
    criteria = if map_size(scenario_scores) >= 3, do: [:multi_domain | criteria], else: criteria

    # Check if any stored best score qualifies for perfect_score
    criteria =
      if scenario_scores |> Map.values() |> Enum.any?(&(&1 >= 95)),
        do: [:perfect_score | criteria],
        else: criteria

    criteria
  end

  @spec speed_demon_eligible?(list()) :: boolean()
  defp speed_demon_eligible?([]), do: false
  defp speed_demon_eligible?([_single]), do: false

  defp speed_demon_eligible?(decisions) do
    timestamps =
      decisions
      |> Enum.map(&Map.get(&1, :timestamp))
      |> Enum.reject(&is_nil/1)

    case {List.first(timestamps), List.last(timestamps)} do
      {nil, _} -> false
      {_, nil} -> false
      {first_ts, last_ts} -> abs(DateTime.diff(last_ts, first_ts)) < 30
    end
  end

  @spec build_badge(atom()) :: map()
  defp build_badge(badge_id) do
    definition = Map.fetch!(@badge_definitions, badge_id)

    %{
      id: badge_id,
      name: definition.name,
      description: definition.description,
      icon: definition.icon,
      points: definition.points,
      earned_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec ensure_ets_table() :: :ok
  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        try do
          :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])
        rescue
          ArgumentError -> :ok
        end

      _ref ->
        :ok
    end
  end
end

defmodule PrismaticCrisis.ProgressTracker do
  @moduledoc """
  User progress tracking for crisis simulation training.

  Maintains per-user cumulative statistics in an ETS table (`:crisis_progress`),
  keyed by user_id. Tracks total points, completion counts, per-scenario-type
  best scores, attempt counts, and last activity timestamps.

  ## Data Structure

      %{
        total_points: non_neg_integer(),
        completed_scenarios: non_neg_integer(),
        scenario_scores: %{atom() => number()},
        scenario_attempts: %{atom() => non_neg_integer()},
        last_activity: DateTime.t() | nil
      }

  The `:scenario_scores` map retains the highest score achieved per scenario type.
  The `:scenario_attempts` map counts total attempts per scenario type.
  """

  @ets_table :crisis_progress

  @doc """
  Returns the accumulated progress data for a user.

  If the user has no prior data, returns a default progress map with
  zeroed counters and nil `:last_activity`.

  ## Parameters
    - `user_id` - Term identifying the user

  ## Returns
    - Progress map with keys `:total_points`, `:completed_scenarios`,
      `:scenario_scores`, `:scenario_attempts`, `:last_activity`
  """
  @spec get_user_progress(term()) :: map()
  def get_user_progress(user_id) do
    ensure_ets_table()

    case :ets.lookup(@ets_table, user_id) do
      [] -> default_progress()
      [{^user_id, progress}] -> progress
    end
  end

  @doc """
  Records a scenario completion and updates the user's cumulative progress.

  Updates the following:
    - `:total_points` - Increased by the rounded score
    - `:completed_scenarios` - Incremented by 1
    - `:scenario_scores` - Stores the best (highest) score per scenario type
    - `:scenario_attempts` - Incremented by 1 for the given scenario type
    - `:last_activity` - Set to current UTC time

  ## Parameters
    - `user_id` - Term identifying the user
    - `scenario_type` - Atom of the completed scenario type
    - `score` - Numeric performance score (0-100)

  ## Returns
    - `:ok`
  """
  @spec record_completion(term(), atom(), number()) :: :ok
  def record_completion(user_id, scenario_type, score) do
    ensure_ets_table()

    current = get_user_progress(user_id)

    existing_best = Map.get(current.scenario_scores, scenario_type, 0)
    new_best = max(existing_best, score)

    existing_attempts = Map.get(current.scenario_attempts, scenario_type, 0)

    updated = %{
      total_points: current.total_points + round(score),
      completed_scenarios: current.completed_scenarios + 1,
      scenario_scores: Map.put(current.scenario_scores, scenario_type, new_best),
      scenario_attempts: Map.put(current.scenario_attempts, scenario_type, existing_attempts + 1),
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    :ets.insert(@ets_table, {user_id, updated})
    :ok
  end

  # -- Private Functions --

  @spec default_progress() :: map()
  defp default_progress do
    %{
      total_points: 0,
      completed_scenarios: 0,
      scenario_scores: %{},
      scenario_attempts: %{},
      last_activity: nil
    }
  end

  @spec ensure_ets_table() :: :ok
  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        try do
          :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])
        rescue
          ArgumentError -> :ok
        end

      _ref ->
        :ok
    end
  end
end
