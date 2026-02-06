defmodule PrismaticDdTest do
  @moduledoc """
  Integration tests for the PrismaticDd public API.
  """
  use ExUnit.Case

  alias PrismaticDd.{Case, Entity}

  setup do
    # Clean up before each test
    Enum.each(PrismaticDd.list_cases(), fn c -> PrismaticDd.delete_case(c.id) end)
    Enum.each(PrismaticDd.list_entities(), fn e -> PrismaticDd.delete_entity(e.id) end)

    :ok
  end

  describe "entity operations" do
    test "create_person/2 creates and stores person" do
      {:ok, person} = PrismaticDd.create_person("John Doe")

      assert person.type == :person
      assert person.name == "John Doe"

      {:ok, retrieved} = PrismaticDd.get_entity(person.id)
      assert retrieved.name == "John Doe"
    end

    test "create_company/2 creates and stores company" do
      {:ok, company} = PrismaticDd.create_company("Acme Corp")

      assert company.type == :company
      assert company.name == "Acme Corp"
    end

    test "list_entities/1 filters by type" do
      {:ok, _} = PrismaticDd.create_person("Person A")
      {:ok, _} = PrismaticDd.create_company("Company A")

      persons = PrismaticDd.list_entities(:person)
      assert Enum.all?(persons, &(&1.type == :person))
    end

    test "search_entities/1 finds by name" do
      {:ok, _} = PrismaticDd.create_person("John Smith")
      {:ok, _} = PrismaticDd.create_company("Smith Inc")

      results = PrismaticDd.search_entities("Smith")
      assert length(results) == 2
    end

    test "add_identifier/3 updates entity" do
      {:ok, person} = PrismaticDd.create_person("Jane")
      {:ok, updated} = PrismaticDd.add_identifier(person.id, "email", "jane@test.com")

      assert updated.identifiers["email"] == "jane@test.com"
    end

    test "delete_entity/1 removes entity and relationships" do
      {:ok, person} = PrismaticDd.create_person("To Delete")
      {:ok, company} = PrismaticDd.create_company("Related")
      {:ok, _} = PrismaticDd.create_relationship(person.id, company.id, :director_of)

      :ok = PrismaticDd.delete_entity(person.id)

      assert {:error, :not_found} = PrismaticDd.get_entity(person.id)
      assert PrismaticDd.relationships_for(person.id) == []
    end
  end

  describe "relationship operations" do
    test "create_relationship/4 links entities" do
      {:ok, person} = PrismaticDd.create_person("Director")
      {:ok, company} = PrismaticDd.create_company("Company")

      {:ok, rel} = PrismaticDd.create_relationship(person.id, company.id, :director_of)

      assert rel.type == :director_of
      assert rel.from_id == person.id
      assert rel.to_id == company.id
    end

    test "relationships_from/1 gets outgoing relationships" do
      {:ok, person} = PrismaticDd.create_person("Investor")
      {:ok, c1} = PrismaticDd.create_company("Company 1")
      {:ok, c2} = PrismaticDd.create_company("Company 2")

      {:ok, _} = PrismaticDd.create_relationship(person.id, c1.id, :invested_in)
      {:ok, _} = PrismaticDd.create_relationship(person.id, c2.id, :invested_in)

      rels = PrismaticDd.relationships_from(person.id)
      assert length(rels) == 2
    end

    test "relationships_for/1 gets all relationships" do
      {:ok, person} = PrismaticDd.create_person("Connected")
      {:ok, company} = PrismaticDd.create_company("Partner")

      {:ok, _} = PrismaticDd.create_relationship(person.id, company.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(company.id, person.id, :employs)

      rels = PrismaticDd.relationships_for(person.id)
      assert length(rels) == 2
    end
  end

  describe "graph traversal" do
    setup do
      # Create a network:
      # Person A -> Company 1 -> Person B -> Company 2
      {:ok, pa} = PrismaticDd.create_person("Person A")
      {:ok, c1} = PrismaticDd.create_company("Company 1")
      {:ok, pb} = PrismaticDd.create_person("Person B")
      {:ok, c2} = PrismaticDd.create_company("Company 2")

      {:ok, _} = PrismaticDd.create_relationship(pa.id, c1.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(c1.id, pb.id, :employs)
      {:ok, _} = PrismaticDd.create_relationship(pb.id, c2.id, :shareholder_of)

      {:ok, person_a: pa, company_1: c1, person_b: pb, company_2: c2}
    end

    test "traverse/2 returns entities at each level", ctx do
      result = PrismaticDd.traverse(ctx.person_a.id, depth: 2)

      assert result[ctx.person_a.id] == 0
      assert result[ctx.company_1.id] == 1
      assert result[ctx.person_b.id] == 2
      refute Map.has_key?(result, ctx.company_2.id)
    end

    test "related_entities/2 excludes start entity", ctx do
      result = PrismaticDd.related_entities(ctx.person_a.id, depth: 1)

      assert ctx.company_1.id in result
      refute ctx.person_a.id in result
    end

    test "explore/2 returns full entity data", ctx do
      result = PrismaticDd.explore(ctx.person_a.id, depth: 2)

      assert result.center.id == ctx.person_a.id
      assert length(result.related) == 2
      assert length(result.relationships) >= 2

      levels = Enum.map(result.related, & &1.level)
      assert 1 in levels
      assert 2 in levels
    end
  end

  describe "case operations" do
    test "create_case/2 creates investigation case" do
      {:ok, case_data} = PrismaticDd.create_case("Fraud Investigation")

      assert case_data.name == "Fraud Investigation"
      assert case_data.status == :draft
    end

    test "add_entity_to_case/2 links entity to case" do
      {:ok, case_data} = PrismaticDd.create_case("Test Case")
      {:ok, person} = PrismaticDd.create_person("Subject")

      {:ok, updated} = PrismaticDd.add_entity_to_case(case_data.id, person.id)

      assert person.id in updated.entity_ids
    end

    test "case_entities/1 returns full entity data" do
      {:ok, case_data} = PrismaticDd.create_case("Entity Case")
      {:ok, p1} = PrismaticDd.create_person("Person 1")
      {:ok, p2} = PrismaticDd.create_person("Person 2")

      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, p1.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, p2.id)

      {:ok, entities} = PrismaticDd.case_entities(case_data.id)
      assert length(entities) == 2
    end

    test "case_graph/1 returns relationships between case entities" do
      {:ok, case_data} = PrismaticDd.create_case("Graph Case")
      {:ok, person} = PrismaticDd.create_person("Director")
      {:ok, company} = PrismaticDd.create_company("Company")
      {:ok, outsider} = PrismaticDd.create_person("Outsider")

      {:ok, _} = PrismaticDd.create_relationship(person.id, company.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(outsider.id, company.id, :shareholder_of)

      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, person.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, company.id)

      {:ok, rels} = PrismaticDd.case_graph(case_data.id)
      # Only person->company relationship should be included (outsider not in case)
      assert length(rels) == 1
      assert hd(rels).type == :director_of
    end

    test "set_case_status/2 updates status" do
      {:ok, case_data} = PrismaticDd.create_case("Status Test")
      {:ok, updated} = PrismaticDd.set_case_status(case_data.id, :active)

      assert updated.status == :active
    end

    test "set_case_risk/2 updates risk level" do
      {:ok, case_data} = PrismaticDd.create_case("Risk Test")
      {:ok, updated} = PrismaticDd.set_case_risk(case_data.id, :high)

      assert updated.risk_level == :high
    end
  end

  describe "real-world scenario: REDACTED network" do
    test "creates complete investigation network" do
      # Create case
      {:ok, case_data} =
        PrismaticDd.create_case("REDACTED Network Analysis", %{
          description: "Czech fintech entrepreneur investigation",
          status: :active,
          risk_level: :medium
        })

      # Create main person
      {:ok, jiri} =
        PrismaticDd.create_person("REDACTED", %{
          identifiers: %{
            "linkedin" => "jiripatak",
            "birth_year" => "1985"
          },
          attributes: %{
            role: "CEO & Founder",
            location: "Prague, Czech Republic"
          }
        })

      # Create companies
      {:ok, dronetag} =
        PrismaticDd.create_company("Dronetag", %{
          identifiers: %{"ico" => "06680917"},
          attributes: %{founded: 2017, sector: "Drone Technology"}
        })

      {:ok, acatise} =
        PrismaticDd.create_company("Acatise", %{
          identifiers: %{"ico" => "05438012"},
          attributes: %{founded: 2016, sector: "Fintech"}
        })

      {:ok, sensorfield} =
        PrismaticDd.create_company("Sensorfield", %{
          identifiers: %{"ico" => "04396383"},
          attributes: %{sector: "IoT"}
        })

      # Create relationships
      {:ok, _} = PrismaticDd.create_relationship(jiri.id, dronetag.id, :founded)
      {:ok, _} = PrismaticDd.create_relationship(jiri.id, dronetag.id, :director_of)
      {:ok, _} = PrismaticDd.create_relationship(jiri.id, acatise.id, :founded)
      {:ok, _} = PrismaticDd.create_relationship(jiri.id, sensorfield.id, :associated_with)

      # Add entities to case
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, jiri.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, dronetag.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, acatise.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, sensorfield.id)

      # Verify network
      result = PrismaticDd.explore(jiri.id, depth: 1)

      assert result.center.name == "REDACTED"
      assert length(result.related) == 3
      assert length(result.relationships) == 4

      # Verify case
      {:ok, entities} = PrismaticDd.case_entities(case_data.id)
      assert length(entities) == 4

      {:ok, graph} = PrismaticDd.case_graph(case_data.id)
      assert length(graph) == 4
    end
  end
end
