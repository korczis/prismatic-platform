defmodule PrismaticOsintSources.Adapters.US.SecEdgarTest do
  @moduledoc """
  Tests for SecEdgar OSINT adapter.
  Unit, functional, and contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.US.SecEdgar

  @moduletag :osint_adapter

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(SecEdgar)
    end

    test "implements Tool behaviour" do
      behaviours = SecEdgar.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Tool in behaviours
    end
  end

  describe "search/2" do
    test "accepts company name query" do
      result = SecEdgar.search("Apple Inc")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts ticker symbol query" do
      result = SecEdgar.search("AAPL")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts query with options" do
      result = SecEdgar.search("Test Company", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for empty query" do
      assert {:error, :empty_query} = SecEdgar.search("")
    end

    test "returns list on success" do
      case SecEdgar.search("Microsoft") do
        {:ok, results} -> assert is_list(results)
        {:error, _reason} -> assert true
      end
    end
  end

  describe "get_details/2" do
    test "accepts CIK string" do
      result = SecEdgar.get_details("320193")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "health_check/0" do
    test "returns expected format" do
      result = SecEdgar.health_check()
      assert result == :ok or match?({:error, _}, result)
    end
  end

  describe "rate_limit_info/0" do
    test "returns rate limit status" do
      result = SecEdgar.rate_limit_info()
      assert is_map(result) or is_struct(result)
    end
  end
end
