defmodule Prismatic.Repo.Migrations.CreateSocialPosts do
  @moduledoc """
  Migration to create social_posts table for storing social media posts/content.
  """
  use Ecto.Migration

  def change do
    create table(:social_posts, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :profile_id, references(:social_profiles, type: :binary_id, on_delete: :delete_all)
      add :platform, :string, null: false
      add :platform_id, :string, null: false
      add :post_type, :string
      add :content, :text
      add :media_urls, {:array, :string}, default: []
      add :link_url, :string
      add :hashtags, {:array, :string}, default: []
      add :mentions, {:array, :string}, default: []
      add :like_count, :integer
      add :comment_count, :integer
      add :share_count, :integer
      add :view_count, :integer
      add :engagement_score, :float
      add :metadata, :map, default: %{}
      add :published_at, :utc_datetime_usec
      add :captured_at, :utc_datetime_usec
      add :deleted_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    # Unique constraint on platform + platform_id
    create unique_index(:social_posts, [:platform, :platform_id],
             name: :social_posts_platform_platform_id_index
           )

    # Indexes for common queries
    create index(:social_posts, [:profile_id])
    create index(:social_posts, [:platform])
    create index(:social_posts, [:post_type])
    create index(:social_posts, [:published_at])
    create index(:social_posts, [:captured_at])
    create index(:social_posts, [:engagement_score])
    create index(:social_posts, [:deleted_at])

    # Index for hashtag searches (GIN index for array operations)
    create index(:social_posts, [:hashtags], using: :gin)
    create index(:social_posts, [:mentions], using: :gin)

    # Full-text search on content (PostgreSQL specific)
    execute(
      """
      CREATE INDEX social_posts_content_search_idx ON social_posts
      USING GIN (to_tsvector('english', coalesce(content, '')))
      """,
      "DROP INDEX IF EXISTS social_posts_content_search_idx"
    )
  end
end
