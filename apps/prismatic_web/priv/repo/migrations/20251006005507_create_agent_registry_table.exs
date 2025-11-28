defmodule PrismaticWeb.Repo.Migrations.CreateAgentRegistryTable do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:agent_registry, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:agent_key, :string, null: false)
      add(:name, :string, null: false)
      add(:type, :string, null: false)
      add(:status, :string, default: "active")
      add(:version, :string)
      add(:capabilities, :map)
      add(:configuration, :map)
      add(:metadata, :map)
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

    create_if_not_exists(unique_index(:agent_registry, [:agent_key]))
    create_if_not_exists(index(:agent_registry, [:type]))
    create_if_not_exists(index(:agent_registry, [:status]))
    create_if_not_exists(index(:agent_registry, [:specialization_domain]))
    create_if_not_exists(index(:agent_registry, [:parent_agent_id]))
    create_if_not_exists(index(:agent_registry, [:health_score]))
    create_if_not_exists(index(:agent_registry, [:last_health_check_at]))
  end
end
