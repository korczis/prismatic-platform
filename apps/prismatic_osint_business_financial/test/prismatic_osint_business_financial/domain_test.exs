defmodule PrismaticOsintBusinessFinancial.DomainTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintBusinessFinancial.Domain

  describe "get_company_profile/1" do
    test "returns error when no identifier provided" do
      assert {:error, :missing_identifier} = Domain.get_company_profile([])
    end

    test "returns error for unsupported jurisdiction" do
      assert {:error, :jurisdiction_not_supported} =
               Domain.get_company_profile(company_number: "123", jurisdiction: :fr)
    end
  end

  describe "search_company/2" do
    test "searches companies by name" do
      assert {:ok, _results} = Domain.search_company("Test Company", limit: 5)
    end
  end

  describe "screen_entity/1" do
    test "returns error when name missing" do
      assert {:error, :missing_name} = Domain.screen_entity(%{})
    end

    test "screens entity with valid name" do
      entity = %{name: "Test Entity", country: "US"}
      assert {:ok, result} = Domain.screen_entity(entity)
      assert is_map(result)
      assert Map.has_key?(result, :match)
    end
  end

  describe "health_check/0" do
    test "returns health status for all sources" do
      health = Domain.health_check()
      assert is_map(health)
      assert Map.has_key?(health, :companies_house)
      assert Map.has_key?(health, :ofac_sanctions)
    end
  end
end
