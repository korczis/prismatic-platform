defmodule Prismatic.Repo.Migrations.CreateDurablePromptQueue do
  use Ecto.Migration

  def change do
    # Create the durable prompt queue table
    create table(:prompt_queue, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:uuid, :uuid, null: false)
      # "prompt_ide" | "api" | "scheduler"
      add(:source, :string, null: false)
      # llm client alias
      add(:client, :string, null: false)
      add(:priority, :integer, null: false, default: 100)
      add(:status, :string, null: false, default: "queued")
      # {prompt, params, context...}
      add(:payload, :map, null: false)
      # optional
      add(:result, :map)
      # optional
      add(:error, :map)
      add(:attempt, :integer, null: false, default: 0)
      add(:locked_by, :string)
      add(:locked_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes for efficient queue operations
    create(unique_index(:prompt_queue, [:uuid]))
    create(index(:prompt_queue, [:status, :priority, :inserted_at]))
    create(index(:prompt_queue, [:locked_by, :locked_at]))
    create(index(:prompt_queue, [:source]))
    create(index(:prompt_queue, [:client]))

    # Create audit table for queue item runs
    create table(:prompt_queue_runs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:queue_item_uuid, :uuid, null: false)
      add(:status, :string, null: false)
      add(:started_at, :utc_datetime_usec)
      add(:finished_at, :utc_datetime_usec)
      add(:metrics, :map)
      add(:log, :map)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:prompt_queue_runs, [:queue_item_uuid]))
    create(index(:prompt_queue_runs, [:status, :inserted_at]))
  end
end
