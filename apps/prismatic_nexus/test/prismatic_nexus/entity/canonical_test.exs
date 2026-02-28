defmodule PrismaticNexus.Entity.CanonicalTest do
  use ExUnit.Case, async: true

  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Evidence

  describe "new/3" do
    test "creates a valid entity with minimum fields" do
      assert {:ok, entity} = Canonical.new(:company, "Navigara AI s.r.o.", %{ico: "21893641"})
      assert entity.type == :company
      assert entity.canonical_name == "Navigara AI s.r.o."
      assert entity.identifiers == %{ico: "21893641"}
      assert is_binary(entity.id)
      assert String.starts_with?(entity.id, "nexus:company:sha256:")
    end

    test "generates deterministic IDs for same inputs" do
      {:ok, e1} = Canonical.new(:company, "Test Corp", %{ico: "12345678"})
      {:ok, e2} = Canonical.new(:company, "Test Corp", %{ico: "12345678"})
      assert e1.id == e2.id
    end

    test "generates different IDs for different types" do
      {:ok, e1} = Canonical.new(:company, "Test", %{id: "1"})
      {:ok, e2} = Canonical.new(:person, "Test", %{id: "1"})
      assert e1.id != e2.id
    end

    test "generates different IDs for different identifiers" do
      {:ok, e1} = Canonical.new(:company, "Corp", %{ico: "111"})
      {:ok, e2} = Canonical.new(:company, "Corp", %{ico: "222"})
      assert e1.id != e2.id
    end

    test "normalizes the name" do
      {:ok, entity} = Canonical.new(:person, "  Jan  NOVAK  ", %{id: "1"})
      assert entity.normalized_name == "jan novak"
    end

    test "strips non-alphanumeric from normalized name" do
      {:ok, entity} = Canonical.new(:company, "Test, s.r.o. (CZ)", %{id: "1"})
      assert entity.normalized_name == "test sro cz"
    end

    test "sets timestamps" do
      {:ok, entity} = Canonical.new(:company, "Test", %{id: "1"})
      assert %DateTime{} = entity.first_seen
      assert %DateTime{} = entity.last_seen
    end

    test "initializes with empty evidence chain" do
      {:ok, entity} = Canonical.new(:company, "Test", %{id: "1"})
      assert entity.evidence_chain == []
      assert entity.confidence == 0.0
      assert entity.source_count == 0
    end

    test "accepts optional attributes" do
      {:ok, entity} =
        Canonical.new(:company, "Test", %{id: "1"}, attributes: %{sector: "technology"})

      assert entity.attributes == %{sector: "technology"}
    end

    test "accepts optional tags as list" do
      {:ok, entity} =
        Canonical.new(:company, "Test", %{id: "1"}, tags: ["active", "czech"])

      assert MapSet.member?(entity.tags, "active")
      assert MapSet.member?(entity.tags, "czech")
    end

    test "accepts optional tags as MapSet" do
      {:ok, entity} =
        Canonical.new(:company, "Test", %{id: "1"}, tags: MapSet.new(["active"]))

      assert MapSet.member?(entity.tags, "active")
    end

    test "accepts optional metadata" do
      {:ok, entity} =
        Canonical.new(:company, "Test", %{id: "1"}, metadata: %{priority: :high})

      assert entity.metadata == %{priority: :high}
    end

    test "accepts optional evidence" do
      evidence =
        Evidence.new(
          source_adapter: "test",
          source_category: :czech,
          confidence: 0.95
        )

      {:ok, entity} =
        Canonical.new(:company, "Test", %{id: "1"}, evidence: [evidence])

      assert length(entity.evidence_chain) == 1
      assert entity.source_count == 1
    end

    test "rejects invalid entity type" do
      assert {:error, {:invalid_entity_type, :invalid}} =
               Canonical.new(:invalid, "Test", %{id: "1"})
    end

    test "rejects empty canonical name" do
      assert {:error, :empty_canonical_name} = Canonical.new(:company, "", %{id: "1"})
    end

    test "rejects non-binary name" do
      assert {:error, :invalid_arguments} = Canonical.new(:company, 123, %{id: "1"})
    end

    test "rejects non-map identifiers" do
      assert {:error, :invalid_arguments} = Canonical.new(:company, "Test", "not a map")
    end
  end

  describe "supported_types/0" do
    test "returns all entity types" do
      types = Canonical.supported_types()
      assert is_list(types)
      assert :person in types
      assert :company in types
      assert :organization in types
      assert :domain in types
      assert :ip_address in types
      assert :email in types
      assert :phone in types
      assert :document in types
      assert :asset in types
      assert :event in types
      assert length(types) == 10
    end
  end

  describe "valid_type?/1" do
    test "returns true for valid types" do
      assert Canonical.valid_type?(:company)
      assert Canonical.valid_type?(:person)
      assert Canonical.valid_type?(:domain)
    end

    test "returns false for invalid types" do
      refute Canonical.valid_type?(:invalid)
      refute Canonical.valid_type?(:foo)
      refute Canonical.valid_type?(nil)
    end
  end

  describe "add_evidence/2" do
    test "adds evidence and updates confidence" do
      {:ok, entity} = Canonical.new(:company, "Test", %{id: "1"})
      assert entity.confidence == 0.0

      evidence =
        Evidence.new(
          source_adapter: "ares",
          source_category: :czech,
          confidence: 0.95
        )

      {:ok, updated} = Canonical.add_evidence(entity, evidence)
      assert length(updated.evidence_chain) == 1
      assert updated.confidence == 0.95
      assert updated.source_count == 1
    end

    test "aggregates confidence from multiple sources" do
      {:ok, entity} = Canonical.new(:company, "Test", %{id: "1"})

      e1 =
        Evidence.new(source_adapter: "ares", source_category: :czech, confidence: 0.8)

      e2 =
        Evidence.new(source_adapter: "justice", source_category: :czech, confidence: 0.7)

      {:ok, updated1} = Canonical.add_evidence(entity, e1)
      {:ok, updated2} = Canonical.add_evidence(updated1, e2)

      assert length(updated2.evidence_chain) == 2
      # Bayesian: 1 - (1-0.8)(1-0.7) = 1 - 0.06 = 0.94
      assert updated2.confidence == 0.94
      assert updated2.source_count == 2
    end

    test "updates last_seen timestamp" do
      {:ok, entity} = Canonical.new(:company, "Test", %{id: "1"})
      initial_last_seen = entity.last_seen

      evidence =
        Evidence.new(source_adapter: "test", source_category: :global, confidence: 0.5)

      # Small delay to ensure timestamp difference
      Process.sleep(10)
      {:ok, updated} = Canonical.add_evidence(entity, evidence)
      assert DateTime.compare(updated.last_seen, initial_last_seen) in [:gt, :eq]
    end
  end

  describe "merge_attributes/2" do
    test "merges new attributes into entity" do
      {:ok, entity} =
        Canonical.new(:company, "Test", %{id: "1"}, attributes: %{sector: "tech"})

      {:ok, updated} =
        Canonical.merge_attributes(entity, %{employees: 50, revenue: "1M"})

      assert updated.attributes == %{sector: "tech", employees: 50, revenue: "1M"}
    end

    test "overwrites existing attributes" do
      {:ok, entity} =
        Canonical.new(:company, "Test", %{id: "1"}, attributes: %{sector: "tech"})

      {:ok, updated} = Canonical.merge_attributes(entity, %{sector: "finance"})
      assert updated.attributes == %{sector: "finance"}
    end
  end

  describe "add_tags/2" do
    test "adds new tags" do
      {:ok, entity} =
        Canonical.new(:company, "Test", %{id: "1"}, tags: ["active"])

      {:ok, updated} = Canonical.add_tags(entity, ["czech", "verified"])
      assert MapSet.member?(updated.tags, "active")
      assert MapSet.member?(updated.tags, "czech")
      assert MapSet.member?(updated.tags, "verified")
    end

    test "does not duplicate existing tags" do
      {:ok, entity} =
        Canonical.new(:company, "Test", %{id: "1"}, tags: ["active"])

      {:ok, updated} = Canonical.add_tags(entity, ["active", "new"])
      assert MapSet.size(updated.tags) == 2
    end
  end

  describe "to_map/1" do
    test "converts entity to serializable map" do
      {:ok, entity} = Canonical.new(:company, "Test Corp", %{ico: "123"})
      map = Canonical.to_map(entity)

      assert map.type == "company"
      assert map.canonical_name == "Test Corp"
      assert map.normalized_name == "test corp"
      assert map.identifiers == %{ico: "123"}
      assert is_binary(map.id)
      assert is_binary(map.first_seen)
      assert is_binary(map.last_seen)
      assert is_list(map.tags)
      assert map.evidence_count == 0
      assert map.confidence == 0.0
      assert map.source_count == 0
    end
  end

  describe "stale?/2" do
    test "returns false for fresh entity" do
      {:ok, entity} = Canonical.new(:company, "Test", %{id: "1"})
      refute Canonical.stale?(entity, 3600)
    end

    test "returns true for entity with nil last_seen" do
      {:ok, entity} = Canonical.new(:company, "Test", %{id: "1"})
      entity = %{entity | last_seen: nil}
      assert Canonical.stale?(entity, 3600)
    end
  end

  describe "age/1" do
    test "returns age in seconds" do
      {:ok, entity} = Canonical.new(:company, "Test", %{id: "1"})
      age = Canonical.age(entity)
      assert is_integer(age)
      assert age >= 0
    end

    test "returns 0 for entity with nil first_seen" do
      {:ok, entity} = Canonical.new(:company, "Test", %{id: "1"})
      entity = %{entity | first_seen: nil}
      assert Canonical.age(entity) == 0
    end
  end
end
