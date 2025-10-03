defmodule Prismatic.Repo.Migrations.CreateGoogleDorks do
  use Ecto.Migration

  def change do
    create table(:google_dorks, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :name, :string, null: false
      add :description, :text
      add :category, :string
      add :query_template, :text, null: false
      add :variables, {:array, :map}, default: []
      add :tags, {:array, :string}, default: []
      add :difficulty, :string
      add :use_case, :text
      add :example_results, :text
      add :author, :string
      add :source_url, :string
      add :popularity_score, :integer, default: 0
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:google_dorks, [:category])
    create index(:google_dorks, [:difficulty])
    create index(:google_dorks, [:popularity_score])
    create index(:google_dorks, [:tags], using: :gin)
    create index(:google_dorks, [:name])
  end
end
