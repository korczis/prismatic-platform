defmodule PrismaticWeb.Repo.Migrations.CreateSocietiesTables do
  @moduledoc false
  use Ecto.Migration

  def change do
    # Core societies table - extends llm_societies with Society Coordinator features
    create_if_not_exists table(:societies, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:llm_society_id, references(:llm_societies, type: :binary_id, on_delete: :delete_all))
      add(:name, :string, null: false)
      add(:type, :string, null: false, default: "custom")
      add(:status, :string, null: false, default: "created")
      add(:description, :text)
      add(:goals, {:array, :string}, default: [])
      add(:capabilities, {:array, :string}, default: [])
      add(:configuration, :map, default: %{})
      add(:metadata, :map, default: %{})

      # Performance metrics
      add(:total_tasks, :integer, default: 0)
      add(:completed_tasks, :integer, default: 0)
      add(:failed_tasks, :integer, default: 0)
      add(:avg_completion_time_ms, :bigint)
      add(:last_active_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:societies, [:llm_society_id]))
    create_if_not_exists(index(:societies, [:name]))
    create_if_not_exists(index(:societies, [:type]))
    create_if_not_exists(index(:societies, [:status]))
    create_if_not_exists(index(:societies, [:last_active_at]))
    create_if_not_exists(index(:societies, [:capabilities], using: "gin"))
    create_if_not_exists(index(:societies, [:goals], using: "gin"))

    # Society agents - agent membership and role assignments within societies
    create_if_not_exists table(:society_agents, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:society_id, references(:societies, type: :binary_id, on_delete: :delete_all), null: false)
      # References external agent system
      add(:agent_id, :string, null: false)
      add(:role, :string, null: false, default: "worker")
      add(:status, :string, null: false, default: "active")
      add(:capabilities, {:array, :string}, default: [])
      add(:configuration, :map, default: %{})
      add(:metadata, :map, default: %{})

      # Performance tracking
      add(:tasks_completed, :integer, default: 0)
      add(:tasks_failed, :integer, default: 0)
      add(:contribution_score, :decimal, precision: 5, scale: 3)
      add(:joined_at, :utc_datetime_usec, null: false)
      add(:last_active_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:society_agents, [:society_id]))
    create_if_not_exists(index(:society_agents, [:agent_id]))
    create_if_not_exists(index(:society_agents, [:role]))
    create_if_not_exists(index(:society_agents, [:status]))
    create_if_not_exists(index(:society_agents, [:last_active_at]))
    create_if_not_exists(index(:society_agents, [:capabilities], using: "gin"))
    create_if_not_exists(unique_index(:society_agents, [:society_id, :agent_id]))

    # Society workflows - workflow definitions with execution patterns and dependencies
    create_if_not_exists table(:society_workflows, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:society_id, references(:societies, type: :binary_id, on_delete: :delete_all), null: false)
      add(:name, :string, null: false)
      add(:description, :text)
      add(:version, :string, null: false, default: "1.0.0")
      add(:status, :string, null: false, default: "draft")

      # Workflow definition
      # JSON workflow definition
      add(:definition, :map, null: false)
      add(:execution_pattern, :string, null: false, default: "sequential")
      add(:dependencies, {:array, :binary_id}, default: [])
      add(:required_capabilities, {:array, :string}, default: [])
      add(:configuration, :map, default: %{})
      add(:metadata, :map, default: %{})

      # Performance metrics
      add(:execution_count, :integer, default: 0)
      add(:success_count, :integer, default: 0)
      add(:failure_count, :integer, default: 0)
      add(:avg_execution_time_ms, :bigint)
      add(:last_executed_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:society_workflows, [:society_id]))
    create_if_not_exists(index(:society_workflows, [:name]))
    create_if_not_exists(index(:society_workflows, [:status]))
    create_if_not_exists(index(:society_workflows, [:version]))
    create_if_not_exists(index(:society_workflows, [:execution_pattern]))
    create_if_not_exists(index(:society_workflows, [:last_executed_at]))
    create_if_not_exists(index(:society_workflows, [:required_capabilities], using: "gin"))
    create_if_not_exists(index(:society_workflows, [:dependencies], using: "gin"))
    create_if_not_exists(unique_index(:society_workflows, [:society_id, :name, :version]))

    # Society tasks - individual task management with assignment and status tracking
    create_if_not_exists table(:society_tasks, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:society_id, references(:societies, type: :binary_id, on_delete: :delete_all), null: false)
      add(:workflow_id, references(:society_workflows, type: :binary_id, on_delete: :nilify_all))
      add(:parent_task_id, references(:society_tasks, type: :binary_id, on_delete: :nilify_all))

      add(:title, :string, null: false)
      add(:description, :text)
      add(:status, :string, null: false, default: "pending")
      add(:priority, :string, null: false, default: "normal")
      add(:type, :string, null: false, default: "general")

      # Task definition and requirements
      add(:requirements, :map, default: %{})
      add(:plan, :map)
      add(:result, :map)
      add(:assigned_agents, {:array, :string}, default: [])
      add(:dependencies, {:array, :binary_id}, default: [])
      add(:configuration, :map, default: %{})
      add(:metadata, :map, default: %{})

      # Progress tracking
      add(:progress_percentage, :integer, default: 0)
      add(:estimated_duration_ms, :bigint)
      add(:actual_duration_ms, :bigint)
      add(:started_at, :utc_datetime_usec)
      add(:completed_at, :utc_datetime_usec)
      add(:deadline_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:society_tasks, [:society_id]))
    create_if_not_exists(index(:society_tasks, [:workflow_id]))
    create_if_not_exists(index(:society_tasks, [:parent_task_id]))
    create_if_not_exists(index(:society_tasks, [:status]))
    create_if_not_exists(index(:society_tasks, [:priority]))
    create_if_not_exists(index(:society_tasks, [:type]))
    create_if_not_exists(index(:society_tasks, [:started_at]))
    create_if_not_exists(index(:society_tasks, [:completed_at]))
    create_if_not_exists(index(:society_tasks, [:deadline_at]))
    create_if_not_exists(index(:society_tasks, [:assigned_agents], using: "gin"))
    create_if_not_exists(index(:society_tasks, [:dependencies], using: "gin"))

    # Society executions - workflow execution instances with progress and results
    create_if_not_exists table(:society_executions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:society_id, references(:societies, type: :binary_id, on_delete: :delete_all), null: false)
      add(:workflow_id, references(:society_workflows, type: :binary_id, on_delete: :delete_all), null: false)
      add(:parent_execution_id, references(:society_executions, type: :binary_id, on_delete: :nilify_all))

      add(:status, :string, null: false, default: "pending")
      add(:execution_mode, :string, null: false, default: "normal")
      add(:trigger_type, :string, null: false, default: "manual")
      add(:trigger_data, :map, default: %{})

      # Execution context and state
      add(:context, :map, default: %{})
      add(:state, :map, default: %{})
      add(:result, :map)
      add(:error_details, :map)
      add(:configuration, :map, default: %{})
      add(:metadata, :map, default: %{})

      # Progress and performance tracking
      add(:progress_percentage, :integer, default: 0)
      add(:steps_total, :integer, default: 0)
      add(:steps_completed, :integer, default: 0)
      add(:steps_failed, :integer, default: 0)
      add(:participating_agents, {:array, :string}, default: [])

      # Timing
      add(:started_at, :utc_datetime_usec)
      add(:completed_at, :utc_datetime_usec)
      add(:estimated_duration_ms, :bigint)
      add(:actual_duration_ms, :bigint)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:society_executions, [:society_id]))
    create_if_not_exists(index(:society_executions, [:workflow_id]))
    create_if_not_exists(index(:society_executions, [:parent_execution_id]))
    create_if_not_exists(index(:society_executions, [:status]))
    create_if_not_exists(index(:society_executions, [:execution_mode]))
    create_if_not_exists(index(:society_executions, [:trigger_type]))
    create_if_not_exists(index(:society_executions, [:started_at]))
    create_if_not_exists(index(:society_executions, [:completed_at]))
    create_if_not_exists(index(:society_executions, [:participating_agents], using: "gin"))

    # Society collaborations - agent collaboration tracking and shared memory management
    create_if_not_exists table(:society_collaborations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:society_id, references(:societies, type: :binary_id, on_delete: :delete_all), null: false)
      add(:execution_id, references(:society_executions, type: :binary_id, on_delete: :delete_all))
      add(:task_id, references(:society_tasks, type: :binary_id, on_delete: :delete_all))

      add(:collaboration_type, :string, null: false, default: "task_sharing")
      add(:status, :string, null: false, default: "active")
      # Agent IDs
      add(:participants, {:array, :string}, null: false)
      # Lead agent ID
      add(:coordinator_agent, :string)

      # Collaboration data and shared memory
      add(:shared_context, :map, default: %{})
      add(:shared_memory, :map, default: %{})
      add(:communication_log, {:array, :map}, default: [])
      add(:decisions, {:array, :map}, default: [])
      add(:configuration, :map, default: %{})
      add(:metadata, :map, default: %{})

      # Performance metrics
      add(:interaction_count, :integer, default: 0)
      add(:decision_count, :integer, default: 0)
      add(:consensus_score, :decimal, precision: 5, scale: 3)
      add(:efficiency_score, :decimal, precision: 5, scale: 3)

      # Timing
      add(:started_at, :utc_datetime_usec, null: false)
      add(:ended_at, :utc_datetime_usec)
      add(:last_interaction_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:society_collaborations, [:society_id]))
    create_if_not_exists(index(:society_collaborations, [:execution_id]))
    create_if_not_exists(index(:society_collaborations, [:task_id]))
    create_if_not_exists(index(:society_collaborations, [:collaboration_type]))
    create_if_not_exists(index(:society_collaborations, [:status]))
    create_if_not_exists(index(:society_collaborations, [:coordinator_agent]))
    create_if_not_exists(index(:society_collaborations, [:started_at]))
    create_if_not_exists(index(:society_collaborations, [:ended_at]))
    create_if_not_exists(index(:society_collaborations, [:last_interaction_at]))
    create_if_not_exists(index(:society_collaborations, [:participants], using: "gin"))

    # Add check constraints for valid enum values
    create(
      constraint(:societies, :valid_type,
        check: "type IN ('osint', 'threat', 'compliance', 'analysis', 'research', 'custom')"
      )
    )

    create(
      constraint(:societies, :valid_status,
        check: "status IN ('created', 'active', 'idle', 'paused', 'archived', 'error')"
      )
    )

    create(
      constraint(:society_agents, :valid_role,
        check: "role IN ('leader', 'specialist', 'worker', 'advisor', 'observer', 'coordinator')"
      )
    )

    create(
      constraint(:society_agents, :valid_status,
        check: "status IN ('active', 'inactive', 'busy', 'unavailable', 'suspended')"
      )
    )

    create(
      constraint(:society_workflows, :valid_status, check: "status IN ('draft', 'active', 'deprecated', 'archived')")
    )

    create(
      constraint(:society_workflows, :valid_execution_pattern,
        check: "execution_pattern IN ('sequential', 'parallel', 'conditional', 'hybrid', 'event_driven')"
      )
    )

    create(
      constraint(:society_tasks, :valid_status,
        check:
          "status IN ('pending', 'planning', 'in_progress', 'review', 'completed', 'failed', 'cancelled', 'blocked')"
      )
    )

    create(
      constraint(:society_tasks, :valid_priority,
        check: "priority IN ('critical', 'high', 'normal', 'low', 'deferred')"
      )
    )

    create(
      constraint(:society_tasks, :valid_progress, check: "progress_percentage >= 0 AND progress_percentage <= 100")
    )

    create(
      constraint(:society_executions, :valid_status,
        check:
          "status IN ('pending', 'initializing', 'running', 'paused', 'completed', 'failed', 'cancelled', 'timeout')"
      )
    )

    create(
      constraint(:society_executions, :valid_execution_mode,
        check: "execution_mode IN ('normal', 'debug', 'simulation', 'test', 'recovery')"
      )
    )

    create(
      constraint(:society_executions, :valid_trigger_type,
        check: "trigger_type IN ('manual', 'scheduled', 'event', 'api', 'webhook', 'dependency')"
      )
    )

    create(
      constraint(:society_executions, :valid_progress, check: "progress_percentage >= 0 AND progress_percentage <= 100")
    )

    create(
      constraint(:society_collaborations, :valid_collaboration_type,
        check:
          "collaboration_type IN ('task_sharing', 'knowledge_sharing', 'decision_making', 'consensus_building', 'peer_review', 'mentoring')"
      )
    )

    create(
      constraint(:society_collaborations, :valid_status,
        check: "status IN ('active', 'paused', 'completed', 'failed', 'cancelled')"
      )
    )

    # Ensure participants array is not empty for collaborations
    create(constraint(:society_collaborations, :participants_not_empty, check: "array_length(participants, 1) > 0"))
  end
end
