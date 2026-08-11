defmodule Prismatic.Repo.Migrations.CreateSessionContexts do
  use Ecto.Migration

  def change do
    create table(:session_contexts, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Core identification
      add(:investigation_type, :string, null: false)
      add(:identifier, :string, null: false)
      add(:status, :string, null: false)

      # Metadata
      add(:metadata, :map, default: %{})
      add(:tags, {:array, :string}, default: [])

      # Mycelial state (JSONB for fast queries and flexibility)
      add(:ir_state, :map, default: %{})
      add(:detection_state, :map, default: %{})
      add(:blackboard_state, :map, default: %{})
      add(:pipeline_state, :map, default: %{})

      # Progress tracking
      add(:progress_percentage, :integer, default: 0)
      add(:current_phase, :string)
      add(:error_message, :text)

      # Timing
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:duration_ms, :integer)

      timestamps(type: :utc_datetime)
    end

    # Indexes for common queries
    create(index(:session_contexts, [:investigation_type]))
    create(index(:session_contexts, [:identifier]))
    create(index(:session_contexts, [:status]))
    create(index(:session_contexts, [:started_at]))
    create(index(:session_contexts, [:tags], using: :gin))

    # GIN indexes for JSONB fields (enables fast mycelial state queries)
    create(index(:session_contexts, [:ir_state], using: :gin))
    create(index(:session_contexts, [:detection_state], using: :gin))
    create(index(:session_contexts, [:blackboard_state], using: :gin))
    create(index(:session_contexts, [:pipeline_state], using: :gin))
  end
end
