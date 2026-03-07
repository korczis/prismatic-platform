defmodule PrismaticDd.SourceTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Source

  describe "validate_config/1" do
    test "returns :ok for valid config with slug, name, group" do
      config = %{slug: "test-source", name: "Test Source", group: :test}
      assert :ok = Source.validate_config(config)
    end

    test "returns :ok for full config with all fields" do
      config = %{
        slug: "forbes-cz",
        name: "Forbes CZ",
        group: :forbes,
        entity_type: :person,
        estimated_count: 100,
        refresh_interval_hours: 168,
        has_static_fallback: true,
        adapter_module: nil,
        adapter_function: nil,
        tags: ["czech", "wealth"]
      }

      assert :ok = Source.validate_config(config)
    end

    test "returns error for config missing slug" do
      config = %{name: "Test", group: :test}
      assert {:error, :invalid_config} = Source.validate_config(config)
    end

    test "returns error for config with non-binary slug" do
      config = %{slug: :test, name: "Test", group: :test}
      assert {:error, :invalid_config} = Source.validate_config(config)
    end

    test "returns error for config with non-binary name" do
      config = %{slug: "test", name: :test, group: :test}
      assert {:error, :invalid_config} = Source.validate_config(config)
    end

    test "returns error for config with non-atom group" do
      config = %{slug: "test", name: "Test", group: "test"}
      assert {:error, :invalid_config} = Source.validate_config(config)
    end

    test "returns error for empty map" do
      assert {:error, :invalid_config} = Source.validate_config(%{})
    end

    test "returns error for nil" do
      assert {:error, :invalid_config} = Source.validate_config(nil)
    end
  end

  describe "Source behaviour implementation" do
    test "ForbesCz implements Source behaviour" do
      config = PrismaticDd.Sources.ForbesCz.get_source_config()
      assert is_map(config)
      assert config.slug == "forbes-cz"
      assert config.group == :forbes
      assert config.entity_type == :person
    end

    test "Parliament implements Source behaviour" do
      config = PrismaticDd.Sources.Parliament.get_source_config()
      assert is_map(config)
      assert config.slug == "parliament"
      assert config.group == :parliament
      assert config.entity_type == :person
    end

    test "Senate implements Source behaviour" do
      config = PrismaticDd.Sources.Senate.get_source_config()
      assert is_map(config)
      assert config.slug == "senate"
      assert config.group == :senate
      assert config.entity_type == :person
    end

    test "LocalGov implements Source behaviour" do
      config = PrismaticDd.Sources.LocalGov.get_source_config()
      assert is_map(config)
      assert config.slug == "local-gov"
      assert config.group == :local_gov
      assert config.entity_type == :person
    end

    test "Isds implements Source behaviour" do
      config = PrismaticDd.Sources.Isds.get_source_config()
      assert is_map(config)
      assert config.slug == "isds"
      assert config.group == :isds
      assert config.entity_type == :mixed
    end
  end

  describe "normalize callback" do
    test "ForbesCz.normalize returns proper entity attrs structure" do
      raw_data = %{
        "name" => "Test Person",
        "rank" => 1,
        "net_worth" => 50_000_000_000,
        "industry" => "Technology"
      }

      result = PrismaticDd.Sources.ForbesCz.normalize(raw_data)

      assert is_map(result)
      assert Map.has_key?(result, :name)
      assert Map.has_key?(result, :type)
      assert Map.has_key?(result, :source_id)
      assert Map.has_key?(result, :attributes)
      assert result.type == "person"
    end

    test "Parliament.normalize returns proper entity attrs structure" do
      raw_data = %{
        "name" => "Test Member",
        "party" => "Party A",
        "region" => "Prague",
        "id" => "123"
      }

      result = PrismaticDd.Sources.Parliament.normalize(raw_data)

      assert is_map(result)
      assert Map.has_key?(result, :name)
      assert Map.has_key?(result, :type)
      assert Map.has_key?(result, :source_id)
    end
  end

  describe "extract_relationships default" do
    test "default extract_relationships returns empty list for data without relationships" do
      assert [] == PrismaticDd.Sources.ForbesCz.extract_relationships(%{}, "entity-1")
      assert [] == PrismaticDd.Sources.Parliament.extract_relationships(%{}, "entity-2")
      assert [] == PrismaticDd.Sources.Senate.extract_relationships(%{}, "entity-3")
      assert [] == PrismaticDd.Sources.LocalGov.extract_relationships(%{}, "entity-4")
      assert [] == PrismaticDd.Sources.Isds.extract_relationships(%{}, "entity-5")
    end

    test "Isds extract_relationships creates ARES link when ICO present" do
      raw = %{"ico" => "12345678"}
      rels = PrismaticDd.Sources.Isds.extract_relationships(raw, "isds-test")
      assert length(rels) == 1
      assert hd(rels).type == "registered_as"
      assert hd(rels).to_source_id == "ares-12345678"
    end
  end
end
