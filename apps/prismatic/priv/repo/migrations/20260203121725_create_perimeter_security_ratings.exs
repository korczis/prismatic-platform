defmodule Prismatic.Repo.Migrations.CreatePerimeterSecurityRatings do
  use Ecto.Migration

  def change do
    create table(:perimeter_security_ratings, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:domain, :string, null: false)
      add(:discovery_id, :string)
      add(:score, :integer, null: false)
      add(:grade, :string, null: false)
      add(:factors, :map, default: %{})
      add(:calculated_at, :utc_datetime, null: false)

      timestamps()
    end

    create(index(:perimeter_security_ratings, [:domain]))
    create(index(:perimeter_security_ratings, [:discovery_id]))
  end
end
