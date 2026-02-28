defmodule PrismaticPropertyIntelligenceTest do
  use ExUnit.Case, async: true

  doctest PrismaticPropertyIntelligence

  alias PrismaticPropertyIntelligence

  describe "search_by_owner/1" do
    test "searches properties by owner name and birth date" do
      assert {:ok, properties} =
               PrismaticPropertyIntelligence.search_by_owner(
                 name: "Tomáš Rašovský",
                 birth_date: ~D[1969-11-15]
               )

      assert is_list(properties)
    end

    test "returns error for missing name" do
      assert {:error, :name_required} =
               PrismaticPropertyIntelligence.search_by_owner(birth_date: ~D[1969-11-15])
    end

    test "returns error for name too short" do
      assert {:error, :name_too_short} =
               PrismaticPropertyIntelligence.search_by_owner(name: "AB")
    end
  end

  describe "search_by_address/1" do
    test "searches properties by address components" do
      assert {:ok, properties} =
               PrismaticPropertyIntelligence.search_by_address(
                 municipality: "Brno",
                 cadastral_area: "Ponava",
                 street: "Skřivanova",
                 house_number: "337",
                 orientation_number: "7"
               )

      assert is_list(properties)
    end

    test "requires municipality parameter" do
      assert {:error, :municipality_required} =
               PrismaticPropertyIntelligence.search_by_address(street: "Skřivanova")
    end
  end

  describe "get_property_details/1" do
    test "retrieves property details by LV number" do
      # Note: This test uses mock data
      assert {:ok, property} = PrismaticPropertyIntelligence.get_property_details("LV123456")

      assert property.list_of_ownership != nil
      assert property.cadastral_area != nil
      assert property.municipality != nil
    end
  end

  describe "estimate_value/1" do
    test "estimates property value by address" do
      assert {:ok, valuation} =
               PrismaticPropertyIntelligence.estimate_value(
                 address: "Skřivanova 337/7, Brno",
                 property_type: :commercial,
                 area_sqm: 120
               )

      assert valuation.estimated_value_czk > 0
      assert valuation.price_per_sqm > 0
      assert valuation.confidence >= 0.0
      assert valuation.confidence <= 1.0
    end

    test "includes value range in estimation" do
      assert {:ok, valuation} =
               PrismaticPropertyIntelligence.estimate_value(
                 address: "Skřivanova 337/7, Brno",
                 property_type: :commercial,
                 area_sqm: 120
               )

      assert valuation.value_range.min < valuation.estimated_value_czk
      assert valuation.value_range.max > valuation.estimated_value_czk
    end
  end

  describe "verify_ownership/2" do
    test "verifies ownership for a person" do
      person = %{name: "Tomáš Rašovský", birth_date: ~D[1969-11-15]}

      assert {:ok, verification} =
               PrismaticPropertyIntelligence.verify_ownership(person, "LV123456")

      assert is_boolean(verification.is_owner)
      assert verification.verified_at != nil
    end

    test "includes ownership details when person is owner" do
      person = %{name: "Tomáš Rašovský", birth_date: ~D[1969-11-15]}

      assert {:ok, verification} =
               PrismaticPropertyIntelligence.verify_ownership(person, "LV123456")

      if verification.is_owner do
        assert verification.ownership_share != nil
        assert verification.ownership_type in [:sole_owner, :co_owner]
      end
    end
  end

  describe "crawl_and_update/2" do
    test "starts async crawl job for owner" do
      assert {:ok, job_id} =
               PrismaticPropertyIntelligence.crawl_and_update(
                 {:owner, "Tomáš Rašovský", ~D[1969-11-15]},
                 async: true
               )

      assert is_binary(job_id)
      assert String.starts_with?(job_id, "crawler-")

      # Clean up
      PrismaticPropertyIntelligence.PropertyCrawler.stop(job_id)
    end

    test "executes synchronous crawl immediately" do
      assert {:ok, properties} =
               PrismaticPropertyIntelligence.crawl_and_update(
                 {:owner, "Tomáš Rašovský", ~D[1969-11-15]},
                 async: false
               )

      assert is_list(properties)
    end
  end
end
