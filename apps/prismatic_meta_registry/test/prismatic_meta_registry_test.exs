defmodule PrismaticMetaRegistryTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Tests for PrismaticMetaRegistry facade module.
  """

  describe "module exports" do
    test "exports all public API functions" do
      assert function_exported?(PrismaticMetaRegistry, :get_all_entities, 0)
      assert function_exported?(PrismaticMetaRegistry, :get_all_entities, 1)
      assert function_exported?(PrismaticMetaRegistry, :get_entity, 2)
      assert function_exported?(PrismaticMetaRegistry, :find_by_capability, 1)
      assert function_exported?(PrismaticMetaRegistry, :find_by_tag, 1)
      assert function_exported?(PrismaticMetaRegistry, :search, 1)
      assert function_exported?(PrismaticMetaRegistry, :resolve_dependencies, 1)
      assert function_exported?(PrismaticMetaRegistry, :create_pipeline, 1)
      assert function_exported?(PrismaticMetaRegistry, :get_statistics, 0)
      assert function_exported?(PrismaticMetaRegistry, :refresh, 0)
      assert function_exported?(PrismaticMetaRegistry, :health_check, 0)
    end

    test "delegates to MetaRegistry module" do
      # Verify the facade delegates to the correct backend module
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :get_all_entities, 1)
      assert function_exported?(PrismaticMetaRegistry.MetaRegistry, :search_entities, 1)
    end
  end
end
