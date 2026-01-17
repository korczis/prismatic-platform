defmodule Sparkline.Repo.Migrations.CreateProviderProductMappings do
  use Ecto.Migration

  def change do
    create table(:provider_product_mappings) do
      add :provider, :string, null: false
      add :environment, :string
      add :package_id, :string, null: false
      add :product_id, :string, null: false
      add :price_cents, :integer, null: false
      add :credits, :integer, null: false
      add :metadata, :map, default: %{}

      timestamps()
    end

    create index(:provider_product_mappings, [:provider, :environment, :package_id])
    create unique_index(:provider_product_mappings, [:provider, :environment, :product_id])
  end
end