defmodule PrismaticCer.SanctionsTest do
  @moduledoc """
  Tests for PrismaticCer.Sanctions module.

  ARCHER SUPREME Enhancement: Sanctions screening integration for ICO vetting.
  """

  use ExUnit.Case, async: false

  alias PrismaticCer.Sanctions

  describe "screen_entity/3" do
    test "returns a properly structured result" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Test Company s.r.o.")

      assert Map.has_key?(result, :entity_id)
      assert Map.has_key?(result, :entity_type)
      assert Map.has_key?(result, :hit)
      assert Map.has_key?(result, :matches)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :sources_checked)
      assert Map.has_key?(result, :screening_date)
      assert Map.has_key?(result, :requires_manual_review)
      assert Map.has_key?(result, :metadata)
    end

    test "entity_id is preserved in result" do
      {:ok, result} = Sanctions.screen_entity("87654321", :company, name: "Another Company")

      assert result.entity_id == "87654321"
    end

    test "entity_type is preserved in result" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Test Company")
      assert result.entity_type == :company

      {:ok, result} = Sanctions.screen_entity("John Doe", :person, name: "John Doe")
      assert result.entity_type == :person
    end

    test "hit is a boolean" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Test Company")

      assert is_boolean(result.hit)
    end

    test "confidence is one of the expected values" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Test Company")

      assert result.confidence in [:high, :medium, :low, :none]
    end

    test "sources_checked contains the expected sources" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Test Company")

      assert :eu_consolidated in result.sources_checked
      assert :ofac_sdn in result.sources_checked
      assert :un_sanctions in result.sources_checked
    end

    test "screening_date is a DateTime" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Test Company")

      assert %DateTime{} = result.screening_date
    end

    test "requires_manual_review is a boolean" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Test Company")

      assert is_boolean(result.requires_manual_review)
    end

    test "matches is a list" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Test Company")

      assert is_list(result.matches)
    end

    test "metadata contains expected fields" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Test Company")

      assert Map.has_key?(result.metadata, :errors)
      assert Map.has_key?(result.metadata, :search_name)
      assert Map.has_key?(result.metadata, :screening_duration_ms)
    end

    test "can screen with custom sources" do
      {:ok, result} =
        Sanctions.screen_entity("12345678", :company,
          name: "Test Company",
          sources: [:eu_consolidated]
        )

      assert result.sources_checked == [:eu_consolidated]
    end
  end

  describe "has_sanctions_hit?/3" do
    test "returns false for non-sanctioned entity" do
      # A generic company name unlikely to match sanctions lists
      refute Sanctions.has_sanctions_hit?("12345678", :company, name: "Random Czech Company s.r.o.")
    end

    test "returns a boolean" do
      result = Sanctions.has_sanctions_hit?("12345678", :company, name: "Test Company")

      assert is_boolean(result)
    end
  end

  describe "sanctions result structure" do
    test "no hit returns :none confidence" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Normal Czech Company s.r.o.")

      if not result.hit do
        assert result.confidence == :none
      end
    end

    test "no hit returns empty matches" do
      {:ok, result} = Sanctions.screen_entity("12345678", :company, name: "Normal Czech Company s.r.o.")

      if not result.hit do
        assert result.matches == []
      end
    end
  end
end
