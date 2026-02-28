defmodule PrismaticAcademy.Badges do
  @moduledoc """
  Badge and certification system for Academy learning achievements.

  Badges are awarded based on exercise completion, case progress,
  and skill demonstration. They provide:

  - Visual achievement indicators in the UI
  - Skill verification for employers/teams
  - Learning path progression gates
  - Gamification engagement mechanics

  ## Badge Tiers

  - `:bronze` - Basic competency demonstrated
  - `:silver` - Intermediate proficiency proven
  - `:gold` - Advanced mastery achieved
  - `:platinum` - Expert-level with perfect or near-perfect scores

  ## Badge Categories

  - `:case_completion` - Awarded for completing Academy cases
  - `:exercise_mastery` - Awarded for perfect exercise scores
  - `:skill_domain` - Awarded for cross-case skill demonstration
  - `:streak` - Awarded for consecutive learning activity
  - `:speed` - Awarded for efficient time-to-completion
  """

  @type badge_tier :: :bronze | :silver | :gold | :platinum
  @type badge_category ::
          :case_completion | :exercise_mastery | :skill_domain | :streak | :speed

  @type badge :: %{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          tier: badge_tier(),
          category: badge_category(),
          icon: String.t(),
          criteria: map(),
          points: non_neg_integer()
        }

  @type user_badge :: %{
          badge_id: String.t(),
          user_id: String.t(),
          earned_at: DateTime.t(),
          context: map()
        }

  @ets_table :prismatic_academy_badges

  @doc """
  List all available badges.

  ## Examples

      iex> badges = PrismaticAcademy.Badges.list_badges()
      iex> length(badges) > 0
      true
  """
  @spec list_badges() :: [badge()]
  def list_badges do
    badge_definitions()
  end

  @doc """
  Get a badge by ID.

  ## Examples

      iex> {:ok, badge} = PrismaticAcademy.Badges.get_badge("osint-analyst-bronze")
      iex> badge.name
      "OSINT Analyst"
  """
  @spec get_badge(String.t()) :: {:ok, badge()} | {:error, :not_found}
  def get_badge(badge_id) when is_binary(badge_id) do
    case Enum.find(badge_definitions(), fn b -> b.id == badge_id end) do
      nil -> {:error, :not_found}
      badge -> {:ok, badge}
    end
  end

  @doc """
  Award a badge to a user.

  Stores the award in ETS and emits telemetry.
  Idempotent: awarding an already-earned badge is a no-op.

  ## Examples

      iex> {:ok, award} = PrismaticAcademy.Badges.award_badge("user-1", "osint-analyst-bronze", %{case: "osint"})
      iex> award.badge_id
      "osint-analyst-bronze"
  """
  @spec award_badge(String.t(), String.t(), map()) ::
          {:ok, user_badge()} | {:error, atom()}
  def award_badge(user_id, badge_id, context \\ %{})
      when is_binary(user_id) and is_binary(badge_id) do
    ensure_ets_table()

    case get_badge(badge_id) do
      {:error, :not_found} ->
        {:error, :badge_not_found}

      {:ok, _badge} ->
        key = {user_id, badge_id}

        case :ets.lookup(@ets_table, key) do
          [{^key, existing}] ->
            {:ok, existing}

          [] ->
            award = %{
              badge_id: badge_id,
              user_id: user_id,
              earned_at: DateTime.utc_now(),
              context: context
            }

            :ets.insert(@ets_table, {key, award})

            :telemetry.execute(
              [:prismatic_academy, :badge, :awarded],
              %{count: 1},
              %{user_id: user_id, badge_id: badge_id}
            )

            {:ok, award}
        end
    end
  end

  @doc """
  List all badges earned by a user.

  ## Examples

      iex> badges = PrismaticAcademy.Badges.user_badges("user-1")
      iex> is_list(badges)
      true
  """
  @spec user_badges(String.t()) :: [user_badge()]
  def user_badges(user_id) when is_binary(user_id) do
    ensure_ets_table()

    :ets.tab2list(@ets_table)
    |> Enum.filter(fn {{uid, _bid}, _award} -> uid == user_id end)
    |> Enum.map(fn {_key, award} -> award end)
    |> Enum.sort_by(& &1.earned_at, {:desc, DateTime})
  end

  @doc """
  Check which badges a user qualifies for based on their progress.

  Returns badges they have earned but not yet been awarded.

  ## Parameters

  - `user_id` - User identifier
  - `progress` - Map with completed cases, exercises, scores

  ## Examples

      iex> progress = %{
      ...>   completed_cases: ["osint-signal-synthesis"],
      ...>   exercise_scores: %{"osint-ex-1-whois" => 15},
      ...>   total_points: 100
      ...> }
      iex> eligible = PrismaticAcademy.Badges.check_eligibility("user-1", progress)
      iex> is_list(eligible)
      true
  """
  @spec check_eligibility(String.t(), map()) :: [badge()]
  def check_eligibility(user_id, progress) when is_binary(user_id) and is_map(progress) do
    earned_ids =
      user_badges(user_id)
      |> Enum.map(& &1.badge_id)
      |> MapSet.new()

    badge_definitions()
    |> Enum.filter(fn badge ->
      badge.id not in earned_ids and meets_criteria?(badge.criteria, progress)
    end)
  end

  @doc """
  Auto-award all eligible badges for a user.

  Checks eligibility and awards any newly qualified badges.
  Returns the list of newly awarded badges.

  ## Examples

      iex> progress = %{completed_cases: [], exercise_scores: %{}, total_points: 0}
      iex> awarded = PrismaticAcademy.Badges.auto_award("user-1", progress)
      iex> is_list(awarded)
      true
  """
  @spec auto_award(String.t(), map()) :: [user_badge()]
  def auto_award(user_id, progress) when is_binary(user_id) and is_map(progress) do
    eligible = check_eligibility(user_id, progress)

    Enum.map(eligible, fn badge ->
      {:ok, award} = award_badge(user_id, badge.id, %{auto_awarded: true})
      award
    end)
  end

  # -- Private --

  defp meets_criteria?(criteria, progress) do
    Enum.all?(Map.to_list(criteria), fn {key, value} ->
      check_criterion(key, value, progress)
    end)
  end

  defp check_criterion(:completed_case, case_slug, progress) do
    completed = Map.get(progress, :completed_cases, [])
    case_slug in completed
  end

  defp check_criterion(:min_total_points, min_points, progress) do
    total = Map.get(progress, :total_points, 0)
    total >= min_points
  end

  defp check_criterion(:completed_cases_count, min_count, progress) do
    completed = Map.get(progress, :completed_cases, [])
    length(completed) >= min_count
  end

  defp check_criterion(:exercise_perfect_score, exercise_id, progress) do
    scores = Map.get(progress, :exercise_scores, %{})
    Map.get(scores, exercise_id, 0) > 0
  end

  defp check_criterion(:min_exercises_completed, min_count, progress) do
    scores = Map.get(progress, :exercise_scores, %{})
    completed = Enum.count(scores, fn {_id, score} -> score > 0 end)
    completed >= min_count
  end

  defp check_criterion(_key, _value, _progress), do: false

  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:named_table, :set, :public, read_concurrency: true])

      _ref ->
        :ok
    end
  end

  defp badge_definitions do
    [
      # -- Case Completion Badges --
      %{
        id: "osint-analyst-bronze",
        name: "OSINT Analyst",
        description: "Completed the OSINT Signal Synthesis case study.",
        tier: :bronze,
        category: :case_completion,
        icon: "magnifying-glass",
        criteria: %{completed_case: "osint-signal-synthesis"},
        points: 50
      },
      %{
        id: "security-assessor-bronze",
        name: "Security Assessor",
        description: "Completed the Security Assessment with Partial Data case.",
        tier: :bronze,
        category: :case_completion,
        icon: "shield-check",
        criteria: %{completed_case: "security-assessment-partial-data"},
        points: 50
      },
      %{
        id: "engineering-strategist-bronze",
        name: "Engineering Strategist",
        description: "Completed the Quality vs Velocity Trade-offs case.",
        tier: :bronze,
        category: :case_completion,
        icon: "scale",
        criteria: %{completed_case: "quality-velocity-tradeoffs"},
        points: 50
      },

      # -- Skill Domain Badges --
      %{
        id: "multi-domain-analyst-silver",
        name: "Multi-Domain Analyst",
        description: "Completed cases across 2 different domains.",
        tier: :silver,
        category: :skill_domain,
        icon: "academic-cap",
        criteria: %{completed_cases_count: 2},
        points: 100
      },
      %{
        id: "platform-master-gold",
        name: "Platform Master",
        description: "Completed all 3 Academy cases.",
        tier: :gold,
        category: :skill_domain,
        icon: "trophy",
        criteria: %{completed_cases_count: 3},
        points: 200
      },

      # -- Exercise Mastery Badges --
      %{
        id: "first-exercise-bronze",
        name: "First Steps",
        description: "Successfully completed your first exercise.",
        tier: :bronze,
        category: :exercise_mastery,
        icon: "check-circle",
        criteria: %{min_exercises_completed: 1},
        points: 25
      },
      %{
        id: "exercise-veteran-silver",
        name: "Exercise Veteran",
        description: "Completed 5 or more exercises.",
        tier: :silver,
        category: :exercise_mastery,
        icon: "star",
        criteria: %{min_exercises_completed: 5},
        points: 75
      },
      %{
        id: "exercise-master-gold",
        name: "Exercise Master",
        description: "Completed all exercises across all cases.",
        tier: :gold,
        category: :exercise_mastery,
        icon: "sparkles",
        criteria: %{min_exercises_completed: 9},
        points: 150
      },

      # -- Points-Based Badges --
      %{
        id: "centurion-silver",
        name: "Centurion",
        description: "Earned 100 or more total exercise points.",
        tier: :silver,
        category: :exercise_mastery,
        icon: "bolt",
        criteria: %{min_total_points: 100},
        points: 50
      },
      %{
        id: "high-achiever-gold",
        name: "High Achiever",
        description: "Earned 200 or more total exercise points.",
        tier: :gold,
        category: :exercise_mastery,
        icon: "fire",
        criteria: %{min_total_points: 200},
        points: 100
      }
    ]
  end
end
