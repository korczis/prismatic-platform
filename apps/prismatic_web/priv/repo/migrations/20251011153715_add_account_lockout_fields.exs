defmodule PrismaticWeb.Repo.Migrations.AddAccountLockoutFields do
  @moduledoc false
  use Ecto.Migration

  def change do
    alter table(:users) do
      add(:failed_login_attempts, :integer, default: 0, null: false)
      add(:last_failed_login_at, :utc_datetime)
      add(:locked_at, :utc_datetime)
      add(:locked_until, :utc_datetime)
    end

    # Add index for efficient lockout queries
    create_if_not_exists(index(:users, [:locked_until]))
    create_if_not_exists(index(:users, [:last_failed_login_at]))
  end
end
