defmodule PrismaticWeb.Repo.Migrations.MigratePlainTextPasswords do
  @moduledoc false
  use Ecto.Migration

  def up do
    # This migration handles the critical security fix for plain text passwords
    # In a real production environment, you would need to:
    # 1. Force all users to reset their passwords
    # 2. Or hash existing passwords if they follow a known pattern

    # For now, we'll add a flag to track which users need password reset
    alter table(:users) do
      add(:password_reset_required, :boolean, default: true)
    end

    # Mark all existing users as needing password reset
    execute("UPDATE users SET password_reset_required = true WHERE hashed_password IS NOT NULL")

    # In production, you might want to:
    # execute "UPDATE users SET hashed_password = NULL WHERE hashed_password IS NOT NULL"
  end

  def down do
    alter table(:users) do
      remove(:password_reset_required)
    end
  end
end
