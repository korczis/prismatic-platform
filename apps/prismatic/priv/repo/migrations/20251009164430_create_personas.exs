defmodule Prismatic.Repo.Migrations.CreatePersonas do
  use Ecto.Migration

  def change do
    create table(:personas, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:name, :string, null: false)
      add(:avatar_url, :string)

      # Traits: personality characteristics, expertise areas, communication style
      # Stored as JSONB for flexibility: %{"creativity" => 0.8, "formality" => 0.6, "expertise" => ["tech", "finance"]}
      add(:traits, :map, null: false, default: %{})

      # Modalities: communication channels, content types, interaction patterns
      # Stored as JSONB: %{"text" => 0.9, "visual" => 0.7, "interactive" => 0.6}
      add(:modalities, :map, null: false, default: %{})

      # Weights: importance multipliers for different aspects
      # Stored as JSONB: %{"engagement" => 1.2, "authenticity" => 1.5, "frequency" => 0.8}
      add(:weights, :map, null: false, default: %{})

      # Status: :active, :paused, :archived
      add(:status, :string, null: false, default: "active")

      # Optional metadata for extensions
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(index(:personas, [:status]))
    create(index(:personas, [:name]))
    create(index(:personas, [:inserted_at]))
  end
end
