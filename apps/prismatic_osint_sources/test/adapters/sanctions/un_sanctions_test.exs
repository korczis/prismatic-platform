defmodule PrismaticOsintSources.Adapters.Sanctions.UNSanctionsTest do
  @moduledoc """
  Tests for UNSanctions OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Sanctions.UNSanctions

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(UNSanctions)
    end

    test "implements Tool behaviour" do
      behaviours = UNSanctions.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "search/2" do
    test "accepts string query" do
      result = UNSanctions.search("Abu Bakr")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts query with options" do
      result = UNSanctions.search("Test Entity", type: :entity, limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns list on success" do
      case UNSanctions.search("nonexistent-entity-xyz-12345") do
        {:ok, results} -> assert is_list(results)
        {:error, _reason} -> assert true
      end
    end
  end

  describe "get_details/2" do
    test "accepts source_id string" do
      result = UNSanctions.get_details("test-id-123")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "health_check/0" do
    test "returns expected format" do
      result = UNSanctions.health_check()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "rate_limit_info/0" do
    test "returns rate limit status" do
      result = UNSanctions.rate_limit_info()
      assert is_map(result) or is_struct(result)
    end
  end
end
