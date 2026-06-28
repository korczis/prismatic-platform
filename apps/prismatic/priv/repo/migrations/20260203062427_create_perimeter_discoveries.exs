defmodule Prismatic.Repo.Migrations.CreatePerimeterDiscoveries do
  use Ecto.Migration

  def change do
    # Create discoveries table
    create table(:perimeter_discoveries, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:discovery_id, :string, null: false)
      add(:domain, :string, null: false)
      add(:status, :string, null: false, default: "pending")
      add(:error_message, :text)
      add(:started_at, :utc_datetime_usec)
      add(:completed_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    # Create assets table
    create table(:perimeter_assets, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(
        :discovery_id,
        references(:perimeter_discoveries, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:type, :string, null: false)
      add(:data, :map, default: %{})
      add(:confidence, :float, default: 1.0)
      add(:discovered_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes for performance
    create(unique_index(:perimeter_discoveries, [:discovery_id]))
    create(index(:perimeter_discoveries, [:domain]))
    create(index(:perimeter_discoveries, [:status]))
    create(index(:perimeter_discoveries, [:completed_at]))

    create(index(:perimeter_assets, [:discovery_id]))
    create(index(:perimeter_assets, [:type]))
  end
end
