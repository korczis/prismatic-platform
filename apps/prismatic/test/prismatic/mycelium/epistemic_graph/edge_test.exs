defmodule Prismatic.Mycelium.EpistemicGraph.EdgeTest do
  use ExUnit.Case, async: true
  # Note: doctest disabled - Edge module has illustrative examples
  # with undefined variables that aren't meant to be executed
  # doctest Prismatic.Mycelium.EpistemicGraph.Edge

  alias Prismatic.Mycelium.EpistemicGraph.Edge

  @from_id "550e8400-e29b-41d4-a716-446655440000"
  @to_id "6ba7b810-9dad-11d1-80b4-00c04fd430c8"

  describe "new/4" do
    test "creates a valid supporting edge with minimal attributes" do
      assert {:ok, edge} = Edge.new(@from_id, @to_id, :supports)
      assert edge.from == @from_id
      assert edge.to == @to_id
      assert edge.relation == :supports
      assert edge.weight == 1.0
      assert edge.confidence == 1.0
      assert edge.metadata == %{}
      assert %DateTime{} = edge.timestamp
    end

    test "creates a valid contradicting edge" do
      assert {:ok, edge} = Edge.new(@from_id, @to_id, :contradicts, weight: 0.7)
      assert edge.relation == :contradicts
      assert edge.weight == 0.7
    end

    test "creates a valid derivation edge" do
      assert {:ok, edge} = Edge.new(@from_id, @to_id, :derives, weight: 0.9, confidence: 0.95)
      assert edge.relation == :derives
      assert edge.weight == 0.9
      assert edge.confidence == 0.95
    end

    test "creates a valid explanatory edge" do
      assert {:ok, edge} = Edge.new(@from_id, @to_id, :explains)
      assert edge.relation == :explains
    end

    test "creates a valid observation edge" do
      assert {:ok, edge} = Edge.new(@from_id, @to_id, :observes)
      assert edge.relation == :observes
    end

    test "creates edge with metadata" do
      metadata = %{strength: "strong", context: "investigation_123"}

      assert {:ok, edge} = Edge.new(@from_id, @to_id, :supports, metadata: metadata)
      assert edge.metadata == metadata
    end

    test "rejects invalid relation type" do
      assert {:error, changeset} = Edge.new(@from_id, @to_id, :invalid_relation)
      assert %{relation: ["is invalid"]} = errors_on(changeset)
    end

    test "rejects self-loop" do
      same_id = @from_id
      assert {:error, changeset} = Edge.new(same_id, same_id, :supports)
      assert %{to: ["cannot be the same as from (self-loops not allowed)"]} = errors_on(changeset)
    end

    test "rejects weight out of bounds" do
      assert {:error, changeset} = Edge.new(@from_id, @to_id, :supports, weight: 1.5)
      assert %{weight: [_msg]} = errors_on(changeset)

      assert {:error, changeset} = Edge.new(@from_id, @to_id, :supports, weight: -0.1)
      assert %{weight: [_msg]} = errors_on(changeset)
    end

    test "rejects confidence out of bounds" do
      assert {:error, changeset} = Edge.new(@from_id, @to_id, :supports, confidence: 1.5)
      assert %{confidence: [_msg]} = errors_on(changeset)

      assert {:error, changeset} = Edge.new(@from_id, @to_id, :supports, confidence: -0.1)
      assert %{confidence: [_msg]} = errors_on(changeset)
    end

    test "rejects invalid UUID format" do
      assert {:error, changeset} = Edge.new("invalid-uuid", @to_id, :supports)
      assert %{from: ["must be a valid UUID"]} = errors_on(changeset)

      assert {:error, changeset} = Edge.new(@from_id, "invalid-uuid", :supports)
      assert %{to: ["must be a valid UUID"]} = errors_on(changeset)
    end

    test "rejects non-binary UUID" do
      assert {:error, changeset} = Edge.new(123, @to_id, :supports)
      errors = errors_on(changeset)
      assert "is invalid" in errors.from or "must be a binary UUID" in errors.from

      assert {:error, changeset} = Edge.new(@from_id, 456, :supports)
      errors = errors_on(changeset)
      assert "is invalid" in errors.to or "must be a binary UUID" in errors.to
    end
  end

  describe "update_weight/2" do
    test "updates weight" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports, weight: 0.5)
      assert edge.weight == 0.5

      assert {:ok, updated} = Edge.update_weight(edge, 0.9)
      assert updated.weight == 0.9
    end

    test "rejects out of bounds weight" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports)

      assert {:error, changeset} = Edge.update_weight(edge, 1.5)
      assert %{weight: [_msg]} = errors_on(changeset)

      assert {:error, changeset} = Edge.update_weight(edge, -0.1)
      assert %{weight: [_msg]} = errors_on(changeset)
    end

    test "preserves other fields" do
      {:ok, edge} =
        Edge.new(@from_id, @to_id, :supports, confidence: 0.95, metadata: %{key: "value"})

      assert {:ok, updated} = Edge.update_weight(edge, 0.7)
      assert updated.weight == 0.7
      assert updated.confidence == 0.95
      assert updated.metadata == %{key: "value"}
      assert updated.relation == :supports
    end
  end

  describe "update_confidence/2" do
    test "updates confidence" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports, confidence: 0.5)
      assert edge.confidence == 0.5

      assert {:ok, updated} = Edge.update_confidence(edge, 0.95)
      assert updated.confidence == 0.95
    end

    test "rejects out of bounds confidence" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports)

      assert {:error, changeset} = Edge.update_confidence(edge, 1.5)
      assert %{confidence: [_msg]} = errors_on(changeset)

      assert {:error, changeset} = Edge.update_confidence(edge, -0.1)
      assert %{confidence: [_msg]} = errors_on(changeset)
    end
  end

  describe "relation predicates" do
    test "supports?/1 returns true for supporting edges" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports)
      assert Edge.supports?(edge) == true

      {:ok, edge} = Edge.new(@from_id, @to_id, :contradicts)
      assert Edge.supports?(edge) == false
    end

    test "contradicts?/1 returns true for contradicting edges" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :contradicts)
      assert Edge.contradicts?(edge) == true

      {:ok, edge} = Edge.new(@from_id, @to_id, :supports)
      assert Edge.contradicts?(edge) == false
    end

    test "derives?/1 returns true for derivation edges" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :derives)
      assert Edge.derives?(edge) == true

      {:ok, edge} = Edge.new(@from_id, @to_id, :explains)
      assert Edge.derives?(edge) == false
    end

    test "explains?/1 returns true for explanatory edges" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :explains)
      assert Edge.explains?(edge) == true

      {:ok, edge} = Edge.new(@from_id, @to_id, :observes)
      assert Edge.explains?(edge) == false
    end

    test "observes?/1 returns true for observation edges" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :observes)
      assert Edge.observes?(edge) == true

      {:ok, edge} = Edge.new(@from_id, @to_id, :derives)
      assert Edge.observes?(edge) == false
    end
  end

  describe "valid_relations/0" do
    test "returns all valid relation types" do
      relations = Edge.valid_relations()
      assert :supports in relations
      assert :contradicts in relations
      assert :derives in relations
      assert :explains in relations
      assert :observes in relations
      assert length(relations) == 5
    end
  end

  describe "JSON encoding" do
    test "encodes edge to JSON" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports, weight: 0.8, confidence: 0.9)

      assert {:ok, json} = Jason.encode(edge)
      assert json =~ "supports"
      assert json =~ "0.8"
      assert json =~ "0.9"
    end

    test "roundtrip encoding and decoding" do
      metadata = %{"context" => "test", "priority" => "high"}
      {:ok, edge} = Edge.new(@from_id, @to_id, :derives, weight: 0.7, metadata: metadata)

      assert {:ok, json} = Jason.encode(edge)
      assert {:ok, decoded} = Jason.decode(json)

      assert decoded["from"] == @from_id
      assert decoded["to"] == @to_id
      assert decoded["relation"] == "derives"
      assert decoded["weight"] == 0.7
      assert decoded["metadata"] == metadata
    end
  end

  describe "edge cases" do
    test "handles empty metadata" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports, metadata: %{})
      assert edge.metadata == %{}
    end

    test "handles nested metadata maps" do
      metadata = %{
        nested: %{
          deeply: %{
            nested: "value"
          }
        }
      }

      assert {:ok, edge} = Edge.new(@from_id, @to_id, :supports, metadata: metadata)
      assert edge.metadata == metadata
    end

    test "handles maximum weight and confidence" do
      assert {:ok, edge} = Edge.new(@from_id, @to_id, :supports, weight: 1.0, confidence: 1.0)
      assert edge.weight == 1.0
      assert edge.confidence == 1.0
    end

    test "handles minimum weight and confidence" do
      assert {:ok, edge} = Edge.new(@from_id, @to_id, :supports, weight: 0.0, confidence: 0.0)
      assert edge.weight == 0.0
      assert edge.confidence == 0.0
    end

    test "preserves timestamp precision" do
      timestamp = DateTime.utc_now()
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports, timestamp: timestamp)

      assert DateTime.compare(edge.timestamp, timestamp) == :eq
    end

    test "accepts UUIDs with different formats" do
      # Uppercase UUID
      from_upper = String.upcase(@from_id)
      {:ok, edge} = Edge.new(from_upper, @to_id, :supports)
      assert edge.from == from_upper

      # Lowercase UUID (already tested)
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports)
      assert edge.from == @from_id
    end
  end

  describe "relation semantics" do
    test "supports relation indicates positive evidence" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :supports, weight: 0.9)
      assert edge.relation == :supports
      assert edge.weight > 0.5
    end

    test "contradicts relation indicates negative evidence" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :contradicts, weight: 0.8)
      assert edge.relation == :contradicts
    end

    test "derives relation indicates logical consequence" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :derives, weight: 1.0)
      assert edge.relation == :derives
      assert edge.weight == 1.0
    end

    test "explains relation indicates causal relationship" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :explains, confidence: 0.9)
      assert edge.relation == :explains
      assert edge.confidence == 0.9
    end

    test "observes relation indicates measurement" do
      {:ok, edge} = Edge.new(@from_id, @to_id, :observes, confidence: 0.95)
      assert edge.relation == :observes
      assert edge.confidence == 0.95
    end
  end

  # Helper function to extract error messages from changeset
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
