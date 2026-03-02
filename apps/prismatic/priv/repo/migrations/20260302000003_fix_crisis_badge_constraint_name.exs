defmodule Prismatic.Repo.Migrations.FixCrisisBadgeConstraintName do
  use Ecto.Migration

  @moduledoc """
  Renames the crisis_user_badges unique index to match the Ecto schema
  unique_constraint name expectation.

  The original migration created the index as :crisis_user_badges_user_badge_idx
  but the UserBadge schema references :crisis_user_badges_user_id_badge_id_index.
  This renames to match the schema convention.
  """

  def up do
    execute "ALTER INDEX crisis_user_badges_user_badge_idx RENAME TO crisis_user_badges_user_id_badge_id_index"
  end

  def down do
    execute "ALTER INDEX crisis_user_badges_user_id_badge_id_index RENAME TO crisis_user_badges_user_badge_idx"
  end
end
