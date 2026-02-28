defmodule PrismaticEmbodiment.OntologyTest do
  use ExUnit.Case, async: true

  alias PrismaticEmbodiment.Ontology

  describe "extract/2" do
    test "extracts entities from simple map data" do
      data = %{
        user: %{name: "alice", role: "admin"},
        post: %{content: "Hello world", likes: 42}
      }

      {:ok, result} = Ontology.extract(data)
      assert is_list(result.entities)
      assert is_list(result.relationships)
      assert is_list(result.concepts)
      assert is_map(result.metadata)
    end

    test "metadata includes extraction information" do
      data = %{field: "value"}
      {:ok, result} = Ontology.extract(data)
      assert %DateTime{} = result.metadata.extracted_at
      assert is_integer(result.metadata.entity_count)
      assert is_integer(result.metadata.relationship_count)
      assert is_integer(result.metadata.concept_count)
      assert is_list(result.metadata.source_keys)
    end

    test "respects shallow depth" do
      data = %{
        user: %{name: "alice", profile: %{bio: "developer", location: "Prague"}}
      }

      {:ok, shallow} = Ontology.extract(data, depth: :shallow)
      {:ok, medium} = Ontology.extract(data, depth: :medium)
      # Medium depth should extract more entities due to nested traversal
      assert length(medium.entities) >= length(shallow.entities)
    end

    test "entities have required fields" do
      data = %{user: %{name: "alice"}}
      {:ok, result} = Ontology.extract(data)

      for entity <- result.entities do
        assert is_binary(entity.id)
        assert entity.type in [:agent, :persona, :account, :content, :interaction, :behavior]
        assert is_map(entity.attributes)
        assert is_list(entity.relationships)
        assert %DateTime{} = entity.extracted_at
      end
    end

    test "infers entity type from key names" do
      data = %{
        user_data: %{name: "alice"},
        post_content: %{text: "hello"},
        like_interaction: %{count: 5}
      }

      {:ok, result} = Ontology.extract(data)
      types = MapSet.new(Enum.map(result.entities, & &1.type))
      assert :agent in types or :content in types
    end

    test "entity ids are deterministic for same data" do
      data = %{user: %{name: "alice"}}
      {:ok, result1} = Ontology.extract(data)
      {:ok, result2} = Ontology.extract(data)
      ids1 = Enum.map(result1.entities, & &1.id) |> Enum.sort()
      ids2 = Enum.map(result2.entities, & &1.id) |> Enum.sort()
      assert ids1 == ids2
    end

    test "entity ids are unique within single extraction" do
      data = %{
        user1: %{name: "alice"},
        user2: %{name: "bob"},
        post1: %{content: "hello"}
      }

      {:ok, result} = Ontology.extract(data)
      ids = Enum.map(result.entities, & &1.id)
      assert length(ids) == length(Enum.uniq(ids))
    end

    test "extracts relationships between entities" do
      data = %{
        user_author: %{name: "alice"},
        post_content: %{text: "hello"}
      }

      {:ok, result} = Ontology.extract(data)

      for rel <- result.relationships do
        assert is_binary(rel.from)
        assert is_binary(rel.to)
        assert rel.type in [:creates, :interacts_with, :references, :similar_to, :derived_from, :controls, :influences]
        assert is_float(rel.weight)
        assert is_list(rel.evidence)
      end
    end

    test "relationships are deduplicated by from-to-type" do
      data = %{
        user: %{name: "alice"},
        content: %{text: "hello"}
      }

      {:ok, result} = Ontology.extract(data)
      rel_keys = Enum.map(result.relationships, fn r -> {r.from, r.to, r.type} end)
      assert length(rel_keys) == length(Enum.uniq(rel_keys))
    end

    test "extracts from empty map" do
      {:ok, result} = Ontology.extract(%{})
      assert result.entities == []
      assert result.relationships == []
      assert result.concepts == []
    end

    test "extracts from list values in data" do
      data = %{
        users: [
          %{name: "alice"},
          %{name: "bob"}
        ]
      }

      {:ok, result} = Ontology.extract(data)
      assert length(result.entities) >= 2
    end

    test "handles nil values in data" do
      data = %{field: nil, other: "value"}
      {:ok, result} = Ontology.extract(data)
      # nil values should be filtered out
      assert is_list(result.entities)
    end

    test "handles empty string values" do
      data = %{field: "", other: "value"}
      {:ok, result} = Ontology.extract(data)
      assert is_list(result.entities)
    end

    test "concepts require minimum frequency of 2" do
      data = %{
        text1: "elixir programming language",
        text2: "elixir functional programming"
      }

      {:ok, result} = Ontology.extract(data)

      for concept <- result.concepts do
        assert concept.confidence > 0.0
      end
    end

    test "concepts have required fields" do
      data = %{
        text1: "programming language elixir development",
        text2: "programming language erlang development"
      }

      {:ok, result} = Ontology.extract(data)

      for concept <- result.concepts do
        assert is_binary(concept.name)
        assert is_atom(concept.category)
        assert is_float(concept.confidence)
        assert is_list(concept.instances)
      end
    end
  end

  describe "extract_behaviors/2" do
    test "extracts behavioral categories" do
      data = %{
        posts: [%{text: "hello world"}],
        interactions: [%{type: :like}]
      }

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      assert is_list(behaviors)
      categories = Enum.map(behaviors, & &1.category)
      assert :posting_pattern in categories
      assert :interaction_style in categories
      assert :temporal_rhythm in categories
    end

    test "posting pattern includes post count and average length" do
      data = %{
        posts: [%{text: "hello"}, %{text: "world again"}]
      }

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      posting = Enum.find(behaviors, &(&1.category == :posting_pattern))
      assert posting.pattern.count == 2
      assert is_number(posting.pattern.average_length)
    end

    test "posting pattern handles content key" do
      data = %{
        content: [%{content: "some content here"}]
      }

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      posting = Enum.find(behaviors, &(&1.category == :posting_pattern))
      assert posting.pattern.count == 1
    end

    test "posting pattern handles string posts" do
      data = %{
        posts: ["hello", "world"]
      }

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      posting = Enum.find(behaviors, &(&1.category == :posting_pattern))
      assert posting.pattern.count == 2
      assert posting.pattern.average_length == 5.0
    end

    test "posting pattern returns zero average for empty posts" do
      data = %{}

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      posting = Enum.find(behaviors, &(&1.category == :posting_pattern))
      assert posting.pattern.count == 0
      assert posting.pattern.average_length == 0
    end

    test "interaction style counts interaction types" do
      data = %{
        interactions: [
          %{type: :like},
          %{type: :comment},
          %{type: :like}
        ]
      }

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      interaction = Enum.find(behaviors, &(&1.category == :interaction_style))
      assert interaction.style.total == 3
    end

    test "interaction style handles missing interactions" do
      data = %{}

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      interaction = Enum.find(behaviors, &(&1.category == :interaction_style))
      assert interaction.style.total == 0
    end

    test "temporal rhythm includes span and regularity" do
      data = %{timestamp: "2026-01-01"}

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      temporal = Enum.find(behaviors, &(&1.category == :temporal_rhythm))
      assert is_map(temporal.rhythm)
      assert Map.has_key?(temporal.rhythm, :span_hours)
      assert Map.has_key?(temporal.rhythm, :regularity)
    end

    test "media detection finds posts with media" do
      data = %{
        posts: [
          %{text: "photo post", media: ["image.jpg"]},
          %{text: "text only"}
        ]
      }

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      posting = Enum.find(behaviors, &(&1.category == :posting_pattern))
      assert posting.pattern.has_media == true
    end

    test "media detection finds posts with images" do
      data = %{
        posts: [
          %{text: "image post", images: ["pic.png"]}
        ]
      }

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      posting = Enum.find(behaviors, &(&1.category == :posting_pattern))
      assert posting.pattern.has_media == true
    end

    test "media detection returns false when no media" do
      data = %{
        posts: [%{text: "plain text"}]
      }

      {:ok, behaviors} = Ontology.extract_behaviors(data)
      posting = Enum.find(behaviors, &(&1.category == :posting_pattern))
      assert posting.pattern.has_media == false
    end
  end

  describe "classify_entity/1" do
    test "returns probability distribution across entity categories" do
      extraction = %{
        entities: [
          %{id: "e1", type: :agent, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()},
          %{id: "e2", type: :content, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: [
          %{from: "e1", to: "e2", type: :creates, weight: 0.5, evidence: []}
        ],
        concepts: [
          %{name: "test", category: :keyword, confidence: 0.5, instances: []}
        ],
        metadata: %{}
      }

      classification = Ontology.classify_entity(extraction)
      assert is_map(classification)
      assert Map.has_key?(classification, :human)
      assert Map.has_key?(classification, :bot)
      assert Map.has_key?(classification, :hybrid)
      assert Map.has_key?(classification, :organization)
      assert Map.has_key?(classification, :automated)
      assert Map.has_key?(classification, :unknown)
    end

    test "probabilities sum to 1.0" do
      extraction = %{
        entities: [
          %{id: "e1", type: :agent, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: [],
        concepts: [],
        metadata: %{}
      }

      classification = Ontology.classify_entity(extraction)
      total = Enum.sum(Map.values(classification))
      assert_in_delta total, 1.0, 0.01
    end

    test "all probabilities are non-negative" do
      extraction = %{
        entities: [
          %{id: "e1", type: :content, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: [],
        concepts: [],
        metadata: %{}
      }

      classification = Ontology.classify_entity(extraction)

      for {_category, prob} <- classification do
        assert prob >= 0.0
      end
    end

    test "diverse entities shift probability toward human" do
      diverse_extraction = %{
        entities: [
          %{id: "e1", type: :agent, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()},
          %{id: "e2", type: :content, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()},
          %{id: "e3", type: :interaction, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()},
          %{id: "e4", type: :persona, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: [],
        concepts: [],
        metadata: %{}
      }

      homogeneous_extraction = %{
        entities: [
          %{id: "e1", type: :content, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()},
          %{id: "e2", type: :content, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: [],
        concepts: [],
        metadata: %{}
      }

      diverse_class = Ontology.classify_entity(diverse_extraction)
      homogeneous_class = Ontology.classify_entity(homogeneous_extraction)

      assert diverse_class.human > homogeneous_class.human
    end
  end

  describe "merge/2" do
    test "merges entities from two extractions" do
      r1 = %{
        entities: [
          %{id: "e1", type: :agent, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: [],
        concepts: [],
        metadata: %{source: "a"}
      }

      r2 = %{
        entities: [
          %{id: "e2", type: :content, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: [],
        concepts: [],
        metadata: %{source: "b"}
      }

      merged = Ontology.merge(r1, r2)
      assert length(merged.entities) == 2
      ids = Enum.map(merged.entities, & &1.id)
      assert "e1" in ids
      assert "e2" in ids
    end

    test "deduplicates entities with same id" do
      entity = %{id: "e1", type: :agent, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}

      r1 = %{entities: [entity], relationships: [], concepts: [], metadata: %{}}
      r2 = %{entities: [entity], relationships: [], concepts: [], metadata: %{}}

      merged = Ontology.merge(r1, r2)
      assert length(merged.entities) == 1
    end

    test "merges relationships and deduplicates" do
      rel = %{from: "e1", to: "e2", type: :creates, weight: 0.5, evidence: []}

      r1 = %{entities: [], relationships: [rel], concepts: [], metadata: %{}}
      r2 = %{entities: [], relationships: [rel], concepts: [], metadata: %{}}

      merged = Ontology.merge(r1, r2)
      assert length(merged.relationships) == 1
    end

    test "merges concepts with same name taking max confidence" do
      r1 = %{
        entities: [],
        relationships: [],
        concepts: [%{name: "elixir", category: :keyword, confidence: 0.3, instances: ["a"]}],
        metadata: %{}
      }

      r2 = %{
        entities: [],
        relationships: [],
        concepts: [%{name: "elixir", category: :keyword, confidence: 0.7, instances: ["b"]}],
        metadata: %{}
      }

      merged = Ontology.merge(r1, r2)
      assert length(merged.concepts) == 1
      assert hd(merged.concepts).confidence == 0.7
    end

    test "merges concepts instances and deduplicates" do
      r1 = %{
        entities: [],
        relationships: [],
        concepts: [%{name: "elixir", category: :keyword, confidence: 0.5, instances: ["a", "b"]}],
        metadata: %{}
      }

      r2 = %{
        entities: [],
        relationships: [],
        concepts: [%{name: "elixir", category: :keyword, confidence: 0.5, instances: ["b", "c"]}],
        metadata: %{}
      }

      merged = Ontology.merge(r1, r2)
      concept = hd(merged.concepts)
      assert Enum.sort(concept.instances) == ["a", "b", "c"]
    end

    test "merged metadata includes sources from both" do
      r1 = %{entities: [], relationships: [], concepts: [], metadata: %{source: "a"}}
      r2 = %{entities: [], relationships: [], concepts: [], metadata: %{source: "b"}}

      merged = Ontology.merge(r1, r2)
      assert %DateTime{} = merged.metadata.merged_at
      assert length(merged.metadata.sources) == 2
    end
  end

  describe "build_graph/1" do
    test "builds graph from extraction result" do
      extraction = %{
        entities: [
          %{id: "e1", type: :agent, attributes: %{name: "alice"}, relationships: [], extracted_at: DateTime.utc_now()},
          %{id: "e2", type: :content, attributes: %{label: "post"}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: [
          %{from: "e1", to: "e2", type: :creates, weight: 0.8, evidence: []}
        ]
      }

      graph = Ontology.build_graph(extraction)
      assert length(graph.nodes) == 2
      assert length(graph.edges) == 1
      assert graph.node_count == 2
      assert graph.edge_count == 1
    end

    test "nodes include id, type, label, and attributes" do
      extraction = %{
        entities: [
          %{id: "e1", type: :agent, attributes: %{name: "alice"}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: []
      }

      graph = Ontology.build_graph(extraction)
      node = hd(graph.nodes)
      assert node.id == "e1"
      assert node.type == :agent
      assert node.label == "alice"
      assert is_map(node.attributes)
    end

    test "node label falls back to label attribute" do
      extraction = %{
        entities: [
          %{id: "e1", type: :content, attributes: %{label: "my_label"}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: []
      }

      graph = Ontology.build_graph(extraction)
      assert hd(graph.nodes).label == "my_label"
    end

    test "node label falls back to id when no name or label" do
      extraction = %{
        entities: [
          %{id: "e1", type: :content, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: []
      }

      graph = Ontology.build_graph(extraction)
      assert hd(graph.nodes).label == "e1"
    end

    test "edges include source, target, type, and weight" do
      extraction = %{
        entities: [],
        relationships: [
          %{from: "e1", to: "e2", type: :creates, weight: 0.8, evidence: []}
        ]
      }

      graph = Ontology.build_graph(extraction)
      edge = hd(graph.edges)
      assert edge.source == "e1"
      assert edge.target == "e2"
      assert edge.type == :creates
      assert edge.weight == 0.8
    end

    test "density is 0 for single node graph" do
      extraction = %{
        entities: [
          %{id: "e1", type: :agent, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: []
      }

      graph = Ontology.build_graph(extraction)
      assert graph.density == 0.0
    end

    test "density is calculated correctly for multi-node graph" do
      extraction = %{
        entities: [
          %{id: "e1", type: :agent, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()},
          %{id: "e2", type: :content, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()},
          %{id: "e3", type: :interaction, attributes: %{}, relationships: [], extracted_at: DateTime.utc_now()}
        ],
        relationships: [
          %{from: "e1", to: "e2", type: :creates, weight: 0.5, evidence: []},
          %{from: "e2", to: "e3", type: :references, weight: 0.5, evidence: []}
        ]
      }

      graph = Ontology.build_graph(extraction)
      # density = edges / (nodes * (nodes - 1)) = 2 / (3 * 2) = 0.333...
      expected_density = 2 / (3 * 2)
      assert_in_delta graph.density, expected_density, 0.001
    end

    test "empty graph has zero density and counts" do
      extraction = %{entities: [], relationships: []}
      graph = Ontology.build_graph(extraction)
      assert graph.node_count == 0
      assert graph.edge_count == 0
      assert graph.density == 0.0
    end
  end
end
