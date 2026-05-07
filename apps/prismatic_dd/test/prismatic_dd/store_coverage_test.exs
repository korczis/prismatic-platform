defmodule PrismaticDd.StoreCoverageTest do
  @moduledoc """
  Targeted tests for store-specific functions not exposed by the main PrismaticDd API.
  Covers coverage gaps in Entity.Store, Graph.Store, and Case.Store.
  """
  use ExUnit.Case

  alias PrismaticDd.Case.Store, as: CaseStore
  alias PrismaticDd.Entity.Store, as: EntityStore
  alias PrismaticDd.Graph.{Relationship, Store}
  alias PrismaticDd.{Case, Entity}

  setup do
    Enum.each(PrismaticDd.list_relationships(), fn r -> PrismaticDd.delete_relationship(r.id) end)
    Enum.each(PrismaticDd.list_cases(), fn c -> PrismaticDd.delete_case(c.id) end)
    Enum.each(PrismaticDd.list_entities(), fn e -> PrismaticDd.delete_entity(e.id) end)
    :ok
  end

  # ============================================================================
  # Entity.Store: find_by_identifier/2
  # ============================================================================

  describe "EntityStore.find_by_identifier/2" do
    test "finds entity by identifier key and value" do
      entity =
        Entity.person("Jan Novak", %{identifiers: %{"ico" => "12345678"}})

      {:ok, _saved} = EntityStore.save(entity)

      results = EntityStore.find_by_identifier("ico", "12345678")
      assert length(results) == 1
      assert hd(results).name == "Jan Novak"
    end

    test "returns empty when no match" do
      entity = Entity.person("Nobody", %{identifiers: %{"ico" => "99999999"}})
      {:ok, _} = EntityStore.save(entity)

      assert EntityStore.find_by_identifier("ico", "00000000") == []
    end

    test "returns empty when identifier key does not exist" do
      entity = Entity.person("No Key")
      {:ok, _} = EntityStore.save(entity)

      assert EntityStore.find_by_identifier("nonexistent_key", "value") == []
    end

    test "finds multiple entities with same identifier" do
      e1 = Entity.company("Company A", %{identifiers: %{"country" => "CZ"}})
      e2 = Entity.company("Company B", %{identifiers: %{"country" => "CZ"}})
      {:ok, _} = EntityStore.save(e1)
      {:ok, _} = EntityStore.save(e2)

      results = EntityStore.find_by_identifier("country", "CZ")
      assert length(results) == 2
    end
  end

  # ============================================================================
  # Entity.Store: search/1
  # ============================================================================

  describe "EntityStore.search/1" do
    test "case-insensitive search" do
      entity = Entity.person("Jan Novak")
      {:ok, _} = EntityStore.save(entity)

      assert length(EntityStore.search("jan")) == 1
      assert length(EntityStore.search("JAN")) == 1
      assert length(EntityStore.search("NOVAK")) == 1
    end

    test "partial name match" do
      entity = Entity.company("Acme Corporation Ltd")
      {:ok, _} = EntityStore.save(entity)

      assert length(EntityStore.search("Corp")) == 1
      assert length(EntityStore.search("Acme")) == 1
    end

    test "no match returns empty" do
      entity = Entity.person("Someone")
      {:ok, _} = EntityStore.save(entity)

      assert EntityStore.search("zzz_nonexistent") == []
    end
  end

  # ============================================================================
  # Case.Store: get_claude_md/1 and put_claude_md/2
  # ============================================================================

  describe "CaseStore.get_claude_md/1 and put_claude_md/2" do
    test "put and get claude.md roundtrip" do
      case_data = Case.new("Claude MD Test")
      {:ok, saved} = CaseStore.save(case_data)

      content = "# Case Context\n\nCustom Claude context for this case."
      :ok = CaseStore.put_claude_md(saved.id, content)

      {:ok, retrieved} = CaseStore.get_claude_md(saved.id)
      assert retrieved == content
    end

    test "get_claude_md/1 returns default content for new case" do
      case_data = Case.new("Default Claude MD")
      {:ok, saved} = CaseStore.save(case_data)

      {:ok, content} = CaseStore.get_claude_md(saved.id)
      assert content =~ "Case Context"
      assert content =~ "Default Claude MD"
    end
  end

  # ============================================================================
  # Case.Store: search/1
  # ============================================================================

  describe "CaseStore.search/1" do
    test "case-insensitive search" do
      case_data = Case.new("Financial Investigation")
      {:ok, _} = CaseStore.save(case_data)

      assert length(CaseStore.search("financial")) == 1
      assert length(CaseStore.search("FINANCIAL")) == 1
    end

    test "partial match" do
      case_data = Case.new("Anti-Money Laundering Case")
      {:ok, _} = CaseStore.save(case_data)

      assert length(CaseStore.search("Money")) == 1
    end
  end

  # ============================================================================
  # Graph.Store: connected_to/1
  # ============================================================================

  describe "Store.connected_to/1" do
    test "returns both incoming and outgoing relationships" do
      {:ok, person} = PrismaticDd.create_person("Hub Person")
      {:ok, company1} = PrismaticDd.create_company("Company 1")
      {:ok, company2} = PrismaticDd.create_company("Company 2")

      {:ok, _} = PrismaticDd.create_relationship(person.id, company1.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(company2.id, person.id, :employs)

      connected = Store.connected_to(person.id)
      assert length(connected) == 2
    end

    test "deduplicates relationships" do
      {:ok, person} = PrismaticDd.create_person("Dedup Person")
      {:ok, company} = PrismaticDd.create_company("Dedup Company")

      {:ok, _} = PrismaticDd.create_relationship(person.id, company.id, :owns)

      connected = Store.connected_to(person.id)
      ids = Enum.map(connected, & &1.id)
      assert ids == Enum.uniq(ids)
    end

    test "returns empty for unknown entity" do
      assert Store.connected_to("unknown-entity") == []
    end
  end

  # ============================================================================
  # Graph.Store: delete_for_entity/1
  # ============================================================================

  describe "Store.delete_for_entity/1" do
    test "removes all relationships for an entity" do
      {:ok, person} = PrismaticDd.create_person("Delete All Rels")
      {:ok, c1} = PrismaticDd.create_company("C1")
      {:ok, c2} = PrismaticDd.create_company("C2")

      {:ok, _} = PrismaticDd.create_relationship(person.id, c1.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(person.id, c2.id, :director_of)

      assert length(Store.connected_to(person.id)) == 2

      Store.delete_for_entity(person.id)

      assert Store.connected_to(person.id) == []
    end

    test "does not affect other entities' relationships" do
      {:ok, p1} = PrismaticDd.create_person("Person 1")
      {:ok, p2} = PrismaticDd.create_person("Person 2")
      {:ok, c} = PrismaticDd.create_company("Shared Company")

      {:ok, _} = PrismaticDd.create_relationship(p1.id, c.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(p2.id, c.id, :director_of)

      Store.delete_for_entity(p1.id)

      assert Store.connected_to(p1.id) == []
      # p2's relationship should still exist
      assert length(Store.from_entity(p2.id)) == 1
    end
  end

  # ============================================================================
  # Graph.Store: traverse/2 multi-level
  # ============================================================================

  describe "Store.traverse/2" do
    test "multi-level traversal with depth 2" do
      {:ok, p} = PrismaticDd.create_person("Root")
      {:ok, c1} = PrismaticDd.create_company("Level 1")
      {:ok, c2} = PrismaticDd.create_company("Level 2")

      {:ok, _} = PrismaticDd.create_relationship(p.id, c1.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(c1.id, c2.id, :owns)

      result = Store.traverse(p.id, 2)

      assert Map.has_key?(result, p.id)
      assert Map.has_key?(result, c1.id)
      assert Map.has_key?(result, c2.id)
      assert result[p.id] == 0
      assert result[c1.id] == 1
      assert result[c2.id] == 2
    end

    test "multi-level traversal with depth 3" do
      {:ok, a} = PrismaticDd.create_person("A")
      {:ok, b} = PrismaticDd.create_company("B")
      {:ok, c} = PrismaticDd.create_company("C")
      {:ok, d} = PrismaticDd.create_company("D")

      {:ok, _} = PrismaticDd.create_relationship(a.id, b.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(b.id, c.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(c.id, d.id, :owns)

      result = Store.traverse(a.id, 3)

      assert map_size(result) == 4
      assert result[a.id] == 0
      assert result[d.id] == 3
    end

    test "cycle detection - does not revisit nodes" do
      {:ok, a} = PrismaticDd.create_person("Cycle A")
      {:ok, b} = PrismaticDd.create_company("Cycle B")
      {:ok, c} = PrismaticDd.create_company("Cycle C")

      {:ok, _} = PrismaticDd.create_relationship(a.id, b.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(b.id, c.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(c.id, a.id, :partner_with)

      result = Store.traverse(a.id, 5)

      # Should visit each node exactly once
      assert map_size(result) == 3
    end
  end

  # ============================================================================
  # Graph.Store: related_entities/2
  # ============================================================================

  describe "Store.related_entities/2" do
    test "excludes start entity from results" do
      {:ok, p} = PrismaticDd.create_person("Start")
      {:ok, c} = PrismaticDd.create_company("End")
      {:ok, _} = PrismaticDd.create_relationship(p.id, c.id, :owns)

      results = Store.related_entities(p.id, 1)
      refute p.id in results
      assert c.id in results
    end

    test "default depth is 1" do
      {:ok, a} = PrismaticDd.create_person("A Default")
      {:ok, b} = PrismaticDd.create_company("B Default")
      {:ok, c} = PrismaticDd.create_company("C Default")

      {:ok, _} = PrismaticDd.create_relationship(a.id, b.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(b.id, c.id, :owns)

      results = Store.related_entities(a.id)
      assert b.id in results
      refute c.id in results
    end
  end

  # ============================================================================
  # Relationship.from_map/1 edge cases
  # ============================================================================

  describe "Relationship.from_map/1 edge cases" do
    test "handles nil attributes and metadata" do
      rel = Relationship.new("from-1", "to-1", :owns)
      map = Relationship.to_map(rel) |> Map.delete(:attributes) |> Map.delete(:metadata)

      roundtripped = Relationship.from_map(map)
      assert roundtripped.attributes == %{}
      assert roundtripped.metadata == %{}
    end

    test "handles nil timestamps" do
      map = %{
        id: "rel-test",
        from_id: "from-1",
        to_id: "to-1",
        type: "owns",
        attributes: %{},
        metadata: %{},
        created_at: nil,
        updated_at: nil
      }

      rel = Relationship.from_map(map)
      assert rel.created_at == nil
      assert rel.updated_at == nil
    end
  end

  # ============================================================================
  # Case.from_map/1 edge cases
  # ============================================================================

  describe "Case.from_map/1 edge cases" do
    test "handles nil optional fields" do
      map = %{
        id: "test-case",
        name: "Test",
        description: nil,
        status: "draft",
        risk_level: "unknown",
        entity_ids: nil,
        tags: nil,
        notes: nil,
        metadata: nil,
        created_at: nil,
        updated_at: nil
      }

      case_data = Case.from_map(map)
      assert case_data.description == ""
      assert case_data.entity_ids == []
      assert case_data.tags == []
      assert case_data.notes == ""
      assert case_data.metadata == %{}
    end

    test "handles string keys" do
      map = %{
        "id" => "test-string-keys",
        "name" => "String Key Test",
        "status" => "active",
        "risk_level" => "high"
      }

      case_data = Case.from_map(map)
      assert case_data.id == "test-string-keys"
      assert case_data.name == "String Key Test"
      assert case_data.status == :active
      assert case_data.risk_level == :high
    end

    test "handles invalid status gracefully" do
      map = %{
        id: "test-invalid",
        name: "Invalid Status",
        status: "invalid_status_value",
        risk_level: "invalid_risk"
      }

      case_data = Case.from_map(map)
      assert case_data.status == :draft
      assert case_data.risk_level == :unknown
    end
  end

  # ============================================================================
  # Entity.from_map/1 edge cases
  # ============================================================================

  describe "Entity.from_map/1 edge cases" do
    test "handles nil optional fields" do
      map = %{
        id: "entity-test",
        type: "person",
        name: "Test",
        identifiers: nil,
        attributes: nil,
        documents: nil,
        analysis: nil,
        metadata: nil,
        created_at: nil,
        updated_at: nil
      }

      entity = Entity.from_map(map)
      assert entity.identifiers == %{}
      assert entity.attributes == %{}
      assert entity.documents == []
      assert entity.analysis == %{}
      assert entity.metadata == %{}
    end

    test "handles string keys" do
      map = %{
        "id" => "entity-string",
        "type" => "company",
        "name" => "String Co"
      }

      entity = Entity.from_map(map)
      assert entity.id == "entity-string"
      assert entity.type == :company
      assert entity.name == "String Co"
    end
  end
end
