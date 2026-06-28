defmodule Prismatic.Repo.Migrations.CreateAdapters do
  use Ecto.Migration

  def change do
    create table(:adapters, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:type, :string, null: false)
      add(:description, :text)
      add(:configuration, :map, default: %{})
      add(:status, :string, default: "inactive")
      add(:healthy, :boolean, default: false)
      add(:last_health_check, :utc_datetime)
      add(:operations_per_second, :integer, default: 0)
      add(:average_latency_ms, :integer, default: 0)
      add(:total_operations, :bigint, default: 0)
      add(:error_count, :integer, default: 0)
      add(:last_error, :text)
      add(:last_error_at, :utc_datetime)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:adapters, [:name]))
    create(index(:adapters, [:type]))
    create(index(:adapters, [:status]))
    create(index(:adapters, [:healthy]))
    create(index(:adapters, [:last_health_check]))
  end
end
