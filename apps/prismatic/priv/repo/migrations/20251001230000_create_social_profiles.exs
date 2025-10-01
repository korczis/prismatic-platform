defmodule Prismatic.Repo.Migrations.CreateSocialProfiles do
  @moduledoc """
  Migration to create social_profiles table for storing unified social media profiles.
  """
  use Ecto.Migration

  def change do
    create table(:social_profiles, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :platform, :string, null: false
      add :platform_id, :string, null: false
      add :username, :string
      add :display_name, :string
      add :bio, :text
      add :avatar_url, :string
      add :cover_url, :string
      add :location, :string
      add :website, :string
      add :verified, :boolean, default: false
      add :follower_count, :integer
      add :following_count, :integer
      add :post_count, :integer
      add :metadata, :map, default: %{}
      add :first_seen_at, :utc_datetime_usec
      add :last_seen_at, :utc_datetime_usec
      add :last_updated_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    # Unique constraint on platform + platform_id
    create unique_index(:social_profiles, [:platform, :platform_id],
             name: :social_profiles_platform_platform_id_index
           )

    # Indexes for common queries
    create index(:social_profiles, [:platform])
    create index(:social_profiles, [:username])
    create index(:social_profiles, [:last_seen_at])
    create index(:social_profiles, [:verified])

    # Full-text search on bio and display_name (PostgreSQL specific)
    execute(
      """
      CREATE INDEX social_profiles_search_idx ON social_profiles
      USING GIN (to_tsvector('english', coalesce(display_name, '') || ' ' || coalesce(bio, '')))
      """,
      "DROP INDEX IF EXISTS social_profiles_search_idx"
    )
  end
end
