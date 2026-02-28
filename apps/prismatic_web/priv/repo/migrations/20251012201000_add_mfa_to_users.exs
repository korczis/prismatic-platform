defmodule PrismaticWeb.Repo.Migrations.AddMfaToUsers do
  @moduledoc false
  use Ecto.Migration

  def change do
    alter table(:users) do
      add(:mfa_secret, :binary, null: true)
      add(:mfa_enabled, :boolean, default: false, null: false)
      add(:mfa_backup_codes, {:array, :string}, default: [])
      add(:mfa_backup_codes_generated_at, :utc_datetime)
      add(:mfa_enabled_at, :utc_datetime)
    end

    create_if_not_exists(index(:users, [:mfa_enabled]))
  end
end
