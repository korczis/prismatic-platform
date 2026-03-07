defmodule PrismaticDd.Sources.IsdsTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Sources.Isds

  describe "get_source_config/0" do
    test "returns valid source configuration" do
      config = Isds.get_source_config()

      assert config.slug == "isds"
      assert config.name == "Czech Data Box Registry (ISDS)"
      assert config.group == :isds
      assert config.entity_type == :mixed
      assert config.estimated_count == 5_000
      assert config.refresh_interval_hours == 168
      assert config.has_static_fallback == false
      assert is_list(config.tags)
      assert "czech" in config.tags
      assert "isds" in config.tags
      assert "government" in config.tags
    end
  end

  describe "normalize/1" do
    test "normalizes OVM (government) data box" do
      raw = %{
        "id" => "abc123",
        "type" => :OVM,
        "name" => "Ministerstvo financí",
        "ico" => "00006947",
        "address_city" => "Praha",
        "address_zip" => "11821",
        "active" => true,
        "open_addressing" => true
      }

      result = Isds.normalize(raw)

      assert result.name == "Ministerstvo financí"
      assert result.type == "government"
      assert result.source_id == "isds-abc123"
      assert result.identifiers["data_box_id"] == "abc123"
      assert result.identifiers["ico"] == "00006947"
      assert result.attributes["data_box_id"] == "abc123"
      assert result.attributes["data_box_type"] == "OVM"
      assert result.attributes["data_box_type_label"] == "government"
      assert result.attributes["ico"] == "00006947"
      assert result.attributes["address_city"] == "Praha"
      assert result.attributes["active"] == true
      assert result.attributes["source"] == "Czech ISDS (Datové Schránky)"
    end

    test "normalizes PO (legal entity) data box" do
      raw = %{
        "id" => "xyz789",
        "type" => :PO,
        "name" => "Navigara s.r.o.",
        "ico" => "27074358",
        "email" => "info@navigara.com",
        "active" => true
      }

      result = Isds.normalize(raw)

      assert result.name == "Navigara s.r.o."
      assert result.type == "company"
      assert result.source_id == "isds-xyz789"
      assert result.identifiers["ico"] == "27074358"
      assert result.identifiers["email"] == "info@navigara.com"
      assert result.attributes["email"] == "info@navigara.com"
    end

    test "normalizes FO (natural person) data box" do
      raw = %{
        "id" => "fo001",
        "type" => :FO,
        "name" => "Jan Novák",
        "nationality" => "CZ",
        "active" => true
      }

      result = Isds.normalize(raw)

      assert result.name == "Jan Novák"
      assert result.type == "person"
      assert result.source_id == "isds-fo001"
      assert result.attributes["nationality"] == "CZ"
    end

    test "normalizes PFO (business person) data box" do
      raw = %{
        "id" => "pfo001",
        "type" => :PFO,
        "name" => "Petr Svoboda",
        "ico" => "12345678",
        "active" => false
      }

      result = Isds.normalize(raw)

      assert result.name == "Petr Svoboda"
      assert result.type == "business_person"
      assert result.source_id == "isds-pfo001"
      assert result.attributes["active"] == false
    end

    test "handles missing fields gracefully" do
      raw = %{"id" => "min001"}

      result = Isds.normalize(raw)

      assert result.name == "Unknown"
      assert result.source_id == "isds-min001"
      assert result.attributes["data_box_id"] == "min001"
      assert result.attributes["source"] == "Czech ISDS (Datové Schránky)"
    end
  end

  describe "extract_relationships/2" do
    test "creates ARES relationship when ICO present" do
      raw = %{"ico" => "27074358", "id" => "xyz789"}
      rels = Isds.extract_relationships(raw, "isds-xyz789")

      assert length(rels) == 1
      [rel] = rels
      assert rel.from_source_id == "isds-xyz789"
      assert rel.to_source_id == "ares-27074358"
      assert rel.type == "registered_as"
      assert rel.attributes["confidence"] == 0.95
      assert rel.attributes["ico"] == "27074358"
      assert rel.attributes["link_type"] == "isds_to_ares"
    end

    test "returns empty list when no ICO" do
      raw = %{"id" => "fo001", "name" => "Jan Novák"}
      assert Isds.extract_relationships(raw, "isds-fo001") == []
    end

    test "returns empty list when ICO is empty string" do
      raw = %{"ico" => "", "id" => "fo002"}
      assert Isds.extract_relationships(raw, "isds-fo002") == []
    end
  end

  describe "fetch/1" do
    test "returns error when no search criteria provided" do
      assert {:error, :no_search_criteria} = Isds.fetch([])
    end
  end
end
