defmodule PrismaticEmbodiment.Repo.Migrations.CreateAvatarIdentities do
  use Ecto.Migration

  def change do
    create table(:avatar_identities) do
      add(:handle, :string, null: false)
      add(:current_persona_signature_id, :integer)
      timestamps(type: :utc_datetime_usec)
    end

    create(unique_index(:avatar_identities, [:handle]))
  end
end
