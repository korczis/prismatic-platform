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
      }
    ]
  end
end
