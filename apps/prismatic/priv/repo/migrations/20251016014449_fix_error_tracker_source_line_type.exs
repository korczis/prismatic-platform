defmodule Prismatic.Repo.Migrations.FixErrorTrackerSourceLineType do
  use Ecto.Migration

  def change do
    # Fix source_line column type to allow file:line format (e.g., "lib/plug/conn.ex:1785")
    # ErrorTracker library expects this to be a string, not an integer
    alter table(:error_tracker_errors) do
      modify :source_line, :string, from: :integer
    end

    alter table(:error_tracker_occurrences) do
      modify :source_line, :string, from: :integer
    end
  end
end
