defmodule Prismatic.Repo.Migrations.CreateBlackboardFrames do
  @moduledoc """
  Creates the blackboard_frames table for persistent blackboard storage.

  This table stores blackboard frames which are the core data structures for
  the multi-agent coordination system. Each frame represents a piece of
  knowledge, hypothesis, goal, plan, or result.

  Part of PLAT-1401/1402: Blackboard Persistence Infrastructure
  """

  use Ecto.Migration

  def change do
    create table(:blackboard_frames, primary_key: false) do
      add(:id, :string, size: 255, primary_key: true)
      add(:frame_type, :string, size: 50, null: false)
      add(:content, :map, null: false)
      add(:metadata, :map, default: %{})
      add(:annotations, {:array, :map}, default: [])
      add(:source, :string, size: 255)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:blackboard_frames, [:frame_type]))
    create(index(:blackboard_frames, [:source]))
    create(index(:blackboard_frames, [:inserted_at]))
    create(index(:blackboard_frames, [:updated_at]))

    # GIN index for JSONB content search
    execute(
      "CREATE INDEX blackboard_frames_content_gin ON blackboard_frames USING GIN (content)",
      "DROP INDEX IF EXISTS blackboard_frames_content_gin"
    )

    # GIN index for JSONB metadata search
    execute(
      "CREATE INDEX blackboard_frames_metadata_gin ON blackboard_frames USING GIN (metadata)",
      "DROP INDEX IF EXISTS blackboard_frames_metadata_gin"
    )

    # Add comments for documentation
    execute(
      "COMMENT ON TABLE blackboard_frames IS 'Persistent storage for blackboard multi-agent coordination frames'"
    )

    execute(
      "COMMENT ON COLUMN blackboard_frames.frame_type IS 'Type: hypothesis, data, goal, plan, result, event, task, trigger_event'"
    )

    execute(
      "COMMENT ON COLUMN blackboard_frames.content IS 'JSONB content of the frame, indexed for fast queries'"
    )
  end
end
