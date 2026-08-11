defmodule Prismatic.Repo.Migrations.CreateCrawlerTables do
  use Ecto.Migration

  def change do
    # Articles table
    create table(:crawler_articles, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:title, :string, size: 500, null: false)
      add(:content, :text)
      add(:summary, :text)
      add(:author, :string)
      add(:published_at, :utc_datetime)
      add(:source_url, :string, null: false)
      add(:image_url, :string)
      add(:category, :string)
      add(:tags, {:array, :string}, default: [])
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(
      unique_index(:crawler_articles, [:source_url], name: :crawler_articles_source_url_index)
    )

    # Places table
    create table(:crawler_places, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, size: 300, null: false)
      add(:address, :string)
      add(:city, :string)
      add(:region, :string)
      add(:postal_code, :string)
      add(:country, :string, default: "Czech Republic")
      add(:latitude, :float)
      add(:longitude, :float)
      add(:place_type, :string)
      add(:description, :text)
      add(:source_url, :string)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:crawler_places, [:source_url], name: :crawler_places_source_url_index))
    create(index(:crawler_places, [:city]))
    create(index(:crawler_places, [:region]))

    # Many-to-many join table for articles and places
    create table(:crawler_articles_places, primary_key: false) do
      add(:article_id, references(:crawler_articles, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:place_id, references(:crawler_places, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:crawler_articles_places, [:article_id, :place_id]))
    create(index(:crawler_articles_places, [:place_id]))
  end
end
