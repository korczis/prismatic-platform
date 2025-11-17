defmodule Prismatic.Graph.EntityGraphTest do
  use ExUnit.Case, async: false
  doctest Prismatic.Graph.EntityGraph

  alias Prismatic.Graph.EntityGraph
  alias PrismaticStorageKuzudb, as: KuzuAdapter

  @moduletag :integration
  @moduletag timeout: :infinity

  setup do
    # Initialize test database
    {:ok, adapter} =
      EntityGraph.init(
        host: "http://localhost:8000",
        database_path: "/tmp/test_investigation_graph_#{:rand.uniform(1_000_000)}"
      )

    on_exit(fn ->
      # Cleanup test database
      if adapter.config[:database_path] do
        File.rm_rf!(adapter.config[:database_path])
      end
    end)

    {:ok, adapter: adapter}
  end

  describe "init/1" do
    test "initializes graph database adapter" do
      {:ok, adapter} = EntityGraph.init()
      assert %KuzuAdapter{} = adapter
    end
  end

  describe "create_entity/4" do
    test "creates a person entity", %{adapter: adapter} do
      {:ok, entity} =
        EntityGraph.create_entity(adapter, :person, %{
          name: "Jan Novák",
          birth_date: ~D[1975-05-15],
          national_id: "750515/1234",
          nationality: "CZ"
        })

      assert entity.type == :person
      assert entity.properties.name == "Jan Novák"
      assert entity.properties.nationality == "CZ"
      assert entity.id =~ "person:"
    end

    test "creates a company entity", %{adapter: adapter} do
      {:ok, entity} =
        EntityGraph.create_entity(adapter, :company, %{
          name: "ABC s.r.o.",
          registration_number: "12345678",
          jurisdiction: "CZ",
          incorporation_date: ~D[2010-01-01]
        })

      assert entity.type == :company
      assert entity.properties.name == "ABC s.r.o."
      assert entity.properties.jurisdiction == "CZ"
      assert entity.id =~ "company:"
    end

    test "creates entity with custom ID", %{adapter: adapter} do
      custom_id = "person:jan-novak"

      {:ok, entity} =
        EntityGraph.create_entity(
          adapter,
          :person,
          %{name: "Jan Novák"},
          id: custom_id
        )

      assert entity.id == custom_id
    end
  end

  describe "create_relationship/6" do
    setup %{adapter: adapter} do
      {:ok, person} =
        EntityGraph.create_entity(adapter, :person, %{name: "Jan Novák"}, id: "person:jan-novak")

      {:ok, company} =
        EntityGraph.create_entity(adapter, :company, %{name: "ABC s.r.o."}, id: "company:abc-sro")

      {:ok, person: person, company: company}
    end

    test "creates a director relationship", %{
      adapter: adapter,
      person: person,
      company: company
    } do
      {:ok, relationship} =
        EntityGraph.create_relationship(
          adapter,
          person.id,
          company.id,
          :director_of,
          %{position: "CEO"},
          confidence_score: 0.95,
          evidence_ids: ["doc-123"],
          valid_from: ~D[2020-01-01]
        )

      assert relationship.from_entity == person.id
      assert relationship.to_entity == company.id
      assert relationship.type == :director_of
      assert relationship.confidence_score == 0.95
      assert relationship.evidence_ids == ["doc-123"]
      assert relationship.valid_from == ~D[2020-01-01]
    end

    test "creates an ownership relationship", %{
      adapter: adapter,
      person: person,
      company: company
    } do
      {:ok, relationship} =
        EntityGraph.create_relationship(
          adapter,
          person.id,
          company.id,
          :owns,
          %{percentage: 51.0},
          confidence_score: 1.0,
          valid_from: ~D[2019-01-01]
        )

      assert relationship.type == :owns
      assert relationship.properties.percentage == 51.0
    end

    test "creates relationship with temporal bounds", %{
      adapter: adapter,
      person: person,
      company: company
    } do
      {:ok, relationship} =
        EntityGraph.create_relationship(
          adapter,
          person.id,
          company.id,
          :employed_by,
          %{},
          valid_from: ~D[2015-01-01],
          valid_until: ~D[2020-12-31]
        )

      assert relationship.valid_from == ~D[2015-01-01]
      assert relationship.valid_until == ~D[2020-12-31]
    end
  end

  describe "get_entity/2" do
    setup %{adapter: adapter} do
      {:ok, entity} =
        EntityGraph.create_entity(adapter, :person, %{name: "Test Person"}, id: "person:test")

      {:ok, entity: entity}
    end

    test "retrieves existing entity", %{adapter: adapter, entity: original} do
      {:ok, retrieved} = EntityGraph.get_entity(adapter, original.id)

      assert retrieved.id == original.id
      assert retrieved.type == original.type
      assert retrieved.properties.name == "Test Person"
    end

    test "returns error for non-existent entity", %{adapter: adapter} do
      assert {:error, :not_found} = EntityGraph.get_entity(adapter, "person:nonexistent")
    end
  end

  describe "find_shortest_path/4" do
    setup %{adapter: adapter} do
      # Create a simple graph: A -> B -> C
      {:ok, person_a} =
        EntityGraph.create_entity(adapter, :person, %{name: "Person A"}, id: "person:a")

      {:ok, person_b} =
        EntityGraph.create_entity(adapter, :person, %{name: "Person B"}, id: "person:b")

      {:ok, person_c} =
        EntityGraph.create_entity(adapter, :person, %{name: "Person C"}, id: "person:c")

      {:ok, _rel1} =
        EntityGraph.create_relationship(
          adapter,
          person_a.id,
          person_b.id,
          :related_to,
          %{},
          confidence_score: 0.9
        )

      {:ok, _rel2} =
        EntityGraph.create_relationship(
          adapter,
          person_b.id,
          person_c.id,
          :related_to,
          %{},
          confidence_score: 0.8
        )

      {:ok, person_a: person_a, person_b: person_b, person_c: person_c}
    end

    @tag :skip
    test "finds shortest path between connected entities", %{
      adapter: adapter,
      person_a: a,
      person_c: c
    } do
      {:ok, path} = EntityGraph.find_shortest_path(adapter, a.id, c.id, max_hops: 5)

      assert path.length == 2
      assert path.total_confidence > 0.7
    end

    @tag :skip
    test "returns error when no path exists", %{adapter: adapter, person_a: a} do
      # Create disconnected entity
      {:ok, isolated} =
        EntityGraph.create_entity(adapter, :person, %{name: "Isolated"}, id: "person:isolated")

      assert {:error, :not_found} = EntityGraph.find_shortest_path(adapter, a.id, isolated.id)
    end

    @tag :skip
    test "respects max_hops limit", %{adapter: adapter, person_a: a, person_c: c} do
      # Should not find path with max_hops: 1
      assert {:error, :not_found} =
               EntityGraph.find_shortest_path(adapter, a.id, c.id, max_hops: 1)
    end

    @tag :skip
    test "filters by relationship types", %{adapter: adapter, person_a: a, person_c: c} do
      # Should find path with :related_to
      {:ok, _path} =
        EntityGraph.find_shortest_path(adapter, a.id, c.id, relationship_types: [:related_to])

      # Should not find path with :owns
      assert {:error, :not_found} =
               EntityGraph.find_shortest_path(adapter, a.id, c.id, relationship_types: [:owns])
    end

    @tag :skip
    test "respects minimum confidence threshold", %{adapter: adapter, person_a: a, person_c: c} do
      # Should find path with min_confidence: 0.7
      {:ok, _path} = EntityGraph.find_shortest_path(adapter, a.id, c.id, min_confidence: 0.7)

      # Should not find path with min_confidence: 0.95 (one link is 0.8)
      assert {:error, :not_found} =
               EntityGraph.find_shortest_path(adapter, a.id, c.id, min_confidence: 0.95)
    end
  end

  describe "temporal_relationships/4" do
    setup %{adapter: adapter} do
      {:ok, entity} =
        EntityGraph.create_entity(adapter, :company, %{name: "Test Company"}, id: "company:test")

      {:ok, person1} =
        EntityGraph.create_entity(adapter, :person, %{name: "Person 1"}, id: "person:1")

      {:ok, person2} =
        EntityGraph.create_entity(adapter, :person, %{name: "Person 2"}, id: "person:2")

      # Historical relationship (ended)
      {:ok, _rel1} =
        EntityGraph.create_relationship(
          adapter,
          person1.id,
          entity.id,
          :director_of,
          %{},
          valid_from: ~D[2015-01-01],
          valid_until: ~D[2019-12-31]
        )

      # Current relationship
      {:ok, _rel2} =
        EntityGraph.create_relationship(
          adapter,
          person2.id,
          entity.id,
          :director_of,
          %{},
          valid_from: ~D[2020-01-01]
        )

      {:ok, entity: entity}
    end

    @tag :skip
    test "finds relationships within time range", %{adapter: adapter, entity: entity} do
      {:ok, relationships} =
        EntityGraph.temporal_relationships(
          adapter,
          entity.id,
          ~D[2015-01-01],
          ~D[2024-12-31]
        )

      assert length(relationships) == 2
    end

    @tag :skip
    test "filters out relationships outside time range", %{adapter: adapter, entity: entity} do
      {:ok, relationships} =
        EntityGraph.temporal_relationships(
          adapter,
          entity.id,
          ~D[2020-01-01],
          ~D[2024-12-31]
        )

      # Should only find the current relationship
      assert length(relationships) == 1
    end
  end

  describe "find_connections/3" do
    setup %{adapter: adapter} do
      # Create a small network
      {:ok, center} =
        EntityGraph.create_entity(adapter, :person, %{name: "Center"}, id: "person:center")

      {:ok, company1} =
        EntityGraph.create_entity(adapter, :company, %{name: "Company 1"}, id: "company:1")

      {:ok, company2} =
        EntityGraph.create_entity(adapter, :company, %{name: "Company 2"}, id: "company:2")

      {:ok, person2} =
        EntityGraph.create_entity(adapter, :person, %{name: "Person 2"}, id: "person:2")

      # Direct connections
      EntityGraph.create_relationship(adapter, center.id, company1.id, :owns, %{},
        confidence_score: 0.9
      )

      EntityGraph.create_relationship(adapter, center.id, company2.id, :owns, %{},
        confidence_score: 0.8
      )

      # 2-hop connection
      EntityGraph.create_relationship(adapter, company1.id, person2.id, :employed_by, %{},
        confidence_score: 0.7
      )

      {:ok, center: center}
    end

    @tag :skip
    test "finds direct connections (1-hop)", %{adapter: adapter, center: center} do
      {:ok, entities} =
        EntityGraph.find_connections(adapter, center.id, max_hops: 1, entity_types: [:company])

      assert length(entities) == 2
    end

    @tag :skip
    test "finds indirect connections (2-hops)", %{adapter: adapter, center: center} do
      {:ok, entities} =
        EntityGraph.find_connections(adapter, center.id, max_hops: 2, entity_types: [:person])

      # Should find person:2 through company:1
      assert length(entities) >= 1
    end

    @tag :skip
    test "filters by minimum confidence", %{adapter: adapter, center: center} do
      {:ok, high_conf} =
        EntityGraph.find_connections(adapter, center.id, max_hops: 2, min_confidence: 0.85)

      {:ok, low_conf} =
        EntityGraph.find_connections(adapter, center.id, max_hops: 2, min_confidence: 0.6)

      # Lower confidence threshold should find more connections
      assert length(low_conf) >= length(high_conf)
    end
  end

  describe "update_entity/3" do
    setup %{adapter: adapter} do
      {:ok, entity} =
        EntityGraph.create_entity(adapter, :company, %{name: "Original Name", status: "pending"},
          id: "company:update-test"
        )

      {:ok, entity: entity}
    end

    test "updates entity properties", %{adapter: adapter, entity: entity} do
      {:ok, updated} =
        EntityGraph.update_entity(adapter, entity.id, %{
          status: "active",
          verified_at: ~D[2024-01-01]
        })

      assert updated.properties.status == "active"
      assert updated.properties.verified_at == "2024-01-01"
      assert updated.properties.name == "Original Name"
    end
  end

  describe "delete_entity/2" do
    setup %{adapter: adapter} do
      {:ok, person} =
        EntityGraph.create_entity(adapter, :person, %{name: "To Delete"}, id: "person:delete")

      {:ok, company} =
        EntityGraph.create_entity(adapter, :company, %{name: "Company"}, id: "company:delete")

      {:ok, _rel} =
        EntityGraph.create_relationship(adapter, person.id, company.id, :related_to, %{})

      {:ok, person: person}
    end

    test "deletes entity and its relationships", %{adapter: adapter, person: person} do
      assert :ok = EntityGraph.delete_entity(adapter, person.id)
      assert {:error, :not_found} = EntityGraph.get_entity(adapter, person.id)
    end
  end

  describe "complex graph scenarios" do
    @tag :skip
    test "circular ownership detection", %{adapter: adapter} do
      # Create circular ownership: A -> B -> C -> A
      {:ok, company_a} =
        EntityGraph.create_entity(adapter, :company, %{name: "Company A"}, id: "company:a")

      {:ok, company_b} =
        EntityGraph.create_entity(adapter, :company, %{name: "Company B"}, id: "company:b")

      {:ok, company_c} =
        EntityGraph.create_entity(adapter, :company, %{name: "Company C"}, id: "company:c")

      EntityGraph.create_relationship(adapter, company_a.id, company_b.id, :owns, %{
        percentage: 60.0
      })

      EntityGraph.create_relationship(adapter, company_b.id, company_c.id, :owns, %{
        percentage: 60.0
      })

      EntityGraph.create_relationship(adapter, company_c.id, company_a.id, :owns, %{
        percentage: 60.0
      })

      # Should be able to find the circular path
      {:ok, path} = EntityGraph.find_shortest_path(adapter, company_a.id, company_a.id)
      assert path.length >= 3
    end

    @tag :skip
    test "multi-layered ownership structure", %{adapter: adapter} do
      # Create complex ownership: Person -> Holding -> Operating Companies
      {:ok, person} =
        EntityGraph.create_entity(adapter, :person, %{name: "Beneficial Owner"},
          id: "person:owner"
        )

      {:ok, holding} =
        EntityGraph.create_entity(adapter, :company, %{name: "Holding Co"}, id: "company:holding")

      {:ok, operating1} =
        EntityGraph.create_entity(adapter, :company, %{name: "Operating 1"},
          id: "company:operating1"
        )

      {:ok, operating2} =
        EntityGraph.create_entity(adapter, :company, %{name: "Operating 2"},
          id: "company:operating2"
        )

      EntityGraph.create_relationship(adapter, person.id, holding.id, :owns, %{percentage: 100.0})

      EntityGraph.create_relationship(adapter, holding.id, operating1.id, :owns, %{
        percentage: 80.0
      })

      EntityGraph.create_relationship(adapter, holding.id, operating2.id, :owns, %{
        percentage: 70.0
      })

      # Find all entities connected to person within 2 hops
      {:ok, connections} =
        EntityGraph.find_connections(adapter, person.id, max_hops: 2, entity_types: [:company])

      assert length(connections) == 3
    end
  end
end
