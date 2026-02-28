defmodule PrismaticNexus.Resolution.CanonicalStoreTest do
  use ExUnit.Case

  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Resolution.CanonicalStore

  setup do
    CanonicalStore.clear()
    :ok
  end

  defp create_entity(name, identifiers, opts \\ []) do
    type = Keyword.get(opts, :type, :company)
    category = Keyword.get(opts, :category, :czech)
    adapter = Keyword.get(opts, :adapter, "ares")

    evidence = Evidence.new(
      source_adapter: adapter,
      source_category: category,
      confidence: 0.95
    )

    {:ok, entity} = Canonical.new(type, name, identifiers, evidence: [evidence])
    entity
  end

  describe "put/1 and get/1" do
    test "stores and retrieves entity" do
      entity = create_entity("Navigara AI", %{ico: "21893641"})
      assert :ok = CanonicalStore.put(entity)
      assert {:ok, retrieved} = CanonicalStore.get(entity.id)
      assert retrieved.canonical_name == "Navigara AI"
    end

    test "returns error for nonexistent entity" do
      assert {:error, :not_found} = CanonicalStore.get("nonexistent_id")
    end

    test "overwrites existing entity" do
      entity_v1 = create_entity("Test Corp V1", %{ico: "11111111"})
      :ok = CanonicalStore.put(entity_v1)

      # Create same ID entity with updated info
      {:ok, entity_v2} = Canonical.merge_attributes(entity_v1, %{website: "test.com"})
      :ok = CanonicalStore.put(entity_v2)

      {:ok, retrieved} = CanonicalStore.get(entity_v1.id)
      assert retrieved.attributes[:website] == "test.com"
    end
  end

  describe "find_by_name/1" do
    test "finds entity by normalized name" do
      entity = create_entity("Navigara AI s.r.o.", %{ico: "21893641"})
      :ok = CanonicalStore.put(entity)

      results = CanonicalStore.find_by_name(entity.normalized_name)
      assert length(results) > 0
      assert List.first(results).id == entity.id
    end

    test "returns empty list for unknown name" do
      assert CanonicalStore.find_by_name("nonexistent name") == []
    end

    test "name lookup is case-insensitive" do
      entity = create_entity("Test Corp", %{ico: "12345678"})
      :ok = CanonicalStore.put(entity)

      results = CanonicalStore.find_by_name("test corp")
      assert length(results) > 0
    end
  end

  describe "find_by_identifier/2" do
    test "finds entity by ICO" do
      entity = create_entity("Navigara AI", %{ico: "21893641"})
      :ok = CanonicalStore.put(entity)

      results = CanonicalStore.find_by_identifier(:ico, "21893641")
      assert length(results) == 1
      assert List.first(results).id == entity.id
    end

    test "finds entity by domain" do
      entity = create_entity("example.com", %{domain: "example.com"}, type: :domain)
      :ok = CanonicalStore.put(entity)

      results = CanonicalStore.find_by_identifier(:domain, "example.com")
      assert length(results) == 1
    end

    test "returns empty list for unknown identifier" do
      assert CanonicalStore.find_by_identifier(:ico, "99999999") == []
    end

    test "identifier lookup is case-insensitive" do
      entity = create_entity("Example Domain", %{domain: "Example.COM"}, type: :domain)
      :ok = CanonicalStore.put(entity)

      results = CanonicalStore.find_by_identifier(:domain, "example.com")
      assert length(results) == 1
    end
  end

  describe "find_by_source/1" do
    test "finds entities by source adapter" do
      entity = create_entity("Test Corp", %{ico: "12345678"}, adapter: "czech_ares")
      :ok = CanonicalStore.put(entity)

      results = CanonicalStore.find_by_source("czech_ares")
      assert length(results) == 1
      assert List.first(results).id == entity.id
    end

    test "returns empty list for unknown source" do
      assert CanonicalStore.find_by_source("nonexistent_adapter") == []
    end
  end

  describe "find_candidates/1" do
    test "finds candidates by identifier match" do
      existing = create_entity("Existing Corp", %{ico: "11111111"})
      :ok = CanonicalStore.put(existing)

      # Use an additional identifier so the incoming entity gets a different
      # deterministic ID while still sharing the ICO for candidate matching
      incoming = create_entity("New Corp", %{ico: "11111111", domain: "newcorp.com"}, adapter: "justice")

      candidates = CanonicalStore.find_candidates(incoming)
      assert length(candidates) > 0
      assert List.first(candidates).id == existing.id
    end

    test "finds candidates by name match" do
      existing = create_entity("Test Company Ltd", %{ico: "22222222"})
      :ok = CanonicalStore.put(existing)

      incoming = create_entity("Test Company Ltd", %{ico: "33333333"}, adapter: "justice")

      candidates = CanonicalStore.find_candidates(incoming)
      assert length(candidates) > 0
    end

    test "excludes self from candidates" do
      entity = create_entity("Self Corp", %{ico: "44444444"})
      :ok = CanonicalStore.put(entity)

      candidates = CanonicalStore.find_candidates(entity)
      assert Enum.empty?(candidates)
    end

    test "returns empty list when no candidates exist" do
      entity = create_entity("Unique Corp", %{ico: "55555555"})
      candidates = CanonicalStore.find_candidates(entity)
      assert candidates == []
    end
  end

  describe "exists?/1" do
    test "returns true for existing entity" do
      entity = create_entity("Exists Corp", %{ico: "66666666"})
      :ok = CanonicalStore.put(entity)
      assert CanonicalStore.exists?(entity.id)
    end

    test "returns false for nonexistent entity" do
      refute CanonicalStore.exists?("nonexistent")
    end
  end

  describe "delete/1" do
    test "removes entity and index entries" do
      entity = create_entity("Delete Me Corp", %{ico: "77777777"})
      :ok = CanonicalStore.put(entity)
      assert CanonicalStore.exists?(entity.id)

      :ok = CanonicalStore.delete(entity.id)
      refute CanonicalStore.exists?(entity.id)
      assert CanonicalStore.find_by_identifier(:ico, "77777777") == []
    end
  end

  describe "count/0" do
    test "returns 0 for empty store" do
      assert CanonicalStore.count() == 0
    end

    test "returns correct count after inserts" do
      entity_a = create_entity("Corp A", %{ico: "11111111"})
      entity_b = create_entity("Corp B", %{ico: "22222222"})
      :ok = CanonicalStore.put(entity_a)
      :ok = CanonicalStore.put(entity_b)

      assert CanonicalStore.count() == 2
    end
  end

  describe "stats/0" do
    test "tracks put operations" do
      entity = create_entity("Stats Corp", %{ico: "88888888"})
      :ok = CanonicalStore.put(entity)

      stats = CanonicalStore.stats()
      assert stats.puts >= 1
    end
  end

  describe "clear/0" do
    test "removes all entities and indexes" do
      entity = create_entity("Clear Corp", %{ico: "99999999"})
      :ok = CanonicalStore.put(entity)
      assert CanonicalStore.count() > 0

      :ok = CanonicalStore.clear()
      assert CanonicalStore.count() == 0
      assert CanonicalStore.find_by_identifier(:ico, "99999999") == []
    end
  end
end
