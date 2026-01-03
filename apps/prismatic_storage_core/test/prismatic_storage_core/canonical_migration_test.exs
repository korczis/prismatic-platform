defmodule PrismaticStorageCore.CanonicalMigrationTest do
  @moduledoc """
  Tests for PrismaticStorageCore.CanonicalMigration.

  Note: Doctests are disabled as they contain placeholder examples.
  """
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.CanonicalMigration

  describe "new/4" do
    test "creates a new migration config with defaults" do
      config = CanonicalMigration.new(:ets_adapter, :postgres_adapter)

      assert config.source_adapter == :ets_adapter
      assert config.target_adapter == :postgres_adapter
      assert config.entity_types == :all
      assert config.migration_type == :full
      assert config.status == :pending
    end

    test "creates a migration config with specified entity types" do
      config = CanonicalMigration.new(:ets_adapter, :postgres_adapter, [:business_profile])

      assert config.entity_types == [:business_profile]
    end
  end

  describe "validate/1" do
    test "validates a migration config successfully" do
      config = CanonicalMigration.new(:ets_adapter, :postgres_adapter)

      assert {:ok, _warnings} = CanonicalMigration.validate(config)
    end
  end
end
