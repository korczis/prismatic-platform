defmodule Prismatic.Mycelium.EpistemicGraph.NodeTest do
  use ExUnit.Case, async: true
  # Note: doctest disabled - Node module has illustrative examples
  # with struct patterns that aren't meant to be executed
  # doctest Prismatic.Mycelium.EpistemicGraph.Node

  alias Prismatic.Mycelium.EpistemicGraph.Node

  describe "new/3" do
    test "creates a valid belief node with minimal attributes" do
      content = %{claim: "System is healthy"}

      assert {:ok, node} = Node.new(:belief, content)
      assert node.type == :belief
      assert node.content == content
      assert node.confidence == 0.5
      assert node.entropy == 0.5
      assert node.revision == 1
      assert %DateTime{} = node.timestamp
      assert node.provenance == []
      assert node.metadata == %{}
    end

    test "creates a valid observation node with full attributes" do
      content = %{sensor: "temp_1", value: 23.5, unit: "celsius"}

      opts = [
        confidence: 0.95,
        entropy: 0.1,
        source: :agent,
        context: "case-123",
        metadata: %{location: "server_room"}
      ]

      assert {:ok, node} = Node.new(:observation, content, opts)
      assert node.type == :observation
      assert node.content == content
      assert node.confidence == 0.95
      assert node.entropy == 0.1
      assert node.source == :agent
      assert node.context == "case-123"
      assert node.metadata == %{location: "server_room"}
    end

    test "creates a valid action node" do
      content = %{action: "restart_service", target: "web_server"}

      assert {:ok, node} = Node.new(:action, content, confidence: 0.8)
      assert node.type == :action
      assert node.content == content
      assert node.confidence == 0.8
    end

    test "creates a valid hypothesis node" do
      content = %{hypothesis: "Network latency causes timeouts"}

      assert {:ok, node} = Node.new(:hypothesis, content, entropy: 0.7)
      assert node.type == :hypothesis
      assert node.entropy == 0.7
    end

    test "creates a valid generalization node" do
      content = %{pattern: "Peak load occurs at 9am daily"}

      assert {:ok, node} = Node.new(:generalization, content)
      assert node.type == :generalization
    end

    test "rejects invalid node type" do
      assert {:error, changeset} = Node.new(:invalid_type, %{})
      assert %{type: ["is invalid"]} = errors_on(changeset)
    end

    test "rejects confidence out of bounds" do
      assert {:error, changeset} = Node.new(:belief, %{}, confidence: 1.5)
      assert %{confidence: [_msg]} = errors_on(changeset)

      assert {:error, changeset} = Node.new(:belief, %{}, confidence: -0.1)
      assert %{confidence: [_msg]} = errors_on(changeset)
    end

    test "rejects entropy out of bounds" do
      assert {:error, changeset} = Node.new(:belief, %{}, entropy: 1.5)
      assert %{entropy: [_msg]} = errors_on(changeset)

      assert {:error, changeset} = Node.new(:belief, %{}, entropy: -0.1)
      assert %{entropy: [_msg]} = errors_on(changeset)
    end

    test "rejects nil content" do
      assert {:error, changeset} = Node.new(:belief, nil)
      errors = errors_on(changeset)
      assert "cannot be nil" in errors.content
    end

    test "rejects non-map content" do
      assert {:error, changeset} = Node.new(:belief, "string content")
      errors = errors_on(changeset)
      # Either Ecto's generic "is invalid" or our custom "must be a map"
      assert "is invalid" in errors.content or "must be a map" in errors.content
    end

    test "accepts valid provenance entries" do
      provenance = [
        %{source: :sensor_a, weight: 0.8, description: "Primary sensor"},
        %{source: :sensor_b, weight: 0.6, description: "Backup sensor"}
      ]

      assert {:ok, node} = Node.new(:observation, %{}, provenance: provenance)
      assert length(node.provenance) == 2
    end

    test "rejects invalid provenance entries" do
      # Missing description
      provenance = [%{source: :sensor, weight: 0.8}]
      assert {:error, changeset} = Node.new(:observation, %{}, provenance: provenance)
      assert %{provenance: [_msg]} = errors_on(changeset)

      # Invalid weight
      provenance = [%{source: :sensor, weight: 1.5, description: "test"}]
      assert {:error, changeset} = Node.new(:observation, %{}, provenance: provenance)
      assert %{provenance: [_msg]} = errors_on(changeset)

      # Non-atom source
      provenance = [%{source: "string", weight: 0.8, description: "test"}]
      assert {:error, changeset} = Node.new(:observation, %{}, provenance: provenance)
      assert %{provenance: [_msg]} = errors_on(changeset)
    end
  end

  describe "update_confidence/2" do
    test "updates confidence and increments revision" do
      {:ok, node} = Node.new(:belief, %{}, confidence: 0.5)
      assert node.revision == 1

      assert {:ok, updated} = Node.update_confidence(node, 0.9)
      assert updated.confidence == 0.9
      assert updated.revision == 2
    end

    test "rejects out of bounds confidence" do
      {:ok, node} = Node.new(:belief, %{})

      assert {:error, changeset} = Node.update_confidence(node, 1.5)
      assert %{confidence: [_msg]} = errors_on(changeset)

      assert {:error, changeset} = Node.update_confidence(node, -0.1)
      assert %{confidence: [_msg]} = errors_on(changeset)
    end

    test "preserves other fields" do
      {:ok, node} =
        Node.new(:belief, %{claim: "test"},
          entropy: 0.3,
          source: :agent,
          metadata: %{key: "value"}
        )

      assert {:ok, updated} = Node.update_confidence(node, 0.85)
      assert updated.confidence == 0.85
      assert updated.entropy == 0.3
      assert updated.source == :agent
      assert updated.metadata == %{key: "value"}
      assert updated.content == %{claim: "test"}
    end
  end

  describe "update_entropy/2" do
    test "updates entropy and increments revision" do
      {:ok, node} = Node.new(:belief, %{}, entropy: 0.5)
      assert node.revision == 1

      assert {:ok, updated} = Node.update_entropy(node, 0.2)
      assert updated.entropy == 0.2
      assert updated.revision == 2
    end

    test "rejects out of bounds entropy" do
      {:ok, node} = Node.new(:belief, %{})

      assert {:error, changeset} = Node.update_entropy(node, 1.5)
      assert %{entropy: [_msg]} = errors_on(changeset)

      assert {:error, changeset} = Node.update_entropy(node, -0.1)
      assert %{entropy: [_msg]} = errors_on(changeset)
    end
  end

  describe "add_provenance/4" do
    test "adds provenance entry and increments revision" do
      {:ok, node} = Node.new(:observation, %{})
      assert node.provenance == []
      assert node.revision == 1

      assert {:ok, updated} = Node.add_provenance(node, :sensor_a, 0.8, "Primary sensor")
      assert length(updated.provenance) == 1
      assert updated.revision == 2

      [entry] = updated.provenance
      assert entry.source == :sensor_a
      assert entry.weight == 0.8
      assert entry.description == "Primary sensor"
    end

    test "appends to existing provenance" do
      {:ok, node} =
        Node.new(:observation, %{},
          provenance: [%{source: :sensor_a, weight: 0.8, description: "First"}]
        )

      assert {:ok, updated} = Node.add_provenance(node, :sensor_b, 0.6, "Second")
      assert length(updated.provenance) == 2
      assert updated.revision == 2
    end

    test "rejects invalid provenance entry" do
      {:ok, node} = Node.new(:observation, %{})

      # Invalid weight
      assert {:error, _changeset} = Node.add_provenance(node, :sensor, 1.5, "Test")

      # Non-atom source would fail at function guard level
      assert_raise FunctionClauseError, fn ->
        Node.add_provenance(node, "string", 0.8, "Test")
      end

      # Non-binary description would fail at function guard level
      assert_raise FunctionClauseError, fn ->
        Node.add_provenance(node, :sensor, 0.8, :atom_desc)
      end
    end
  end

  describe "valid_types/0" do
    test "returns all valid node types" do
      types = Node.valid_types()
      assert :belief in types
      assert :observation in types
      assert :action in types
      assert :hypothesis in types
      assert :generalization in types
      assert length(types) == 5
    end
  end

  describe "JSON encoding" do
    test "encodes node to JSON" do
      {:ok, node} = Node.new(:belief, %{claim: "test"}, confidence: 0.9)

      assert {:ok, json} = Jason.encode(node)
      assert json =~ "belief"
      assert json =~ "0.9"
      assert json =~ "test"
    end

    test "roundtrip encoding and decoding" do
      {:ok, node} =
        Node.new(:observation, %{value: 42}, confidence: 0.95, entropy: 0.1, source: :agent)

      assert {:ok, json} = Jason.encode(node)
      assert {:ok, decoded} = Jason.decode(json)

      assert decoded["type"] == "observation"
      assert decoded["confidence"] == 0.95
      assert decoded["entropy"] == 0.1
      assert decoded["source"] == "agent"
    end
  end

  describe "edge cases" do
    test "handles empty metadata" do
      {:ok, node} = Node.new(:belief, %{}, metadata: %{})
      assert node.metadata == %{}
    end

    test "handles nested content maps" do
      content = %{
        nested: %{
          deeply: %{
            nested: "value"
          }
        }
      }

      assert {:ok, node} = Node.new(:belief, content)
      assert node.content == content
    end

    test "handles maximum confidence and entropy" do
      assert {:ok, node} = Node.new(:belief, %{}, confidence: 1.0, entropy: 1.0)
      assert node.confidence == 1.0
      assert node.entropy == 1.0
    end

    test "handles minimum confidence and entropy" do
      assert {:ok, node} = Node.new(:belief, %{}, confidence: 0.0, entropy: 0.0)
      assert node.confidence == 0.0
      assert node.entropy == 0.0
    end

    test "preserves timestamp precision" do
      timestamp = DateTime.truncate(DateTime.utc_now(), :second)
      {:ok, node} = Node.new(:belief, %{}, timestamp: timestamp)

      assert DateTime.compare(node.timestamp, timestamp) == :eq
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
