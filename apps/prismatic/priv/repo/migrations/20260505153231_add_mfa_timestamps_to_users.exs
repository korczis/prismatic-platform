defmodule Prismatic.Repo.Migrations.AddMfaTimestampsToUsers do
  @moduledoc """
  Adds MFA lifecycle timestamps referenced by `PrismaticWeb.Accounts.User` and
  `PrismaticWeb.Accounts.MFA` but never reflected in the schema. The earlier
  add_credits_to_users migration introduced `mfa_enabled` / `mfa_secret` /
  `mfa_backup_codes` columns but omitted these two timestamps, so every guest
  lookup raised `42703 undefined_column`.

  An orphan migration with the same purpose lived in
  `apps/prismatic_web/priv/repo/migrations/20251012201000_add_mfa_to_users.exs`
  but `PrismaticWeb.Repo` is a stub that delegates to `Prismatic.Repo`, so it
  was never executed. The orphan is removed alongside this migration.
  """

  use Ecto.Migration

  def change do
    alter table(:users) do
      add_if_not_exists(:mfa_backup_codes_generated_at, :utc_datetime)
      add_if_not_exists(:mfa_enabled_at, :utc_datetime)
    end
  end
end
