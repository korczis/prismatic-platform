defmodule Prismatic.Repo.Migrations.CreateAgentRegistryTable do
  use Ecto.Migration

  def change do
    # Create agent_registry table
    create table(:agent_registry, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:agent_key, :string, null: false)
      add(:name, :string, null: false)
      add(:type, :string, null: false)
      add(:status, :string, default: "active")
      add(:version, :string, default: "1.0.0")
      add(:capabilities, :map, default: %{})
      add(:configuration, :map, default: %{})
      add(:metadata, :map, default: %{})
      add(:parent_agent_id, :binary_id)
      add(:hierarchy_level, :integer, default: 0)
      add(:specialization_domain, :string)
      add(:total_executions, :integer, default: 0)
      add(:successful_executions, :integer, default: 0)
      add(:failed_executions, :integer, default: 0)
      add(:avg_execution_time_ms, :float)
      add(:last_health_check_at, :utc_datetime_usec)
      add(:last_execution_at, :utc_datetime_usec)
      add(:health_score, :float, default: 1.0)

      timestamps(type: :utc_datetime_usec)
    end

    # Create agent_executions table
    create table(:agent_executions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:execution_id, :string, null: false)

      add(:agent_id, references(:agent_registry, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:task_type, :string, null: false)
      add(:status, :string, null: false)
      add(:duration_ms, :integer)
      add(:started_at, :utc_datetime_usec, null: false)
      add(:completed_at, :utc_datetime_usec)
      add(:error_message, :text)

      timestamps(type: :utc_datetime_usec)
    end

    # Create apps_registry table (separate from agent_registry)
    create table(:apps_registry, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:slug, :string, null: false)
      add(:name, :string, null: false)
      add(:summary, :string)
      add(:description, :text)
      add(:version, :string, default: "1.0.0")
      add(:status, :string, default: "active")
      add(:route, :string, null: false)
      add(:icon, :string)
      add(:tags, {:array, :string}, default: [])
      add(:capabilities, {:array, :string}, default: [])
      add(:classification_level, :string, default: "public")
      add(:metadata, :map, default: %{})
      add(:config, :map, default: %{})

      # Metrics and analytics
      add(:usage_count, :integer, default: 0)
      add(:avg_response_time_ms, :float)
      add(:success_rate, :float, default: 1.0)
      add(:user_rating, :float)
      add(:total_ratings, :integer, default: 0)

      # Deployment and health
      add(:health_status, :string, default: "healthy")
      add(:last_health_check_at, :utc_datetime_usec)
      add(:deployment_status, :string, default: "deployed")
      add(:last_deployed_at, :utc_datetime_usec)

      # Ownership and management
      add(:created_by, :binary_id)
      add(:maintained_by, :binary_id)

      # Feature flags
      add(:is_featured, :boolean, default: false)
      add(:is_beta, :boolean, default: false)
      add(:is_deprecated, :boolean, default: false)
      add(:requires_auth, :boolean, default: true)

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for agent_registry
    create(unique_index(:agent_registry, [:agent_key]))
    create(index(:agent_registry, [:type]))
    create(index(:agent_registry, [:status]))
    create(index(:agent_registry, [:parent_agent_id]))
    create(index(:agent_registry, [:hierarchy_level]))
    create(index(:agent_registry, [:specialization_domain]))
    create(index(:agent_registry, [:last_execution_at]))
    create(index(:agent_registry, [:health_score]))

    # Indexes for agent_executions
    create(index(:agent_executions, [:agent_id]))
    create(index(:agent_executions, [:execution_id]))
    create(index(:agent_executions, [:task_type]))
    create(index(:agent_executions, [:status]))
    create(index(:agent_executions, [:started_at]))

    # Indexes for apps_registry
    create(unique_index(:apps_registry, [:slug]))
    create(unique_index(:apps_registry, [:route]))
    create(index(:apps_registry, [:status]))
    create(index(:apps_registry, [:classification_level]))
    create(index(:apps_registry, [:capabilities], using: :gin))
    create(index(:apps_registry, [:tags], using: :gin))
    create(index(:apps_registry, [:is_featured]))
    create(index(:apps_registry, [:health_status]))
    create(index(:apps_registry, [:deployment_status]))
    create(index(:apps_registry, [:created_by]))
    create(index(:apps_registry, [:maintained_by]))
    create(index(:apps_registry, [:usage_count]))
    create(index(:apps_registry, [:user_rating]))
    create(index(:apps_registry, [:inserted_at]))
  end
end
