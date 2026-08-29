defmodule Prismatic.Repo.Migrations.ReconcileApiKeysTableSchema do
  @moduledoc """
  Replaces the `api_keys` table with the shape `PrismaticApi.Security.ApiKey`
  actually expects.

  ## The bug this fixes

  `PrismaticApi.Security.ApiKeyManager` (via `alias Prismatic.Repo` and
  `PrismaticApi.Security.ApiKey`) reads/writes an `api_keys` table with
  columns `user_id`, `scopes`, `tier`, `domain_restrictions`, `rate_limits`,
  `created_at`, `expires_at`, `revoked_at`, `usage_count`.

  The table that actually exists — created by
  `20251216223000_add_api_keys_table.exs`, also under `Prismatic.Repo` — has
  a completely different, incompatible shape: `customer_id`, `name`,
  `active`, `rate_limit_per_minute`, `rate_limit_per_hour`, `request_count`.
  Confirmed via `psql \\d api_keys` against both `prismatic_dev` and
  `prismatic_test`: the deployed table is the customer_id-shaped one in
  both, so every `PrismaticApi.Security.ApiKeyManager.generate_key/1` /
  `validate_key/2` call has been failing against a real database (undefined
  column) since the customer_id migration was written — independent of and
  in addition to the ApiKeyManagerSecurityTest compile bug fixed in the same
  commit as this migration.

  A second migration, `priv/repo/migrations/20260301000001_create_api_keys_table.exs`
  at the umbrella root, already encodes the correct (user_id-based) shape —
  it matches `PrismaticApi.Security.ApiKey`'s schema and its own embedded
  `migration_up/0` doc string field-for-field. But `Prismatic.Repo` has
  `otp_app: :prismatic`, so Ecto's migration path resolves to
  `apps/prismatic/priv/repo/migrations/`, not the umbrella root — that
  migration has never run and never will from its current location. This
  migration ports its content into the path Ecto actually loads.

  ## Why drop-and-recreate, not ALTER

  The customer_id-shaped table has no live writer: `Prismatic.Auth.ApiKey`
  (the only other module referencing api-key auth in `apps/prismatic`) is an
  unconditional stub — `validate_key/1` always returns `{:error,
  :invalid_key}` — and no other module in the umbrella declares
  `schema "api_keys"` against `Prismatic.Repo` (confirmed via grep;
  `PrismaticApi.Security.ApiKey` is the only one, and `sparkline`'s
  `schema "api_keys"` was a distinct table under the retired Sparkline repo /
  `sparkline_dev`/`sparkline_test` — a separate database, no collision).
  Row count is 0 in both `prismatic_dev` and `prismatic_test` as of writing
  this — there is nothing to migrate forward on this branch today. That is
  a point-in-time fact about two databases, not a guarantee about every
  database this migration might run against, so `up/0` re-checks the row
  count itself and raises rather than dropping a nonempty table.
  """

  use Ecto.Migration

  def up do
    # Enforced, not just documented: the moduledoc's "row count is 0" claim
    # is a point-in-time fact about this branch's dev/test databases, not a
    # guarantee about whatever database this migration eventually runs
    # against. Refuse to drop a table that has rows — an AI-review round
    # correctly caught that relying on a comment instead of a runtime check
    # would silently destroy any data a future run of this migration found,
    # in an environment this session never inspected.
    case repo().query!("SELECT to_regclass('public.api_keys')") do
      %{rows: [[nil]]} ->
        :ok

      _exists ->
        case repo().query!("SELECT count(*) FROM api_keys") do
          %{rows: [[0]]} ->
            :ok

          %{rows: [[count]]} ->
            raise Ecto.MigrationError,
              message: """
              Refusing to drop api_keys: it has #{count} row(s).

              This migration replaces a table with an incompatible schema
              (see the moduledoc). It was written and verified against
              prismatic_dev/prismatic_test, both empty at the time. Running
              it here would destroy #{count} row(s) this session never
              inspected.

              If those rows are the dead customer_id-shaped data this
              migration is meant to retire, back them up and confirm, then
              wrap `drop_if_exists table(:api_keys)` in an explicit
              `execute("TRUNCATE api_keys")` (or equivalent) once a human
              has made that call for this specific database. Do not remove
              this guard to make the migration proceed silently.
              """
        end
    end

    drop_if_exists table(:api_keys)

    create table(:api_keys, primary_key: false) do
      add :id, :uuid, primary_key: true, null: false
      add :key_hash, :string, size: 100, null: false
      add :user_id, :string, size: 255, null: false
      add :scopes, {:array, :string}, default: ["read"], null: false
      add :tier, :string, size: 50, default: "free", null: false
      add :description, :text
      add :domain_restrictions, {:array, :string}
      add :rate_limits, :map
      add :created_at, :utc_datetime, null: false, default: fragment("NOW()")
      add :expires_at, :utc_datetime
      add :last_used_at, :utc_datetime
      add :revoked_at, :utc_datetime
      add :usage_count, :integer, default: 0, null: false
    end

    create unique_index(:api_keys, [:key_hash], name: :api_keys_key_hash_index)
    create index(:api_keys, [:user_id], name: :api_keys_user_id_index)
    create index(:api_keys, [:created_at], name: :api_keys_created_at_index)

    create index(:api_keys, [:expires_at],
             name: :api_keys_expires_at_index,
             where: "expires_at IS NOT NULL"
           )

    create index(:api_keys, [:revoked_at],
             name: :api_keys_revoked_at_index,
             where: "revoked_at IS NOT NULL"
           )

    create index(:api_keys, [:tier], name: :api_keys_tier_index)

    # NOTE: the source this was ported from (both PrismaticApi.Security.ApiKey's
    # own migration_up/0 doc string and the orphaned root-level migration) used
    # `expires_at > NOW()` in this predicate. Postgres rejects that: NOW() is
    # STABLE, not IMMUTABLE, and index predicates require IMMUTABLE expressions
    # (42P17 invalid_object_definition) — confirmed by actually running this
    # migration, which neither source had ever been. Dropped the expiry half of
    # the predicate; :api_keys_expires_at_index above still covers expiry
    # lookups, and callers filter "is this key still valid right now" in
    # application code (ApiKeyManager.validate_key/2), not via this index.
    create index(:api_keys, [:user_id, :created_at],
             name: :api_keys_active_index,
             where: "revoked_at IS NULL"
           )

    execute """
            ALTER TABLE api_keys ADD CONSTRAINT api_keys_tier_check
            CHECK (tier IN ('free', 'pro', 'enterprise'))
            """,
            ""

    execute """
            ALTER TABLE api_keys ADD CONSTRAINT api_keys_scopes_check
            CHECK (array_length(scopes, 1) > 0)
            """,
            ""

    execute """
            ALTER TABLE api_keys ADD CONSTRAINT api_keys_expires_at_check
            CHECK (expires_at IS NULL OR expires_at > created_at)
            """,
            ""

    execute """
            ALTER TABLE api_keys ADD CONSTRAINT api_keys_revoked_at_check
            CHECK (revoked_at IS NULL OR revoked_at >= created_at)
            """,
            ""
  end

  def down do
    drop table(:api_keys)

    create table(:api_keys, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :key_hash, :string, null: false
      add :customer_id, :string, null: false
      add :name, :string, null: false
      add :active, :boolean, default: true, null: false
      add :rate_limit_per_minute, :integer, default: 100
      add :rate_limit_per_hour, :integer, default: 1000
      add :last_used_at, :utc_datetime
      add :request_count, :integer, default: 0

      timestamps()
    end

    create unique_index(:api_keys, [:key_hash])
    create index(:api_keys, [:customer_id])
    create index(:api_keys, [:active])
  end
end
