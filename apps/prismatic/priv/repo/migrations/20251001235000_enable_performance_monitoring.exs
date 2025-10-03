defmodule Prismatic.Repo.Migrations.EnablePerformanceMonitoring do
  use Ecto.Migration

  @moduledoc """
  Enable PostgreSQL performance monitoring extensions.

  This migration enables:
  - pg_stat_statements: Track execution statistics of all SQL statements
  - pg_trgm: Trigram matching for fast text search

  These extensions are critical for production performance monitoring and optimization.
  """

  def up do
    # Enable pg_stat_statements for query performance tracking
    execute "CREATE EXTENSION IF NOT EXISTS pg_stat_statements"

    # Enable pg_trgm for fast text search (trigram matching)
    execute "CREATE EXTENSION IF NOT EXISTS pg_trgm"

    # Note: pg_stat_statements_reset() is intentionally NOT called here
    # because it requires the extension to be loaded via shared_preload_libraries
    # in postgresql.conf, which requires server restart and DBA access.
    # The extension will still collect statistics without the reset.
  end

  def down do
    # Drop extensions in reverse order
    execute "DROP EXTENSION IF EXISTS pg_trgm CASCADE"
    execute "DROP EXTENSION IF EXISTS pg_stat_statements CASCADE"
  end
end
