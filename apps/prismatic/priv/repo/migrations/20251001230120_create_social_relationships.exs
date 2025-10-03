defmodule Prismatic.Repo.Migrations.CreateSocialRelationships do
  @moduledoc """
  Migration to create social_relationships table for storing connections between profiles.
  """
  use Ecto.Migration

  def change do
    create table(:social_relationships, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :source_profile_id,
          references(:social_profiles, type: :binary_id, on_delete: :delete_all),
          null: false

      add :target_profile_id,
          references(:social_profiles, type: :binary_id, on_delete: :delete_all),
          null: false

      add :relationship_type, :string, null: false
      add :platform, :string, null: false
      add :metadata, :map, default: %{}
      add :first_seen_at, :utc_datetime_usec
      add :last_seen_at, :utc_datetime_usec
      add :ended_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    # Unique constraint on source + target + type + platform
    create unique_index(
             :social_relationships,
             [:source_profile_id, :target_profile_id, :relationship_type, :platform],
             name: :social_relationships_unique_index
           )

    # Indexes for common queries
    create index(:social_relationships, [:source_profile_id])
    create index(:social_relationships, [:target_profile_id])
    create index(:social_relationships, [:relationship_type])
    create index(:social_relationships, [:platform])
    create index(:social_relationships, [:first_seen_at])
    create index(:social_relationships, [:last_seen_at])
    create index(:social_relationships, [:ended_at])

    # Composite indexes for network analysis
    create index(:social_relationships, [:source_profile_id, :relationship_type])
    create index(:social_relationships, [:target_profile_id, :relationship_type])
    create index(:social_relationships, [:source_profile_id, :platform])
    create index(:social_relationships, [:target_profile_id, :platform])
  end
end
