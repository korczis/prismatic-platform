defmodule EpRun.SimpleTest do
  use ExUnit.Case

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
    test "creates and formats errors correctly" do
      error = Error.invalid(:confidence, :range)
      assert error == {:invalid, :confidence, :range}
      assert Error.format(error) =~ "Invalid field 'confidence'"
    end
  end

  describe "NablaScore.V1" do
    test "validates confidence range" do
      # Valid confidence
      assert {:ok, %NablaScore{confidence: 0.85}} =
        NablaScore.new(%{confidence: 0.85, rubric: "test", justification: "test"})

      # Invalid confidence
      assert {:error, {:invalid, :confidence, :range}} =
        NablaScore.new(%{confidence: 1.5, rubric: "test", justification: "test"})
    end

    test "validates required fields" do
      assert {:error, {:invalid, :rubric, :empty}} =
        NablaScore.new(%{confidence: 0.5, rubric: "", justification: "test"})

      assert {:error, {:invalid, :justification, :empty}} =
        NablaScore.new(%{confidence: 0.5, rubric: "test", justification: ""})
    end
  end

  describe "IRNode.V1 and IREdge.V1" do
    test "creates valid nodes and edges" do
      assert {:ok, %IRNode{id: "n1", kind: :query}} =
        IRNode.new(%{id: "n1", kind: :query, text: "What is X?"})

      assert {:ok, %IREdge{from: "n1", to: "n2", kind: :supports}} =
        IREdge.new(%{from: "n1", to: "n2", kind: :supports})
    end

    test "rejects invalid node kinds" do
      assert {:error, {:invalid, :kind, :unsupported}} =
        IRNode.new(%{id: "n1", kind: :invalid, text: "test"})
    end

    test "rejects self-loops in edges" do
      assert {:error, {:invalid, :edge, :self_loop}} =
        IREdge.new(%{from: "n1", to: "n1", kind: :supports})
    end
  end

  describe "IR.V1" do
    test "creates valid IR with nodes and edges" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, edge1} = IREdge.new(%{from: "n1", to: "n2", kind: :supports})

      assert {:ok, %IR{}} = IR.new([node1, node2], [edge1])
    end

    test "rejects dangling edges" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, edge1} = IREdge.new(%{from: "n1", to: "missing", kind: :supports})

      assert {:error, {:invalid, :edges, :dangling}} = IR.new([node1], [edge1])
    end

    test "detects cycles" do
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, edge1} = IREdge.new(%{from: "n1", to: "n2", kind: :supports})
      {:ok, edge2} = IREdge.new(%{from: "n2", to: "n1", kind: :supports})

      assert {:error, :invariant_violation} = IR.new([node1, node2], [edge1, edge2])
    end
  end

  describe "Claim.V1" do
    test "creates valid claims" do
      assert {:ok, %Claim{id: "c1", confidence: 0.85}} =
        Claim.new(%{id: "c1", statement: "Test statement", confidence: 0.85})
    end

    test "validates confidence range" do
      assert {:error, {:invalid, :confidence, :range}} =
        Claim.new(%{id: "c1", statement: "test", confidence: 1.5})
    end

    test "sorts claims by confidence" do
      {:ok, claim1} = Claim.new(%{id: "c1", statement: "s1", confidence: 0.3})
      {:ok, claim2} = Claim.new(%{id: "c2", statement: "s2", confidence: 0.8})
      {:ok, claim3} = Claim.new(%{id: "c3", statement: "s3", confidence: 0.6})

      sorted = Claim.sort_by_confidence([claim1, claim2, claim3])
      confidences = Enum.map(sorted, & &1.confidence)

      assert confidences == [0.8, 0.6, 0.3]
    end
  end

  describe "EpEvent.V1" do
    test "creates valid events" do
      assert {:ok, %EpEvent{stage: :planned}} =
        EpEvent.new(%{ts_mono: 1000, stage: :planned})
    end

    test "validates timeline monotonicity" do
      {:ok, event1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      {:ok, event2} = EpEvent.new(%{ts_mono: 2000, stage: :executing})
      {:ok, event3} = EpEvent.new(%{ts_mono: 3000, stage: :scored})

      assert EpEvent.timeline_valid?([event1, event2, event3])

      # Non-monotonic should fail
      refute EpEvent.timeline_valid?([event1, event3, event2])
    end
  end

  describe "Metrics.V1" do
    test "creates valid metrics" do
      assert {:ok, %Metrics{time_to_truth_ms: 2500}} =
        Metrics.new(%{time_to_truth_ms: 2500, confidence_drift: 0.15, coverage_pct: 0.92})
    end

    test "validates field ranges" do
      # Negative time should fail
      assert {:error, {:invalid, :time_to_truth_ms, :negative}} =
        Metrics.new(%{time_to_truth_ms: -1, confidence_drift: 0.1, coverage_pct: 0.9})

      # Invalid drift range should fail
      assert {:error, {:invalid, :confidence_drift, :range}} =
        Metrics.new(%{time_to_truth_ms: 1000, confidence_drift: 1.5, coverage_pct: 0.9})
    end

    test "calculates coverage correctly" do
      assert Metrics.calculate_coverage(18, 20) == 0.9
      assert Metrics.calculate_coverage(0, 10) == 0.0
      assert Metrics.calculate_coverage(10, 10) == 1.0
    end
  end

  describe "Artifact.V1" do
    test "creates different artifact types" do
      assert {:ok, %Artifact{kind: :md}} =
        Artifact.markdown("report.md", "# Report")

      assert {:ok, %Artifact{kind: :json}} =
        Artifact.json("data.json", %{key: "value"})

      assert {:ok, %Artifact{kind: :binary}} =
        Artifact.binary("data.bin", <<1, 2, 3>>)
    end

    test "validates content types" do
      # MD with non-binary content should fail
      assert {:error, {:invalid, :content, :type_mismatch}} =
        Artifact.new(%{name: "test.md", kind: :md, content: 123})
    end
  end

  describe "EpRun.V1 integration" do
    test "validates coverage consistency" do
      # Create basic components
      {:ok, node1} = IRNode.new(%{id: "n1", kind: :query, text: "Q1"})
      {:ok, node2} = IRNode.new(%{id: "n2", kind: :evidence, text: "E1"})
      {:ok, ir} = IR.new([node1, node2], [])

      {:ok, score1} = NablaScore.new(%{confidence: 0.8, rubric: "r1", justification: "j1"})
      scores = %{"n1" => score1}  # 1 out of 2 nodes = 0.5 coverage

      {:ok, claim1} = Claim.new(%{id: "c1", statement: "s1", confidence: 0.8})
      claims = %{top: [claim1], all: [claim1]}

      {:ok, event1} = EpEvent.new(%{ts_mono: 1000, stage: :planned})
      timeline = [event1]

      # Metrics with wrong coverage should fail
      {:ok, wrong_metrics} = Metrics.new(%{time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: 0.9})

      assert {:error, {:invalid, :metrics, :coverage_mismatch}} = EpRun.new(%{
        run_id: "test_run",
        ir: ir,
        scores: scores,
        claims: claims,
        timeline: timeline,
        artifacts: [],
        metrics: wrong_metrics
      })

      # Correct coverage should work
      {:ok, correct_metrics} = Metrics.new(%{time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: 0.5})

      assert {:ok, %EpRun{run_id: "test_run"}} = EpRun.new(%{
        run_id: "test_run",
        ir: ir,
        scores: scores,
        claims: claims,
        timeline: timeline,
        artifacts: [],
        metrics: correct_metrics
      })
    end
  end
end
