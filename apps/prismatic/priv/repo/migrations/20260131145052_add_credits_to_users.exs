defmodule Prismatic.Repo.Migrations.AddCreditsToUsers do
  use Ecto.Migration

  def change do
    alter table(:users) do
      add(:credits, :integer, default: 0)
      add(:username, :string)
      add(:tenant_id, :binary_id)
      add(:role_bindings, {:array, :map}, default: [])
      add(:avatar_url, :string)
      add(:clearance, :string)

      # MFA
      add(:mfa_enabled, :boolean, default: false)
      add(:mfa_secret, :string)
      add(:encrypted_backup_codes, :string)
      add(:mfa_backup_codes, {:array, :string}, default: [])

      # Lockout - already exists?
      # add :locked_at, :utc_datetime
      add(:locked_until, :utc_datetime)
      add(:failed_login_attempts, :integer, default: 0)
      add(:last_failed_login_at, :utc_datetime)
    end

    create(index(:users, [:username]))
    create(index(:users, [:tenant_id]))
  end
end
