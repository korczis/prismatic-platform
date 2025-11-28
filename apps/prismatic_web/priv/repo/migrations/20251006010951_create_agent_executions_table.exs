defmodule PrismaticWeb.Repo.Migrations.CreateAgentExecutionsTable do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:agent_executions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:execution_id, :string, null: false)
      add(:agent_id, references(:agent_registry, type: :binary_id, on_delete: :delete_all), null: false)
      add(:task_type, :string, null: false)
      add(:status, :string, null: false)
      add(:duration_ms, :integer)
      add(:started_at, :utc_datetime_usec, null: false)
      add(:completed_at, :utc_datetime_usec)
      add(:error_message, :text)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(unique_index(:agent_executions, [:execution_id]))
    create_if_not_exists(index(:agent_executions, [:agent_id]))
    create_if_not_exists(index(:agent_executions, [:status]))
    create_if_not_exists(index(:agent_executions, [:started_at]))
    create_if_not_exists(index(:agent_executions, [:task_type]))
  end
end
