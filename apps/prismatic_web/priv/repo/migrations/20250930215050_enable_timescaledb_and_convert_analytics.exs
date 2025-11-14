defmodule Prismatic.Repo.Migrations.EnableTimescaledbAndConvertAnalytics do
  @moduledoc false
  use Ecto.Migration

  def up do
    # No-op migration - TimescaleDB is not available on Fly.io PostgreSQL
    # This migration is a placeholder to satisfy the migration history
    # Original functionality would have enabled TimescaleDB extension
    # but we're skipping it for compatibility with managed PostgreSQL services
  end

  def down do
    # No-op for rollback as well
  end
end
