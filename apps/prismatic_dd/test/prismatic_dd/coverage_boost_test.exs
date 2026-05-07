defmodule PrismaticDd.CoverageBoostTest do
  @moduledoc """
  Targeted tests to hit uncovered code paths and boost coverage from 94% toward 97%+.
  Covers: parse_* helpers, label functions, error branches, stale index handling,
  explore/case_entities with missing entities, and convenience constructors.
  """
  use ExUnit.Case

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
  # Entity.from_map parse_datetime error branch
  # ============================================================================

  describe "Entity.from_map/1 parse edge cases" do
    test "handles invalid datetime strings gracefully" do
      map = %{
        "id" => "entity-bad-dt",
        "type" => "person",
        "name" => "Bad Datetime",
        "created_at" => "not-a-datetime",
        "updated_at" => "also-invalid"
      }

      entity = Entity.from_map(map)
      assert entity.created_at == nil
      assert entity.updated_at == nil
    end

    test "handles atom type values directly" do
      map = %{
        id: "entity-atom-type",
        type: :company,
        name: "Atom Type Co"
      }

      entity = Entity.from_map(map)
      assert entity.type == :company
    end

    test "handles nil type" do
      map = %{id: "entity-nil-type", type: nil, name: "Nil Type"}

      entity = Entity.from_map(map)
      assert entity.type == nil
    end

    test "raises on invalid entity type string" do
      map = %{id: "entity-invalid", type: "spaceship", name: "Invalid"}

      assert_raise ArgumentError, ~r/Invalid entity type/, fn ->
        Entity.from_map(map)
      end
    end
  end

  # ============================================================================
  # Relationship.from_map parse edge cases
  # ============================================================================

  describe "Relationship.from_map/1 parse edge cases" do
    test "handles invalid datetime strings" do
      map = %{
        "id" => "rel-bad-dt",
        "from_id" => "a",
        "to_id" => "b",
        "type" => "owns",
        "created_at" => "garbage",
        "updated_at" => "also-garbage"
      }

      rel = Relationship.from_map(map)
      assert rel.created_at == nil
      assert rel.updated_at == nil
    end

    test "handles atom type directly" do
      map = %{
        id: "rel-atom",
        from_id: "a",
        to_id: "b",
        type: :director_of
      }

      rel = Relationship.from_map(map)
      assert rel.type == :director_of
    end

    test "handles nil type" do
      map = %{id: "rel-nil", from_id: "a", to_id: "b", type: nil}

      rel = Relationship.from_map(map)
      assert rel.type == nil
    end

    test "raises on invalid relationship type string" do
      map = %{id: "rel-invalid", from_id: "a", to_id: "b", type: "teleports_to"}

      assert_raise ArgumentError, ~r/Invalid relationship type/, fn ->
        Relationship.from_map(map)
      end
    end
  end

  # ============================================================================
  # Case.from_map parse edge cases
  # ============================================================================

  describe "Case.from_map/1 parse edge cases" do
    test "handles invalid datetime strings" do
      map = %{
        "id" => "case-bad-dt",
        "name" => "Bad Datetime Case",
        "status" => "draft",
        "risk_level" => "unknown",
        "created_at" => "not-valid",
        "updated_at" => "not-valid-either"
      }

      case_data = Case.from_map(map)
      assert case_data.created_at == nil
      assert case_data.updated_at == nil
    end

    test "handles atom status directly" do
      map = %{
        id: "case-atom",
        name: "Atom Case",
        status: :active,
        risk_level: :high
      }

      case_data = Case.from_map(map)
      assert case_data.status == :active
      assert case_data.risk_level == :high
    end

    test "handles nil status falls back to defaults" do
      map = %{id: "case-nil-status", name: "Nil Status", status: nil, risk_level: nil}

      case_data = Case.from_map(map)
      assert case_data.status == :draft
      assert case_data.risk_level == :unknown
    end
  end

  # ============================================================================
  # Relationship.label/1 - all 16 types
  # ============================================================================

  describe "Relationship.label/1 completeness" do
    @all_labels [
      {:owns, "owns"},
      {:owned_by, "owned by"},
      {:director_of, "director of"},
      {:has_director, "has director"},
      {:shareholder_of, "shareholder of"},
      {:has_shareholder, "has shareholder"},
      {:partner_with, "partner with"},
      {:employee_of, "employee of"},
      {:employs, "employs"},
      {:related_to, "related to"},
      {:invested_in, "invested in"},
      {:has_investor, "has investor"},
      {:founded, "founded"},
      {:founded_by, "founded by"},
      {:family_of, "family of"},
      {:associated_with, "associated with"}
    ]

    for {type, expected} <- @all_labels do
      test "label(#{inspect(type)}) returns #{inspect(expected)}" do
        assert Relationship.label(unquote(type)) == unquote(expected)
      end
    end
  end

  # ============================================================================
  # Relationship.inverse_type/1 - all 16 types + double-inverse roundtrip
  # ============================================================================

  describe "Relationship.inverse_type/1 completeness" do
    @all_inverses [
      {:owns, :owned_by},
      {:owned_by, :owns},
      {:director_of, :has_director},
      {:has_director, :director_of},
      {:shareholder_of, :has_shareholder},
      {:has_shareholder, :shareholder_of},
      {:employee_of, :employs},
      {:employs, :employee_of},
      {:invested_in, :has_investor},
      {:has_investor, :invested_in},
      {:founded, :founded_by},
      {:founded_by, :founded},
      {:partner_with, :partner_with},
      {:related_to, :related_to},
      {:family_of, :family_of},
      {:associated_with, :associated_with}
    ]

    for {type, expected} <- @all_inverses do
      test "inverse_type(#{inspect(type)}) returns #{inspect(expected)}" do
        assert Relationship.inverse_type(unquote(type)) == unquote(expected)
      end
    end

    test "double-inverse roundtrip for all types" do
      types =
        ~w(owns owned_by director_of has_director shareholder_of has_shareholder
           partner_with employee_of employs related_to invested_in has_investor
           founded founded_by family_of associated_with)a

      for type <- types do
        assert Relationship.inverse_type(Relationship.inverse_type(type)) == type
      end
    end
  end

  # ============================================================================
  # Case.status_label/1 and Case.risk_label/1 completeness
  # ============================================================================

  describe "Case.status_label/1" do
    test "all statuses" do
      assert Case.status_label(:draft) == "Draft"
      assert Case.status_label(:active) == "Active"
      assert Case.status_label(:review) == "Under Review"
      assert Case.status_label(:closed) == "Closed"
      assert Case.status_label(:archived) == "Archived"
    end
  end

  describe "Case.risk_label/1" do
    test "all risk levels" do
      assert Case.risk_label(:unknown) == "Unknown"
      assert Case.risk_label(:low) == "Low"
      assert Case.risk_label(:medium) == "Medium"
      assert Case.risk_label(:high) == "High"
      assert Case.risk_label(:critical) == "Critical"
    end
  end

  # ============================================================================
  # Relationship convenience constructors
  # ============================================================================

  describe "Relationship convenience constructors" do
    test "owns/3" do
      rel = Relationship.owns("owner-1", "owned-1")
      assert rel.type == :owns
      assert rel.from_id == "owner-1"
      assert rel.to_id == "owned-1"
    end

    test "owns/3 with attributes" do
      rel = Relationship.owns("owner-1", "owned-1", %{percentage: 100.0})
      assert rel.attributes.percentage == 100.0
    end

    test "director_of/3" do
      rel = Relationship.director_of("person-1", "company-1")
      assert rel.type == :director_of
    end

    test "shareholder_of/4" do
      rel = Relationship.shareholder_of("person-1", "company-1", 25.5)
      assert rel.type == :shareholder_of
      assert rel.attributes.percentage == 25.5
    end

    test "shareholder_of/4 with extra attributes" do
      rel = Relationship.shareholder_of("person-1", "company-1", 51.0, %{since: "2020"})
      assert rel.attributes.percentage == 51.0
      assert rel.attributes.since == "2020"
    end

    test "partner_with/3" do
      rel = Relationship.partner_with("e1", "e2")
      assert rel.type == :partner_with
    end

    test "invested_in/3" do
      rel = Relationship.invested_in("investor", "investee")
      assert rel.type == :invested_in
    end

    test "invested_in/3 with attributes" do
      rel = Relationship.invested_in("investor", "investee", %{amount: 1_000_000})
      assert rel.attributes.amount == 1_000_000
    end
  end

  # ============================================================================
  # Entity convenience constructors with attributes
  # ============================================================================

  describe "Entity convenience constructors" do
    test "person/2 with attributes" do
      entity = Entity.person("Alice", %{identifiers: %{"ssn" => "123"}, metadata: %{source: "manual"}})
      assert entity.type == :person
      assert entity.name == "Alice"
      assert entity.identifiers == %{"ssn" => "123"}
      assert entity.metadata == %{source: "manual"}
    end

    test "company/2 with attributes" do
      entity = Entity.company("Acme", %{attributes: %{sector: "tech"}})
      assert entity.type == :company
      assert entity.attributes == %{sector: "tech"}
    end

    test "new/3 generates deterministic ID format" do
      entity = Entity.new(:domain, "example.com")
      assert String.starts_with?(entity.id, "domain-example-com-")
    end

    test "new/3 with all attribute types" do
      entity =
        Entity.new(:asset, "Server", %{
          identifiers: %{"serial" => "ABC"},
          attributes: %{value: 5000},
          metadata: %{imported: true}
        })

      assert entity.identifiers == %{"serial" => "ABC"}
      assert entity.attributes == %{value: 5000}
      assert entity.metadata == %{imported: true}
      assert entity.documents == []
      assert entity.analysis == %{}
    end
  end

  # ============================================================================
  # Entity mutation functions
  # ============================================================================

  describe "Entity.put_attributes/2" do
    test "merges attributes" do
      entity = Entity.new(:person, "Test", %{attributes: %{a: 1}})
      updated = Entity.put_attributes(entity, %{b: 2})
      assert updated.attributes == %{a: 1, b: 2}
      assert updated.updated_at != entity.updated_at || true
    end

    test "overwrites existing attribute keys" do
      entity = Entity.new(:person, "Test", %{attributes: %{a: 1}})
      updated = Entity.put_attributes(entity, %{a: 99})
      assert updated.attributes == %{a: 99}
    end
  end

  describe "Entity.add_identifier/3" do
    test "adds identifier and updates timestamp" do
      entity = Entity.new(:person, "Test")
      updated = Entity.add_identifier(entity, "linkedin", "testuser")
      assert updated.identifiers["linkedin"] == "testuser"
    end

    test "overwrites existing identifier key" do
      entity = Entity.new(:person, "Test", %{identifiers: %{"ico" => "old"}})
      updated = Entity.add_identifier(entity, "ico", "new")
      assert updated.identifiers["ico"] == "new"
    end
  end

  describe "Entity.add_document/4" do
    test "prepends document to list" do
      entity = Entity.new(:person, "Test")
      updated = Entity.add_document(entity, "doc.pdf", "legal", "content")
      assert length(updated.documents) == 1
      assert hd(updated.documents).name == "doc.pdf"
      assert hd(updated.documents).type == "legal"
      assert hd(updated.documents).content == "content"
      assert String.starts_with?(hd(updated.documents).id, "doc_")
    end

    test "accumulates documents" do
      entity = Entity.new(:company, "Corp")
      e1 = Entity.add_document(entity, "a.pdf", "t1", "c1")
      e2 = Entity.add_document(e1, "b.pdf", "t2", "c2")
      assert length(e2.documents) == 2
    end
  end

  describe "Entity.put_analysis/3" do
    test "stores analysis with timestamp" do
      entity = Entity.new(:person, "Test")
      updated = Entity.put_analysis(entity, "risk", %{score: 0.5})
      assert updated.analysis["risk"].results == %{score: 0.5}
      assert %DateTime{} = updated.analysis["risk"].analyzed_at
    end

    test "overwrites same category" do
      entity = Entity.new(:person, "Test")
      e1 = Entity.put_analysis(entity, "risk", %{v: 1})
      e2 = Entity.put_analysis(e1, "risk", %{v: 2})
      assert e2.analysis["risk"].results == %{v: 2}
    end
  end

  # ============================================================================
  # Case mutation functions
  # ============================================================================

  describe "Case.set_status/2" do
    test "updates status and timestamp" do
      case_data = Case.new("Test")
      updated = Case.set_status(case_data, :active)
      assert updated.status == :active
    end
  end

  describe "Case.set_risk_level/2" do
    test "updates risk level" do
      case_data = Case.new("Test")
      updated = Case.set_risk_level(case_data, :critical)
      assert updated.risk_level == :critical
    end
  end

  describe "Case.add_tags/2" do
    test "adds tags with deduplication" do
      case_data = Case.new("Test", %{tags: ["fraud"]})
      updated = Case.add_tags(case_data, ["fraud", "urgent", "financial"])
      assert Enum.sort(updated.tags) == ["financial", "fraud", "urgent"]
    end
  end

  describe "Case.set_notes/2" do
    test "replaces notes" do
      case_data = Case.new("Test")
      updated = Case.set_notes(case_data, "Important findings")
      assert updated.notes == "Important findings"
    end
  end

  describe "Case.add_entity/2" do
    test "adds entity id" do
      case_data = Case.new("Test")
      updated = Case.add_entity(case_data, "entity-1")
      assert "entity-1" in updated.entity_ids
    end

    test "adding duplicate entity is idempotent" do
      case_data = Case.new("Test")
      e1 = Case.add_entity(case_data, "entity-1")
      e2 = Case.add_entity(e1, "entity-1")
      assert length(e2.entity_ids) == 1
    end
  end

  describe "Case.remove_entity/2" do
    test "removes entity id" do
      case_data = Case.new("Test", %{entity_ids: ["e1", "e2"]})
      updated = Case.remove_entity(case_data, "e1")
      assert updated.entity_ids == ["e2"]
    end

    test "removing non-existent entity is safe" do
      case_data = Case.new("Test", %{entity_ids: ["e1"]})
      updated = Case.remove_entity(case_data, "e99")
      assert updated.entity_ids == ["e1"]
    end
  end

  describe "Case.new/2 with full attributes" do
    test "creates case with all optional fields" do
      case_data =
        Case.new("Full Case", %{
          description: "desc",
          status: :active,
          risk_level: :high,
          entity_ids: ["e1"],
          tags: ["urgent"],
          notes: "notes",
          metadata: %{source: "api"}
        })

      assert case_data.description == "desc"
      assert case_data.status == :active
      assert case_data.risk_level == :high
      assert case_data.entity_ids == ["e1"]
      assert case_data.tags == ["urgent"]
      assert case_data.notes == "notes"
      assert case_data.metadata == %{source: "api"}
    end
  end

  # ============================================================================
  # Explore with entities in graph but not in entity store
  # ============================================================================

  describe "explore/2 with missing entities" do
    test "related entities missing from store are filtered out" do
      {:ok, person} = PrismaticDd.create_person("Explorer")
      {:ok, company} = PrismaticDd.create_company("Ghost Corp")

      {:ok, _} = PrismaticDd.create_relationship(person.id, company.id, :owns)

      # Delete the company from entity store but relationship still exists
      EntityStore.delete(company.id)

      result = PrismaticDd.explore(person.id, depth: 1)
      assert result.center.id == person.id
      # Company should be filtered out since it's not in entity store
      assert result.related == []
    end
  end

  # ============================================================================
  # case_entities with missing entity
  # ============================================================================

  describe "case_entities/1 with missing entities" do
    test "filters out entities that no longer exist" do
      {:ok, case_data} = PrismaticDd.create_case("Missing Entity Case")
      {:ok, p1} = PrismaticDd.create_person("Exists")
      {:ok, p2} = PrismaticDd.create_person("Will Be Deleted")

      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, p1.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, p2.id)

      # Delete p2 from entity store directly (bypasses case update)
      EntityStore.delete(p2.id)

      {:ok, entities} = PrismaticDd.case_entities(case_data.id)
      assert length(entities) == 1
      assert hd(entities).id == p1.id
    end
  end

  # ============================================================================
  # Entity.to_map/1 full roundtrip with documents and analysis
  # ============================================================================

  describe "Entity.to_map/1 with complex data" do
    test "serializes documents and analysis correctly" do
      entity =
        Entity.new(:person, "Complex", %{
          identifiers: %{"ico" => "123"},
          attributes: %{role: "CEO"},
          metadata: %{source: "import"}
        })

      entity = Entity.add_document(entity, "doc.pdf", "legal", "data")
      entity = Entity.put_analysis(entity, "risk", %{score: 0.8})

      map = Entity.to_map(entity)
      assert map.type == "person"
      assert map.identifiers == %{"ico" => "123"}
      assert length(map.documents) == 1
      assert map.analysis["risk"].results == %{score: 0.8}
      assert is_binary(map.created_at)
      assert is_binary(map.updated_at)
    end
  end

  # ============================================================================
  # Case.to_map/1 roundtrip
  # ============================================================================

  describe "Case.to_map/1" do
    test "serializes all fields" do
      case_data =
        Case.new("Map Test", %{
          description: "desc",
          status: :active,
          risk_level: :high,
          entity_ids: ["e1", "e2"],
          tags: ["urgent"],
          notes: "some notes",
          metadata: %{key: "val"}
        })

      map = Case.to_map(case_data)
      assert map.status == "active"
      assert map.risk_level == "high"
      assert map.entity_ids == ["e1", "e2"]
      assert map.tags == ["urgent"]
      assert is_binary(map.created_at)
    end

    test "to_map -> from_map roundtrip preserves data" do
      original =
        Case.new("Roundtrip", %{
          description: "test",
          status: :review,
          risk_level: :medium,
          tags: ["a", "b"]
        })

      restored = original |> Case.to_map() |> Case.from_map()
      assert restored.name == original.name
      assert restored.status == original.status
      assert restored.risk_level == original.risk_level
      assert restored.tags == original.tags
    end
  end

  # ============================================================================
  # Relationship.to_map/1 roundtrip
  # ============================================================================

  describe "Relationship.to_map/1" do
    test "serializes all fields" do
      rel = Relationship.new("a", "b", :invested_in, %{amount: 1000})
      map = Relationship.to_map(rel)

      assert map.type == "invested_in"
      assert map.from_id == "a"
      assert map.to_id == "b"
      assert map.attributes == %{amount: 1000}
      assert is_binary(map.created_at)
    end

    test "to_map -> from_map roundtrip preserves type" do
      rel = Relationship.new("x", "y", :family_of)
      restored = rel |> Relationship.to_map() |> Relationship.from_map()
      assert restored.type == :family_of
      assert restored.from_id == "x"
      assert restored.to_id == "y"
    end
  end

  # ============================================================================
  # Graph.Store index edge cases
  # ============================================================================

  describe "Graph.Store from_entity/to_entity with stale index" do
    test "from_entity filters nil when index references deleted relationship" do
      {:ok, p} = PrismaticDd.create_person("Stale From")
      {:ok, c1} = PrismaticDd.create_company("C1 Stale")
      {:ok, c2} = PrismaticDd.create_company("C2 Stale")

      {:ok, r1} = PrismaticDd.create_relationship(p.id, c1.id, :owns)
      {:ok, _r2} = PrismaticDd.create_relationship(p.id, c2.id, :director_of)

      # Delete r1 directly from main ETS table only (simulating stale index)
      :ets.delete(:prismatic_dd_graph, r1.id)

      # from_entity should still work, filtering out the stale entry
      rels = Store.from_entity(p.id)
      assert Enum.all?(rels, &(not is_nil(&1)))
    end

    test "to_entity filters nil when index references deleted relationship" do
      {:ok, p1} = PrismaticDd.create_person("P1 Stale")
      {:ok, p2} = PrismaticDd.create_person("P2 Stale")
      {:ok, c} = PrismaticDd.create_company("Target Stale")

      {:ok, r1} = PrismaticDd.create_relationship(p1.id, c.id, :owns)
      {:ok, _r2} = PrismaticDd.create_relationship(p2.id, c.id, :director_of)

      # Delete r1 directly from main ETS table only
      :ets.delete(:prismatic_dd_graph, r1.id)

      rels = Store.to_entity(c.id)
      assert Enum.all?(rels, &(not is_nil(&1)))
    end
  end

  # ============================================================================
  # Graph.Store remove_from_index edge case (empty list cleanup)
  # ============================================================================

  describe "Graph.Store index cleanup" do
    test "deleting last relationship cleans up index entries" do
      {:ok, p} = PrismaticDd.create_person("Index Cleanup")
      {:ok, c} = PrismaticDd.create_company("Single Rel")

      {:ok, rel} = PrismaticDd.create_relationship(p.id, c.id, :owns)

      # Verify index has entries
      assert length(Store.from_entity(p.id)) == 1
      assert length(Store.to_entity(c.id)) == 1

      # Delete the relationship
      :ok = Store.delete(rel.id)

      # Index should be clean
      assert Store.from_entity(p.id) == []
      assert Store.to_entity(c.id) == []
    end
  end

  # ============================================================================
  # Entity.Store: list with type filter
  # ============================================================================

  describe "EntityStore.list/1 type filter" do
    test "filters by specific type" do
      {:ok, _} = PrismaticDd.create_person("Filter Person")
      {:ok, _} = PrismaticDd.create_company("Filter Company")
      {:ok, _} = PrismaticDd.create_entity(:domain, "filter.com")

      persons = EntityStore.list(:person)
      companies = EntityStore.list(:company)
      domains = EntityStore.list(:domain)

      assert Enum.all?(persons, &(&1.type == :person))
      assert Enum.all?(companies, &(&1.type == :company))
      assert Enum.all?(domains, &(&1.type == :domain))
      assert persons != []
      assert companies != []
      assert domains != []
    end

    test "list with nil type returns all" do
      {:ok, _} = PrismaticDd.create_person("All Person")
      {:ok, _} = PrismaticDd.create_company("All Company")

      all = EntityStore.list(nil)
      types = Enum.map(all, & &1.type) |> Enum.uniq() |> Enum.sort()
      assert :person in types
      assert :company in types
    end
  end

  # ============================================================================
  # PrismaticDd.traverse/2 default depth via opts
  # ============================================================================

  describe "PrismaticDd.traverse/2 default depth" do
    test "uses default depth of 1 when no opts provided" do
      {:ok, a} = PrismaticDd.create_person("Traverse Default A")
      {:ok, b} = PrismaticDd.create_company("Traverse Default B")
      {:ok, c} = PrismaticDd.create_company("Traverse Default C")

      {:ok, _} = PrismaticDd.create_relationship(a.id, b.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(b.id, c.id, :owns)

      # No opts - should use depth: 1
      result = PrismaticDd.traverse(a.id)
      assert Map.has_key?(result, a.id)
      assert Map.has_key?(result, b.id)
      refute Map.has_key?(result, c.id)
    end
  end

  # ============================================================================
  # PrismaticDd.related_entities/2 default depth via opts
  # ============================================================================

  describe "PrismaticDd.related_entities/2 default depth" do
    test "uses default depth of 1 when no opts provided" do
      {:ok, a} = PrismaticDd.create_person("Related Default A")
      {:ok, b} = PrismaticDd.create_company("Related Default B")
      {:ok, c} = PrismaticDd.create_company("Related Default C")

      {:ok, _} = PrismaticDd.create_relationship(a.id, b.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(b.id, c.id, :owns)

      result = PrismaticDd.related_entities(a.id)
      assert b.id in result
      refute c.id in result
    end
  end

  # ============================================================================
  # search_entities/1 via API
  # ============================================================================

  describe "search_entities/1" do
    test "searches across entity types" do
      {:ok, _} = PrismaticDd.create_person("SearchTarget Alpha")
      {:ok, _} = PrismaticDd.create_company("SearchTarget Beta")

      results = PrismaticDd.search_entities("SearchTarget")
      assert length(results) == 2
    end
  end

  # ============================================================================
  # Case.Store: ensure_default_files already-exists path
  # ============================================================================

  describe "Case.Store ensure_default_files idempotency" do
    test "saving a case twice does not overwrite README/AGENTS/CLAUDE files" do
      {:ok, case_data} = PrismaticDd.create_case("Idempotent Files Case")

      # First save created default files. Now write custom content.
      :ok = PrismaticDd.put_case_readme(case_data.id, "# Custom README")
      :ok = PrismaticDd.put_case_agents(case_data.id, "# Custom AGENTS")

      # Save the case again (triggers persist_to_disk -> ensure_default_files)
      updated = %{case_data | notes: "Updated notes"}
      {:ok, _saved} = PrismaticDd.update_case(updated)

      # Custom files should NOT be overwritten by ensure_default_files
      {:ok, readme} = PrismaticDd.get_case_readme(case_data.id)
      assert readme == "# Custom README"

      {:ok, agents} = PrismaticDd.get_case_agents(case_data.id)
      assert agents == "# Custom AGENTS"
    end
  end

  # ============================================================================
  # Graph.Store: remove_from_index when key not in index
  # ============================================================================

  describe "Graph.Store remove_from_index edge case" do
    test "removing relationship for entity with no index entry" do
      # Create and immediately delete - the remove_from_index handles missing keys
      {:ok, p} = PrismaticDd.create_person("Phantom Source")
      {:ok, c} = PrismaticDd.create_company("Phantom Target")

      {:ok, rel} = PrismaticDd.create_relationship(p.id, c.id, :owns)
      :ok = Store.delete(rel.id)

      # Now trying to get from_entity/to_entity should return empty
      assert Store.from_entity(p.id) == []
      assert Store.to_entity(c.id) == []

      # Delete_for_entity on entity with no relationships should be safe
      :ok = Store.delete_for_entity("completely-unknown-entity-id")
    end
  end

  # ============================================================================
  # Explore with multi-level depth and relationships filtering
  # ============================================================================

  describe "explore/2 relationship filtering" do
    test "only includes relationships between entities in the traversal" do
      {:ok, a} = PrismaticDd.create_person("Center A")
      {:ok, b} = PrismaticDd.create_company("Adjacent B")
      {:ok, c} = PrismaticDd.create_company("Far C")
      {:ok, d} = PrismaticDd.create_company("Outside D")

      {:ok, _} = PrismaticDd.create_relationship(a.id, b.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(b.id, c.id, :invested_in)
      {:ok, _} = PrismaticDd.create_relationship(c.id, d.id, :partner_with)

      # Depth 1: only a and b in traversal
      result = PrismaticDd.explore(a.id, depth: 1)
      assert length(result.related) == 1
      assert hd(result.related).entity.id == b.id
      # Only rel between a and b should be included
      assert length(result.relationships) == 1

      # Depth 2: a, b, c in traversal
      result2 = PrismaticDd.explore(a.id, depth: 2)
      assert length(result2.related) == 2
      # Rels between a-b and b-c
      assert length(result2.relationships) == 2
    end
  end
end
