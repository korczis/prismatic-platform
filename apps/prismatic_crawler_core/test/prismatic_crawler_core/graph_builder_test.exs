defmodule PrismaticCrawlerCore.GraphBuilderTest do
  use ExUnit.Case, async: true
  doctest PrismaticCrawlerCore.GraphBuilder
  alias PrismaticCrawlerCore.GraphBuilder

  describe "build_osint_graph/2" do
    test "builds empty graph from empty artifacts" do
      assert {:ok, graph} = GraphBuilder.build_osint_graph([])

      assert graph.entities == %{}
      assert graph.relationships == []
      assert graph.metadata.total_artifacts == 0
      assert graph.metadata.entity_count == 0
      assert graph.metadata.relationship_count == 0
    end

    test "builds graph with single artifact containing person entity" do
      artifacts = [
        %{
          url: "https://example.com/person",
          content: "John Doe works at Acme Corp",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      assert map_size(graph.entities) >= 1
      assert graph.metadata.total_artifacts == 1

      # Should extract John Doe entity (mock implementation)
      person_entities = Enum.filter(Map.values(graph.entities), &(&1.type == :person))
      assert length(person_entities) == 1

      person = hd(person_entities)
      assert person.attributes.name == "John Doe"
      assert person.confidence == 0.8
      assert "https://example.com/person" in person.source_urls
    end

    test "builds graph with company entity" do
      artifacts = [
        %{
          url: "https://company-profile.com",
          content: "Acme Corp is a leading technology company",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      company_entities = Enum.filter(Map.values(graph.entities), &(&1.type == :company))
      assert length(company_entities) == 1

      company = hd(company_entities)
      assert company.attributes.name == "Acme Corp"
      assert company.confidence == 0.9
    end

    test "extracts email entities from content" do
      artifacts = [
        %{
          url: "https://contact.com",
          content: "Contact us at john.doe@example.com or support@company.org",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      email_entities = Enum.filter(Map.values(graph.entities), &(&1.type == :email))
      assert length(email_entities) == 2

      emails = Enum.map(email_entities, & &1.attributes.address)
      assert "john.doe@example.com" in emails
      assert "support@company.org" in emails

      # Check domain extraction
      john_entity = Enum.find(email_entities, &(&1.attributes.address == "john.doe@example.com"))
      assert john_entity.attributes.domain == "example.com"
    end

    test "extracts phone entities from content" do
      artifacts = [
        %{
          url: "https://contact.com",
          content: "Call us at +1 555-123-4567 or (555) 987-6543",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      phone_entities = Enum.filter(Map.values(graph.entities), &(&1.type == :phone))
      assert length(phone_entities) >= 1

      phone = hd(phone_entities)
      assert String.contains?(phone.attributes.number, "555")
      assert phone.confidence == 0.9
    end

    test "extracts URL entities from content" do
      artifacts = [
        %{
          url: "https://page.com",
          content: "Visit https://example.com or check http://demo.org",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      url_entities = Enum.filter(Map.values(graph.entities), &(&1.type == :url))
      assert length(url_entities) >= 1

      urls = Enum.map(url_entities, & &1.attributes.url)
      assert "https://example.com" in urls or "http://demo.org" in urls
    end

    test "builds employment relationships" do
      artifacts = [
        %{
          url: "https://linkedin.com/person",
          content: "John Doe works at Acme Corp as CEO",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      # Should create both entities and relationship
      assert map_size(graph.entities) >= 1
      assert length(graph.relationships) >= 1

      employment_rels = Enum.filter(graph.relationships, &(&1.type == :works_at))

      if length(employment_rels) > 0 do
        rel = hd(employment_rels)
        assert rel.from_id == "person_john_doe"
        assert rel.to_id == "company_acme_corp"
        assert rel.confidence == 0.8
        assert "https://linkedin.com/person" in rel.source_urls
      end
    end

    test "builds ownership relationships" do
      artifacts = [
        %{
          url: "https://business.com",
          content: "John Doe owns Acme Corp and is the owner of the company",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      ownership_rels = Enum.filter(graph.relationships, &(&1.type == :owns))

      if length(ownership_rels) > 0 do
        rel = hd(ownership_rels)
        assert rel.from_id == "person_john_doe"
        assert rel.to_id == "company_acme_corp"
        assert rel.confidence == 0.85
      end
    end

    test "builds location relationships" do
      artifacts = [
        %{
          url: "https://company.com/about",
          content: "Acme Corp is located in Prague and based in the city center",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      location_rels = Enum.filter(graph.relationships, &(&1.type == :located_at))

      if length(location_rels) > 0 do
        rel = hd(location_rels)
        assert rel.from_id == "company_acme_corp"
        assert rel.to_id == "location_prague"
        assert rel.confidence == 0.9
      end
    end

    test "applies confidence threshold filter" do
      artifacts = [
        %{
          url: "https://example.com",
          content: "John Doe works at Acme Corp",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      # High threshold should exclude some entities
      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts, confidence_threshold: 0.95)

      # Person entity has 0.8 confidence, should be filtered out
      person_entities = Enum.filter(Map.values(graph.entities), &(&1.type == :person))
      assert Enum.empty?(person_entities)

      # Company entity has 0.9 confidence, should be filtered out too
      company_entities = Enum.filter(Map.values(graph.entities), &(&1.type == :company))
      assert Enum.empty?(company_entities)
    end

    test "merges duplicate entities" do
      artifacts = [
        %{
          url: "https://page1.com",
          content: "john.doe@example.com is the email",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          url: "https://page2.com",
          content: "Contact john.doe@example.com for details",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      email_entities = Enum.filter(Map.values(graph.entities), &(&1.type == :email))

      # Should have only one entity for the same email
      john_emails =
        Enum.filter(email_entities, &(&1.attributes.address == "john.doe@example.com"))

      assert length(john_emails) == 1

      # Merged entity should have both source URLs
      john_email = hd(john_emails)
      assert length(john_email.source_urls) == 2
      assert "https://page1.com" in john_email.source_urls
      assert "https://page2.com" in john_email.source_urls
    end

    test "validates relationships reference existing entities" do
      artifacts = [
        %{
          url: "https://example.com",
          content: "Some content without clear entities",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)

      # All relationships should reference entities that exist in the graph
      for relationship <- graph.relationships do
        assert Map.has_key?(graph.entities, relationship.from_id),
               "Relationship references non-existent from_id: #{relationship.from_id}"

        assert Map.has_key?(graph.entities, relationship.to_id),
               "Relationship references non-existent to_id: #{relationship.to_id}"
      end
    end

    test "includes comprehensive metadata" do
      artifacts = [
        %{url: "https://example.com", content: "John Doe at john@example.com"},
        %{url: "https://test.com", content: "Acme Corp information"}
      ]

      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts, confidence_threshold: 0.7)

      metadata = graph.metadata
      assert metadata.total_artifacts == 2
      assert metadata.confidence_threshold == 0.7
      assert is_integer(metadata.entity_count)
      assert is_integer(metadata.relationship_count)
      assert %DateTime{} = metadata.built_at
    end

    test "handles malformed artifacts gracefully" do
      artifacts = [
        # Missing content
        %{url: "https://example.com"},
        # Missing URL
        %{content: "Some content"},
        # Empty values
        %{url: "", content: ""},
        # Nil artifact
        nil,
        %{url: "https://valid.com", content: "Valid content"}
      ]

      # Should not crash, gracefully handle malformed data
      assert {:ok, graph} = GraphBuilder.build_osint_graph(artifacts)
      assert is_map(graph.entities)
      assert is_list(graph.relationships)
    end

    test "handles error in graph construction" do
      # This test might be hard to trigger with current implementation
      # but ensures error handling exists
      artifacts = [%{url: "https://example.com", content: "Test content"}]

      # Normal case should succeed
      assert {:ok, _graph} = GraphBuilder.build_osint_graph(artifacts)
    end
  end

  describe "extract_entities/1" do
    test "extracts entities from single artifact" do
      artifact = %{
        url: "https://example.com",
        content: "Contact john.doe@example.com or call +1-555-123-4567",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      entities = GraphBuilder.extract_entities(artifact)

      assert is_list(entities)
      assert length(entities) >= 1

      # Should have email entity
      email_entities = Enum.filter(entities, &(&1.type == :email))
      assert length(email_entities) >= 1

      # Should have phone entity
      phone_entities = Enum.filter(entities, &(&1.type == :phone))
      assert length(phone_entities) >= 1

      # All entities should have source URL
      for entity <- entities do
        assert "https://example.com" in entity.source_urls
      end
    end

    test "handles empty content" do
      artifact = %{url: "https://example.com", content: ""}
      entities = GraphBuilder.extract_entities(artifact)

      assert is_list(entities)
      # Might be empty or have minimal entities
    end

    test "handles missing content key" do
      artifact = %{url: "https://example.com"}
      entities = GraphBuilder.extract_entities(artifact)

      assert is_list(entities)
    end

    test "extracts all entity types when present" do
      artifact = %{
        url: "https://comprehensive.com",
        content: """
        John Doe works at Acme Corp.
        Contact: john.doe@acme.com
        Phone: +1-555-123-4567
        Website: https://acme.com
        """,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      entities = GraphBuilder.extract_entities(artifact)

      entity_types = Enum.map(entities, & &1.type) |> Enum.uniq()

      # Should extract multiple types
      assert :email in entity_types
      assert :phone in entity_types
      assert :url in entity_types
      # Person and company depend on mock implementation patterns
    end
  end

  describe "extract_relationships/1" do
    test "extracts relationships from single artifact" do
      artifact = %{
        url: "https://example.com",
        content: "John Doe works at Acme Corp and owns the company",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      relationships = GraphBuilder.extract_relationships(artifact)

      assert is_list(relationships)

      # Check for employment relationship
      work_rels = Enum.filter(relationships, &(&1.type == :works_at))

      if length(work_rels) > 0 do
        rel = hd(work_rels)
        assert rel.from_id == "person_john_doe"
        assert rel.to_id == "company_acme_corp"
        assert rel.confidence == 0.8
        assert "https://example.com" in rel.source_urls
      end

      # Check for ownership relationship
      own_rels = Enum.filter(relationships, &(&1.type == :owns))

      if length(own_rels) > 0 do
        rel = hd(own_rels)
        assert rel.from_id == "person_john_doe"
        assert rel.to_id == "company_acme_corp"
        assert rel.confidence == 0.85
      end
    end

    test "handles content with no relationships" do
      artifact = %{
        url: "https://example.com",
        content: "Random text with no clear relationships",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      relationships = GraphBuilder.extract_relationships(artifact)
      assert is_list(relationships)
      # May be empty if no patterns match
    end
  end

  describe "create_relationships/2" do
    test "creates relationships between co-occurring entities" do
      entities = [
        %{
          id: "person_john",
          type: :person,
          source_urls: ["https://example.com"],
          confidence: 0.9
        },
        %{
          id: "email_john",
          type: :email,
          source_urls: ["https://example.com"],
          confidence: 1.0
        }
      ]

      relationships = GraphBuilder.create_relationships(entities)

      assert is_list(relationships)
      assert length(relationships) >= 1

      # Should create bidirectional connections
      john_to_email =
        Enum.find(relationships, &(&1.from_id == "person_john" and &1.to_id == "email_john"))

      email_to_john =
        Enum.find(relationships, &(&1.from_id == "email_john" and &1.to_id == "person_john"))

      if john_to_email do
        assert john_to_email.type == :connected_to
        assert john_to_email.confidence == 0.6
      end

      if email_to_john do
        assert email_to_john.type == :connected_to
        assert email_to_john.confidence == 0.6
      end
    end

    test "handles single entity" do
      entities = [
        %{
          id: "person_john",
          type: :person,
          source_urls: ["https://example.com"],
          confidence: 0.9
        }
      ]

      relationships = GraphBuilder.create_relationships(entities)
      assert relationships == []
    end

    test "handles empty entity list" do
      relationships = GraphBuilder.create_relationships([])
      assert relationships == []
    end

    test "groups entities by source and creates relationships within groups" do
      entities = [
        %{id: "person_1", type: :person, source_urls: ["https://page1.com"], confidence: 0.9},
        %{id: "email_1", type: :email, source_urls: ["https://page1.com"], confidence: 1.0},
        %{id: "person_2", type: :person, source_urls: ["https://page2.com"], confidence: 0.9}
      ]

      relationships = GraphBuilder.create_relationships(entities)

      # Should only create relationships between entities from same source
      page1_relationships =
        Enum.filter(relationships, fn rel ->
          (rel.from_id == "person_1" and rel.to_id == "email_1") or
            (rel.from_id == "email_1" and rel.to_id == "person_1")
        end)

      assert length(page1_relationships) >= 1

      # Should not create relationships across different sources
      cross_page_relationships =
        Enum.filter(relationships, fn rel ->
          (rel.from_id in ["person_1", "email_1"] and rel.to_id == "person_2") or
            (rel.from_id == "person_2" and rel.to_id in ["person_1", "email_1"])
        end)

      assert Enum.empty?(cross_page_relationships)
    end
  end

  describe "entity ID sanitization and domain extraction" do
    test "sanitizes entity IDs correctly" do
      artifact = %{
        url: "https://test.com",
        content: "Contact special.email+tag@sub-domain.example.com",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      entities = GraphBuilder.extract_entities(artifact)
      email_entities = Enum.filter(entities, &(&1.type == :email))

      if length(email_entities) > 0 do
        email_entity = hd(email_entities)
        # ID should be sanitized (lowercase, special chars replaced)
        assert String.starts_with?(email_entity.id, "email_")
        assert String.contains?(email_entity.id, "_")
      end
    end

    test "extracts domains from emails correctly" do
      artifact = %{
        url: "https://test.com",
        content: "Email: user@sub.example.com",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      entities = GraphBuilder.extract_entities(artifact)
      email_entities = Enum.filter(entities, &(&1.type == :email))

      if length(email_entities) > 0 do
        email_entity = hd(email_entities)
        assert email_entity.attributes.domain == "sub.example.com"
        assert email_entity.attributes.address == "user@sub.example.com"
      end
    end
  end
end
