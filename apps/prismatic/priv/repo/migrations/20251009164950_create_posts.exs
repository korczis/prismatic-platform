defmodule Prismatic.Repo.Migrations.CreatePosts do
  use Ecto.Migration

  def change do
    create table(:posts, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:persona_id, references(:personas, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:channel_id, references(:persona_channels, type: :binary_id, on_delete: :delete_all))

      add(:content, :text, null: false)
      add(:media_urls, {:array, :string}, default: [])

      add(:status, :string, default: "draft", null: false)
      # Status: "draft", "scheduled", "published", "failed", "deleted"

      add(:scheduled_at, :utc_datetime)
      add(:published_at, :utc_datetime)
      add(:failed_at, :utc_datetime)

      add(:platform_post_id, :string)
      # External platform post ID after publishing

      add(:metrics, :map, default: %{})
      # Engagement metrics: likes, shares, comments, impressions

      add(:error_message, :text)
      add(:retry_count, :integer, default: 0)

      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(index(:posts, [:persona_id]))
    create(index(:posts, [:channel_id]))
    create(index(:posts, [:status]))
    create(index(:posts, [:scheduled_at]))
    create(index(:posts, [:published_at]))
  end
end
