defmodule Prismatic.Repo.Migrations.CreateIpEnrichments do
  use Ecto.Migration

  def change do
    create table(:ip_enrichments) do
      add(:ip_address, :string, null: false)
      add(:city, :string)
      add(:region, :string)
      add(:country, :string)
      add(:country_name, :string)
      add(:latitude, :float)
      add(:longitude, :float)
      add(:org, :string)
      add(:asn, :string)
      add(:postal, :string)
      add(:timezone, :string)
      add(:hostname, :string)
      add(:bogon, :boolean, default: false)
      add(:provider, :string, null: false)
      add(:raw_response, :map)

      timestamps()
    end

    # Unique index on IP address - we'll update existing records
    create(unique_index(:ip_enrichments, [:ip_address]))

    # Index for lookups by country
    create(index(:ip_enrichments, [:country]))

    # Index for lookups by organization
    create(index(:ip_enrichments, [:org]))

    # Index for updated_at to find stale records
    create(index(:ip_enrichments, [:updated_at]))
  end
end
