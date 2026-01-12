defmodule Sparkline.Repo.Migrations.CreateProviderProductMappings do
  use Ecto.Migration

  def change do
    create table(:provider_product_mappings, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      # Provider information
      add :provider, :string, null: false
      add :environment, :string, null: false, default: "test"

      # Product mapping
      add :external_product_id, :string, null: false
      add :internal_package_id, :string, null: false

      # Package details (denormalized for performance)
      add :credits, :integer, null: false
      add :price_cents, :integer, null: false
      add :currency, :string, null: false, default: "USD"
      add :name, :string
      add :description, :text

      # Metadata for flexibility
      add :metadata, :map, default: %{}

      # Status and management
      add :enabled, :boolean, default: true, null: false
      add :priority, :integer, default: 100

      # Workspace/brand scoping (optional - for multi-tenant)
      add :workspace_id, references(:workspaces, on_delete: :delete_all, type: :uuid), null: true
      add :brand_id, :uuid, null: true

      timestamps()
    end

    # Unique constraint: one product per provider/environment/workspace combo
    create unique_index(
             :provider_product_mappings,
             [:provider, :environment, :external_product_id, :workspace_id],
             name: :unique_product_mapping,
             where: "workspace_id IS NOT NULL"
           )

    # Unique constraint for global mappings (no workspace)
    create unique_index(
             :provider_product_mappings,
             [:provider, :environment, :external_product_id],
             name: :unique_global_product_mapping,
             where: "workspace_id IS NULL"
           )

    # Fast lookup indexes
    create index(:provider_product_mappings, [:provider, :environment, :enabled])
    create index(:provider_product_mappings, [:external_product_id])
    create index(:provider_product_mappings, [:internal_package_id])
    create index(:provider_product_mappings, [:workspace_id])

    # Index for priority-based lookups
    create index(:provider_product_mappings, [:provider, :environment, :priority])
  end
end
