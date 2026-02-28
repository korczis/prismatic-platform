defmodule PrismaticOsintBusinessFinancial.SanctionsScreenerTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintBusinessFinancial.SanctionsScreener

  describe "screen_entity/1" do
    test "screens entity against all sanctions lists" do
      entity = %{
        name: "Test Entity",
        country: "US"
      }

      assert {:ok, result} = SanctionsScreener.screen_entity(entity)
      assert is_boolean(result.match)
      assert result.confidence in [:none, :low, :medium, :high]
      assert is_list(result.matches)
      assert result.screened_lists == [:ofac, :eu, :un]
    end
  end

  describe "screen_individual/2" do
    test "screens individual with nationality" do
      assert {:ok, result} = SanctionsScreener.screen_individual("John Doe", nationality: "US")
      assert is_map(result)
      assert Map.has_key?(result, :match)
    end
  end

  describe "screen_company/2" do
    test "screens company with country" do
      assert {:ok, result} = SanctionsScreener.screen_company("ACME Corp", country: "US")
      assert is_map(result)
      assert Map.has_key?(result, :match)
    end
  end
end
