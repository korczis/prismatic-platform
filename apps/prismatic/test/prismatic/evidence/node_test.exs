defmodule Prismatic.Evidence.NodeTest do
  @moduledoc """
  Tests for Prismatic.Evidence.Node module.

  Verifies evidence node creation, validation, serialization,
  and relation management.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evidence.Node
  alias Prismatic.Evidence.Relation

  describe "new/1" do
    test "creates a valid node with required fields" do
      attrs = %{
        tenant_id: "tenant-123",
        type: :company,
        source: :ares,
        attributes: %{name: "Acme Corp", ico: "12345678"},
        confidence: 0.9
      }

      node = Node.new(attrs)

      assert node.tenant_id == "tenant-123"
      assert node.type == :company
      assert node.source == :ares
      assert node.attributes == %{name: "Acme Corp", ico: "12345678"}
      assert node.confidence == 0.9
      assert node.status == :active
      assert node.version == 1
      assert node.relations == []
      assert String.starts_with?(node.id, "evnode-")
      assert %DateTime{} = node.inserted_at
      assert %DateTime{} = node.updated_at
    end

    test "accepts optional fields" do
      attrs = %{
        tenant_id: "tenant-123",
        type: :person,
        source: :manual,
        attributes: %{name: "John Doe"},
        confidence: 0.8,
        status: :inactive,
        version: 2,
        metadata: %{source_url: "https://example.com"}
      }

      node = Node.new(attrs)

      assert node.status == :inactive
      assert node.version == 2
      assert node.metadata == %{source_url: "https://example.com"}
    end

    test "accepts custom id" do
      attrs = %{
        id: "custom-node-id",
        tenant_id: "tenant-123",
        type: :email,
        source: :osint_engine,
        attributes: %{email: "test@example.com"},
        confidence: 0.95
      }

      node = Node.new(attrs)

      assert node.id == "custom-node-id"
    end
  end

  describe "validate/1" do
    test "returns ok for valid node" do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "Acme"},
          confidence: 0.9
        })

      assert {:ok, ^node} = Node.validate(node)
    end

    test "returns error for invalid type" do
      node = %Node{
        id: "evnode-123",
        tenant_id: "tenant-123",
        type: :invalid_type,
        source: :ares,
        attributes: %{},
        confidence: 0.5,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:error, {:invalid_node_type, :invalid_type}} = Node.validate(node)
    end

    test "returns error for invalid source" do
      node = %Node{
        id: "evnode-123",
        tenant_id: "tenant-123",
        type: :company,
        source: :invalid_source,
        attributes: %{},
        confidence: 0.5,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:error, {:invalid_source, :invalid_source}} = Node.validate(node)
    end

    test "returns error for confidence out of bounds" do
      node = %Node{
        id: "evnode-123",
        tenant_id: "tenant-123",
        type: :company,
        source: :ares,
        attributes: %{},
        confidence: 1.5,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:error, {:invalid_confidence, _}} = Node.validate(node)
    end

    test "returns error for negative confidence" do
      node = %Node{
        id: "evnode-123",
        tenant_id: "tenant-123",
        type: :company,
        source: :ares,
        attributes: %{},
        confidence: -0.1,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:error, {:invalid_confidence, _}} = Node.validate(node)
    end

    test "returns error for empty tenant_id" do
      node = %Node{
        id: "evnode-123",
        tenant_id: "",
        type: :company,
        source: :ares,
        attributes: %{},
        confidence: 0.5,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:error, :invalid_tenant_id} = Node.validate(node)
    end
  end

  describe "add_relation/2" do
    test "adds a relation to the node" do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "Acme"},
          confidence: 0.9
        })

      relation =
        Relation.new(%{
          edge_type: :owns,
          target_node_id: "evnode-456",
          confidence: 0.85
        })

      updated_node = Node.add_relation(node, relation)

      assert length(updated_node.relations) == 1
      assert hd(updated_node.relations) == relation
      assert updated_node.version == node.version + 1
      assert DateTime.compare(updated_node.updated_at, node.updated_at) in [:gt, :eq]
    end

    test "appends multiple relations" do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      rel1 = Relation.new(%{edge_type: :owns, target_node_id: "evnode-1", confidence: 0.8})
      rel2 = Relation.new(%{edge_type: :controls, target_node_id: "evnode-2", confidence: 0.7})

      updated =
        node
        |> Node.add_relation(rel1)
        |> Node.add_relation(rel2)

      assert length(updated.relations) == 2
      assert updated.version == node.version + 2
    end
  end

  describe "supersede/1" do
    test "marks node as superseded" do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      superseded = Node.supersede(node)

      assert superseded.status == :superseded
      assert superseded.version == node.version + 1
    end
  end

  describe "update_attributes/2" do
    test "merges new attributes" do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :person,
          source: :manual,
          attributes: %{name: "John", role: "CEO"},
          confidence: 0.9
        })

      updated = Node.update_attributes(node, %{role: "CTO", department: "Engineering"})

      assert updated.attributes.name == "John"
      assert updated.attributes.role == "CTO"
      assert updated.attributes.department == "Engineering"
      assert updated.version == node.version + 1
    end

    test "stores attribute history in metadata" do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :person,
          source: :manual,
          attributes: %{role: "CEO"},
          confidence: 0.9
        })

      updated = Node.update_attributes(node, %{role: "CTO"})

      assert Map.has_key?(updated.metadata, :attribute_history)
      history = updated.metadata.attribute_history
      assert length(history) == 1
      assert hd(history).attributes.role == "CEO"
    end
  end

  describe "to_map/1" do
    test "serializes node to map" do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "Acme"},
          confidence: 0.9,
          metadata: %{imported: true}
        })

      map = Node.to_map(node)

      assert map.id == node.id
      assert map.tenant_id == "tenant-123"
      assert map.type == "company"
      assert map.source == "ares"
      assert map.attributes == %{name: "Acme"}
      assert map.confidence == 0.9
      assert map.status == "active"
      assert map.version == 1
      assert is_binary(map.inserted_at)
      assert is_binary(map.updated_at)
    end

    test "serializes relations" do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      relation =
        Relation.new(%{
          edge_type: :owns,
          target_node_id: "evnode-456",
          confidence: 0.85
        })

      node_with_rel = Node.add_relation(node, relation)
      map = Node.to_map(node_with_rel)

      assert length(map.relations) == 1
      assert hd(map.relations).edge_type == "owns"
    end
  end

  describe "from_map/1" do
    test "deserializes map to node" do
      original =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "Acme"},
          confidence: 0.9
        })

      map = Node.to_map(original)
      {:ok, restored} = Node.from_map(map)

      assert restored.id == original.id
      assert restored.tenant_id == original.tenant_id
      assert restored.type == :company
      assert restored.source == :ares
      assert restored.confidence == 0.9
    end

    test "handles string keys" do
      map = %{
        "id" => "evnode-123",
        "tenant_id" => "tenant-123",
        "type" => "company",
        "source" => "ares",
        "attributes" => %{},
        "confidence" => 0.9,
        "status" => "active",
        "version" => 1
      }

      {:ok, node} = Node.from_map(map)

      assert node.id == "evnode-123"
      assert node.type == :company
      assert node.source == :ares
    end

    test "returns error for invalid map" do
      assert {:error, {:deserialization_failed, _}} = Node.from_map(%{})
    end
  end

  describe "valid_node_types/0" do
    test "returns all valid node types" do
      types = Node.valid_node_types()

      assert :person in types
      assert :company in types
      assert :domain in types
      assert :email in types
      assert length(types) == 13
    end
  end

  describe "valid_sources/0" do
    test "returns all valid sources" do
      sources = Node.valid_sources()

      assert :ares in sources
      assert :or in sources
      assert :whois in sources
      assert :llm in sources
      assert length(sources) == 11
    end
  end
end
