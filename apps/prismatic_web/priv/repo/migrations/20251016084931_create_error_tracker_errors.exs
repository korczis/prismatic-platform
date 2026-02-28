defmodule PrismaticWeb.Repo.Migrations.CreateErrorTrackerErrors do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:error_tracker_errors, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:message, :string, null: false)
      add(:stacktrace, :text)
      add(:source, :string)
      add(:context, :map)
      add(:occurred_at, :utc_datetime_usec, null: false)

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:error_tracker_errors, [:occurred_at]))
  end
end
