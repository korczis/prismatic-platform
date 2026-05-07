defmodule EpRun.SafetyContractsTest do
  use ExUnit.Case
  doctest EpRun.Error
  doctest EpRun.Guards
  doctest NablaScore.V1
  doctest IRNode.V1
  doctest IREdge.V1
  doctest IR.V1
  doctest Claim.V1
  doctest Artifact.V1
  doctest EpEvent.V1
  doctest Metrics.V1
  doctest EpRun.V1

  alias Artifact.V1, as: Artifact
  alias Claim.V1, as: Claim
  alias EpEvent.V1, as: EpEvent
  alias EpRun.Error
  alias EpRun.V1, as: EpRun
  alias IR.V1, as: IR
  alias IREdge.V1, as: IREdge
  alias IRNode.V1, as: IRNode
  alias Metrics.V1, as: Metrics
  alias NablaScore.V1, as: NablaScore

  describe "Error taxonomy" do
    test "creates field validation errors" do
      error = Error.invalid(:confidence, :range)
      assert error == {:invalid, :confidence, :range}
    end

    test "creates upstream errors" do
      error = Error.upstream(MyModule, {:error, :not_found})
      assert error == {:upstream, MyModule, {:error, :not_found}}
    end

    test "formats errors correctly" do
      assert Error.format({:invalid, :confidence, :range}) =~ "Invalid field 'confidence'"
      assert Error.format(:timeout) == "Operation timed out"
      assert Error.format(:unavailable) == "Service unavailable"
      assert Error.format(:invariant_violation) == "Invariant violation detected"
      # Module names are prefixed with Elixir. when inspected
      assert Error.format({:upstream, MyModule, :reason}) =~ "Upstream error from"
      assert Error.format({:upstream, MyModule, :reason}) =~ "MyModule"
    end
  end

  describe "NablaScore.V1 invariants" do
    test "rejects confidence outside range" do
      assert {:error, {:invalid, :confidence, :range}} =
               NablaScore.new(%{confidence: 1.5, rubric: "test", justification: "test"})

      assert {:error, {:invalid, :confidence, :range}} =
               NablaScore.new(%{confidence: -0.1, rubric: "test", justification: "test"})
    end

    test "rejects empty rubric" do
      assert {:error, {:invalid, :rubric, :empty}} =
               NablaScore.new(%{confidence: 0.5, rubric: "", justification: "test"})
    end

    test "rejects empty justification" do
      assert {:error, {:invalid, :justification, :empty}} =
               NablaScore.new(%{confidence: 0.5, rubric: "test", justification: ""})
    end

    test "accepts valid score" do
      assert {:ok, %NablaScore{confidence: 0.85}} =
               NablaScore.new(%{
                 confidence: 0.85,
                 rubric: "evidence_strength",
                 justification: "Strong evidence"
               })
    end
  end

  describe "IREdge.V1 invariants" do
    test "rejects dangling edge endpoints" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, edge1} = IREdge.new(%{from: "n1", to: "n_missing", kind: :supports})

      assert {:error, {:invalid, :edges, :dangling}} = IR.new([node1], [edge1])
    end

    test "rejects self-loops" do
      assert {:error, {:invalid, :edge, :self_loop}} =
               IREdge.new(%{from: "node_001", to: "node_001", kind: :supports})
    end

    test "accepts valid edge" do
      assert {:ok, %IREdge{from: "n1", to: "n2", kind: :supports}} =
               IREdge.new(%{from: "n1", to: "n2", kind: :supports})
    end
  end

  describe "IR.V1 cycle detection" do
    test "rejects cyclic graph" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, node3} = IRNode.new(%{id: "n3", kind: :synthesis, text: "S1"})

      # Create cycle: n1 -> n2 -> n3 -> n1
      {:ok, edge1} = IREdge.new(%{from: "n1", to: "n2", kind: :supports})
      {:ok, edge2} = IREdge.new(%{from: "n2", to: "n3", kind: :supports})
      {:ok, edge3} = IREdge.new(%{from: "n3", to: "n1", kind: :supports})

      assert {:error, :invariant_violation} = IR.new([node1, node2, node3], [edge1, edge2, edge3])
    end

    test "accepts acyclic graph" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, node3} = IRNode.new(%{id: "n3", kind: :synthesis, text: "S1"})

      # Create DAG: n1 -> n2 -> n3
      {:ok, edge1} = IREdge.new(%{from: "n1", to: "n2", kind: :supports})
      {:ok, edge2} = IREdge.new(%{from: "n2", to: "n3", kind: :supports})

      assert {:ok, %IR{}} = IR.new([node1, node2, node3], [edge1, edge2])
    end
  end

  describe "Claim.V1 invariants" do
    test "rejects confidence outside range" do
      assert {:error, {:invalid, :confidence, :range}} =
               Claim.new(%{id: "c1", statement: "test", confidence: 1.5})
    end

    test "validates unique claim IDs" do
      {:ok, claim1} = Claim.new(%{id: "c1", statement: "s1", confidence: 0.5})
      {:ok, claim2} = Claim.new(%{id: "c1", statement: "s2", confidence: 0.6})

      refute Claim.unique_ids?([claim1, claim2])
    end

    test "accepts valid claim" do
      assert {:ok, %Claim{id: "c1", confidence: 0.85}} =
               Claim.new(%{
                 id: "c1",
                 statement: "Paris is the capital of France",
                 confidence: 0.85,
                 sources: ["source1"]
               })
    end
  end

  describe "EpEvent.V1 timeline validation" do
    test "rejects regressive timeline" do
      {:ok, event1} = EpEvent.new(%{ts_mono: 2000, stage: :planned})
      {:ok, event2} = EpEvent.new(%{ts_mono: 1000, stage: :executing})

      refute EpEvent.timeline_valid?([event1, event2])
    end

    test "accepts monotonic timeline" do
      {:ok, event1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, event2} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, event3} = EpEvent.new(%{ts_mono: 3000, stage: :scored})

      assert EpEvent.timeline_valid?([event1, event2, event3])
    end
  end

  describe "Metrics.V1 validation" do
    test "rejects negative time_to_truth_ms" do
      assert {:error, {:invalid, :time_to_truth_ms, :negative}} =
               Metrics.new(%{time_to_truth_ms: -1, confidence_drift: 0.1, coverage_pct: 0.9})
    end

    test "rejects confidence_drift outside range" do
      assert {:error, {:invalid, :confidence_drift, :range}} =
               Metrics.new(%{time_to_truth_ms: 1000, confidence_drift: 1.5, coverage_pct: 0.9})
    end

    test "rejects coverage_pct outside range" do
      assert {:error, {:invalid, :coverage_pct, :range}} =
               Metrics.new(%{time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: 1.5})
    end

    test "accepts valid metrics" do
      assert {:ok, %Metrics{time_to_truth_ms: 2500}} =
               Metrics.new(%{
                 time_to_truth_ms: 2500,
                 confidence_drift: 0.15,
                 coverage_pct: 0.92
               })
    end
  end

  describe "Artifact.V1 content validation" do
    test "rejects md artifact with non-binary content" do
      assert {:error, {:invalid, :content, :type_mismatch}} =
               Artifact.new(%{name: "test.md", kind: :md, content: 123})
    end

    test "rejects json artifact with non-serializable content" do
      # Create a struct that can't be JSON-serialized
      non_serializable = %{pid: self()}

      assert {:error, {:invalid, :content, :not_json_serializable}} =
               Artifact.new(%{name: "test.json", kind: :json, content: non_serializable})
    end

    test "accepts valid artifacts" do
      assert {:ok, %Artifact{kind: :md}} =
               Artifact.markdown("report.md", "# Report\n\nContent")

      assert {:ok, %Artifact{kind: :json}} =
               Artifact.json("data.json", %{key: "value"})

      assert {:ok, %Artifact{kind: :binary}} =
               Artifact.binary("data.bin", <<1, 2, 3, 4>>)
    end
  end

  describe "Serde round-trip tests" do
    test "IR round-trip stability" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "What is X?"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "Evidence Y"})
      {:ok, edge1} = IREdge.new(%{from: "n1", to: "n2", kind: :supports})
      {:ok, ir} = IR.new([node1, node2], [edge1])

      # Convert to JSON and back
      json_data = %{
        nodes: Enum.map(ir.nodes, &Map.from_struct/1),
        edges: Enum.map(ir.edges, &Map.from_struct/1)
      }

      json_string = Jason.encode!(json_data)
      decoded_data = Jason.decode!(json_string, keys: :atoms)

      # Reconstruct IR - convert kind to atom if it's a string
      nodes = Enum.map(decoded_data.nodes, fn node_data ->
        node_data = if is_binary(node_data[:kind]) do
          %{node_data | kind: String.to_existing_atom(node_data[:kind])}
        else
          node_data
        end
        IRNode.new(node_data)
      end)

      edges = Enum.map(decoded_data.edges, fn edge_data ->
        edge_data = if is_binary(edge_data[:kind]) do
          %{edge_data | kind: String.to_existing_atom(edge_data[:kind])}
        else
          edge_data
        end
        IREdge.new(edge_data)
      end)

      assert Enum.all?(nodes, &match?({:ok, _}, &1))
      assert Enum.all?(edges, &match?({:ok, _}, &1))

      reconstructed_nodes = Enum.map(nodes, fn {:ok, node} -> node end)
      reconstructed_edges = Enum.map(edges, fn {:ok, edge} -> edge end)

      {:ok, reconstructed_ir} = IR.new(reconstructed_nodes, reconstructed_edges)

      # Verify stability
      assert length(reconstructed_ir.nodes) == length(ir.nodes)
      assert length(reconstructed_ir.edges) == length(ir.edges)
    end

    test "Claim round-trip stability" do
      {:ok, claim} = Claim.new(%{
        id: "claim_001",
        statement: "Test statement",
        confidence: 0.85,
        sources: ["source1", "source2"]
      })

      # Convert to map and back
      claim_map = Map.from_struct(claim)
      {:ok, reconstructed_claim} = Claim.new(claim_map)

      assert reconstructed_claim.id == claim.id
      assert reconstructed_claim.statement == claim.statement
      assert reconstructed_claim.confidence == claim.confidence
      assert reconstructed_claim.sources == claim.sources
    end
  end

  describe "EpRun.V1 integration" do
    test "creates valid EpRun with all components" do
      # Create components
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, ir} = IR.new([node1, node2], [])

      {:ok, score1} = NablaScore.new(%{confidence: 0.8, rubric: "r1", justification: "j1"})
      scores = %{"n1" => score1}

      {:ok, claim1} = Claim.new(%{id: "c1", statement: "s1", confidence: 0.8})
      claims = %{top: [claim1], all: [claim1]}

      {:ok, event1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, event2} = EpEvent.new(%{ts_mono: 2000, stage: :finalized})
      timeline = [event1, event2]

      {:ok, artifact1} = Artifact.markdown("report.md", "# Report")
      artifacts = [artifact1]

      {:ok, metrics} = Metrics.new(%{
        time_to_truth_ms: 1000,
        confidence_drift: 0.1,
        coverage_pct: 0.5
      })

      # Create EpRun
      assert {:ok, %EpRun{run_id: "run_001"}} = EpRun.new(%{
        run_id: "run_001",
        ir: ir,
        scores: scores,
        claims: claims,
        timeline: timeline,
        artifacts: artifacts,
        metrics: metrics
      })
    end

    test "validates coverage_pct matches actual coverage" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, ir} = IR.new([node1, node2], [])

      {:ok, score1} = NablaScore.new(%{confidence: 0.8, rubric: "r1", justification: "j1"})
      scores = %{"n1" => score1}  # 1 out of 2 nodes scored = 0.5 coverage

      {:ok, claim1} = Claim.new(%{id: "c1", statement: "s1", confidence: 0.8})
      claims = %{top: [claim1], all: [claim1]}

      {:ok, event1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      timeline = [event1]

      # Wrong coverage_pct (should be 0.5, not 0.9)
      {:ok, wrong_metrics} = Metrics.new(%{
        time_to_truth_ms: 1000,
        confidence_drift: 0.1,
        coverage_pct: 0.9
      })

      assert {:error, {:invalid, :metrics, :coverage_mismatch}} = EpRun.new(%{
        run_id: "run_001",
        ir: ir,
        scores: scores,
        claims: claims,
        timeline: timeline,
        artifacts: [],
        metrics: wrong_metrics
      })
    end
  end
end
