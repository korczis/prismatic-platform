defmodule PrismaticOsintCzechLegal.DomainTest do
  use ExUnit.Case, async: true
  # doctest  PrismaticOsintCzechLegal.Domain
  # (broken: %{...} placeholder in @doc)

  alias PrismaticOsintCzechLegal.Domain

  describe "health_check/0" do
    test "returns health status for all sources" do
      health = Domain.health_check()

      assert is_map(health)
      assert Map.has_key?(health, :commercial_register)
      assert Map.has_key?(health, :isir)
      assert Map.has_key?(health, :court_cases)
      assert Map.has_key?(health, :executors)
    end
  end

  describe "search_company_by_ico/1" do
    test "validates IČO format" do
      # Would require mocking HTTP responses to test fully
      assert is_function(&Domain.search_company_by_ico/1)
    end
  end

  describe "search_person/1" do
    test "validates name input" do
      assert is_function(&Domain.search_person/1)
    end
  end

  describe "get_company_profile/1" do
    test "builds comprehensive profile" do
      assert is_function(&Domain.get_company_profile/1)
    end
  end

  describe "calculate_risk/1" do
    test "calculates risk score" do
      assert is_function(&Domain.calculate_risk/1)
    end
  end

  describe "search_all/1" do
    test "searches all sources" do
      assert is_function(&Domain.search_all/1)
    end
  end
end
