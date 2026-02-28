defmodule PrismaticWeb.Repo.Migrations.CreateAuditEvents do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:audit_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:action, :string, null: false)
      add(:subject_type, :string)
      add(:subject_id, :string)
      add(:meta, :map, default: %{})
      add(:actor_id, references(:users, on_delete: :nilify_all, type: :binary_id))

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:audit_events, [:actor_id]))
    create_if_not_exists(index(:audit_events, [:subject_type, :subject_id]))
    create_if_not_exists(index(:audit_events, [:inserted_at]))
  end
end
