defmodule PrismaticDd.E2eTest do
  @moduledoc """
  End-to-end workflow tests for complete DD investigation lifecycle.
  """
  use ExUnit.Case

  setup do
    Enum.each(PrismaticDd.list_relationships(), fn r -> PrismaticDd.delete_relationship(r.id) end)
    Enum.each(PrismaticDd.list_cases(), fn c -> PrismaticDd.delete_case(c.id) end)
    Enum.each(PrismaticDd.list_entities(), fn e -> PrismaticDd.delete_entity(e.id) end)
    :ok
  end

  # ============================================================================
  # Full investigation lifecycle
  # ============================================================================

  describe "full investigation lifecycle" do
    test "create entities -> build graph -> create case -> add entities -> traverse -> close" do
      # 1. Create entities
      {:ok, person} =
        PrismaticDd.create_person("Jan Novak", %{
          identifiers: %{"ico" => "12345678"},
          attributes: %{role: "CEO"}
        })

      {:ok, company1} =
        PrismaticDd.create_company("TechCo s.r.o.", %{
          identifiers: %{"ico" => "87654321"},
          attributes: %{sector: "technology"}
        })

      {:ok, company2} =
        PrismaticDd.create_company("FinCo a.s.", %{
          attributes: %{sector: "finance"}
        })

      {:ok, domain} = PrismaticDd.create_entity(:domain, "techco.cz")

      # 2. Build relationship graph
      {:ok, _} = PrismaticDd.create_relationship(person.id, company1.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(person.id, company1.id, :shareholder_of, %{percentage: 60.0})
      {:ok, _} = PrismaticDd.create_relationship(person.id, company2.id, :founded)
      {:ok, _} = PrismaticDd.create_relationship(company1.id, company2.id, :invested_in, %{amount: 500_000})
      {:ok, _} = PrismaticDd.create_relationship(company1.id, domain.id, :owns)

      # 3. Create investigation case
      {:ok, case_data} =
        PrismaticDd.create_case("Jan Novak Investigation", %{
          description: "Due diligence on Jan Novak's business network",
          risk_level: :medium
        })

      assert case_data.status == :draft

      # 4. Add entities to case
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, person.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, company1.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, company2.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, domain.id)

      # 5. Verify case entities
      {:ok, entities} = PrismaticDd.case_entities(case_data.id)
      assert length(entities) == 4

      # 6. Verify case graph
      {:ok, graph} = PrismaticDd.case_graph(case_data.id)
      assert length(graph) == 5

      # 7. Graph traversal
      exploration = PrismaticDd.explore(person.id, depth: 2)
      assert exploration.center.name == "Jan Novak"
      assert length(exploration.related) >= 3

      # 8. Status transitions
      {:ok, active} = PrismaticDd.set_case_status(case_data.id, :active)
      assert active.status == :active

      {:ok, review} = PrismaticDd.set_case_status(case_data.id, :review)
      assert review.status == :review

      {:ok, closed} = PrismaticDd.set_case_status(case_data.id, :closed)
      assert closed.status == :closed
    end
  end

  # ============================================================================
  # Entity CRUD lifecycle
  # ============================================================================

  describe "entity CRUD lifecycle" do
    test "create -> read -> update -> add identifiers -> add docs -> add analysis -> delete" do
      # Create
      {:ok, person} = PrismaticDd.create_person("Lifecycle Person")
      assert person.type == :person

      # Read
      {:ok, fetched} = PrismaticDd.get_entity(person.id)
      assert fetched.id == person.id

      # Update via update_entity
      updated = %{fetched | attributes: %{role: "CTO", location: "Prague"}}
      {:ok, saved} = PrismaticDd.update_entity(updated)
      assert saved.attributes.role == "CTO"

      # Add identifier
      {:ok, identified} = PrismaticDd.add_identifier(person.id, "linkedin", "lifecycleperson")
      assert identified.identifiers["linkedin"] == "lifecycleperson"

      # Add document
      {:ok, documented} = PrismaticDd.add_document(person.id, "cv.pdf", "resume", "content")
      assert length(documented.documents) == 1

      # Add analysis
      {:ok, analyzed} = PrismaticDd.add_analysis(person.id, "background", %{risk: :low})
      assert analyzed.analysis["background"].results.risk == :low

      # Search
      results = PrismaticDd.search_entities("Lifecycle")
      assert results != []

      # Delete
      :ok = PrismaticDd.delete_entity(person.id)
      assert {:error, :not_found} = PrismaticDd.get_entity(person.id)
    end
  end

  # ============================================================================
  # Relationship management lifecycle
  # ============================================================================

  describe "relationship management lifecycle" do
    test "create -> get -> list -> query directions -> delete" do
      {:ok, p} = PrismaticDd.create_person("Rel Lifecycle P")
      {:ok, c} = PrismaticDd.create_company("Rel Lifecycle C")

      # Create
      {:ok, rel} = PrismaticDd.create_relationship(p.id, c.id, :director_of)
      assert rel.type == :director_of

      # Get
      {:ok, fetched} = PrismaticDd.get_relationship(rel.id)
      assert fetched.id == rel.id

      # List
      all_rels = PrismaticDd.list_relationships()
      assert Enum.any?(all_rels, &(&1.id == rel.id))

      # From direction
      from_rels = PrismaticDd.relationships_from(p.id)
      assert length(from_rels) == 1

      # To direction
      to_rels = PrismaticDd.relationships_to(c.id)
      assert length(to_rels) == 1

      # Both directions
      all_for = PrismaticDd.relationships_for(p.id)
      assert all_for != []

      # Delete
      :ok = PrismaticDd.delete_relationship(rel.id)
      assert {:error, :not_found} = PrismaticDd.get_relationship(rel.id)
      assert PrismaticDd.relationships_from(p.id) == []
    end
  end

  # ============================================================================
  # Case lifecycle with documents
  # ============================================================================

  describe "case lifecycle with documents" do
    test "create -> set readme -> set agents -> update status -> risk -> delete" do
      # Create
      {:ok, case_data} =
        PrismaticDd.create_case("Document Case", %{
          description: "Testing case documents"
        })

      # Set README
      :ok = PrismaticDd.put_case_readme(case_data.id, "# Investigation\n\nCustom readme.")
      {:ok, readme} = PrismaticDd.get_case_readme(case_data.id)
      assert readme =~ "Custom readme"

      # Set AGENTS.md
      :ok = PrismaticDd.put_case_agents(case_data.id, "# OSINT Findings\n\nAgent notes here.")
      {:ok, agents} = PrismaticDd.get_case_agents(case_data.id)
      assert agents =~ "OSINT Findings"

      # Status transitions
      {:ok, _} = PrismaticDd.set_case_status(case_data.id, :active)
      {:ok, _} = PrismaticDd.set_case_risk(case_data.id, :high)

      {:ok, final} = PrismaticDd.get_case(case_data.id)
      assert final.status == :active
      assert final.risk_level == :high

      # Search
      results = PrismaticDd.search_cases("Document")
      assert length(results) == 1

      # Delete
      :ok = PrismaticDd.delete_case(case_data.id)
      assert {:error, :not_found} = PrismaticDd.get_case(case_data.id)
    end
  end

  # ============================================================================
  # Entity removal from case
  # ============================================================================

  describe "entity removal from case" do
    test "removing entity preserves other entities" do
      {:ok, case_data} = PrismaticDd.create_case("Remove Test")
      {:ok, p1} = PrismaticDd.create_person("Stay")
      {:ok, p2} = PrismaticDd.create_person("Leave")

      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, p1.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, p2.id)

      {:ok, updated} = PrismaticDd.remove_entity_from_case(case_data.id, p2.id)
      assert p1.id in updated.entity_ids
      refute p2.id in updated.entity_ids

      {:ok, entities} = PrismaticDd.case_entities(case_data.id)
      assert length(entities) == 1
      assert hd(entities).name == "Stay"
    end
  end

  # ============================================================================
  # Graph traversal within case scope
  # ============================================================================

  describe "graph traversal within case scope" do
    test "case_graph excludes relationships to entities outside the case" do
      {:ok, insider1} = PrismaticDd.create_person("Insider 1")
      {:ok, insider2} = PrismaticDd.create_company("Insider Corp")
      {:ok, outsider} = PrismaticDd.create_person("Outsider")

      {:ok, _} = PrismaticDd.create_relationship(insider1.id, insider2.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(outsider.id, insider2.id, :shareholder_of)

      {:ok, case_data} = PrismaticDd.create_case("Scoped Graph")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, insider1.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, insider2.id)

      {:ok, graph} = PrismaticDd.case_graph(case_data.id)
      assert length(graph) == 1
      assert hd(graph).type == :director_of
    end
  end

  # ============================================================================
  # Multi-type entity investigation
  # ============================================================================

  describe "multi-type entity investigation" do
    test "investigation with person, company, domain, asset, document entities" do
      {:ok, person} = PrismaticDd.create_person("Multi-Type Person")
      {:ok, company} = PrismaticDd.create_company("Multi-Type Corp")
      {:ok, domain} = PrismaticDd.create_entity(:domain, "multi-type.com")
      {:ok, asset} = PrismaticDd.create_entity(:asset, "Patent Portfolio")
      {:ok, doc} = PrismaticDd.create_entity(:document, "Annual Report")

      {:ok, _} = PrismaticDd.create_relationship(person.id, company.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(company.id, domain.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(company.id, asset.id, :owns)
      {:ok, _} = PrismaticDd.create_relationship(doc.id, company.id, :related_to)

      {:ok, case_data} = PrismaticDd.create_case("Multi-Type Investigation")

      for e <- [person, company, domain, asset, doc] do
        {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, e.id)
      end

      {:ok, entities} = PrismaticDd.case_entities(case_data.id)
      assert length(entities) == 5

      types = Enum.map(entities, & &1.type) |> Enum.sort()
      assert types == [:asset, :company, :document, :domain, :person]

      {:ok, graph} = PrismaticDd.case_graph(case_data.id)
      assert length(graph) == 4
    end
  end

  # ============================================================================
  # Duplicate entity add to case (idempotent)
  # ============================================================================

  describe "idempotent operations" do
    test "adding same entity to case twice doesn't duplicate" do
      {:ok, case_data} = PrismaticDd.create_case("Idempotent Case")
      {:ok, person} = PrismaticDd.create_person("Idempotent Person")

      {:ok, once} = PrismaticDd.add_entity_to_case(case_data.id, person.id)
      {:ok, twice} = PrismaticDd.add_entity_to_case(case_data.id, person.id)

      assert length(once.entity_ids) == 1
      assert length(twice.entity_ids) == 1
    end
  end

  # ============================================================================
  # Delete entity cascades relationship cleanup
  # ============================================================================

  describe "cascading delete" do
    test "deleting entity removes all its relationships" do
      {:ok, center} = PrismaticDd.create_person("Hub")
      {:ok, c1} = PrismaticDd.create_company("Spoke 1")
      {:ok, c2} = PrismaticDd.create_company("Spoke 2")

      {:ok, r1} = PrismaticDd.create_relationship(center.id, c1.id, :director_of)
      {:ok, r2} = PrismaticDd.create_relationship(center.id, c2.id, :owns)
      {:ok, r3} = PrismaticDd.create_relationship(c1.id, center.id, :employs)

      :ok = PrismaticDd.delete_entity(center.id)

      assert {:error, :not_found} = PrismaticDd.get_relationship(r1.id)
      assert {:error, :not_found} = PrismaticDd.get_relationship(r2.id)
      assert {:error, :not_found} = PrismaticDd.get_relationship(r3.id)
    end
  end
end
