defmodule Prismatic.Repo.Migrations.CreateCrisisManagementTables do
  @moduledoc """
  Comprehensive Crisis Management Database Schema Migration

  Creates tables for crisis simulation training, negotiation exercises, and
  user progress persistence:
  - crisis_scenario_templates: Reusable scenario definitions (9 built-in + extensible)
  - crisis_exercises: Active/completed exercise instances with state snapshots
  - crisis_decisions: Individual decisions made during exercises
  - crisis_negotiations: Negotiation session records with opponent modeling
  - crisis_ics_assignments: ICS role assignments for emergency exercises
  - crisis_resource_deployments: Resource deployment records with effectiveness
  - crisis_communications: Inter-agency communication log
  - crisis_user_progress: Persistent user progress (replaces ETS-backed ProgressTracker)
  - crisis_user_badges: Badge awards (replaces ETS-backed BadgeSystem)
  - crisis_replays: Scenario replay data with timeline and analysis
  """

  use Ecto.Migration

  def up do
    # ──────────────────────────────────────────────────────────────────
    # 1. crisis_scenario_templates
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_scenario_templates, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:slug, :string, null: false)
      add(:name, :string, null: false)
      add(:category, :string, null: false)
      add(:scenario_type, :string, null: false)
      add(:difficulty, :string, null: false)
      add(:duration_minutes, :integer, null: false)
      add(:total_steps, :integer, null: false)
      add(:time_limit_seconds, :integer, null: false)
      add(:briefing, :text, null: false)
      add(:objectives, :map, null: false, default: fragment("'[]'::jsonb"))
      add(:rules, :map, null: false, default: fragment("'[]'::jsonb"))
      add(:steps, :map, null: false, default: fragment("'{}'::jsonb"))
      add(:metadata, :map, default: %{})
      add(:glossary_terms, :map, default: fragment("'[]'::jsonb"))
      add(:academy_topics, :map, default: fragment("'[]'::jsonb"))
      add(:lab_integrations, :map, default: fragment("'[]'::jsonb"))
      add(:tags, {:array, :string}, default: [])
      add(:source_document, :string)
      add(:is_active, :boolean, default: true, null: false)

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:crisis_scenario_templates, [:slug]))
    create(index(:crisis_scenario_templates, [:category]))
    create(index(:crisis_scenario_templates, [:scenario_type]))
    create(index(:crisis_scenario_templates, [:is_active]))
    create(index(:crisis_scenario_templates, [:difficulty]))
    create(index(:crisis_scenario_templates, [:category, :is_active]))

    # ──────────────────────────────────────────────────────────────────
    # 2. crisis_exercises
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_exercises, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :template_id,
        references(:crisis_scenario_templates, on_delete: :nilify_all, type: :binary_id)
      )

      add(:user_id, :string, null: false)
      add(:scenario_type, :string, null: false)
      add(:status, :string, null: false, default: "pending")
      add(:current_step, :integer, null: false, default: 1)
      add(:score, :integer, null: false, default: 0)
      add(:trust_level, :integer, null: false, default: 50)
      add(:time_elapsed_seconds, :integer, null: false, default: 0)
      add(:state_data, :map, default: %{})
      add(:metadata, :map, default: %{})
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    create(index(:crisis_exercises, [:user_id]))
    create(index(:crisis_exercises, [:template_id]))
    create(index(:crisis_exercises, [:status]))
    create(index(:crisis_exercises, [:scenario_type]))
    create(index(:crisis_exercises, [:user_id, :status]))
    create(index(:crisis_exercises, [:user_id, :scenario_type]))

    # ──────────────────────────────────────────────────────────────────
    # 3. crisis_decisions
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_decisions, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :exercise_id,
        references(:crisis_exercises, on_delete: :delete_all, type: :binary_id),
        null: false
      )

      add(:step_number, :integer, null: false)
      add(:option_id, :string, null: false)
      add(:option_text, :text)
      add(:risk_level, :string, null: false)
      add(:consequence_type, :string, null: false)
      add(:consequence_text, :text)
      add(:impact, :string, null: false)
      add(:score_impact, :integer, null: false, default: 0)
      add(:trust_delta, :integer, null: false, default: 0)
      add(:response_time_ms, :integer)
      add(:metadata, :map, default: %{})
      add(:decided_at, :utc_datetime, null: false)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create(index(:crisis_decisions, [:exercise_id]))
    create(index(:crisis_decisions, [:exercise_id, :step_number]))

    # ──────────────────────────────────────────────────────────────────
    # 4. crisis_negotiations
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_negotiations, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :exercise_id,
        references(:crisis_exercises, on_delete: :nilify_all, type: :binary_id)
      )

      add(:user_id, :string, null: false)
      add(:negotiation_type, :string, null: false)
      add(:status, :string, null: false, default: "active")
      add(:total_rounds, :integer, null: false)
      add(:current_round, :integer, null: false, default: 0)
      add(:time_limit_seconds, :integer, null: false)
      add(:opponent_profile, :map, null: false, default: %{})
      add(:available_techniques, :map, default: fragment("'[]'::jsonb"))
      add(:cultural_factors, :map, default: fragment("'[]'::jsonb"))
      add(:relationship_score, :integer, null: false, default: 50)
      add(:outcome, :string)
      add(:negotiation_history, :map, default: fragment("'[]'::jsonb"))
      add(:metadata, :map, default: %{})
      add(:started_at, :utc_datetime, null: false)
      add(:concluded_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    create(index(:crisis_negotiations, [:user_id]))
    create(index(:crisis_negotiations, [:exercise_id]))
    create(index(:crisis_negotiations, [:user_id, :status]))
    create(index(:crisis_negotiations, [:negotiation_type]))

    # ──────────────────────────────────────────────────────────────────
    # 5. crisis_ics_assignments
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_ics_assignments, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :exercise_id,
        references(:crisis_exercises, on_delete: :delete_all, type: :binary_id),
        null: false
      )

      add(:position, :string, null: false)
      add(:person_name, :string, null: false)
      add(:agency, :string, null: false)
      add(:status, :string, null: false, default: "active")
      add(:assigned_at, :utc_datetime, null: false)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create(index(:crisis_ics_assignments, [:exercise_id]))
    create(index(:crisis_ics_assignments, [:exercise_id, :position]))

    # ──────────────────────────────────────────────────────────────────
    # 6. crisis_resource_deployments
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_resource_deployments, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :exercise_id,
        references(:crisis_exercises, on_delete: :delete_all, type: :binary_id),
        null: false
      )

      add(:resource_type, :string, null: false)
      add(:quantity, :integer, null: false, default: 1)
      add(:location, :string, null: false)
      add(:response_time_minutes, :integer)
      add(:effectiveness_percent, :integer)
      add(:confidence_impact, :integer, default: 0)
      add(:deployed_at, :utc_datetime, null: false)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create(index(:crisis_resource_deployments, [:exercise_id]))
    create(index(:crisis_resource_deployments, [:exercise_id, :resource_type]))

    # ──────────────────────────────────────────────────────────────────
    # 7. crisis_communications
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_communications, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :exercise_id,
        references(:crisis_exercises, on_delete: :delete_all, type: :binary_id),
        null: false
      )

      add(:from_agency, :string, null: false)
      add(:to_agency, :string, null: false)
      add(:content, :text, null: false)
      add(:priority, :string, null: false, default: "normal")
      add(:delivery_status, :string, null: false, default: "sent")
      add(:sent_at, :utc_datetime, null: false)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create(index(:crisis_communications, [:exercise_id]))
    create(index(:crisis_communications, [:exercise_id, :priority]))

    # ──────────────────────────────────────────────────────────────────
    # 8. crisis_user_progress
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_user_progress, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:user_id, :string, null: false)
      add(:total_points, :integer, null: false, default: 0)
      add(:completed_scenarios, :integer, null: false, default: 0)
      add(:scenario_scores, :map, null: false, default: %{})
      add(:scenario_attempts, :map, null: false, default: %{})
      add(:level, :integer, null: false, default: 1)
      add(:experience_points, :integer, null: false, default: 0)
      add(:last_activity_at, :utc_datetime)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:crisis_user_progress, [:user_id]))

    # ──────────────────────────────────────────────────────────────────
    # 9. crisis_user_badges
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_user_badges, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:user_id, :string, null: false)
      add(:badge_id, :string, null: false)
      add(:badge_name, :string, null: false)
      add(:badge_description, :text)
      add(:badge_icon, :string)
      add(:points_awarded, :integer, null: false, default: 0)
      add(:earned_at, :utc_datetime, null: false)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create(
      unique_index(:crisis_user_badges, [:user_id, :badge_id],
        name: :crisis_user_badges_user_badge_idx
      )
    )

    create(index(:crisis_user_badges, [:user_id]))

    # ──────────────────────────────────────────────────────────────────
    # 10. crisis_replays
    # ──────────────────────────────────────────────────────────────────
    create table(:crisis_replays, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :exercise_id,
        references(:crisis_exercises, on_delete: :delete_all, type: :binary_id),
        null: false
      )

      add(:decisions, :map, null: false, default: fragment("'[]'::jsonb"))
      add(:timeline, :map, null: false, default: fragment("'[]'::jsonb"))
      add(:analysis, :map, null: false, default: %{})
      add(:metadata, :map, default: %{})
      add(:generated_at, :utc_datetime, null: false)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create(unique_index(:crisis_replays, [:exercise_id]))
  end

  def down do
    drop_if_exists(table(:crisis_replays))
    drop_if_exists(table(:crisis_user_badges))
    drop_if_exists(table(:crisis_user_progress))
    drop_if_exists(table(:crisis_communications))
    drop_if_exists(table(:crisis_resource_deployments))
    drop_if_exists(table(:crisis_ics_assignments))
    drop_if_exists(table(:crisis_negotiations))
    drop_if_exists(table(:crisis_decisions))
    drop_if_exists(table(:crisis_exercises))
    drop_if_exists(table(:crisis_scenario_templates))
  end
end
