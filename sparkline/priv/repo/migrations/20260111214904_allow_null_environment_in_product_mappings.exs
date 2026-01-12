defmodule Sparkline.Repo.Migrations.AllowNullEnvironmentInProductMappings do
  use Ecto.Migration

  def change do
    # Allow environment to be null for global mappings
    alter table(:provider_product_mappings) do
      modify :environment, :string, null: true, from: {:string, null: false}
    end

    # Update the unique index to handle null environment
    drop_if_exists index(
                     :provider_product_mappings,
                     [:provider, :environment, :external_product_id, :workspace_id],
                     name: :provider_product_mappings_unique_idx
                   )

    drop_if_exists index(
                     :provider_product_mappings,
                     [:provider, :environment, :external_product_id],
                     name: :provider_product_mappings_unique_global_idx
                   )

    # Create new indexes that handle null environments properly
    # For workspace-specific mappings
    create_if_not_exists unique_index(
                           :provider_product_mappings,
                           [:provider, :external_product_id, :workspace_id, :environment],
                           name: :provider_product_mappings_unique_workspace_idx,
                           where: "workspace_id IS NOT NULL"
                         )

    # For global mappings with environment
    create_if_not_exists unique_index(
                           :provider_product_mappings,
                           [:provider, :external_product_id, :environment],
                           name: :provider_product_mappings_unique_env_idx,
                           where: "workspace_id IS NULL AND environment IS NOT NULL"
                         )

    # For global mappings without environment (ultimate fallback)
    create_if_not_exists unique_index(
                           :provider_product_mappings,
                           [:provider, :external_product_id],
                           name: :provider_product_mappings_unique_global_idx,
                           where: "workspace_id IS NULL AND environment IS NULL"
                         )
  end
end
