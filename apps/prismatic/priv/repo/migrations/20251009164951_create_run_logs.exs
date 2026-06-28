defmodule Prismatic.Repo.Migrations.CreateRunLogs do
  use Ecto.Migration

  def change do
    create table(:run_logs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:persona_id, references(:personas, type: :binary_id, on_delete: :delete_all))

      add(:action, :string, null: false)
      # Action type: "post_created", "post_published", "trait_updated", etc.

      add(:input, :map, default: %{})
      # Input parameters for the action

      add(:output, :map, default: %{})
      # Output/result of the action

      add(:duration_ms, :integer)
      # Execution duration in milliseconds

      add(:status, :string, default: "success", null: false)
      # Status: "success", "error", "warning"

      add(:error, :text)
      # Error message if status is "error"

      add(:metadata, :map, default: %{})

      add(:timestamp, :utc_datetime, null: false)

      timestamps(type: :utc_datetime)
    end

    create(index(:run_logs, [:persona_id]))
    create(index(:run_logs, [:action]))
    create(index(:run_logs, [:status]))
    create(index(:run_logs, [:timestamp]))
  end
end
