defmodule PrismaticDd.ApiTest do
  @moduledoc """
  Comprehensive API tests for PrismaticDd public interface.
  Covers all functions not exercised by prismatic_dd_test.exs.
  """
  use ExUnit.Case

  alias PrismaticDd.{Case, Entity}

  setup do
    # Clean relationships first (before entities, since delete_entity also cleans rels)
    Enum.each(PrismaticDd.list_relationships(), fn r -> PrismaticDd.delete_relationship(r.id) end)
    Enum.each(PrismaticDd.list_cases(), fn c -> PrismaticDd.delete_case(c.id) end)
    Enum.each(PrismaticDd.list_entities(), fn e -> PrismaticDd.delete_entity(e.id) end)
    :ok
  end

  # ============================================================================
  # Entity: create_entity/3
  # ============================================================================

  describe "create_entity/3" do
    test "creates domain entity" do
      {:ok, entity} = PrismaticDd.create_entity(:domain, "example.com")

      assert entity.type == :domain
      assert entity.name == "example.com"
      assert String.starts_with?(entity.id, "domain-")
    end

    test "creates asset entity with attributes" do
      {:ok, entity} =
        PrismaticDd.create_entity(:asset, "Server Rack A", %{
          attributes: %{location: "DC1", value: 50_000}
        })

      assert entity.type == :asset
      assert entity.attributes.location == "DC1"
    end

    test "creates document entity" do
      {:ok, entity} = PrismaticDd.create_entity(:document, "Annual Report 2025")

      assert entity.type == :document
      assert entity.name == "Annual Report 2025"
    end
  end

  # ============================================================================
  # Entity: update_entity/1
  # ============================================================================

  describe "update_entity/1" do
    test "updates entity name" do
      {:ok, person} = PrismaticDd.create_person("Old Name")
      updated = %{person | name: "New Name"}

      {:ok, saved} = PrismaticDd.update_entity(updated)
      assert saved.name == "New Name"

      {:ok, retrieved} = PrismaticDd.get_entity(person.id)
      assert retrieved.name == "New Name"
    end

    test "updates entity attributes" do
      {:ok, company} = PrismaticDd.create_company("Corp")
      updated = %{company | attributes: %{sector: "fintech", employees: 100}}

      {:ok, saved} = PrismaticDd.update_entity(updated)
      assert saved.attributes.sector == "fintech"
    end
  end

  # ============================================================================
  # Entity: add_document/4
  # ============================================================================

  describe "add_document/4" do
    test "adds document to entity" do
      {:ok, person} = PrismaticDd.create_person("Doc Test")

      {:ok, updated} =
        PrismaticDd.add_document(person.id, "passport.pdf", "identity", "base64content")

      assert length(updated.documents) == 1
      doc = hd(updated.documents)
      assert doc.name == "passport.pdf"
      assert doc.type == "identity"
      assert doc.content == "base64content"
    end

    test "accumulates multiple documents" do
      {:ok, person} = PrismaticDd.create_person("Multi Doc")

      {:ok, _} = PrismaticDd.add_document(person.id, "doc1.pdf", "financial", "c1")
      {:ok, updated} = PrismaticDd.add_document(person.id, "doc2.pdf", "legal", "c2")

      assert length(updated.documents) == 2
    end

    test "returns error for nonexistent entity" do
      assert {:error, :not_found} =
               PrismaticDd.add_document("nonexistent-id", "doc.pdf", "type", "content")
    end
  end

  # ============================================================================
  # Entity: add_analysis/3
  # ============================================================================

  describe "add_analysis/3" do
    test "adds analysis results to entity" do
      {:ok, company} = PrismaticDd.create_company("Analysis Target")

      {:ok, updated} =
        PrismaticDd.add_analysis(company.id, "financial", %{
          revenue: 1_000_000,
          risk_score: 0.3
        })

      assert updated.analysis["financial"].results.revenue == 1_000_000
      assert updated.analysis["financial"].results.risk_score == 0.3
    end

    test "overwrites analysis for same category" do
      {:ok, company} = PrismaticDd.create_company("Overwrite Test")

      {:ok, _} = PrismaticDd.add_analysis(company.id, "financial", %{version: 1})
      {:ok, updated} = PrismaticDd.add_analysis(company.id, "financial", %{version: 2})

      assert updated.analysis["financial"].results.version == 2
    end

    test "returns error for nonexistent entity" do
      assert {:error, :not_found} =
               PrismaticDd.add_analysis("nonexistent-id", "category", %{})
    end
  end

  # ============================================================================
  # Relationship: get_relationship/1
  # ============================================================================

  describe "get_relationship/1" do
    test "retrieves relationship by ID" do
      {:ok, person} = PrismaticDd.create_person("Getter Person")
      {:ok, company} = PrismaticDd.create_company("Getter Company")
      {:ok, rel} = PrismaticDd.create_relationship(person.id, company.id, :director_of)

      {:ok, retrieved} = PrismaticDd.get_relationship(rel.id)
      assert retrieved.id == rel.id
      assert retrieved.type == :director_of
    end

    test "returns error for nonexistent relationship" do
      assert {:error, :not_found} = PrismaticDd.get_relationship("rel-nonexistent")
    end
  end

  # ============================================================================
  # Relationship: list_relationships/0
  # ============================================================================

  describe "list_relationships/0" do
    test "returns empty list when no relationships" do
      assert PrismaticDd.list_relationships() == []
    end

    test "lists all relationships" do
      {:ok, p} = PrismaticDd.create_person("Lister")
      {:ok, c1} = PrismaticDd.create_company("Company A")
      {:ok, c2} = PrismaticDd.create_company("Company B")

      {:ok, _} = PrismaticDd.create_relationship(p.id, c1.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(p.id, c2.id, :director_of)

      rels = PrismaticDd.list_relationships()
      assert length(rels) == 2
    end
  end

  # ============================================================================
  # Relationship: relationships_to/1
  # ============================================================================

  describe "relationships_to/1" do
    test "gets incoming relationships" do
      {:ok, person} = PrismaticDd.create_person("Target")
      {:ok, company} = PrismaticDd.create_company("Source")

      {:ok, _} = PrismaticDd.create_relationship(company.id, person.id, :employs)

      rels = PrismaticDd.relationships_to(person.id)
      assert length(rels) == 1
      assert hd(rels).to_id == person.id
    end

    test "returns empty for entity with no incoming relationships" do
      {:ok, person} = PrismaticDd.create_person("Lonely")
      assert PrismaticDd.relationships_to(person.id) == []
    end
  end

  # ============================================================================
  # Relationship: delete_relationship/1
  # ============================================================================

  describe "delete_relationship/1" do
    test "deletes existing relationship" do
      {:ok, p} = PrismaticDd.create_person("Del Rel Person")
      {:ok, c} = PrismaticDd.create_company("Del Rel Company")
      {:ok, rel} = PrismaticDd.create_relationship(p.id, c.id, :owns)

      :ok = PrismaticDd.delete_relationship(rel.id)
      assert {:error, :not_found} = PrismaticDd.get_relationship(rel.id)
    end

    test "returns error for nonexistent relationship" do
      assert {:error, :not_found} = PrismaticDd.delete_relationship("rel-nonexistent")
    end
  end

  # ============================================================================
  # Case: search_cases/1
  # ============================================================================

  describe "search_cases/1" do
    test "searches by name (case-insensitive)" do
      {:ok, _} = PrismaticDd.create_case("Alpha Investigation")
      {:ok, _} = PrismaticDd.create_case("Beta Analysis")

      results = PrismaticDd.search_cases("alpha")
      assert length(results) == 1
      assert hd(results).name == "Alpha Investigation"
    end

    test "partial match returns results" do
      {:ok, _} = PrismaticDd.create_case("Fraud Investigation Prague")
      {:ok, _} = PrismaticDd.create_case("Money Laundering Investigation")

      results = PrismaticDd.search_cases("Investigation")
      assert length(results) == 2
    end

    test "no match returns empty" do
      {:ok, _} = PrismaticDd.create_case("Something")
      assert PrismaticDd.search_cases("nonexistent") == []
    end
  end

  # ============================================================================
  # Case: update_case/1
  # ============================================================================

  describe "update_case/1" do
    test "updates case fields directly" do
      {:ok, case_data} = PrismaticDd.create_case("Update Test")
      updated = %{case_data | description: "Updated description", tags: ["urgent"]}

      {:ok, saved} = PrismaticDd.update_case(updated)
      assert saved.description == "Updated description"
      assert saved.tags == ["urgent"]
    end
  end

  # ============================================================================
  # Case: delete_case/1
  # ============================================================================

  describe "delete_case/1" do
    test "deletes existing case" do
      {:ok, case_data} = PrismaticDd.create_case("To Delete Case")

      :ok = PrismaticDd.delete_case(case_data.id)
      assert {:error, :not_found} = PrismaticDd.get_case(case_data.id)
    end

    test "returns error for nonexistent case" do
      assert {:error, :not_found} = PrismaticDd.delete_case("nonexistent-case-id")
    end
  end

  # ============================================================================
  # Case: remove_entity_from_case/2
  # ============================================================================

  describe "remove_entity_from_case/2" do
    test "removes entity from case" do
      {:ok, case_data} = PrismaticDd.create_case("Remove Entity Case")
      {:ok, person} = PrismaticDd.create_person("Removable")

      {:ok, with_entity} = PrismaticDd.add_entity_to_case(case_data.id, person.id)
      assert person.id in with_entity.entity_ids

      {:ok, without_entity} = PrismaticDd.remove_entity_from_case(case_data.id, person.id)
      refute person.id in without_entity.entity_ids
    end

    test "returns error for nonexistent case" do
      assert {:error, :not_found} =
               PrismaticDd.remove_entity_from_case("nonexistent-case", "entity-id")
    end
  end

  # ============================================================================
  # Case: get_case_readme/1 and put_case_readme/2
  # ============================================================================

  describe "case readme operations" do
    test "put_case_readme/2 and get_case_readme/1 round-trip" do
      {:ok, case_data} = PrismaticDd.create_case("Readme Case")
      content = "# Investigation Notes\n\nThis is the readme content."

      :ok = PrismaticDd.put_case_readme(case_data.id, content)
      {:ok, retrieved} = PrismaticDd.get_case_readme(case_data.id)

      assert retrieved == content
    end

    test "get_case_readme/1 returns default content for new case" do
      {:ok, case_data} = PrismaticDd.create_case("New Readme Case")

      {:ok, content} = PrismaticDd.get_case_readme(case_data.id)
      assert content =~ "New Readme Case"
    end
  end

  # ============================================================================
  # Case: get_case_agents/1 and put_case_agents/2
  # ============================================================================

  describe "case agents operations" do
    test "put_case_agents/2 and get_case_agents/1 round-trip" do
      {:ok, case_data} = PrismaticDd.create_case("Agents Case")
      content = "# Agent Notes\n\nFindings from OSINT analysis."

      :ok = PrismaticDd.put_case_agents(case_data.id, content)
      {:ok, retrieved} = PrismaticDd.get_case_agents(case_data.id)

      assert retrieved == content
    end

    test "get_case_agents/1 returns default content for new case" do
      {:ok, case_data} = PrismaticDd.create_case("New Agents Case")

      {:ok, content} = PrismaticDd.get_case_agents(case_data.id)
      assert content =~ "Agent Notes"
    end
  end

  # ============================================================================
  # Explore: edge cases
  # ============================================================================

  describe "explore/2 edge cases" do
    test "explore with nonexistent entity returns nil center" do
      result = PrismaticDd.explore("nonexistent-entity-id")

      assert result.center == nil
      assert result.related == []
      assert result.relationships == []
    end

    test "explore with depth 0 returns only center" do
      {:ok, person} = PrismaticDd.create_person("Center Only")
      {:ok, company} = PrismaticDd.create_company("Connected")
      {:ok, _} = PrismaticDd.create_relationship(person.id, company.id, :owns)

      result = PrismaticDd.explore(person.id, depth: 0)

      assert result.center.id == person.id
      assert result.related == []
    end

    test "explore with disconnected entity returns empty related" do
      {:ok, person} = PrismaticDd.create_person("Disconnected")

      result = PrismaticDd.explore(person.id, depth: 3)

      assert result.center.id == person.id
      assert result.related == []
      assert result.relationships == []
    end
  end

  # ============================================================================
  # Case graph: edge cases
  # ============================================================================

  describe "case_graph/1 edge cases" do
    test "empty case returns empty graph" do
      {:ok, case_data} = PrismaticDd.create_case("Empty Graph Case")

      {:ok, rels} = PrismaticDd.case_graph(case_data.id)
      assert rels == []
    end

    test "case with single entity returns empty graph" do
      {:ok, case_data} = PrismaticDd.create_case("Single Entity Case")
      {:ok, person} = PrismaticDd.create_person("Solo")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, person.id)

      {:ok, rels} = PrismaticDd.case_graph(case_data.id)
      assert rels == []
    end

    test "returns error for nonexistent case" do
      assert {:error, :not_found} = PrismaticDd.case_graph("nonexistent-case")
    end
  end

  # ============================================================================
  # Error paths: nonexistent IDs
  # ============================================================================

  describe "error paths" do
    test "get_entity/1 with nonexistent ID" do
      assert {:error, :not_found} = PrismaticDd.get_entity("nonexistent-id")
    end

    test "delete_entity/1 with nonexistent ID" do
      assert {:error, :not_found} = PrismaticDd.delete_entity("nonexistent-id")
    end

    test "get_case/1 with nonexistent ID" do
      assert {:error, :not_found} = PrismaticDd.get_case("nonexistent-case")
    end

    test "add_identifier/3 with nonexistent entity" do
      assert {:error, :not_found} = PrismaticDd.add_identifier("nonexistent", "key", "val")
    end

    test "add_entity_to_case/2 with nonexistent case" do
      assert {:error, :not_found} = PrismaticDd.add_entity_to_case("nonexistent", "entity-id")
    end

    test "set_case_status/2 with nonexistent case" do
      assert {:error, :not_found} = PrismaticDd.set_case_status("nonexistent", :active)
    end

    test "set_case_risk/2 with nonexistent case" do
      assert {:error, :not_found} = PrismaticDd.set_case_risk("nonexistent", :high)
    end

    test "case_entities/1 with nonexistent case" do
      assert {:error, :not_found} = PrismaticDd.case_entities("nonexistent-case")
    end
  end

  # ============================================================================
  # Traverse edge cases
  # ============================================================================

  describe "traverse/2 edge cases" do
    test "traverse with nonexistent entity returns only start" do
      result = PrismaticDd.traverse("nonexistent-id", depth: 3)
      assert result == %{"nonexistent-id" => 0}
    end

    test "traverse with depth 0 returns only start" do
      {:ok, person} = PrismaticDd.create_person("Traverse Zero")
      result = PrismaticDd.traverse(person.id, depth: 0)
      assert result == %{person.id => 0}
    end
  end

  # ============================================================================
  # List operations edge cases
  # ============================================================================

  describe "list_entities/1 edge cases" do
    test "list_entities with nil returns all" do
      {:ok, _} = PrismaticDd.create_person("List All Person")
      {:ok, _} = PrismaticDd.create_company("List All Company")

      all = PrismaticDd.list_entities(nil)
      assert length(all) >= 2
    end

    test "list_entities returns empty for unmatched type" do
      {:ok, _} = PrismaticDd.create_person("Only Person")

      assert PrismaticDd.list_entities(:domain) == []
    end
  end

  describe "list_cases/1 edge cases" do
    test "list_cases with status filter" do
      {:ok, c1} = PrismaticDd.create_case("Draft Case")
      {:ok, _} = PrismaticDd.set_case_status(c1.id, :active)
      {:ok, _} = PrismaticDd.create_case("Another Draft")

      active_cases = PrismaticDd.list_cases(:active)
      assert length(active_cases) == 1
      assert hd(active_cases).status == :active
    end

    test "list_cases with nil returns all" do
      {:ok, _} = PrismaticDd.create_case("All Cases Test")
      all = PrismaticDd.list_cases(nil)
      assert length(all) >= 1
    end
  end

  # ============================================================================
  # Related entities edge cases
  # ============================================================================

  describe "related_entities/2 edge cases" do
    test "returns empty for disconnected entity" do
      {:ok, person} = PrismaticDd.create_person("No Relations")
      assert PrismaticDd.related_entities(person.id) == []
    end

    test "returns empty for nonexistent entity" do
      assert PrismaticDd.related_entities("nonexistent") == []
    end
  end

  # ============================================================================
  # Relationship with attributes
  # ============================================================================

  describe "create_relationship/4 with attributes" do
    test "stores custom attributes" do
      {:ok, p} = PrismaticDd.create_person("Shareholder")
      {:ok, c} = PrismaticDd.create_company("Target Corp")

      {:ok, rel} =
        PrismaticDd.create_relationship(p.id, c.id, :shareholder_of, %{
          percentage: 45.5,
          since: "2024-01-01"
        })

      assert rel.attributes.percentage == 45.5
      assert rel.attributes.since == "2024-01-01"
    end
  end
end
