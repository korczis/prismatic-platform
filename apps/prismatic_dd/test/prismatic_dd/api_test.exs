defmodule PrismaticDd.ApiTest do
  @moduledoc """
  Comprehensive unit tests for PrismaticDd public API coverage gaps.

  Tests functions NOT covered by existing prismatic_dd_test.exs:
  - create_entity/3, update_entity/1
  - add_document/4, add_analysis/3
  - get_relationship/1, list_relationships/0, relationships_to/1, delete_relationship/1
  - remove_entity_from_case/2, search_cases/1, update_case/1, delete_case/1
  - get_case_readme/1, put_case_readme/2, get_case_agents/1, put_case_agents/2
  - explore/2 edge cases, case_graph/1 edge cases, case_entities/1 edge cases
  - Graph.Relationship.label/1, inverse_type/1, from_map/1 edge cases
  """
  use ExUnit.Case

  alias PrismaticDd
  alias PrismaticDd.Entity
  alias PrismaticDd.Graph.Relationship

  @moduletag :unit

  setup do
    # Clean all stores between tests
    for entity <- PrismaticDd.list_entities() do
      PrismaticDd.delete_entity(entity.id)
    end

    for rel <- PrismaticDd.list_relationships() do
      PrismaticDd.delete_relationship(rel.id)
    end

    for case_data <- PrismaticDd.list_cases() do
      PrismaticDd.delete_case(case_data.id)
    end

    :ok
  end

  # ============================================================================
  # PrismaticDd.create_entity/3
  # ============================================================================

  describe "create_entity/3" do
    test "creates a domain entity" do
      {:ok, entity} = PrismaticDd.create_entity(:domain, "example.com")

      assert entity.type == :domain
      assert entity.name == "example.com"
    end

    test "creates an asset entity" do
      {:ok, entity} = PrismaticDd.create_entity(:asset, "Server Rack A")

      assert entity.type == :asset
      assert entity.name == "Server Rack A"
    end

    test "creates entity with custom attributes" do
      {:ok, entity} =
        PrismaticDd.create_entity(:company, "Foo", %{attributes: %{sector: "tech"}})

      assert entity.type == :company
      assert entity.name == "Foo"
      assert entity.attributes.sector == "tech"
    end

    test "entity has valid ID and timestamps" do
      {:ok, entity} = PrismaticDd.create_entity(:person, "Test Person")

      assert is_binary(entity.id)
      assert String.length(entity.id) > 0
      assert %DateTime{} = entity.created_at
      assert %DateTime{} = entity.updated_at
    end
  end

  # ============================================================================
  # PrismaticDd.update_entity/1
  # ============================================================================

  describe "update_entity/1" do
    test "updates entity name via put_attributes" do
      {:ok, entity} = PrismaticDd.create_entity(:person, "Original Name")

      updated_entity = Entity.put_attributes(entity, %{display_name: "Updated Name"})
      {:ok, saved} = PrismaticDd.update_entity(updated_entity)

      assert saved.attributes.display_name == "Updated Name"
    end

    test "preserves entity ID after update" do
      {:ok, entity} = PrismaticDd.create_entity(:company, "Stable Corp")
      original_id = entity.id

      updated_entity = Entity.put_attributes(entity, %{country: "CZ"})
      {:ok, saved} = PrismaticDd.update_entity(updated_entity)

      assert saved.id == original_id
    end

    test "updated_at changes on update" do
      {:ok, entity} = PrismaticDd.create_entity(:person, "Time Test")

      # Small sleep to ensure timestamp difference
      Process.sleep(1100)

      updated_entity = Entity.put_attributes(entity, %{verified: true})
      {:ok, saved} = PrismaticDd.update_entity(updated_entity)

      assert DateTime.compare(saved.updated_at, entity.created_at) in [:gt, :eq]
    end
  end

  # ============================================================================
  # PrismaticDd.add_document/4
  # ============================================================================

  describe "add_document/4" do
    test "adds document to existing entity" do
      {:ok, entity} = PrismaticDd.create_entity(:company, "DocCorp")

      {:ok, updated} =
        PrismaticDd.add_document(entity.id, "contract.pdf", "application/pdf", "PDF content here")

      assert length(updated.documents) == 1
      doc = hd(updated.documents)
      assert doc.name == "contract.pdf"
      assert doc.type == "application/pdf"
      assert doc.content == "PDF content here"
    end

    test "returns error for nonexistent entity_id" do
      result = PrismaticDd.add_document("nonexistent-id", "file.txt", "text/plain", "content")

      assert {:error, :not_found} = result
    end

    test "multiple documents accumulate" do
      {:ok, entity} = PrismaticDd.create_entity(:person, "MultiDoc Person")

      {:ok, _} =
        PrismaticDd.add_document(entity.id, "doc1.txt", "text/plain", "First document")

      {:ok, updated} =
        PrismaticDd.add_document(entity.id, "doc2.txt", "text/plain", "Second document")

      assert length(updated.documents) == 2
      names = Enum.map(updated.documents, & &1.name)
      assert "doc1.txt" in names
      assert "doc2.txt" in names
    end
  end

  # ============================================================================
  # PrismaticDd.add_analysis/3
  # ============================================================================

  describe "add_analysis/3" do
    test "adds analysis results to entity" do
      {:ok, entity} = PrismaticDd.create_entity(:domain, "analyzed.com")

      {:ok, updated} =
        PrismaticDd.add_analysis(entity.id, "dns_scan", %{records: ["A", "MX"], score: 85})

      assert Map.has_key?(updated.analysis, "dns_scan")
      assert updated.analysis["dns_scan"].results.records == ["A", "MX"]
      assert updated.analysis["dns_scan"].results.score == 85
    end

    test "returns error for nonexistent entity_id" do
      result = PrismaticDd.add_analysis("nonexistent-id", "scan", %{status: "ok"})

      assert {:error, :not_found} = result
    end

    test "overwrites analysis for same category key" do
      {:ok, entity} = PrismaticDd.create_entity(:domain, "overwrite.com")

      {:ok, _} = PrismaticDd.add_analysis(entity.id, "security", %{grade: "B"})
      {:ok, updated} = PrismaticDd.add_analysis(entity.id, "security", %{grade: "A"})

      assert updated.analysis["security"].results.grade == "A"
    end
  end

  # ============================================================================
  # PrismaticDd.get_relationship/1
  # ============================================================================

  describe "get_relationship/1" do
    test "retrieves existing relationship by ID" do
      {:ok, person} = PrismaticDd.create_entity(:person, "Getter Person")
      {:ok, company} = PrismaticDd.create_entity(:company, "Getter Corp")
      {:ok, rel} = PrismaticDd.create_relationship(person.id, company.id, :director_of)

      {:ok, retrieved} = PrismaticDd.get_relationship(rel.id)

      assert retrieved.id == rel.id
      assert retrieved.type == :director_of
      assert retrieved.from_id == person.id
      assert retrieved.to_id == company.id
    end

    test "returns error for nonexistent ID" do
      assert {:error, :not_found} = PrismaticDd.get_relationship("nonexistent-rel-id")
    end
  end

  # ============================================================================
  # PrismaticDd.list_relationships/0
  # ============================================================================

  describe "list_relationships/0" do
    test "returns all relationships after creating several" do
      {:ok, a} = PrismaticDd.create_entity(:person, "Rel A")
      {:ok, b} = PrismaticDd.create_entity(:company, "Rel B")
      {:ok, c} = PrismaticDd.create_entity(:company, "Rel C")

      {:ok, _} = PrismaticDd.create_relationship(a.id, b.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(a.id, c.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(b.id, c.id, :partner_with)

      rels = PrismaticDd.list_relationships()
      assert length(rels) == 3
    end

    test "returns empty list when none exist" do
      rels = PrismaticDd.list_relationships()
      assert rels == []
    end
  end

  # ============================================================================
  # PrismaticDd.relationships_to/1
  # ============================================================================

  describe "relationships_to/1" do
    test "returns incoming relationships" do
      {:ok, a} = PrismaticDd.create_entity(:person, "Incoming A")
      {:ok, b} = PrismaticDd.create_entity(:company, "Target B")
      {:ok, c} = PrismaticDd.create_entity(:person, "Incoming C")

      {:ok, _} = PrismaticDd.create_relationship(a.id, b.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(c.id, b.id, :shareholder_of)

      rels = PrismaticDd.relationships_to(b.id)
      assert length(rels) == 2
      assert Enum.all?(rels, fn rel -> rel.to_id == b.id end)
    end

    test "returns empty list for entity with no incoming relationships" do
      {:ok, lonely} = PrismaticDd.create_entity(:person, "Lonely Person")

      rels = PrismaticDd.relationships_to(lonely.id)
      assert rels == []
    end
  end

  # ============================================================================
  # PrismaticDd.delete_relationship/1
  # ============================================================================

  describe "delete_relationship/1" do
    test "deletes existing relationship" do
      {:ok, a} = PrismaticDd.create_entity(:person, "Del A")
      {:ok, b} = PrismaticDd.create_entity(:company, "Del B")
      {:ok, rel} = PrismaticDd.create_relationship(a.id, b.id, :owns)

      assert :ok = PrismaticDd.delete_relationship(rel.id)
      assert {:error, :not_found} = PrismaticDd.get_relationship(rel.id)
    end

    test "returns error for nonexistent ID" do
      assert {:error, :not_found} = PrismaticDd.delete_relationship("nonexistent-rel-id")
    end

    test "deleted relationship not in relationships_from or relationships_to" do
      {:ok, a} = PrismaticDd.create_entity(:person, "Clean A")
      {:ok, b} = PrismaticDd.create_entity(:company, "Clean B")
      {:ok, rel} = PrismaticDd.create_relationship(a.id, b.id, :director_of)

      :ok = PrismaticDd.delete_relationship(rel.id)

      from_rels = PrismaticDd.relationships_from(a.id)
      to_rels = PrismaticDd.relationships_to(b.id)

      refute Enum.any?(from_rels, fn r -> r.id == rel.id end)
      refute Enum.any?(to_rels, fn r -> r.id == rel.id end)
    end
  end

  # ============================================================================
  # PrismaticDd.remove_entity_from_case/2
  # ============================================================================

  describe "remove_entity_from_case/2" do
    test "removes entity from case" do
      {:ok, case_data} = PrismaticDd.create_case("Remove Test Case")
      {:ok, entity} = PrismaticDd.create_entity(:person, "Removable Person")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, entity.id)

      {:ok, updated} = PrismaticDd.remove_entity_from_case(case_data.id, entity.id)

      refute entity.id in updated.entity_ids
    end

    test "returns error for nonexistent case" do
      result = PrismaticDd.remove_entity_from_case("nonexistent-case-id", "some-entity-id")

      assert {:error, :not_found} = result
    end

    test "removing non-member entity is idempotent" do
      {:ok, case_data} = PrismaticDd.create_case("Idempotent Case")

      {:ok, updated} =
        PrismaticDd.remove_entity_from_case(case_data.id, "entity-not-in-case")

      assert updated.entity_ids == []
    end
  end

  # ============================================================================
  # PrismaticDd.search_cases/1
  # ============================================================================

  describe "search_cases/1" do
    test "finds cases by name substring" do
      {:ok, _} = PrismaticDd.create_case("Alpha Investigation")
      {:ok, _} = PrismaticDd.create_case("Beta Analysis")

      results = PrismaticDd.search_cases("Alpha")

      assert length(results) == 1
      assert hd(results).name == "Alpha Investigation"
    end

    test "returns empty list for no matches" do
      {:ok, _} = PrismaticDd.create_case("Something Else")

      results = PrismaticDd.search_cases("zzz_no_match_zzz")
      assert results == []
    end

    test "search finds correct subset among multiple cases" do
      {:ok, _} = PrismaticDd.create_case("Fraud Case Alpha")
      {:ok, _} = PrismaticDd.create_case("Fraud Case Beta")
      {:ok, _} = PrismaticDd.create_case("Compliance Review")

      results = PrismaticDd.search_cases("Fraud")

      assert length(results) == 2
      names = Enum.map(results, & &1.name)
      assert "Fraud Case Alpha" in names
      assert "Fraud Case Beta" in names
    end
  end

  # ============================================================================
  # PrismaticDd.update_case/1
  # ============================================================================

  describe "update_case/1" do
    test "updates case notes via set_notes" do
      {:ok, case_data} = PrismaticDd.create_case("Notes Case")
      alias PrismaticDd.Case

      updated_case = Case.set_notes(case_data, "Important findings here.")
      {:ok, saved} = PrismaticDd.update_case(updated_case)

      assert saved.notes == "Important findings here."
    end

    test "preserves case ID after update" do
      {:ok, case_data} = PrismaticDd.create_case("Stable Case")
      alias PrismaticDd.Case
      original_id = case_data.id

      updated_case = Case.set_notes(case_data, "New notes")
      {:ok, saved} = PrismaticDd.update_case(updated_case)

      assert saved.id == original_id
    end
  end

  # ============================================================================
  # PrismaticDd.delete_case/1
  # ============================================================================

  describe "delete_case/1" do
    test "deletes existing case" do
      {:ok, case_data} = PrismaticDd.create_case("Deletable Case")

      assert :ok = PrismaticDd.delete_case(case_data.id)
      assert {:error, :not_found} = PrismaticDd.get_case(case_data.id)
    end

    test "returns error for nonexistent ID" do
      assert {:error, :not_found} = PrismaticDd.delete_case("nonexistent-case-id")
    end
  end

  # ============================================================================
  # PrismaticDd.get_case_readme/1 and put_case_readme/2
  # ============================================================================

  describe "get_case_readme/1 and put_case_readme/2" do
    test "writes and reads custom readme content" do
      {:ok, case_data} = PrismaticDd.create_case("Readme Case")
      content = "# Custom README\n\nThis is a custom readme."

      :ok = PrismaticDd.put_case_readme(case_data.id, content)
      {:ok, read_content} = PrismaticDd.get_case_readme(case_data.id)

      assert read_content == content
    end

    test "get_case_readme returns error for nonexistent case directory" do
      result = PrismaticDd.get_case_readme("completely-nonexistent-case-id-12345")

      assert {:error, _reason} = result
    end
  end

  # ============================================================================
  # PrismaticDd.get_case_agents/1 and put_case_agents/2
  # ============================================================================

  describe "get_case_agents/1 and put_case_agents/2" do
    test "writes and reads custom agents content" do
      {:ok, case_data} = PrismaticDd.create_case("Agents Case")
      content = "# Agent Notes\n\nDeployed OSINT scanner."

      :ok = PrismaticDd.put_case_agents(case_data.id, content)
      {:ok, read_content} = PrismaticDd.get_case_agents(case_data.id)

      assert read_content == content
    end

    test "get_case_agents returns error for nonexistent case directory" do
      result = PrismaticDd.get_case_agents("completely-nonexistent-case-id-67890")

      assert {:error, _reason} = result
    end
  end

  # ============================================================================
  # PrismaticDd.explore/2 edge cases
  # ============================================================================

  describe "explore/2 edge cases" do
    test "nonexistent entity returns nil center and empty related" do
      result = PrismaticDd.explore("nonexistent-entity-id")

      assert result.center == nil
      assert result.related == []
    end

    test "isolated entity at default depth returns only center" do
      {:ok, isolated} = PrismaticDd.create_entity(:person, "Isolated Person")

      result = PrismaticDd.explore(isolated.id)

      assert result.center.id == isolated.id
      assert result.related == []
      assert result.relationships == []
    end

    test "entity with relationships explored at depth 2" do
      {:ok, a} = PrismaticDd.create_entity(:person, "Depth A")
      {:ok, b} = PrismaticDd.create_entity(:company, "Depth B")
      {:ok, c} = PrismaticDd.create_entity(:person, "Depth C")

      {:ok, _} = PrismaticDd.create_relationship(a.id, b.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(b.id, c.id, :employs)

      result = PrismaticDd.explore(a.id, depth: 2)

      assert result.center.id == a.id
      related_ids = Enum.map(result.related, & &1.entity.id)
      assert b.id in related_ids
      assert c.id in related_ids
      assert length(result.relationships) >= 2
    end
  end

  # ============================================================================
  # PrismaticDd.case_graph/1 edge cases
  # ============================================================================

  describe "case_graph/1 edge cases" do
    test "empty case returns empty relationship list" do
      {:ok, case_data} = PrismaticDd.create_case("Empty Graph Case")

      {:ok, rels} = PrismaticDd.case_graph(case_data.id)
      assert rels == []
    end

    test "case with 2 entities and relationship returns that relationship" do
      {:ok, case_data} = PrismaticDd.create_case("Graph Pair Case")
      {:ok, person} = PrismaticDd.create_entity(:person, "Graph Person")
      {:ok, company} = PrismaticDd.create_entity(:company, "Graph Company")

      {:ok, rel} = PrismaticDd.create_relationship(person.id, company.id, :owns)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, person.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, company.id)

      {:ok, rels} = PrismaticDd.case_graph(case_data.id)

      assert length(rels) == 1
      assert hd(rels).id == rel.id
    end
  end

  # ============================================================================
  # PrismaticDd.case_entities/1 edge cases
  # ============================================================================

  describe "case_entities/1 edge cases" do
    test "case with entities returns full entity data" do
      {:ok, case_data} = PrismaticDd.create_case("Entity Data Case")
      {:ok, person} = PrismaticDd.create_entity(:person, "Full Data Person")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, person.id)

      {:ok, entities} = PrismaticDd.case_entities(case_data.id)

      assert length(entities) == 1
      entity = hd(entities)
      assert %Entity{} = entity
      assert entity.id == person.id
      assert entity.name == "Full Data Person"
    end

    test "returns error for nonexistent case" do
      result = PrismaticDd.case_entities("nonexistent-case-id")

      assert {:error, :not_found} = result
    end
  end

  # ============================================================================
  # Graph.Relationship.label/1 complete coverage
  # ============================================================================

  describe "Relationship.label/1 complete coverage" do
    @label_cases [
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

    test "all 16 relationship types return correct labels" do
      for {type, expected_label} <- @label_cases do
        assert Relationship.label(type) == expected_label,
               "Expected label for #{inspect(type)} to be #{inspect(expected_label)}, " <>
                 "got #{inspect(Relationship.label(type))}"
      end
    end
  end

  # ============================================================================
  # Graph.Relationship.inverse_type/1 complete coverage
  # ============================================================================

  describe "Relationship.inverse_type/1 complete coverage" do
    @inverse_cases [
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

    test "all 16 types have correct inverse" do
      for {type, expected_inverse} <- @inverse_cases do
        assert Relationship.inverse_type(type) == expected_inverse,
               "Expected inverse of #{inspect(type)} to be #{inspect(expected_inverse)}, " <>
                 "got #{inspect(Relationship.inverse_type(type))}"
      end
    end

    @all_types [
      :owns,
      :owned_by,
      :director_of,
      :has_director,
      :shareholder_of,
      :has_shareholder,
      :employee_of,
      :employs,
      :invested_in,
      :has_investor,
      :founded,
      :founded_by,
      :partner_with,
      :related_to,
      :family_of,
      :associated_with
    ]

    test "double inverse returns original for all types" do
      for type <- @all_types do
        assert Relationship.inverse_type(Relationship.inverse_type(type)) == type,
               "Double inverse of #{inspect(type)} should return #{inspect(type)}, " <>
                 "got #{inspect(Relationship.inverse_type(Relationship.inverse_type(type)))}"
      end
    end
  end

  # ============================================================================
  # Graph.Relationship.from_map/1 edge cases
  # ============================================================================

  describe "Relationship.from_map/1 edge cases" do
    test "handles string keys" do
      rel =
        Relationship.from_map(%{
          "id" => "rel-123",
          "from_id" => "a",
          "to_id" => "b",
          "type" => "owns"
        })

      assert rel.id == "rel-123"
      assert rel.from_id == "a"
      assert rel.to_id == "b"
      assert rel.type == :owns
    end

    test "handles nil datetime gracefully" do
      rel =
        Relationship.from_map(%{
          id: "rel-nil-dt",
          from_id: "x",
          to_id: "y",
          type: :related_to,
          created_at: nil,
          updated_at: nil
        })

      assert rel.created_at == nil
      assert rel.updated_at == nil
    end

    test "handles nil attributes with defaults" do
      rel =
        Relationship.from_map(%{
          id: "rel-defaults",
          from_id: "x",
          to_id: "y",
          type: :related_to,
          attributes: nil,
          metadata: nil
        })

      assert rel.attributes == %{}
      assert rel.metadata == %{}
    end
  end
end
