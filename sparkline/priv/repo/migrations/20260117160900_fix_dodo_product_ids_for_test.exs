defmodule Sparkline.Repo.Migrations.FixDodoProductIdsForTest do
  use Ecto.Migration
  import Ecto.Query

  def up do
    # Update the product IDs to match the actual Dodo test environment IDs
    # These are the IDs from environment variables that should have been used

    execute """
    UPDATE provider_product_mappings
    SET external_product_id = 'pdt_0NVgfw3xekACXtEBDfnWf'
    WHERE provider = 'dodo'
      AND environment = 'test'
      AND internal_package_id = 'starter'
    """

    execute """
    UPDATE provider_product_mappings
    SET external_product_id = 'pdt_0NW0UkePdYk623AZeRwpZ'
    WHERE provider = 'dodo'
      AND environment = 'test'
      AND internal_package_id = 'pro'
    """
  end

  def down do
    # Revert to the incorrect hardcoded values (not recommended)
    execute """
    UPDATE provider_product_mappings
    SET external_product_id = 'pdt_test_starter'
    WHERE provider = 'dodo'
      AND environment = 'test'
      AND internal_package_id = 'starter'
    """

    execute """
    UPDATE provider_product_mappings
    SET external_product_id = 'pdt_test_pro'
    WHERE provider = 'dodo'
      AND environment = 'test'
      AND internal_package_id = 'pro'
    """
  end
end