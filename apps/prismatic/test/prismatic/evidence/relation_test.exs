defmodule Prismatic.Evidence.RelationTest do
  @moduledoc """
  Tests for Prismatic.Evidence.Relation module.

  Verifies evidence relation creation, validation, and serialization.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evidence.Relation

  describe "new/1" do
    test "creates a valid relation with required fields" do
      attrs = %{
        edge_type: :owns,
        target_node_id: "evnode-456",
        confidence: 0.85
      }

      relation = Relation.new(attrs)

      assert relation.edge_type == :owns
      assert relation.target_node_id == "evnode-456"
      assert relation.confidence == 0.85
      assert relation.metadata == %{}
      assert is_nil(relation.evidence_ref)
      assert String.starts_with?(relation.id, "evrel-")
      assert %DateTime{} = relation.inserted_at
    end

    test "accepts optional fields" do
      attrs = %{
        edge_type: :controls,
        target_node_id: "evnode-789",
        confidence: 0.9,
        evidence_ref: "evidence-123",
        metadata: %{share_percentage: 51.0}
      }

      relation = Relation.new(attrs)

      assert relation.evidence_ref == "evidence-123"
      assert relation.metadata == %{share_percentage: 51.0}
    end

    test "accepts custom id" do
      attrs = %{
        id: "custom-rel-id",
        edge_type: :linked_to,
        target_node_id: "evnode-123",
        confidence: 0.7
      }

      relation = Relation.new(attrs)

      assert relation.id == "custom-rel-id"
    end
  end

  describe "validate/1" do
    test "returns ok for valid relation" do
      relation =
        Relation.new(%{
          edge_type: :owns,
          target_node_id: "evnode-456",
          confidence: 0.85
        })

      assert {:ok, ^relation} = Relation.validate(relation)
    end

    test "returns error for invalid edge type" do
      relation = %Relation{
        id: "evrel-123",
        edge_type: :invalid_edge,
        target_node_id: "evnode-456",
        confidence: 0.5,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:error, {:invalid_edge_type, :invalid_edge}} = Relation.validate(relation)
    end

    test "returns error for confidence out of bounds" do
      relation = %Relation{
        id: "evrel-123",
        edge_type: :owns,
        target_node_id: "evnode-456",
        confidence: 1.5,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:error, {:invalid_confidence, _}} = Relation.validate(relation)
    end

    test "returns error for negative confidence" do
      relation = %Relation{
        id: "evrel-123",
        edge_type: :owns,
        target_node_id: "evnode-456",
        confidence: -0.1,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:error, {:invalid_confidence, _}} = Relation.validate(relation)
    end

    test "returns error for empty target_node_id" do
      relation = %Relation{
        id: "evrel-123",
        edge_type: :owns,
        target_node_id: "",
        confidence: 0.5,
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert {:error, :invalid_target_node_id} = Relation.validate(relation)
    end
  end

  describe "update_confidence/2" do
    test "updates confidence to valid value" do
      relation =
        Relation.new(%{
          edge_type: :owns,
          target_node_id: "evnode-456",
          confidence: 0.5
        })

      updated = Relation.update_confidence(relation, 0.95)

      assert updated.confidence == 0.95
    end

    test "returns error for invalid confidence" do
      relation =
        Relation.new(%{
          edge_type: :owns,
          target_node_id: "evnode-456",
          confidence: 0.5
        })

      assert {:error, :invalid_confidence} = Relation.update_confidence(relation, 1.5)
      assert {:error, :invalid_confidence} = Relation.update_confidence(relation, -0.1)
    end
  end

  describe "to_map/1" do
    test "serializes relation to map" do
      relation =
        Relation.new(%{
          edge_type: :owns,
          target_node_id: "evnode-456",
          confidence: 0.85,
          evidence_ref: "evidence-123",
          metadata: %{share: 51.0}
        })

      map = Relation.to_map(relation)

      assert map.id == relation.id
      assert map.edge_type == "owns"
      assert map.target_node_id == "evnode-456"
      assert map.confidence == 0.85
      assert map.evidence_ref == "evidence-123"
      assert map.metadata == %{share: 51.0}
      assert is_binary(map.inserted_at)
    end
  end

  describe "from_map/1" do
    test "deserializes map to relation" do
      original =
        Relation.new(%{
          edge_type: :controls,
          target_node_id: "evnode-789",
          confidence: 0.9,
          metadata: %{role: "director"}
        })

      map = Relation.to_map(original)
      {:ok, restored} = Relation.from_map(map)

      assert restored.id == original.id
      assert restored.edge_type == :controls
      assert restored.target_node_id == "evnode-789"
      assert restored.confidence == 0.9
    end

    test "handles string keys" do
      map = %{
        "id" => "evrel-123",
        "edge_type" => "owns",
        "target_node_id" => "evnode-456",
        "confidence" => 0.85
      }

      {:ok, relation} = Relation.from_map(map)

      assert relation.id == "evrel-123"
      assert relation.edge_type == :owns
      assert relation.target_node_id == "evnode-456"
    end
  end

  describe "valid_edge_types/0" do
    test "returns all valid edge types" do
      types = Relation.valid_edge_types()

      assert :represents in types
      assert :owns in types
      assert :controls in types
      assert :linked_to in types
      assert :employed_by in types
      assert :member_of in types
      assert length(types) == 13
    end
  end

  describe "edge type coverage" do
    test "all edge types can be created" do
      edge_types = [
        :represents,
        :owns,
        :controls,
        :linked_to,
        :employed_by,
        :member_of,
        :located_at,
        :communicates_with,
        :registered_to,
        :associated_with,
        :derived_from,
        :references,
        :supersedes
      ]

      for edge_type <- edge_types do
        relation =
          Relation.new(%{
            edge_type: edge_type,
            target_node_id: "evnode-123",
            confidence: 0.5
          })

        assert {:ok, _} = Relation.validate(relation)
      end
    end
  end
end
