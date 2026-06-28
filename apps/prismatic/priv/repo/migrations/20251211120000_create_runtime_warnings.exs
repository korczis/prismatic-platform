defmodule Prismatic.Repo.Migrations.CreateRuntimeWarnings do
  use Ecto.Migration

  def change do
    create table(:runtime_warnings, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:message, :text, null: false)
      add(:message_hash, :string, null: false)

      add(
        :category,
        :string,
        null: false,
        default: "general"
      )

      add(:source_file, :string)
      add(:source_line, :integer)
      add(:source_function, :string)
      add(:module, :string)

      add(:metadata, :map, default: %{})

      add(:count, :integer, null: false, default: 1)
      add(:first_seen_at, :utc_datetime, null: false)
      add(:last_seen_at, :utc_datetime, null: false)

      add(:status, :string, null: false, default: "new")
      add(:fix_attempts, :integer, null: false, default: 0)
      add(:last_fix_attempt_at, :utc_datetime)
      add(:fixed_by, :string)
      add(:fix_commit, :string)

      timestamps(type: :utc_datetime)
    end

    # Index for fast lookup by message hash (deduplication)
    create(unique_index(:runtime_warnings, [:message_hash]))

    # Index for filtering by category
    create(index(:runtime_warnings, [:category]))

    # Index for filtering by status
    create(index(:runtime_warnings, [:status]))

    # Index for time-based queries
    create(index(:runtime_warnings, [:first_seen_at]))
    create(index(:runtime_warnings, [:last_seen_at]))

    # Index for source file lookups
    create(index(:runtime_warnings, [:source_file]))

    # Composite index for common query patterns
    create(index(:runtime_warnings, [:category, :status]))
    create(index(:runtime_warnings, [:status, :last_seen_at]))
  end
end
