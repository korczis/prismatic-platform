defmodule Prismatic.Repo.Migrations.CreateRateLimitEntriesTable do
  use Ecto.Migration

  def up do
    create table(:rate_limit_entries, primary_key: false) do
      add :key, :string, size: 255, primary_key: true, null: false
      add :value, :binary, null: false
      add :expires_at, :utc_datetime
      add :created_at, :utc_datetime, null: false, default: fragment("NOW()")
      add :updated_at, :utc_datetime, null: false, default: fragment("NOW()")
    end

    # Index for cleanup queries
    create index(:rate_limit_entries, [:expires_at],
      name: :rate_limit_entries_expires_at_index,
      where: "expires_at IS NOT NULL"
    )

    # Index for updated_at to help with cache invalidation
    create index(:rate_limit_entries, [:updated_at], name: :rate_limit_entries_updated_at_index)

    # Trigger to automatically update updated_at
    execute """
    CREATE OR REPLACE FUNCTION update_updated_at_column()
    RETURNS TRIGGER AS $$
    BEGIN
      NEW.updated_at = NOW();
      RETURN NEW;
    END;
    $$ LANGUAGE 'plpgsql';
    """

    execute """
    CREATE TRIGGER update_rate_limit_entries_updated_at
    BEFORE UPDATE ON rate_limit_entries
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_rate_limit_entries_updated_at ON rate_limit_entries;"
    execute "DROP FUNCTION IF EXISTS update_updated_at_column();"
    drop table(:rate_limit_entries)
  end
end