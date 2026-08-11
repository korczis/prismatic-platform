defmodule Prismatic.Repo.Migrations.CreateErrorTrackerTables do
  use Ecto.Migration

  def change do
    create table(:error_tracker_errors, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:kind, :string, null: false)
      add(:reason, :text, null: false)
      add(:message, :text)
      add(:source_file, :string)
      add(:source_line, :integer)
      add(:source_function, :string)
      add(:context, :map, default: %{})
      add(:status, :string, default: "unresolved")
      add(:fingerprint, :string, null: false)
      add(:first_seen_at, :utc_datetime, null: false)
      add(:last_seen_at, :utc_datetime, null: false)
      add(:resolved_at, :utc_datetime)
      add(:resolved_by, :string)
      add(:count, :integer, default: 1)

      timestamps(type: :utc_datetime)
    end

    create table(:error_tracker_occurrences, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:error_id, references(:error_tracker_errors, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:kind, :string, null: false)
      add(:reason, :text, null: false)
      add(:message, :text)
      add(:stacktrace, :text)
      add(:source_file, :string)
      add(:source_line, :integer)
      add(:source_function, :string)
      add(:context, :map, default: %{})
      add(:user_id, :string)
      add(:request_id, :string)
      add(:url, :string)
      add(:user_agent, :string)
      add(:ip_address, :string)
      add(:occurred_at, :utc_datetime, null: false)

      timestamps(type: :utc_datetime)
    end

    create(index(:error_tracker_errors, [:fingerprint], unique: true))
    create(index(:error_tracker_errors, [:status]))
    create(index(:error_tracker_errors, [:first_seen_at]))
    create(index(:error_tracker_errors, [:last_seen_at]))
    create(index(:error_tracker_errors, [:kind]))

    create(index(:error_tracker_occurrences, [:error_id]))
    create(index(:error_tracker_occurrences, [:occurred_at]))
    create(index(:error_tracker_occurrences, [:request_id]))
    create(index(:error_tracker_occurrences, [:user_id]))
  end
end
