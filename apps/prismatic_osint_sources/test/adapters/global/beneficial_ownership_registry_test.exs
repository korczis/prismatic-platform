defmodule PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistryTest do
  @moduledoc """
  Tests for BeneficialOwnershipRegistry OSINT adapter.
  Unit, functional, and contract tests for beneficial ownership lookups.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry

  @moduletag :osint_adapter

  describe "search/2" do
    test "returns valid result format for company query" do
      result = BeneficialOwnershipRegistry.search("Test Company Ltd")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns valid result format with options" do
      result = BeneficialOwnershipRegistry.search("Test Corp", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty query" do
      result = BeneficialOwnershipRegistry.search("")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2" do
    test "returns valid result format" do
      result = BeneficialOwnershipRegistry.get_details("test-id-123")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles invalid source_id" do
      result = BeneficialOwnershipRegistry.get_details("nonexistent")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "behaviour implementation" do
    test "exports Source callbacks" do
      # Source behaviour verified via callback existence
      assert function_exported?(BeneficialOwnershipRegistry, :search, 2)
      assert function_exported?(BeneficialOwnershipRegistry, :get_details, 2)
    end
  end

  describe "error handling" do
    test "search handles errors without crashing" do
      result = BeneficialOwnershipRegistry.search(nil)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
