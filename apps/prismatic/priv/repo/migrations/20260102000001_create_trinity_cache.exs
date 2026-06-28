defmodule Prismatic.Repo.Migrations.CreateTrinityCache do
  @moduledoc """
  Creates the trinity_cache table for L4 persistent caching of Trinity Bridge
  verification results.

  This table enables:
  - Cross-restart persistence of expensive verification results
  - Historical analysis of verification patterns
  - Backup/recovery of cached proofs
  - Hit count tracking for cache optimization

  Part of the TrinityCache 4-tier caching system:
  - L1: ETS hot cache (60s TTL)
  - L2: Semantic cache (embedding similarity)
  - L3: Proof cache (dependency-aware, Lean4)
  - L4: Persistent PostgreSQL cache (this table)
  """

  use Ecto.Migration

  def up do
    create table(:trinity_cache, primary_key: false) do
      add(:cache_key, :string, size: 255, primary_key: true)
      add(:compressed_value, :binary, null: false)
      add(:request_type, :string, size: 50, null: false)
      add(:hit_count, :integer, default: 0, null: false)

      timestamps(type: :utc_datetime)
    end

    create(index(:trinity_cache, [:request_type]))
    create(index(:trinity_cache, [:updated_at]))
    create(index(:trinity_cache, [:hit_count], where: "hit_count > 0"))

    # Add comment for documentation
    execute("""
    COMMENT ON TABLE trinity_cache IS 'L4 persistent cache for Trinity Bridge verification results'
    """)

    execute("""
    COMMENT ON COLUMN trinity_cache.cache_key IS 'SHA256 hash of verification request (base64 encoded)'
    """)

    execute("""
    COMMENT ON COLUMN trinity_cache.compressed_value IS 'zlib-compressed Erlang term binary of verification result'
    """)

    execute("""
    COMMENT ON COLUMN trinity_cache.request_type IS 'Verification type: kuzu, prolog, lean4, trinity'
    """)
  end

  def down do
    drop(table(:trinity_cache))
  end
end
