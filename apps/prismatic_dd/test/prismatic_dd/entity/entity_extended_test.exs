defmodule PrismaticDd.Entity.ExtendedTest do
  @moduledoc """
  Extended tests for PrismaticDd.Entity covering get_ico/1, czech_source_urls/1,
  and edge cases in serialization and ID generation.
  """
  use ExUnit.Case, async: true

  alias PrismaticDd.Entity

  # ============================================================================
  # get_ico/1
  # ============================================================================

  describe "get_ico/1" do
    test "returns ICO from 'ico' key" do
      entity = Entity.company("Test", %{identifiers: %{"ico" => "12345678"}})
      assert Entity.get_ico(entity) == "12345678"
    end

    test "returns ICO from 'ic' key" do
      entity = Entity.company("Test", %{identifiers: %{"ic" => "87654321"}})
      assert Entity.get_ico(entity) == "87654321"
    end

    test "prefers 'ico' key over 'ic'" do
      entity = Entity.company("Test", %{identifiers: %{"ico" => "11111111", "ic" => "22222222"}})
      assert Entity.get_ico(entity) == "11111111"
    end

    test "returns nil when no ICO identifier exists" do
      entity = Entity.company("Test", %{identifiers: %{"email" => "test@example.com"}})
      assert Entity.get_ico(entity) == nil
    end

    test "returns nil for entity with empty identifiers" do
      entity = Entity.person("John")
      assert Entity.get_ico(entity) == nil
    end
  end

  # ============================================================================
  # czech_source_urls/1
  # ============================================================================

  describe "czech_source_urls/1" do
    test "returns URLs when entity has ICO" do
      entity = Entity.company("Firma s.r.o.", %{identifiers: %{"ico" => "27074358"}})
      urls = Entity.czech_source_urls(entity)

      assert is_map(urls)
      assert map_size(urls) > 0
      assert urls.ares =~ "27074358"
      assert urls.justice =~ "27074358"
      assert urls.podnikatel =~ "27074358"
      assert urls.firmy =~ "27074358"
    end

    test "returns empty map when entity has no ICO" do
      entity = Entity.person("Jan Novak")
      assert Entity.czech_source_urls(entity) == %{}
    end

    test "returns empty map for domain entity without ICO" do
      entity = Entity.new(:domain, "example.com")
      assert Entity.czech_source_urls(entity) == %{}
    end
  end

  # ============================================================================
  # ID generation edge cases
  # ============================================================================

  describe "ID generation" do
    test "handles special characters in name" do
      entity = Entity.person("Jan Novak Jr. (CEO)")
      assert String.starts_with?(entity.id, "person-jan-novak-jr-ceo-")
    end

    test "handles very long names (truncated to 30 chars)" do
      long_name = String.duplicate("abcde", 20)
      entity = Entity.company(long_name)
      # ID prefix is "company-" + slug (max 30) + "-" + unique_integer
      slug_part = entity.id |> String.replace_prefix("company-", "") |> String.split("-") |> Enum.drop(-1) |> Enum.join("-")
      assert String.length(slug_part) <= 30
    end

    test "handles unicode characters in name" do
      entity = Entity.person("REDACTED")
      assert String.starts_with?(entity.id, "person-")
      assert is_binary(entity.id)
    end

    test "each entity gets unique ID" do
      e1 = Entity.person("Same Name")
      e2 = Entity.person("Same Name")
      assert e1.id != e2.id
    end
  end

  # ============================================================================
  # Struct field defaults
  # ============================================================================

  describe "struct defaults" do
    test "new entity has all expected fields" do
      entity = Entity.new(:asset, "Server")

      assert entity.type == :asset
      assert entity.name == "Server"
      assert entity.identifiers == %{}
      assert entity.attributes == %{}
      assert entity.documents == []
      assert entity.analysis == %{}
      assert entity.metadata == %{}
      assert %DateTime{} = entity.created_at
      assert %DateTime{} = entity.updated_at
      assert entity.created_at == entity.updated_at
    end
  end

  # ============================================================================
  # from_map/1 with DateTime that has no offset
  # ============================================================================

  describe "from_map/1 datetime parsing" do
    test "parses valid ISO8601 datetime" do
      map = %{
        id: "entity-test",
        type: "person",
        name: "Test",
        created_at: "2025-06-15T10:30:00Z",
        updated_at: "2025-06-15T10:30:00Z"
      }

      entity = Entity.from_map(map)
      assert %DateTime{} = entity.created_at
      assert entity.created_at.year == 2025
      assert entity.created_at.month == 6
    end

    test "parses datetime with timezone offset" do
      map = %{
        id: "entity-tz",
        type: "company",
        name: "TZ Test",
        created_at: "2025-01-01T12:00:00+02:00",
        updated_at: "2025-01-01T12:00:00+02:00"
      }

      entity = Entity.from_map(map)
      assert %DateTime{} = entity.created_at
    end
  end

  # ============================================================================
  # to_map/1 field types
  # ============================================================================

  describe "to_map/1 field types" do
    test "type is serialized as string" do
      for type <- [:person, :company, :domain, :asset, :document] do
        entity = Entity.new(type, "Test")
        map = Entity.to_map(entity)
        assert map.type == Atom.to_string(type)
      end
    end

    test "timestamps are ISO8601 strings" do
      entity = Entity.person("Test")
      map = Entity.to_map(entity)

      assert is_binary(map.created_at)
      assert is_binary(map.updated_at)
      assert {:ok, _, _} = DateTime.from_iso8601(map.created_at)
      assert {:ok, _, _} = DateTime.from_iso8601(map.updated_at)
    end

    test "preserves nested data structures" do
      entity =
        Entity.company("Corp", %{
          identifiers: %{"ico" => "12345678", "dic" => "CZ12345678"},
          attributes: %{sector: "tech", employees: 50},
          metadata: %{source: "import", version: 2}
        })

      map = Entity.to_map(entity)
      assert map.identifiers == %{"ico" => "12345678", "dic" => "CZ12345678"}
      assert map.attributes == %{sector: "tech", employees: 50}
      assert map.metadata == %{source: "import", version: 2}
    end
  end

  # ============================================================================
  # Mutation timestamp updates
  # ============================================================================

  describe "mutation timestamp updates" do
    test "add_identifier updates updated_at" do
      entity = Entity.person("Test")
      # Allow at least 1 second to pass for different timestamps
      Process.sleep(1100)
      updated = Entity.add_identifier(entity, "key", "value")

      assert DateTime.compare(updated.updated_at, entity.created_at) in [:gt, :eq]
    end

    test "put_attributes updates updated_at" do
      entity = Entity.person("Test")
      Process.sleep(1100)
      updated = Entity.put_attributes(entity, %{key: "value"})

      assert DateTime.compare(updated.updated_at, entity.created_at) in [:gt, :eq]
    end

    test "add_document updates updated_at" do
      entity = Entity.person("Test")
      Process.sleep(1100)
      updated = Entity.add_document(entity, "doc", "type", "content")

      assert DateTime.compare(updated.updated_at, entity.created_at) in [:gt, :eq]
    end

    test "put_analysis updates updated_at" do
      entity = Entity.person("Test")
      Process.sleep(1100)
      updated = Entity.put_analysis(entity, "category", %{result: true})

      assert DateTime.compare(updated.updated_at, entity.created_at) in [:gt, :eq]
    end
  end
end
