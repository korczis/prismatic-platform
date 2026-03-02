defmodule PrismaticCrisis.Crisis do
  @moduledoc """
  Context module for the PrismaticCrisis domain.

  Provides CRUD operations, query functions, and domain logic for all crisis
  simulation tables. This module serves as the primary interface for database
  operations across scenario templates, exercises, decisions, negotiations,
  user progress, badges, and replays.

  ## Architecture

  This context module bridges the ETS-backed runtime engines (ScenarioEngine,
  NegotiationEngine, BadgeSystem, ProgressTracker, ReplaySystem) with persistent
  PostgreSQL storage via Ecto schemas. It enables:

  - Persistent scenario template management (vs hardcoded ScenarioEngine configs)
  - Durable exercise state for resume/review across sessions
  - Auditable decision trails for compliance and analysis
  - Historical progress tracking and leaderboards
  - Badge persistence and cross-session achievement tracking
  - Replay data archival for long-term analysis

  ## Usage

      alias PrismaticCrisis.Crisis

      # List active templates
      templates = Crisis.list_templates(is_active: true, category: "negotiation")

      # Start an exercise
      {:ok, exercise} = Crisis.start_exercise("user-123", template_id)

      # Record a decision
      {:ok, decision} = Crisis.record_decision(exercise, %{
        step_number: 1,
        option_id: "hn_1_calm",
        option_text: "Introduce yourself calmly...",
        risk_level: "low",
        score_impact: 10,
        trust_delta: 15
      })

      # Check progress and badges
      {:ok, progress} = Crisis.get_or_create_progress("user-123")
      badges = Crisis.list_user_badges("user-123")
  """

  import Ecto.Query, warn: false

  alias Prismatic.Repo

  alias PrismaticCrisis.Schemas.{
    ScenarioTemplate,
    Exercise,
    Decision,
    Negotiation,
    UserProgress,
    UserBadge,
    Replay
  }

  require Logger

  # ---------------------------------------------------------------------------
  # Template Operations
  # ---------------------------------------------------------------------------

  @doc """
  Lists scenario templates with optional filters.

  ## Options

  - `:category` - Filter by category string
  - `:difficulty` - Filter by difficulty string
  - `:is_active` - Filter by active status (boolean)
  - `:scenario_type` - Filter by scenario type string

  ## Examples

      Crisis.list_templates()
      Crisis.list_templates(category: "negotiation", is_active: true)
      Crisis.list_templates(difficulty: "advanced")
  """
  @spec list_templates(keyword()) :: [ScenarioTemplate.t()]
  def list_templates(filters \\ []) do
    ScenarioTemplate
    |> apply_template_filters(filters)
    |> order_by([t], asc: t.name)
    |> Repo.all()
  end

  @doc """
  Gets a template by ID. Raises `Ecto.NoResultsError` if not found.
  """
  @spec get_template!(binary()) :: ScenarioTemplate.t()
  def get_template!(id) do
    Repo.get!(ScenarioTemplate, id)
  end

  @doc """
  Gets a template by slug. Returns `nil` if not found.

  ## Examples

      Crisis.get_template_by_slug("hostage-negotiation")
      #=> %ScenarioTemplate{slug: "hostage-negotiation", ...}
  """
  @spec get_template_by_slug(String.t()) :: ScenarioTemplate.t() | nil
  def get_template_by_slug(slug) do
    Repo.get_by(ScenarioTemplate, slug: slug)
  end

  @doc """
  Creates a new scenario template.

  ## Examples

      {:ok, template} = Crisis.create_template(%{
        slug: "custom-hostage",
        name: "Custom Hostage Negotiation",
        category: "negotiation",
        scenario_type: "hostage_negotiation",
        total_steps: 5,
        briefing: "A gunman has taken hostages...",
        steps: %{"1" => %{prompt: "...", options: [...]}}
      })
  """
  @spec create_template(map()) :: {:ok, ScenarioTemplate.t()} | {:error, Ecto.Changeset.t()}
  def create_template(attrs) do
    %ScenarioTemplate{}
    |> ScenarioTemplate.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing scenario template.
  """
  @spec update_template(ScenarioTemplate.t(), map()) ::
          {:ok, ScenarioTemplate.t()} | {:error, Ecto.Changeset.t()}
  def update_template(%ScenarioTemplate{} = template, attrs) do
    template
    |> ScenarioTemplate.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Seeds the database with the 9 default scenario templates from ScenarioEngine.

  Creates templates for: hostage_negotiation, suicide_intervention, active_shooter,
  emergency_response, chemical_incident, natural_disaster, cyber_attack,
  infrastructure_failure, and public_health.

  Uses `Repo.insert/2` with `on_conflict: :nothing` to make the operation
  idempotent -- re-running does not duplicate templates.

  Returns the list of inserted or existing template structs.
  """
  @spec seed_default_templates() :: {:ok, [ScenarioTemplate.t()]}
  def seed_default_templates do
    templates =
      default_template_configs()
      |> Enum.map(fn config ->
        case Repo.get_by(ScenarioTemplate, slug: config.slug) do
          nil ->
            {:ok, template} =
              %ScenarioTemplate{}
              |> ScenarioTemplate.changeset(config)
              |> Repo.insert()

            template

          existing ->
            existing
        end
      end)

    {:ok, templates}
  end

  # ---------------------------------------------------------------------------
  # Exercise Operations
  # ---------------------------------------------------------------------------

  @doc """
  Starts a new exercise for a user.

  Accepts either a template ID (UUID binary) or a scenario type string.
  When a template ID is provided, the exercise is linked to that template.
  When a scenario type string is provided, the exercise is created without
  a template link (for backward compatibility with ETS-based scenarios).

  ## Examples

      # From template
      {:ok, exercise} = Crisis.start_exercise("user-123", template_id)

      # From scenario type
      {:ok, exercise} = Crisis.start_exercise("user-123", "hostage_negotiation")
  """
  @spec start_exercise(String.t(), binary() | String.t()) ::
          {:ok, Exercise.t()} | {:error, Ecto.Changeset.t() | :template_not_found}
  def start_exercise(user_id, template_id_or_type) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    attrs =
      case resolve_template(template_id_or_type) do
        {:template, template} ->
          %{
            user_id: user_id,
            template_id: template.id,
            scenario_type: template.scenario_type,
            status: "active",
            current_step: 1,
            score: 0.0,
            trust_level: 50.0,
            time_elapsed_seconds: 0,
            state_data: %{
              briefing: template.briefing,
              objectives: template.objectives,
              rules: template.rules,
              total_steps: template.total_steps,
              time_limit_seconds: template.time_limit_seconds
            },
            started_at: now
          }

        {:type, scenario_type} ->
          %{
            user_id: user_id,
            scenario_type: scenario_type,
            status: "active",
            current_step: 1,
            score: 0.0,
            trust_level: 50.0,
            time_elapsed_seconds: 0,
            state_data: %{},
            started_at: now
          }

        :not_found ->
          :not_found
      end

    case attrs do
      :not_found ->
        {:error, :template_not_found}

      exercise_attrs ->
        %Exercise{}
        |> Exercise.changeset(exercise_attrs)
        |> Repo.insert()
    end
  end

  @doc """
  Gets an exercise by ID with template and decisions preloaded.
  Raises `Ecto.NoResultsError` if not found.
  """
  @spec get_exercise!(binary()) :: Exercise.t()
  def get_exercise!(id) do
    Exercise
    |> Repo.get!(id)
    |> Repo.preload([:template, :decisions, :replay])
  end

  @doc """
  Updates an exercise's mutable state fields.
  """
  @spec update_exercise(Exercise.t(), map()) ::
          {:ok, Exercise.t()} | {:error, Ecto.Changeset.t()}
  def update_exercise(%Exercise{} = exercise, attrs) do
    exercise
    |> Exercise.update_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Marks an exercise as completed and triggers badge evaluation.

  Sets the status to "completed", records the completion timestamp,
  updates the user's progress, and checks for newly earned badges.

  Returns the updated exercise and any newly earned badges.
  """
  @spec complete_exercise(Exercise.t()) ::
          {:ok, %{exercise: Exercise.t(), badges: [UserBadge.t()]}}
          | {:error, Ecto.Changeset.t()}
  def complete_exercise(%Exercise{} = exercise) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    case update_exercise(exercise, %{status: "completed", completed_at: now}) do
      {:ok, updated_exercise} ->
        {:ok, progress} =
          update_progress(
            exercise.user_id,
            exercise.scenario_type,
            exercise.score
          )

        badges = check_and_award_badges(exercise.user_id, progress)

        {:ok, %{exercise: updated_exercise, badges: badges}}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Lists exercises for a specific user with optional filters.

  ## Options

  - `:status` - Filter by status string
  - `:scenario_type` - Filter by scenario type
  - `:limit` - Maximum number of results (default: 50)

  ## Examples

      Crisis.list_user_exercises("user-123")
      Crisis.list_user_exercises("user-123", status: "completed", limit: 10)
  """
  @spec list_user_exercises(String.t(), keyword()) :: [Exercise.t()]
  def list_user_exercises(user_id, filters \\ []) do
    limit = Keyword.get(filters, :limit, 50)

    Exercise
    |> where([e], e.user_id == ^user_id)
    |> apply_exercise_filters(filters)
    |> order_by([e], desc: e.inserted_at)
    |> limit(^limit)
    |> Repo.all()
    |> Repo.preload(:template)
  end

  @doc """
  Gets an exercise with all associated decisions ordered by step number.
  Raises `Ecto.NoResultsError` if not found.
  """
  @spec get_exercise_with_decisions(binary()) :: Exercise.t()
  def get_exercise_with_decisions(id) do
    decisions_query = from(d in Decision, order_by: [asc: d.step_number])

    Exercise
    |> Repo.get!(id)
    |> Repo.preload(decisions: decisions_query)
    |> Repo.preload([:template, :replay])
  end

  # ---------------------------------------------------------------------------
  # Decision Operations
  # ---------------------------------------------------------------------------

  @doc """
  Records a decision made during an exercise.

  Automatically sets `exercise_id` from the provided exercise and `decided_at`
  to the current time if not provided in attrs.

  ## Examples

      {:ok, decision} = Crisis.record_decision(exercise, %{
        step_number: 1,
        option_id: "hn_1_calm",
        option_text: "Introduce yourself calmly...",
        risk_level: "low",
        consequence_type: "success",
        consequence_text: "The suspect pauses...",
        impact: "positive",
        score_impact: 10,
        trust_delta: 15,
        response_time_ms: 4500
      })
  """
  @spec record_decision(Exercise.t(), map()) ::
          {:ok, Decision.t()} | {:error, Ecto.Changeset.t()}
  def record_decision(%Exercise{} = exercise, decision_attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    attrs =
      decision_attrs
      |> Map.put(:exercise_id, exercise.id)
      |> Map.put_new(:decided_at, now)

    %Decision{}
    |> Decision.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Lists all decisions for an exercise, ordered by step number.
  """
  @spec list_decisions(binary()) :: [Decision.t()]
  def list_decisions(exercise_id) do
    Decision
    |> where([d], d.exercise_id == ^exercise_id)
    |> order_by([d], asc: d.step_number)
    |> Repo.all()
  end

  # ---------------------------------------------------------------------------
  # Negotiation Operations
  # ---------------------------------------------------------------------------

  @doc """
  Starts a new negotiation session for a user.

  Initializes the negotiation with configuration from the NegotiationEngine
  based on the negotiation type.

  ## Examples

      {:ok, negotiation} = Crisis.start_negotiation("user-123", "business_contract")
  """
  @spec start_negotiation(String.t(), String.t()) ::
          {:ok, Negotiation.t()} | {:error, Ecto.Changeset.t()}
  def start_negotiation(user_id, negotiation_type) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    type_atom = String.to_existing_atom(negotiation_type)

    {:ok, session} = PrismaticCrisis.NegotiationEngine.start_session(type_atom, user_id)

    attrs = %{
      user_id: user_id,
      negotiation_type: negotiation_type,
      status: "active",
      total_rounds: session.total_rounds,
      current_round: 0,
      time_limit_seconds: session.time_limit,
      opponent_profile: session.opponent_profile,
      available_techniques: Enum.map(session.available_techniques, &to_string/1),
      cultural_factors: session.cultural_factors,
      relationship_score: 50.0,
      negotiation_history: [],
      started_at: now
    }

    %Negotiation{}
    |> Negotiation.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a negotiation session's mutable state.
  """
  @spec update_negotiation(Negotiation.t(), map()) ::
          {:ok, Negotiation.t()} | {:error, Ecto.Changeset.t()}
  def update_negotiation(%Negotiation{} = negotiation, attrs) do
    negotiation
    |> Negotiation.update_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Concludes a negotiation session with a final outcome.

  ## Valid Outcomes

  - `"success"` - Full agreement reached
  - `"partial_success"` - Partial agreement reached
  - `"failure"` - No agreement
  - `"deadlock"` - Stalemate
  - `"walkaway"` - One party walked away

  ## Examples

      {:ok, negotiation} = Crisis.conclude_negotiation(negotiation, "success")
  """
  @spec conclude_negotiation(Negotiation.t(), String.t()) ::
          {:ok, Negotiation.t()} | {:error, Ecto.Changeset.t()}
  def conclude_negotiation(%Negotiation{} = negotiation, outcome) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    update_negotiation(negotiation, %{
      status: "concluded",
      outcome: outcome,
      concluded_at: now
    })
  end

  @doc """
  Lists all negotiation sessions for a user, ordered by most recent first.
  """
  @spec list_user_negotiations(String.t()) :: [Negotiation.t()]
  def list_user_negotiations(user_id) do
    Negotiation
    |> where([n], n.user_id == ^user_id)
    |> order_by([n], desc: n.inserted_at)
    |> Repo.all()
  end

  # ---------------------------------------------------------------------------
  # Progress Operations
  # ---------------------------------------------------------------------------

  @doc """
  Gets or creates a user progress record.

  If no progress record exists for the user, creates a default one with
  zeroed counters and level 1.

  ## Examples

      {:ok, progress} = Crisis.get_or_create_progress("user-123")
  """
  @spec get_or_create_progress(String.t()) ::
          {:ok, UserProgress.t()} | {:error, Ecto.Changeset.t()}
  def get_or_create_progress(user_id) do
    case Repo.get_by(UserProgress, user_id: user_id) do
      nil ->
        %UserProgress{}
        |> UserProgress.changeset(%{user_id: user_id})
        |> Repo.insert()

      progress ->
        {:ok, progress}
    end
  end

  @doc """
  Updates user progress after completing a scenario exercise.

  Increments completed_scenarios, adds points, tracks best score per
  scenario type, increments attempt count, and updates last activity.

  ## Examples

      {:ok, progress} = Crisis.update_progress("user-123", "hostage_negotiation", 85.0)
  """
  @spec update_progress(String.t(), String.t(), number()) ::
          {:ok, UserProgress.t()} | {:error, Ecto.Changeset.t()}
  def update_progress(user_id, scenario_type, score) do
    {:ok, progress} = get_or_create_progress(user_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    existing_best = Map.get(progress.scenario_scores, scenario_type, 0)
    new_best = max(existing_best, score)

    existing_attempts = Map.get(progress.scenario_attempts, scenario_type, 0)

    new_level = calculate_level(progress.experience_points + round(score))

    attrs = %{
      total_points: progress.total_points + round(score),
      completed_scenarios: progress.completed_scenarios + 1,
      scenario_scores: Map.put(progress.scenario_scores, scenario_type, new_best),
      scenario_attempts: Map.put(progress.scenario_attempts, scenario_type, existing_attempts + 1),
      experience_points: progress.experience_points + round(score),
      level: new_level,
      last_activity_at: now
    }

    progress
    |> UserProgress.update_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Returns the top users by total points for leaderboard display.

  ## Examples

      leaderboard = Crisis.get_leaderboard(10)
      #=> [%UserProgress{user_id: "user-1", total_points: 1500, ...}, ...]
  """
  @spec get_leaderboard(pos_integer()) :: [UserProgress.t()]
  def get_leaderboard(limit \\ 10) do
    UserProgress
    |> order_by([p], desc: p.total_points)
    |> limit(^limit)
    |> Repo.all()
  end

  # ---------------------------------------------------------------------------
  # Badge Operations
  # ---------------------------------------------------------------------------

  @doc """
  Awards a badge to a user.

  Returns `{:error, changeset}` if the user already has this badge
  (unique constraint on [user_id, badge_id]).

  ## Examples

      {:ok, badge} = Crisis.award_badge("user-123", "first_responder", %{
        badge_name: "First Responder",
        badge_description: "Complete your first crisis scenario",
        badge_icon: "badge-check",
        points_awarded: 100
      })
  """
  @spec award_badge(String.t(), String.t(), map()) ::
          {:ok, UserBadge.t()} | {:error, Ecto.Changeset.t()}
  def award_badge(user_id, badge_id, badge_attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    attrs =
      badge_attrs
      |> Map.put(:user_id, user_id)
      |> Map.put(:badge_id, badge_id)
      |> Map.put_new(:earned_at, now)

    %UserBadge{}
    |> UserBadge.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Lists all badges earned by a user, ordered by most recently earned first.
  """
  @spec list_user_badges(String.t()) :: [UserBadge.t()]
  def list_user_badges(user_id) do
    UserBadge
    |> where([b], b.user_id == ^user_id)
    |> order_by([b], desc: b.earned_at)
    |> Repo.all()
  end

  @doc """
  Checks badge eligibility and awards any newly earned badges.

  Evaluates the user's progress against badge criteria from the BadgeSystem
  and awards any badges the user has not yet earned.

  Returns the list of newly awarded badge records.
  """
  @spec check_and_award_badges(String.t(), UserProgress.t()) :: [UserBadge.t()]
  def check_and_award_badges(user_id, %UserProgress{} = progress) do
    existing_badge_ids =
      list_user_badges(user_id)
      |> MapSet.new(& &1.badge_id)

    badge_definitions()
    |> Enum.filter(fn {badge_id, criteria_fn} ->
      not MapSet.member?(existing_badge_ids, badge_id) and criteria_fn.(progress)
    end)
    |> Enum.flat_map(fn {badge_id, _criteria_fn} ->
      definition = badge_definition_for(badge_id)

      case award_badge(user_id, badge_id, definition) do
        {:ok, badge} -> [badge]
        {:error, _changeset} -> []
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Replay Operations
  # ---------------------------------------------------------------------------

  @doc """
  Creates a replay record for a completed exercise.

  Generates timeline and analysis data from the exercise's decisions
  using the ReplaySystem, then persists it to the database.

  ## Examples

      {:ok, replay} = Crisis.create_replay(exercise_id, decisions)
  """
  @spec create_replay(binary(), [map()]) ::
          {:ok, Replay.t()} | {:error, Ecto.Changeset.t()}
  def create_replay(exercise_id, decisions) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    timeline = build_replay_timeline(decisions)
    analysis = build_replay_analysis(decisions)

    decision_snapshots =
      Enum.map(decisions, fn d ->
        %{
          step_number: d.step_number,
          option_id: d.option_id,
          risk_level: d.risk_level,
          score_impact: d.score_impact,
          trust_delta: d.trust_delta,
          decided_at: d.decided_at
        }
      end)

    attrs = %{
      exercise_id: exercise_id,
      decisions: decision_snapshots,
      timeline: timeline,
      analysis: analysis,
      generated_at: now
    }

    %Replay{}
    |> Replay.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Gets the replay record for an exercise. Returns `nil` if no replay exists.
  """
  @spec get_replay(binary()) :: Replay.t() | nil
  def get_replay(exercise_id) do
    Repo.get_by(Replay, exercise_id: exercise_id)
  end

  # ---------------------------------------------------------------------------
  # Private Functions - Template Filters
  # ---------------------------------------------------------------------------

  @spec apply_template_filters(Ecto.Queryable.t(), keyword()) :: Ecto.Queryable.t()
  defp apply_template_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:category, category}, q ->
        where(q, [t], t.category == ^category)

      {:difficulty, difficulty}, q ->
        where(q, [t], t.difficulty == ^difficulty)

      {:is_active, is_active}, q ->
        where(q, [t], t.is_active == ^is_active)

      {:scenario_type, scenario_type}, q ->
        where(q, [t], t.scenario_type == ^scenario_type)

      _other, q ->
        q
    end)
  end

  # ---------------------------------------------------------------------------
  # Private Functions - Exercise Filters
  # ---------------------------------------------------------------------------

  @spec apply_exercise_filters(Ecto.Queryable.t(), keyword()) :: Ecto.Queryable.t()
  defp apply_exercise_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:status, status}, q ->
        where(q, [e], e.status == ^status)

      {:scenario_type, scenario_type}, q ->
        where(q, [e], e.scenario_type == ^scenario_type)

      _other, q ->
        q
    end)
  end

  # ---------------------------------------------------------------------------
  # Private Functions - Template Resolution
  # ---------------------------------------------------------------------------

  @spec resolve_template(binary() | String.t()) ::
          {:template, ScenarioTemplate.t()} | {:type, String.t()} | :not_found
  defp resolve_template(template_id_or_type) do
    case Ecto.UUID.cast(template_id_or_type) do
      {:ok, uuid} ->
        case Repo.get(ScenarioTemplate, uuid) do
          nil -> :not_found
          template -> {:template, template}
        end

      :error ->
        {:type, template_id_or_type}
    end
  end

  # ---------------------------------------------------------------------------
  # Private Functions - Level Calculation
  # ---------------------------------------------------------------------------

  @spec calculate_level(non_neg_integer()) :: pos_integer()
  defp calculate_level(experience_points) do
    # Level thresholds: 0-99 = L1, 100-299 = L2, 300-599 = L3, etc.
    # Formula: level = floor(sqrt(xp / 50)) + 1, minimum 1
    level = trunc(:math.sqrt(experience_points / 50)) + 1
    max(level, 1)
  end

  # ---------------------------------------------------------------------------
  # Private Functions - Badge Definitions
  # ---------------------------------------------------------------------------

  @spec badge_definitions() :: [{String.t(), (UserProgress.t() -> boolean())}]
  defp badge_definitions do
    [
      {"first_responder", fn p -> p.completed_scenarios >= 1 end},
      {"crisis_veteran", fn p -> p.completed_scenarios >= 5 end},
      {"perfect_score", fn p ->
        p.scenario_scores
        |> Map.values()
        |> Enum.any?(&(&1 >= 95))
      end},
      {"multi_domain", fn p -> map_size(p.scenario_scores) >= 3 end}
    ]
  end

  @spec badge_definition_for(String.t()) :: map()
  defp badge_definition_for("first_responder") do
    %{
      badge_name: "First Responder",
      badge_description: "Complete your first crisis scenario",
      badge_icon: "badge-check",
      points_awarded: 100
    }
  end

  defp badge_definition_for("crisis_veteran") do
    %{
      badge_name: "Crisis Veteran",
      badge_description: "Complete 5 crisis simulations",
      badge_icon: "shield-check",
      points_awarded: 500
    }
  end

  defp badge_definition_for("perfect_score") do
    %{
      badge_name: "Perfect Score",
      badge_description: "Achieve a score of 95 or higher",
      badge_icon: "star",
      points_awarded: 750
    }
  end

  defp badge_definition_for("multi_domain") do
    %{
      badge_name: "Multi-Domain Specialist",
      badge_description: "Complete scenarios in 3 or more different types",
      badge_icon: "globe-alt",
      points_awarded: 600
    }
  end

  defp badge_definition_for(_unknown) do
    %{
      badge_name: "Unknown Badge",
      badge_description: "Unrecognized badge type",
      badge_icon: "question-mark-circle",
      points_awarded: 0
    }
  end

  # ---------------------------------------------------------------------------
  # Private Functions - Replay Building
  # ---------------------------------------------------------------------------

  @spec build_replay_timeline([Decision.t()] | [map()]) :: [map()]
  defp build_replay_timeline(decisions) do
    decisions
    |> Enum.with_index()
    |> Enum.map(fn {decision, idx} ->
      %{
        step: idx + 1,
        timestamp: Map.get(decision, :decided_at),
        decision: Map.get(decision, :option_id),
        risk_level: Map.get(decision, :risk_level),
        impact: Map.get(decision, :impact),
        score_impact: Map.get(decision, :score_impact),
        trust_delta: Map.get(decision, :trust_delta)
      }
    end)
  end

  @spec build_replay_analysis([Decision.t()] | [map()]) :: map()
  defp build_replay_analysis(decisions) do
    total = length(decisions)

    avg_response_time =
      decisions
      |> Enum.map(&Map.get(&1, :response_time_ms, 0))
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> 0
        times -> div(Enum.sum(times), length(times))
      end

    total_score =
      decisions
      |> Enum.map(&(Map.get(&1, :score_impact, 0) || 0))
      |> Enum.sum()

    risk_distribution =
      decisions
      |> Enum.group_by(&Map.get(&1, :risk_level, "unknown"))
      |> Map.new(fn {level, items} -> {level, length(items)} end)

    %{
      total_decisions: total,
      average_response_time_ms: avg_response_time,
      total_score_impact: total_score,
      risk_distribution: risk_distribution,
      decision_quality: assess_decision_quality(decisions)
    }
  end

  @spec assess_decision_quality([Decision.t()] | [map()]) :: String.t()
  defp assess_decision_quality(decisions) do
    positive_count =
      Enum.count(decisions, fn d ->
        Map.get(d, :impact) in ["positive", :positive]
      end)

    total = length(decisions)

    cond do
      total == 0 -> "no_data"
      positive_count / total >= 0.8 -> "excellent"
      positive_count / total >= 0.6 -> "good"
      positive_count / total >= 0.4 -> "fair"
      true -> "needs_improvement"
    end
  end

  # ---------------------------------------------------------------------------
  # Private Functions - Default Template Configurations
  # ---------------------------------------------------------------------------

  @spec default_template_configs() :: [map()]
  defp default_template_configs do
    [
      %{
        slug: "hostage-negotiation",
        name: "Hostage Negotiation",
        category: "negotiation",
        scenario_type: "hostage_negotiation",
        difficulty: "advanced",
        duration_minutes: 45,
        total_steps: 5,
        time_limit_seconds: 300,
        briefing:
          "A gunman has taken three hostages in a downtown bank. Police have established a perimeter. " <>
            "You are the lead negotiator. The suspect is agitated and has made demands for a vehicle and " <>
            "safe passage. Communication has been established via phone. Your goal is to de-escalate " <>
            "the situation and secure the safe release of all hostages.",
        objectives: [
          %{description: "Establish rapport with the hostage-taker"},
          %{description: "Ensure hostage safety at all times"},
          %{description: "De-escalate emotional tension"},
          %{description: "Negotiate incremental concessions"},
          %{description: "Achieve peaceful resolution"}
        ],
        rules: [
          %{description: "Every decision affects trust level with the suspect"},
          %{description: "Time pressure increases suspect agitation"},
          %{description: "Aggressive moves risk hostage safety"},
          %{description: "Patience and active listening build rapport"}
        ],
        steps: %{},
        tags: ["negotiation", "hostage", "law-enforcement"]
      },
      %{
        slug: "suicide-intervention",
        name: "Suicide Intervention",
        category: "psychological",
        scenario_type: "suicide_intervention",
        difficulty: "advanced",
        duration_minutes: 30,
        total_steps: 4,
        time_limit_seconds: 180,
        briefing:
          "You've received a call about an individual standing on a bridge overpass threatening to jump. " <>
            "First responders have established a safety perimeter. You are the crisis intervention specialist. " <>
            "The individual appears to be a male in his 30s, visibly distressed. Communication must be " <>
            "handled with extreme care and empathy.",
        objectives: [
          %{description: "Establish verbal contact safely"},
          %{description: "Build trust and rapport"},
          %{description: "Identify underlying issues"},
          %{description: "Guide toward accepting help"}
        ],
        rules: [
          %{description: "Empathy and active listening are critical"},
          %{description: "Avoid commands or ultimatums"},
          %{description: "Every word matters - choose carefully"},
          %{description: "Time is your ally if used wisely"}
        ],
        steps: %{},
        tags: ["psychological", "intervention", "crisis"]
      },
      %{
        slug: "active-shooter",
        name: "Active Shooter",
        category: "law_enforcement",
        scenario_type: "active_shooter",
        difficulty: "expert",
        duration_minutes: 20,
        total_steps: 4,
        time_limit_seconds: 120,
        briefing:
          "Reports of shots fired at a shopping center. Multiple casualties reported. " <>
            "You are the incident commander coordinating the response. SWAT is en route. " <>
            "Patrol units are on scene. Civilians are still evacuating. The situation is dynamic.",
        objectives: [
          %{description: "Establish unified command"},
          %{description: "Coordinate evacuation routes"},
          %{description: "Direct tactical response"},
          %{description: "Manage casualty triage"}
        ],
        rules: [
          %{description: "Speed of response is critical"},
          %{description: "Civilian safety is the priority"},
          %{description: "Communication between units is essential"},
          %{description: "Resource allocation determines outcomes"}
        ],
        steps: %{},
        tags: ["law-enforcement", "tactical", "emergency"]
      },
      %{
        slug: "emergency-response",
        name: "Multi-Agency Emergency Response",
        category: "emergency",
        scenario_type: "emergency_response",
        difficulty: "advanced",
        duration_minutes: 60,
        total_steps: 6,
        time_limit_seconds: 360,
        briefing:
          "A major earthquake has struck the metropolitan area. Multiple buildings have collapsed. " <>
            "Power is out across wide areas. Hospital ERs are overwhelmed. You are the emergency " <>
            "operations center commander coordinating multi-agency response.",
        objectives: [
          %{description: "Establish emergency operations center"},
          %{description: "Prioritize search and rescue"},
          %{description: "Coordinate medical response"},
          %{description: "Manage public communication"},
          %{description: "Allocate scarce resources"},
          %{description: "Set up emergency shelters"}
        ],
        rules: [
          %{description: "Resources are severely limited"},
          %{description: "Multiple agencies must coordinate"},
          %{description: "Public information prevents panic"},
          %{description: "Triage decisions affect survival"}
        ],
        steps: %{},
        tags: ["emergency", "multi-agency", "earthquake"]
      },
      %{
        slug: "chemical-incident",
        name: "HAZMAT Chemical Incident",
        category: "emergency",
        scenario_type: "chemical_incident",
        difficulty: "advanced",
        duration_minutes: 40,
        total_steps: 5,
        time_limit_seconds: 240,
        briefing:
          "A train derailment has released an unknown chemical agent near a residential area. " <>
            "Residents are reporting respiratory symptoms. HAZMAT is en route. You are the " <>
            "on-scene commander. Wind is shifting toward a school two blocks away.",
        objectives: [
          %{description: "Identify the chemical agent"},
          %{description: "Establish hot/warm/cold zones"},
          %{description: "Order evacuation of at-risk areas"},
          %{description: "Coordinate decontamination"},
          %{description: "Manage medical triage"}
        ],
        rules: [
          %{description: "Unknown chemicals require maximum caution"},
          %{description: "Wind direction determines evacuation zones"},
          %{description: "First responder safety is paramount"},
          %{description: "Public communication prevents secondary exposure"}
        ],
        steps: %{},
        tags: ["emergency", "hazmat", "chemical"]
      },
      %{
        slug: "natural-disaster",
        name: "Hurricane Disaster Management",
        category: "emergency",
        scenario_type: "natural_disaster",
        difficulty: "advanced",
        duration_minutes: 90,
        total_steps: 6,
        time_limit_seconds: 540,
        briefing:
          "Category 4 hurricane is making landfall. Mandatory evacuation was issued but many residents " <>
            "refused to leave. Storm surge is exceeding predictions. Multiple rescue calls coming in. " <>
            "You are the regional emergency director. Resources are stretched to breaking point.",
        objectives: [
          %{description: "Prioritize rescue operations"},
          %{description: "Manage shelter capacity"},
          %{description: "Coordinate with National Guard"},
          %{description: "Maintain communication infrastructure"},
          %{description: "Distribute emergency supplies"},
          %{description: "Plan for post-storm recovery"}
        ],
        rules: [
          %{description: "You cannot save everyone simultaneously"},
          %{description: "Weather conditions limit rescue operations"},
          %{description: "Communication failures compound problems"},
          %{description: "Resource allocation is zero-sum"}
        ],
        steps: %{},
        tags: ["emergency", "natural-disaster", "hurricane"]
      },
      %{
        slug: "cyber-attack",
        name: "Critical Infrastructure Cyber Attack",
        category: "emergency",
        scenario_type: "cyber_attack",
        difficulty: "expert",
        duration_minutes: 50,
        total_steps: 5,
        time_limit_seconds: 300,
        briefing:
          "A sophisticated cyber attack has been detected targeting your city's critical infrastructure. " <>
            "The power grid SCADA systems are showing anomalous behavior, water treatment plant controls " <>
            "are unresponsive, and hospital networks are reporting ransomware. You are the cyber incident " <>
            "commander coordinating the response across multiple agencies and private sector partners.",
        objectives: [
          %{description: "Identify the attack vector and scope"},
          %{description: "Isolate compromised systems to prevent lateral movement"},
          %{description: "Coordinate with federal cyber agencies (CISA, FBI)"},
          %{description: "Maintain essential services through manual overrides"},
          %{description: "Establish secure communication channels"}
        ],
        rules: [
          %{description: "Disconnecting systems can cause cascading physical failures"},
          %{description: "Attribution should not delay defensive action"},
          %{description: "Manual overrides exist but require trained operators"},
          %{description: "Public communication must balance transparency with operational security"}
        ],
        steps: %{},
        tags: ["emergency", "cyber", "critical-infrastructure"]
      },
      %{
        slug: "infrastructure-failure",
        name: "Cascading Infrastructure Collapse",
        category: "emergency",
        scenario_type: "infrastructure_failure",
        difficulty: "expert",
        duration_minutes: 60,
        total_steps: 5,
        time_limit_seconds: 360,
        briefing:
          "A major bridge collapse during rush hour has triggered a cascading infrastructure crisis. " <>
            "The collapse has severed a main water line, ruptured a gas main, and knocked out power " <>
            "transmission lines serving the hospital district. Hundreds of vehicles are stranded. " <>
            "You are the city emergency manager facing simultaneous infrastructure emergencies.",
        objectives: [
          %{description: "Coordinate immediate rescue of bridge collapse survivors"},
          %{description: "Isolate ruptured gas main to prevent explosion"},
          %{description: "Restore water and power to the hospital district"},
          %{description: "Manage traffic rerouting and evacuation"},
          %{description: "Establish unified command across utility companies"}
        ],
        rules: [
          %{description: "Gas leak creates explosion risk near rescue operations"},
          %{description: "Hospital district has limited backup generator fuel"},
          %{description: "Rescue and utility repair teams share limited heavy equipment"},
          %{description: "Every hour of hospital power outage increases patient risk"}
        ],
        steps: %{},
        tags: ["emergency", "infrastructure", "cascading-failure"]
      },
      %{
        slug: "public-health",
        name: "Disease Outbreak Emergency Response",
        category: "emergency",
        scenario_type: "public_health",
        difficulty: "advanced",
        duration_minutes: 70,
        total_steps: 5,
        time_limit_seconds: 420,
        briefing:
          "A novel respiratory pathogen has been identified in three hospital clusters in your metropolitan " <>
            "area. Initial cases show high transmissibility and 8% hospitalization rate. CDC is en route " <>
            "but you are the local public health emergency commander. Early containment decisions in the " <>
            "next 72 hours will determine the trajectory of this outbreak.",
        objectives: [
          %{description: "Implement disease surveillance and contact tracing"},
          %{description: "Coordinate hospital surge capacity planning"},
          %{description: "Establish public communication and guidance"},
          %{description: "Deploy containment measures proportional to threat"},
          %{description: "Coordinate with state and federal health agencies"}
        ],
        rules: [
          %{description: "Early aggressive containment is most effective but most disruptive"},
          %{description: "Public trust in health authorities determines compliance"},
          %{description: "Hospital capacity is the binding constraint"},
          %{description: "Information gaps require decisions under uncertainty"}
        ],
        steps: %{},
        tags: ["emergency", "public-health", "outbreak"]
      },
      # --- Negotiation Templates ---
      %{
        slug: "business-contract-negotiation",
        name: "Business Contract Negotiation",
        category: "negotiation",
        scenario_type: "business_contract_negotiation",
        difficulty: "intermediate",
        duration_minutes: 60,
        total_steps: 6,
        time_limit_seconds: 360,
        briefing:
          "A critical supplier contract worth $4.2M is up for renewal. The supplier has indicated they intend " <>
            "to raise prices by 18% citing raw material costs, but your company cannot absorb more than 8%. " <>
            "You are the procurement director leading negotiations. A breakdown would disrupt production " <>
            "for at least six weeks while onboarding an alternative vendor.",
        objectives: [
          %{description: "Maintain supplier relationship while protecting margins"},
          %{description: "Negotiate price increase below 10% threshold"},
          %{description: "Secure favorable payment terms and volume commitments"},
          %{description: "Establish escalation clause for future cost fluctuations"},
          %{description: "Reach agreement within two negotiation rounds"},
          %{description: "Protect intellectual property provisions"}
        ],
        rules: [
          %{description: "Walking away triggers a six-week production gap"},
          %{description: "The supplier has two other interested buyers"},
          %{description: "Internal stakeholders demand cost certainty for annual planning"},
          %{description: "Relationship history affects future negotiation leverage"},
          %{description: "Creative deal structures can unlock hidden value"}
        ],
        steps: %{},
        tags: ["negotiation", "business", "procurement", "contract"],
        glossary_terms: ["negotiation-tactics", "conflict-mediation", "rapport-building", "active-listening"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/business-contract-negotiation.md"
      },
      %{
        slug: "hostage-situation-negotiation",
        name: "Hostage Situation Negotiation",
        category: "negotiation",
        scenario_type: "hostage_situation_negotiation",
        difficulty: "expert",
        duration_minutes: 45,
        total_steps: 5,
        time_limit_seconds: 270,
        briefing:
          "An armed individual has barricaded himself inside a daycare center with 14 children and two staff " <>
            "members. He is a recently fired employee with no prior criminal record but has made statements " <>
            "about 'making everyone pay.' You are the FBI-trained crisis negotiator on scene. Tactical teams " <>
            "are staged but the risk to children makes an entry extremely dangerous.",
        objectives: [
          %{description: "Establish direct communication with the barricaded subject"},
          %{description: "Assess the subject's mental state and motivations"},
          %{description: "Negotiate the release of children in small groups"},
          %{description: "Prevent escalation to violence"},
          %{description: "Coordinate with tactical teams for contingency planning"}
        ],
        rules: [
          %{description: "Children's safety overrides all other considerations"},
          %{description: "The subject's emotional state is highly volatile"},
          %{description: "Media presence increases pressure on the subject"},
          %{description: "Tactical entry risks collateral casualties among children"},
          %{description: "Every concession must be exchanged for hostage releases"}
        ],
        steps: %{},
        tags: ["negotiation", "hostage", "law-enforcement", "high-stakes"],
        glossary_terms: ["hostage-negotiation", "crisis-intervention", "de-escalation", "active-listening"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/hostage-situation-negotiation.md"
      },
      %{
        slug: "diplomatic-treaty",
        name: "Diplomatic Treaty Negotiation",
        category: "negotiation",
        scenario_type: "diplomatic_treaty",
        difficulty: "expert",
        duration_minutes: 90,
        total_steps: 8,
        time_limit_seconds: 540,
        briefing:
          "Two neighboring nations are on the brink of armed conflict over a disputed maritime boundary " <>
            "rich in natural gas reserves. You represent the UN mediation team tasked with brokering a " <>
            "bilateral treaty. Both governments face domestic pressure to appear strong, and a nationalist " <>
            "rally is planned in the disputed capital for next week. Failure could trigger a regional arms race.",
        objectives: [
          %{description: "Establish a ceasefire framework for the disputed zone"},
          %{description: "Propose a joint economic development arrangement"},
          %{description: "Address sovereignty concerns for both parties"},
          %{description: "Create a mechanism for future dispute resolution"},
          %{description: "Secure commitments from both heads of state"},
          %{description: "Develop confidence-building measures for military forces"},
          %{description: "Draft a preliminary agreement text"},
          %{description: "Establish a timeline for formal ratification"}
        ],
        rules: [
          %{description: "Both sides must be able to claim a domestic political victory"},
          %{description: "Historical grievances surface repeatedly and derail progress"},
          %{description: "Third-party powers are quietly influencing both sides"},
          %{description: "Media leaks can collapse negotiations overnight"},
          %{description: "Cultural protocols must be observed to maintain respect"}
        ],
        steps: %{},
        tags: ["negotiation", "diplomatic", "international", "treaty"],
        glossary_terms: ["negotiation-tactics", "conflict-mediation", "cultural-sensitivity", "de-escalation"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/diplomatic-treaty.md"
      },
      %{
        slug: "labor-dispute",
        name: "Labor Dispute Resolution",
        category: "negotiation",
        scenario_type: "labor_dispute",
        difficulty: "advanced",
        duration_minutes: 75,
        total_steps: 6,
        time_limit_seconds: 450,
        briefing:
          "A 3,200-member transit workers union has voted to authorize a strike starting Monday. The city " <>
            "depends on public transit for 400,000 daily commuters. Core issues are wages, safety conditions " <>
            "after two on-the-job fatalities, and pension funding. You are the federal mediator. The mayor " <>
            "is threatening to invoke emergency powers, which would inflame the situation further.",
        objectives: [
          %{description: "Prevent a transit strike that would paralyze the city"},
          %{description: "Address legitimate worker safety concerns"},
          %{description: "Find a wage compromise acceptable to both sides"},
          %{description: "Negotiate pension funding without bankrupting the transit authority"},
          %{description: "Build a framework for ongoing labor-management cooperation"},
          %{description: "Defuse political posturing by both sides"}
        ],
        rules: [
          %{description: "The union leadership faces pressure from rank-and-file members"},
          %{description: "The transit authority has genuine budget constraints"},
          %{description: "Safety failures are documented and cannot be dismissed"},
          %{description: "Political actors will exploit the crisis for their own agendas"},
          %{description: "A strike costs the city $12M per day in economic impact"}
        ],
        steps: %{},
        tags: ["negotiation", "labor", "mediation", "public-sector"],
        glossary_terms: ["conflict-mediation", "negotiation-tactics", "de-escalation", "rapport-building"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/labor-dispute.md"
      },
      %{
        slug: "family-mediation",
        name: "High-Conflict Family Mediation",
        category: "negotiation",
        scenario_type: "family_mediation",
        difficulty: "intermediate",
        duration_minutes: 50,
        total_steps: 4,
        time_limit_seconds: 300,
        briefing:
          "A divorcing couple is in a bitter custody dispute over their two children, ages 7 and 11. The " <>
            "father has accused the mother of parental alienation; the mother alleges emotional neglect. Both " <>
            "have retained aggressive attorneys. You are a court-appointed mediator with a mandate to reach " <>
            "a parenting plan before the judge imposes one.",
        objectives: [
          %{description: "Establish ground rules for respectful communication"},
          %{description: "Identify the children's best interests as the guiding principle"},
          %{description: "Develop a workable custody schedule"},
          %{description: "Address underlying emotional grievances constructively"}
        ],
        rules: [
          %{description: "Emotional outbursts are frequent and must be managed"},
          %{description: "Attorneys may undermine mediation to escalate litigation"},
          %{description: "Children's welfare must remain the central focus"},
          %{description: "Both parents must feel heard for any agreement to hold"}
        ],
        steps: %{},
        tags: ["negotiation", "family", "mediation", "custody"],
        glossary_terms: ["conflict-mediation", "empathy", "active-listening", "de-escalation"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/family-mediation.md"
      },
      %{
        slug: "merger-acquisition",
        name: "Hostile Merger & Acquisition Negotiation",
        category: "negotiation",
        scenario_type: "merger_acquisition",
        difficulty: "expert",
        duration_minutes: 120,
        total_steps: 8,
        time_limit_seconds: 720,
        briefing:
          "Your company has launched an unsolicited $2.8B acquisition bid for a competitor. The target's " <>
            "board has adopted a poison pill defense and is seeking a white knight. Activist shareholders on " <>
            "both sides are applying pressure. You are the lead negotiator for the acquiring firm. Regulatory " <>
            "scrutiny is likely, and the target holds three patents critical to your five-year strategy.",
        objectives: [
          %{description: "Persuade the target board to enter formal negotiations"},
          %{description: "Structure a deal that satisfies regulatory requirements"},
          %{description: "Address employee retention concerns at the target company"},
          %{description: "Secure the critical patent portfolio"},
          %{description: "Manage activist shareholder expectations on both sides"},
          %{description: "Negotiate a fair exchange ratio or premium"},
          %{description: "Develop integration roadmap commitments"},
          %{description: "Establish governance structure for combined entity"}
        ],
        rules: [
          %{description: "The target's board has a fiduciary duty to maximize shareholder value"},
          %{description: "Regulatory approval is uncertain and can take 6-12 months"},
          %{description: "Key talent at the target will leave without retention guarantees"},
          %{description: "Activist shareholders can derail either side's strategy"},
          %{description: "Information asymmetry creates trust deficits"}
        ],
        steps: %{},
        tags: ["negotiation", "corporate", "m-and-a", "high-stakes"],
        glossary_terms: ["negotiation-tactics", "risk-assessment", "conflict-mediation", "rapport-building"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/merger-acquisition.md"
      },
      # --- Emergency Templates ---
      %{
        slug: "earthquake-response",
        name: "Major Earthquake Response",
        category: "emergency",
        scenario_type: "earthquake_response",
        difficulty: "expert",
        duration_minutes: 120,
        total_steps: 6,
        time_limit_seconds: 720,
        briefing:
          "A 7.2 magnitude earthquake has struck a densely populated urban corridor. Multiple high-rise " <>
            "buildings have partially collapsed, freeway overpasses are down, and aftershocks above 5.0 " <>
            "continue at 20-minute intervals. You are the state emergency management director. Communications " <>
            "infrastructure is severely degraded, hospitals are reporting structural damage, and an estimated " <>
            "50,000 people are displaced.",
        objectives: [
          %{description: "Establish a unified command post with satellite communications"},
          %{description: "Prioritize urban search and rescue for collapsed structures"},
          %{description: "Coordinate medical surge capacity across the region"},
          %{description: "Manage mass displacement and emergency sheltering"},
          %{description: "Assess and secure critical infrastructure against aftershocks"},
          %{description: "Activate mutual aid agreements with neighboring jurisdictions"}
        ],
        rules: [
          %{description: "Aftershocks make rescue operations intermittently unsafe"},
          %{description: "Communications failure creates fog-of-war conditions"},
          %{description: "Hospital damage reduces medical capacity when demand peaks"},
          %{description: "Infrastructure damage creates cascading utility failures"},
          %{description: "Volunteer convergence can overwhelm organized response"}
        ],
        steps: %{},
        tags: ["emergency", "earthquake", "urban-search-rescue", "mass-casualty"],
        glossary_terms: ["emergency-management", "incident-response", "risk-assessment", "crisis-intervention"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/earthquake-response.md"
      },
      %{
        slug: "flash-flood-emergency",
        name: "Flash Flood Emergency",
        category: "emergency",
        scenario_type: "flash_flood_emergency",
        difficulty: "advanced",
        duration_minutes: 90,
        total_steps: 5,
        time_limit_seconds: 540,
        briefing:
          "A dam upstream is showing signs of imminent failure after three days of record rainfall. The " <>
            "flood plain below contains a town of 12,000 residents, a school, and a nursing home. You are " <>
            "the county emergency director. Evacuation routes are limited to two roads, one of which is " <>
            "already experiencing flooding. You have approximately 90 minutes before predicted overtopping.",
        objectives: [
          %{description: "Execute mandatory evacuation with limited road capacity"},
          %{description: "Prioritize evacuation of vulnerable populations"},
          %{description: "Position swift-water rescue teams at critical points"},
          %{description: "Coordinate with dam operators for real-time status updates"},
          %{description: "Establish reception centers for evacuees on high ground"}
        ],
        rules: [
          %{description: "Road capacity limits simultaneous evacuation volume"},
          %{description: "Some residents will refuse to evacuate"},
          %{description: "The nursing home requires specialized transport vehicles"},
          %{description: "Communications may fail as water rises"},
          %{description: "Weather conditions are deteriorating continuously"}
        ],
        steps: %{},
        tags: ["emergency", "flood", "evacuation", "natural-disaster"],
        glossary_terms: ["emergency-management", "incident-response", "risk-assessment", "crisis-resolution"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/flash-flood-emergency.md"
      },
      %{
        slug: "hazmat-incident",
        name: "Industrial HAZMAT Incident",
        category: "emergency",
        scenario_type: "hazmat_incident",
        difficulty: "expert",
        duration_minutes: 150,
        total_steps: 6,
        time_limit_seconds: 900,
        briefing:
          "An explosion at a chemical manufacturing plant has released a cloud of chlorine gas and ignited " <>
            "a secondary fire involving stored ammonium nitrate. The plant is 800 meters from a residential " <>
            "neighborhood of 6,000 people. Wind is carrying the toxic cloud toward populated areas at 15 km/h. " <>
            "You are the HAZMAT incident commander. Three plant workers are unaccounted for inside the facility.",
        objectives: [
          %{description: "Establish exclusion zones based on chemical dispersion modeling"},
          %{description: "Execute shelter-in-place or evacuation for threatened neighborhoods"},
          %{description: "Coordinate rescue of missing plant workers with appropriate PPE"},
          %{description: "Suppress secondary fire to prevent ammonium nitrate detonation"},
          %{description: "Deploy air monitoring teams to track the toxic plume"},
          %{description: "Coordinate with hospitals for mass decontamination and treatment"}
        ],
        rules: [
          %{description: "The ammonium nitrate creates a potential mass-explosion hazard"},
          %{description: "Chlorine gas exposure above 10 ppm causes serious injury"},
          %{description: "Wind shifts can rapidly change the threat zone"},
          %{description: "Rescue of missing workers requires Level A HAZMAT suits"},
          %{description: "Firefighting water runoff can contaminate waterways"}
        ],
        steps: %{},
        tags: ["emergency", "hazmat", "chemical", "industrial"],
        glossary_terms: ["emergency-management", "incident-response", "risk-assessment", "crisis-intervention"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/hazmat-incident.md"
      },
      %{
        slug: "mass-casualty-incident",
        name: "Mass Casualty Incident",
        category: "emergency",
        scenario_type: "mass_casualty_incident",
        difficulty: "expert",
        duration_minutes: 100,
        total_steps: 5,
        time_limit_seconds: 600,
        briefing:
          "A commuter train derailment during morning rush hour has caused an estimated 200+ casualties. " <>
            "Three carriages have overturned, one partially submerged in a drainage canal. Walking wounded " <>
            "are streaming from the wreckage. The nearest Level 1 trauma center is 22 minutes by ground " <>
            "ambulance. You are the EMS incident commander and first medical authority on scene.",
        objectives: [
          %{description: "Establish triage using START protocol for mass casualties"},
          %{description: "Coordinate helicopter and ground transport to multiple hospitals"},
          %{description: "Manage the partially submerged carriage as a concurrent rescue"},
          %{description: "Set up casualty collection and treatment areas"},
          %{description: "Prevent hospital overload by distributing patients across the region"}
        ],
        rules: [
          %{description: "Triage decisions directly determine who survives"},
          %{description: "Hospital capacity is the binding constraint on patient flow"},
          %{description: "Walking wounded can overwhelm nearby hospitals independently"},
          %{description: "The submerged carriage creates a time-critical drowning hazard"},
          %{description: "Family members arriving on scene create crowd management challenges"}
        ],
        steps: %{},
        tags: ["emergency", "mass-casualty", "triage", "transportation"],
        glossary_terms: ["emergency-management", "incident-response", "crisis-intervention", "risk-assessment"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/mass-casualty-incident.md"
      },
      %{
        slug: "pandemic-emergency",
        name: "Pandemic Emergency Operations",
        category: "emergency",
        scenario_type: "pandemic_emergency",
        difficulty: "advanced",
        duration_minutes: 180,
        total_steps: 7,
        time_limit_seconds: 1080,
        briefing:
          "A novel airborne pathogen with a 3% case fatality rate and R0 of 4.5 has been confirmed in " <>
            "your metropolitan area. Fourteen cases have been identified across six hospitals, with genomic " <>
            "sequencing indicating community spread began two weeks ago. You are the city public health " <>
            "director. No vaccine or specific treatment exists. ICU beds are at 78% capacity from baseline load.",
        objectives: [
          %{description: "Activate the city pandemic response plan and emergency operations center"},
          %{description: "Deploy aggressive contact tracing and testing infrastructure"},
          %{description: "Implement non-pharmaceutical interventions proportional to spread"},
          %{description: "Coordinate hospital surge planning and alternate care sites"},
          %{description: "Establish supply chain for PPE, ventilators, and testing reagents"},
          %{description: "Manage public communication to maintain trust and compliance"},
          %{description: "Coordinate with state and federal agencies for additional resources"}
        ],
        rules: [
          %{description: "Early intervention is exponentially more effective than delayed action"},
          %{description: "Public compliance depends on trust in government messaging"},
          %{description: "Healthcare worker infection rates determine system capacity"},
          %{description: "Economic impacts create political pressure against restrictions"},
          %{description: "Supply chains for medical equipment are globally constrained"}
        ],
        steps: %{},
        tags: ["emergency", "pandemic", "public-health", "containment"],
        glossary_terms: ["emergency-management", "incident-response", "risk-assessment", "crisis-resolution"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/pandemic-emergency.md"
      },
      %{
        slug: "cyber-physical-attack",
        name: "Cyber-Physical Infrastructure Attack",
        category: "emergency",
        scenario_type: "cyber_physical_attack",
        difficulty: "expert",
        duration_minutes: 200,
        total_steps: 6,
        time_limit_seconds: 1200,
        briefing:
          "A coordinated cyber-physical attack has simultaneously targeted the city's water treatment SCADA " <>
            "systems, traffic signal network, and natural gas distribution controls. Water treatment chemical " <>
            "dosing has been altered to dangerous levels, traffic signals across the downtown core are cycling " <>
            "randomly causing collisions, and gas pressure anomalies suggest deliberate manipulation. You are " <>
            "the city's chief resilience officer coordinating the unified response.",
        objectives: [
          %{description: "Isolate compromised SCADA systems and switch to manual operations"},
          %{description: "Issue immediate public water safety advisory"},
          %{description: "Deploy traffic control officers to critical intersections"},
          %{description: "Coordinate with gas utility for emergency pressure shutdowns"},
          %{description: "Establish a joint cyber-physical operations center"},
          %{description: "Coordinate with FBI and CISA for attribution and containment"}
        ],
        rules: [
          %{description: "Physical consequences of cyber actions create immediate danger to life"},
          %{description: "Manual overrides exist but require trained operators at each site"},
          %{description: "The attack may have additional stages not yet triggered"},
          %{description: "Public panic can cause secondary casualties from traffic and water"},
          %{description: "Attribution must not delay defensive actions"}
        ],
        steps: %{},
        tags: ["emergency", "cyber-physical", "critical-infrastructure", "coordinated-attack"],
        glossary_terms: ["emergency-management", "incident-response", "risk-assessment", "crisis-intervention"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/cyber-physical-attack.md"
      },
      # --- Crisis Document Templates ---
      %{
        slug: "cross-border-hostage",
        name: "Cross-Border Hostage Crisis",
        category: "negotiation",
        scenario_type: "cross_border_hostage",
        difficulty: "expert",
        duration_minutes: 60,
        total_steps: 5,
        time_limit_seconds: 360,
        briefing:
          "Four foreign aid workers have been kidnapped by an armed militia group operating in a border " <>
            "region between two politically unstable countries. Neither government has effective control " <>
            "over the area. The hostage-takers are demanding $8M ransom and the release of imprisoned " <>
            "fighters. You are the lead negotiator for the international crisis response team.",
        objectives: [
          %{description: "Establish a secure communication channel with the hostage-takers"},
          %{description: "Verify proof of life for all four hostages"},
          %{description: "Navigate competing jurisdictional claims between two governments"},
          %{description: "Negotiate release terms within legal and policy constraints"},
          %{description: "Coordinate contingency extraction plans with military partners"}
        ],
        rules: [
          %{description: "Ransom payment is legally prohibited by some hostage nations"},
          %{description: "Both host governments may use the crisis for political leverage"},
          %{description: "Communication channels are unreliable and may be monitored"},
          %{description: "The hostage-takers have multiple competing factions"},
          %{description: "Media coverage increases hostage value to the kidnappers"}
        ],
        steps: %{},
        tags: ["negotiation", "hostage", "international", "cross-border"],
        glossary_terms: ["hostage-negotiation", "crisis-intervention", "negotiation-tactics", "cultural-sensitivity"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/cross-border-hostage-cases.md"
      },
      %{
        slug: "armed-robbery-intervention",
        name: "Armed Robbery Intervention",
        category: "law_enforcement",
        scenario_type: "armed_robbery_intervention",
        difficulty: "advanced",
        duration_minutes: 30,
        total_steps: 4,
        time_limit_seconds: 180,
        briefing:
          "Two armed suspects have taken over a jewelry store during business hours. Six customers and " <>
            "three employees are inside. One suspect is at the front with a shotgun, the other is in the " <>
            "back forcing employees to open the vault. A silent alarm was triggered four minutes ago. You " <>
            "are the first patrol supervisor on scene establishing initial containment.",
        objectives: [
          %{description: "Establish inner and outer perimeters safely"},
          %{description: "Prevent suspects from escaping with hostages"},
          %{description: "Initiate contact without escalating the situation"},
          %{description: "Coordinate arriving units and request negotiator response"}
        ],
        rules: [
          %{description: "The suspects do not yet know police are outside"},
          %{description: "Premature contact could trigger a hostage situation"},
          %{description: "Bystanders and passing vehicles create crossfire risks"},
          %{description: "Response time for specialized units is 12-15 minutes"}
        ],
        steps: %{},
        tags: ["law-enforcement", "armed-robbery", "containment", "tactical"],
        glossary_terms: ["crisis-intervention", "incident-response", "de-escalation", "risk-assessment"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/armed-robbery-intervention.md"
      },
      %{
        slug: "multiple-hostage-taker",
        name: "Multiple Hostage-Taker Scenario",
        category: "negotiation",
        scenario_type: "multiple_hostage_taker",
        difficulty: "expert",
        duration_minutes: 50,
        total_steps: 5,
        time_limit_seconds: 300,
        briefing:
          "Three individuals have seized control of a regional government building, holding 28 employees " <>
            "on the third floor. The group appears ideologically motivated and has issued a manifesto via " <>
            "social media. One hostage-taker is making demands by phone, another is posting live video, " <>
            "and the third has not been identified. You are the lead crisis negotiator. The internal " <>
            "dynamics between the three subjects are unclear.",
        objectives: [
          %{description: "Identify the decision-maker among the three hostage-takers"},
          %{description: "Establish rapport with the primary communicator"},
          %{description: "Assess whether the group has internal disagreements to leverage"},
          %{description: "Negotiate the release of hostages with medical conditions"},
          %{description: "Counter the social media narrative to reduce external escalation"}
        ],
        rules: [
          %{description: "Multiple hostage-takers have competing motivations and personalities"},
          %{description: "Social media presence attracts copycat threats and complicates negotiations"},
          %{description: "The unidentified third subject is an unknown variable"},
          %{description: "Internal group dynamics may shift the power structure unexpectedly"},
          %{description: "Live-streamed negotiations constrain what can be said"}
        ],
        steps: %{},
        tags: ["negotiation", "hostage", "multiple-subjects", "ideological"],
        glossary_terms: ["hostage-negotiation", "crisis-intervention", "psychological-profiling", "negotiation-tactics"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/multiple-hostage-taker.md"
      },
      %{
        slug: "terrorist-crisis-replay",
        name: "Terrorist Crisis Replay Analysis",
        category: "law_enforcement",
        scenario_type: "terrorist_crisis_replay",
        difficulty: "expert",
        duration_minutes: 45,
        total_steps: 5,
        time_limit_seconds: 270,
        briefing:
          "Intelligence indicates a terrorist cell is planning a coordinated attack on three transit " <>
            "stations during peak commuter hours. One suspect has been identified and is under surveillance. " <>
            "The threat window is 48 hours. You are the counter-terrorism operations commander. Disrupting " <>
            "too early may alert other cell members; waiting too long risks mass casualties.",
        objectives: [
          %{description: "Assess the intelligence reliability and fill critical gaps"},
          %{description: "Expand surveillance to identify remaining cell members"},
          %{description: "Prepare coordinated interdiction across all three target locations"},
          %{description: "Develop contingency plans if the attack timeline accelerates"},
          %{description: "Coordinate with transit authorities for covert security hardening"}
        ],
        rules: [
          %{description: "Premature action alerts the broader network and loses intelligence"},
          %{description: "Delayed action risks the attack proceeding as planned"},
          %{description: "Surveillance resources are limited and must be allocated carefully"},
          %{description: "Public alerting creates panic and tips off the suspects"},
          %{description: "Legal constraints govern the scope of surveillance and detention"}
        ],
        steps: %{},
        tags: ["law-enforcement", "counter-terrorism", "intelligence", "interdiction"],
        glossary_terms: ["crisis-intervention", "risk-assessment", "incident-response", "crisis-resolution"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/terrorist-crisis-replay.md"
      },
      %{
        slug: "community-mediation",
        name: "Community Conflict Mediation",
        category: "psychological",
        scenario_type: "community_mediation",
        difficulty: "intermediate",
        duration_minutes: 40,
        total_steps: 4,
        time_limit_seconds: 240,
        briefing:
          "A fatal police shooting of an unarmed teenager has triggered widespread community outrage. " <>
            "Peaceful protests are escalating, with reports of property damage near the precinct. Community " <>
            "leaders are demanding a meeting with city officials. You are the crisis mediator brought in " <>
            "by the mayor's office. Trust between the community and law enforcement is at an all-time low.",
        objectives: [
          %{description: "Facilitate a structured dialogue between community leaders and officials"},
          %{description: "Acknowledge community grief and anger without dismissing concerns"},
          %{description: "Identify concrete actions that can be taken immediately"},
          %{description: "Establish an ongoing community oversight mechanism"}
        ],
        rules: [
          %{description: "Emotional intensity is extremely high and can derail dialogue"},
          %{description: "Media presence amplifies every statement made by participants"},
          %{description: "Both sides have factions that oppose any negotiation"},
          %{description: "Symbolic gestures carry enormous weight in building or destroying trust"}
        ],
        steps: %{},
        tags: ["psychological", "community", "mediation", "police-relations"],
        glossary_terms: ["conflict-mediation", "empathy", "de-escalation", "active-listening"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/community-mediation.md"
      },
      %{
        slug: "domestic-violence-deescalation",
        name: "Domestic Violence De-escalation",
        category: "psychological",
        scenario_type: "domestic_violence_deescalation",
        difficulty: "advanced",
        duration_minutes: 35,
        total_steps: 4,
        time_limit_seconds: 210,
        briefing:
          "Patrol officers have responded to a domestic violence call. A man is barricaded in the bedroom " <>
            "with his partner. He has a history of violence and a restraining order violation. Children ages " <>
            "4 and 6 are in the living room with a neighbor. The man is audibly intoxicated and threatening " <>
            "self-harm. You are the crisis intervention team specialist called to the scene.",
        objectives: [
          %{description: "Ensure immediate safety of the partner and children"},
          %{description: "Establish verbal contact with the barricaded individual"},
          %{description: "De-escalate the self-harm threat through empathetic engagement"},
          %{description: "Guide the individual toward voluntary surrender"}
        ],
        rules: [
          %{description: "Intoxication impairs the subject's judgment and impulse control"},
          %{description: "The presence of children elevates urgency for resolution"},
          %{description: "History of violence indicates elevated risk of lethal outcome"},
          %{description: "Forced entry may trigger violence against the partner"}
        ],
        steps: %{},
        tags: ["psychological", "domestic-violence", "de-escalation", "crisis-intervention"],
        glossary_terms: ["crisis-intervention", "de-escalation", "empathy", "active-listening"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/domestic-violence-deescalation.md"
      },
      %{
        slug: "crowd-panic-deescalation",
        name: "Crowd Panic De-escalation",
        category: "emergency",
        scenario_type: "crowd_panic_deescalation",
        difficulty: "advanced",
        duration_minutes: 25,
        total_steps: 4,
        time_limit_seconds: 150,
        briefing:
          "A stampede has begun at an outdoor music festival with 45,000 attendees after a false report " <>
            "of gunfire. Crowd crush is developing at two exit points. Multiple people have fallen and are " <>
            "at risk of being trampled. The sound system is still operational. You are the festival safety " <>
            "director in the command post with access to PA, lighting, and barrier controls.",
        objectives: [
          %{description: "Use PA system to provide clear, calming directions to the crowd"},
          %{description: "Open additional exit routes by deploying barrier removal crews"},
          %{description: "Direct medical teams to crowd crush points"},
          %{description: "Coordinate with law enforcement to confirm no active threat"}
        ],
        rules: [
          %{description: "Panic spreads faster than accurate information"},
          %{description: "Crowd density above 6 people per square meter causes crush injuries"},
          %{description: "Incorrect PA announcements can worsen the stampede"},
          %{description: "Darkness and noise impair crowd situational awareness"}
        ],
        steps: %{},
        tags: ["emergency", "crowd-management", "stampede", "festival"],
        glossary_terms: ["emergency-management", "incident-response", "de-escalation", "crisis-intervention"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/crowd-panic-deescalation.md"
      },
      %{
        slug: "cultural-negotiation-adaptation",
        name: "Cross-Cultural Negotiation Adaptation",
        category: "negotiation",
        scenario_type: "cultural_negotiation_adaptation",
        difficulty: "advanced",
        duration_minutes: 55,
        total_steps: 5,
        time_limit_seconds: 330,
        briefing:
          "You are mediating a high-stakes business partnership between a Japanese conglomerate and a " <>
            "Middle Eastern sovereign wealth fund. The deal involves a $1.5B infrastructure project. " <>
            "Cultural miscommunications have already caused two walkouts. The Japanese delegation " <>
            "values consensus and indirect communication; the Middle Eastern team expects direct " <>
            "negotiation with senior decision-makers. You must bridge these cultural gaps.",
        objectives: [
          %{description: "Identify and address cultural friction points in communication styles"},
          %{description: "Establish protocol that respects both cultural frameworks"},
          %{description: "Facilitate face-saving mechanisms for previous misunderstandings"},
          %{description: "Guide both parties toward a shared decision-making structure"},
          %{description: "Secure commitment to continue negotiations through to agreement"}
        ],
        rules: [
          %{description: "Direct confrontation is considered offensive by one party"},
          %{description: "Hierarchy and seniority carry different weight in each culture"},
          %{description: "Silence and pauses have different meanings across cultures"},
          %{description: "Gift-giving and hospitality protocols must be navigated carefully"},
          %{description: "Loss of face can permanently damage the negotiation"}
        ],
        steps: %{},
        tags: ["negotiation", "cross-cultural", "international", "business"],
        glossary_terms: ["cultural-sensitivity", "negotiation-tactics", "rapport-building", "active-listening"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/cultural-negotiation-adaptation.md"
      },
      %{
        slug: "psychopathic-profile-simulation",
        name: "Psychopathic Profile Crisis Simulation",
        category: "psychological",
        scenario_type: "psychopathic_profile_simulation",
        difficulty: "expert",
        duration_minutes: 60,
        total_steps: 5,
        time_limit_seconds: 360,
        briefing:
          "A corporate executive with diagnosed antisocial personality disorder has locked himself in " <>
            "the CEO's office with proprietary data and is threatening to release it to competitors unless " <>
            "his demands are met. He shows no emotional distress and speaks with calculated precision. " <>
            "Standard rapport-building techniques are ineffective. You are a forensic psychologist " <>
            "advising the negotiation team on adapting their approach.",
        objectives: [
          %{description: "Assess the subject's specific psychopathic traits and manipulation patterns"},
          %{description: "Develop a negotiation strategy that leverages instrumental motivations"},
          %{description: "Identify what the subject truly values beyond stated demands"},
          %{description: "Prevent the negotiation team from being manipulated"},
          %{description: "Guide the situation toward a resolution the subject perceives as a win"}
        ],
        rules: [
          %{description: "Emotional appeals and empathy-based tactics are counterproductive"},
          %{description: "The subject will attempt to manipulate and control the negotiators"},
          %{description: "Grandiosity can be leveraged but also triggers narcissistic rage"},
          %{description: "Promises made by the subject are unreliable without enforcement"},
          %{description: "The subject thrives on feeling in control of the situation"}
        ],
        steps: %{},
        tags: ["psychological", "profiling", "psychopathy", "corporate-crisis"],
        glossary_terms: ["psychological-profiling", "crisis-intervention", "negotiation-tactics", "risk-assessment"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/psychopathic-profile-simulation.md"
      },
      %{
        slug: "narcissistic-offender-handling",
        name: "Narcissistic Offender Crisis Handling",
        category: "psychological",
        scenario_type: "narcissistic_offender_handling",
        difficulty: "expert",
        duration_minutes: 45,
        total_steps: 5,
        time_limit_seconds: 270,
        briefing:
          "A disgruntled former employee with strong narcissistic traits has returned to his former " <>
            "workplace armed with a handgun. He is demanding a public apology from the CEO and reinstatement " <>
            "to his position. He believes he was fired unjustly and that the company conspired against him. " <>
            "He is broadcasting live on social media, narrating his actions. You are the crisis negotiator.",
        objectives: [
          %{description: "Feed the subject's need for recognition without reinforcing delusions"},
          %{description: "Avoid direct challenges to the subject's grandiose self-image"},
          %{description: "Channel the subject's desire for audience into de-escalation"},
          %{description: "Negotiate incremental concessions while maintaining safety"},
          %{description: "Use the social media audience as a motivation for peaceful resolution"}
        ],
        rules: [
          %{description: "Narcissistic injury (feeling disrespected) triggers rage and violence"},
          %{description: "The subject craves validation and will respond to perceived admiration"},
          %{description: "Direct confrontation or humiliation escalates the crisis immediately"},
          %{description: "The live audience makes the subject both more dangerous and more predictable"},
          %{description: "Loss of attention or perceived irrelevance is a secondary trigger"}
        ],
        steps: %{},
        tags: ["psychological", "narcissism", "workplace-violence", "live-broadcast"],
        glossary_terms: ["psychological-profiling", "crisis-intervention", "de-escalation", "active-listening"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/narcissistic-offender-handling.md"
      },
      %{
        slug: "ego-destabilization-scenario",
        name: "Ego Destabilization Crisis Scenario",
        category: "psychological",
        scenario_type: "ego_destabilization_scenario",
        difficulty: "expert",
        duration_minutes: 50,
        total_steps: 5,
        time_limit_seconds: 300,
        briefing:
          "A decorated military veteran experiencing a psychotic break has taken a defensive position in " <>
            "a public park with a rifle. He believes he is under enemy attack and is responding to " <>
            "hallucinated threats. His previous identity as a competent soldier is in conflict with his " <>
            "current deteriorating mental state. Standard verbal commands are being interpreted as enemy " <>
            "communications. You are a specialist trained in psychological crisis intervention.",
        objectives: [
          %{description: "Establish communication using language consistent with the subject's reality"},
          %{description: "Gradually introduce reality anchors without triggering defensive aggression"},
          %{description: "Identify the specific delusion structure to work within it safely"},
          %{description: "Leverage the subject's military identity and sense of duty"},
          %{description: "Guide the subject toward voluntary disarmament"}
        ],
        rules: [
          %{description: "Contradicting the delusion directly triggers defensive violence"},
          %{description: "The subject's military training makes him tactically dangerous"},
          %{description: "Sudden movements or loud noises may trigger a combat response"},
          %{description: "The subject responds to authority figures consistent with his delusion"},
          %{description: "Medication history may provide clues to effective communication"}
        ],
        steps: %{},
        tags: ["psychological", "psychosis", "veteran", "armed-crisis"],
        glossary_terms: ["psychological-profiling", "crisis-intervention", "de-escalation", "empathy"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/ego-destabilization-scenario.md"
      },
      %{
        slug: "deepframe-disruption-training",
        name: "DeepFrame Disruption Training",
        category: "training",
        scenario_type: "deepframe_disruption_training",
        difficulty: "advanced",
        duration_minutes: 40,
        total_steps: 5,
        time_limit_seconds: 240,
        briefing:
          "This training module simulates a scenario where a deepfake video has been released showing " <>
            "a public official making inflammatory statements. Protests are forming based on the fabricated " <>
            "content. Your team must identify the deception, develop a counter-narrative, and de-escalate " <>
            "the public response before it spirals into violence. You are the strategic communications " <>
            "crisis manager coordinating the response.",
        objectives: [
          %{description: "Identify technical indicators of deepfake manipulation"},
          %{description: "Develop a credible counter-narrative with verifiable evidence"},
          %{description: "Coordinate rapid dissemination through trusted channels"},
          %{description: "De-escalate protest activity driven by the false narrative"},
          %{description: "Preserve public trust in institutional communications"}
        ],
        rules: [
          %{description: "Denial without evidence reinforces belief in the deepfake"},
          %{description: "Speed of response is critical before the narrative becomes entrenched"},
          %{description: "Technical debunking alone does not change emotional convictions"},
          %{description: "Trusted intermediaries are more effective than official statements"},
          %{description: "The original creators may release additional fabricated content"}
        ],
        steps: %{},
        tags: ["training", "deepfake", "disinformation", "crisis-communication"],
        glossary_terms: ["crisis-intervention", "de-escalation", "risk-assessment", "crisis-resolution"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/deepframe-disruption-training.md"
      },
      %{
        slug: "virtual-coach-rookie",
        name: "Virtual Coach for Rookie Negotiators",
        category: "training",
        scenario_type: "virtual_coach_rookie",
        difficulty: "intermediate",
        duration_minutes: 30,
        total_steps: 4,
        time_limit_seconds: 180,
        briefing:
          "You are a rookie crisis negotiator on your first real deployment. A distraught parent is " <>
            "threatening to harm herself and her infant in a locked apartment. Your experienced partner " <>
            "has been delayed and will arrive in 20 minutes. Dispatch has you on scene with patrol " <>
            "backup only. The virtual coaching system will guide your decisions in real-time as you " <>
            "attempt to establish contact and begin de-escalation.",
        objectives: [
          %{description: "Apply the behavioral change stairway model from training"},
          %{description: "Establish initial contact through the apartment door"},
          %{description: "Demonstrate active listening and emotional labeling"},
          %{description: "Maintain the situation until experienced negotiator arrives"}
        ],
        rules: [
          %{description: "The coaching system provides real-time feedback on technique"},
          %{description: "Mistakes are learning opportunities, not failures"},
          %{description: "The subject's emotional state changes based on your approach"},
          %{description: "Time pressure increases as the situation develops"}
        ],
        steps: %{},
        tags: ["training", "rookie", "coaching", "negotiation-basics"],
        glossary_terms: ["active-listening", "empathy", "de-escalation", "rapport-building"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/virtual-coach-rookie.md"
      },
      %{
        slug: "larp-negotiator-prompts",
        name: "LARP Negotiator Training Prompts",
        category: "training",
        scenario_type: "larp_negotiator_prompts",
        difficulty: "intermediate",
        duration_minutes: 45,
        total_steps: 5,
        time_limit_seconds: 270,
        briefing:
          "This live-action role-play module presents five sequential micro-scenarios that test different " <>
            "negotiation competencies. Each prompt places you in a compressed crisis vignette requiring " <>
            "rapid assessment and response. Scenarios include a workplace hostage, a bridge jumper, a " <>
            "barricaded domestic, a school lockdown caller, and a kidnapping ransom call. Performance " <>
            "is scored on technique, timing, and outcome.",
        objectives: [
          %{description: "Demonstrate proficiency across five distinct crisis types"},
          %{description: "Apply appropriate negotiation frameworks to each scenario"},
          %{description: "Manage rapid context-switching between crisis types"},
          %{description: "Maintain composure and technique under time pressure"},
          %{description: "Achieve positive outcomes in at least four of five scenarios"}
        ],
        rules: [
          %{description: "Each scenario has a strict time limit simulating real-world pressure"},
          %{description: "Techniques must match the crisis type and subject profile"},
          %{description: "Scoring penalizes both under-reaction and over-reaction"},
          %{description: "Transition time between scenarios tests mental agility"},
          %{description: "After-action review follows each scenario for learning"}
        ],
        steps: %{},
        tags: ["training", "larp", "role-play", "multi-scenario"],
        glossary_terms: ["crisis-intervention", "negotiation-tactics", "active-listening", "de-escalation"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/larp-negotiator-prompts.md"
      },
      %{
        slug: "youth-crisis-simulation",
        name: "Youth Crisis Intervention Simulation",
        category: "psychological",
        scenario_type: "youth_crisis_simulation",
        difficulty: "intermediate",
        duration_minutes: 35,
        total_steps: 4,
        time_limit_seconds: 210,
        briefing:
          "A 16-year-old student has barricaded herself in a school bathroom after a severe bullying " <>
            "incident. She sent a text to a friend indicating she has access to her parent's prescription " <>
            "medication and is considering taking all of it. The school counselor and a police school " <>
            "resource officer are on scene. You are the youth crisis specialist called to intervene.",
        objectives: [
          %{description: "Establish trust-based communication appropriate for an adolescent"},
          %{description: "Assess the immediate risk of self-harm and access to means"},
          %{description: "Validate the student's emotional experience without minimizing it"},
          %{description: "Guide the student toward accepting help and opening the door"}
        ],
        rules: [
          %{description: "Adolescents respond differently than adults to authority figures"},
          %{description: "Peer relationships and social standing are central to the crisis"},
          %{description: "Parental notification is legally required but may complicate the situation"},
          %{description: "The student's trust must be earned through genuine empathy, not technique"}
        ],
        steps: %{},
        tags: ["psychological", "youth", "suicide-prevention", "school"],
        glossary_terms: ["crisis-intervention", "empathy", "active-listening", "de-escalation"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/youth-crisis-simulation.md"
      },
      %{
        slug: "empathy-reframing-toolkit",
        name: "Empathy Reframing Toolkit Training",
        category: "training",
        scenario_type: "empathy_reframing_toolkit",
        difficulty: "intermediate",
        duration_minutes: 25,
        total_steps: 3,
        time_limit_seconds: 150,
        briefing:
          "This training module develops the core skill of empathetic reframing under pressure. You " <>
            "will be presented with increasingly hostile statements from crisis subjects and must respond " <>
            "with reframed statements that acknowledge emotion, validate experience, and redirect toward " <>
            "problem-solving. The difficulty escalates from cooperative subjects to highly aggressive and " <>
            "irrational individuals.",
        objectives: [
          %{description: "Transform hostile statements into collaborative dialogue openings"},
          %{description: "Maintain empathetic posture under verbal abuse and provocation"},
          %{description: "Demonstrate progressive reframing from acknowledgment to action"}
        ],
        rules: [
          %{description: "Reframing must be genuine, not formulaic or dismissive"},
          %{description: "The subject detects and rejects insincere empathy attempts"},
          %{description: "Each successful reframe builds cumulative trust"},
          %{description: "Defensive or argumentative responses reset trust to zero"}
        ],
        steps: %{},
        tags: ["training", "empathy", "reframing", "communication-skills"],
        glossary_terms: ["empathy", "active-listening", "de-escalation", "rapport-building"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/empathy-reframing-toolkit.md"
      },
      %{
        slug: "trust-trajectory-models",
        name: "Trust Trajectory Modeling Training",
        category: "training",
        scenario_type: "trust_trajectory_models",
        difficulty: "advanced",
        duration_minutes: 40,
        total_steps: 5,
        time_limit_seconds: 240,
        briefing:
          "This advanced training module teaches you to recognize and influence trust trajectories in " <>
            "real-time during crisis negotiations. You will work through a prolonged hostage scenario " <>
            "where the trust level between you and the subject fluctuates based on your decisions. " <>
            "A visible trust meter and trajectory graph provide feedback. Your goal is to build trust " <>
            "from hostile to cooperative across five negotiation phases.",
        objectives: [
          %{description: "Identify verbal and behavioral indicators of trust level changes"},
          %{description: "Map trust-building and trust-breaking patterns in your responses"},
          %{description: "Navigate trust setbacks without losing cumulative progress"},
          %{description: "Achieve and maintain cooperative trust level for resolution"},
          %{description: "Analyze the trust trajectory post-scenario for pattern recognition"}
        ],
        rules: [
          %{description: "Trust builds slowly but can collapse rapidly from a single error"},
          %{description: "The subject tests your sincerity at each trust threshold"},
          %{description: "Broken promises permanently reduce maximum achievable trust"},
          %{description: "Consistency in behavior builds trust faster than grand gestures"},
          %{description: "Cultural and personal factors modify the trust-building rate"}
        ],
        steps: %{},
        tags: ["training", "trust-building", "behavioral-modeling", "advanced-negotiation"],
        glossary_terms: ["rapport-building", "active-listening", "negotiation-tactics", "empathy"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/trust-trajectory-models.md"
      },
      %{
        slug: "gign-fbi-manual-augmentation",
        name: "GIGN/FBI Manual Augmentation Scenarios",
        category: "law_enforcement",
        scenario_type: "gign_fbi_manual_augmentation",
        difficulty: "expert",
        duration_minutes: 60,
        total_steps: 6,
        time_limit_seconds: 360,
        briefing:
          "This expert-level module presents scenarios derived from declassified GIGN and FBI crisis " <>
            "intervention case studies. You will face a fortified compound standoff involving a religious " <>
            "group refusing to surrender, with women and children inside. Historical parallels include " <>
            "Waco and the GIGN Ouvea cave operation. Your decisions must balance tactical pressure with " <>
            "patient negotiation, drawing on lessons from documented successes and failures.",
        objectives: [
          %{description: "Apply GIGN progressive pressure methodology appropriately"},
          %{description: "Implement FBI behavioral change stairway model in extended standoff"},
          %{description: "Balance tactical positioning with negotiation space preservation"},
          %{description: "Protect non-combatant lives inside the compound"},
          %{description: "Manage extended timeline fatigue for your team and the subjects"},
          %{description: "Achieve resolution without replicating historical failures"}
        ],
        rules: [
          %{description: "Historical case parallels provide lessons but each situation is unique"},
          %{description: "Group dynamics inside the compound are influenced by a charismatic leader"},
          %{description: "Children inside create absolute constraints on tactical options"},
          %{description: "Extended standoffs erode both negotiator and subject decision quality"},
          %{description: "Media and political pressure intensify as the standoff continues"}
        ],
        steps: %{},
        tags: ["law-enforcement", "standoff", "gign", "fbi", "compound"],
        glossary_terms: ["crisis-intervention", "hostage-negotiation", "negotiation-tactics", "psychological-profiling"],
        academy_topics: ["CognitiveLoadCrisisManagement"],
        source_document: "docs/applications/crisis-intervention-negotiation/gign-fbi-manual-augmentation.md"
      }
    ]
  end
end
