defmodule EpRun.EpRunTest do
  @moduledoc """
  Comprehensive test suite for EpRun.V1 module.

  Tests cover:
  - Valid EpRun creation
  - Invalid inputs and edge cases
  - add_artifact functionality
  - update_scores functionality
  - current_stage functionality
  - total_duration_ms functionality
  - meets_quality_criteria? functionality
  """
  use ExUnit.Case, async: true
  doctest EpRun.V1

  alias Artifact.V1, as: Artifact
  alias Claim.V1, as: Claim
  alias EpEvent.V1, as: EpEvent
  alias EpRun.V1, as: EpRun
  alias IR.V1, as: IR
  alias IREdge.V1, as: IREdge
  alias IRNode.V1, as: IRNode
  alias Metrics.V1, as: Metrics
  alias NablaScore.V1, as: NablaScore

  # =============================================================================
  # Test Helpers
  # =============================================================================

  defp create_valid_node(id, kind \\ :query, text \\ "Test node") do
    {:ok, node} = IRNode.new(%{id: id, kind: kind, text: text})
    node
  end

  defp create_valid_edge(from_id, to_id, kind \\ :supports) do
    {:ok, edge} = IREdge.new(%{from: from_id, to: to_id, kind: kind})
    edge
  end

  defp create_valid_ir(nodes \\ nil, edges \\ nil) do
    nodes = nodes || [create_valid_node("n1"), create_valid_node("n2", :evidence)]
    edges = edges || [create_valid_edge("n1", "n2")]
    {:ok, ir} = IR.new(nodes, edges)
    ir
  end

  defp create_valid_claim(id, confidence \\ 0.8) do
    {:ok, claim} = Claim.new(%{id: id, statement: "Test statement #{id}", confidence: confidence})
    claim
  end

  defp create_valid_event(ts, stage \\ :planned) do
    {:ok, event} = EpEvent.new(%{ts_mono: ts, stage: stage})
    event
  end

  defp create_valid_artifact(name, kind \\ :md) do
    {:ok, artifact} = Artifact.new(%{name: name, kind: kind, content: "Test content"})
    artifact
  end

  defp create_valid_score(confidence \\ 0.8) do
    {:ok, score} = NablaScore.new(%{
      confidence: confidence,
      rubric: "test_rubric",
      justification: "Test justification for score"
    })
    score
  end

  defp create_valid_metrics do
    {:ok, metrics} = Metrics.new(%{
      time_to_truth_ms: 1000,
      confidence_drift: 0.1,
      coverage_pct: 0.0
    })
    metrics
  end

  defp create_valid_ep_run_attrs do
    ir = create_valid_ir()
    claim1 = create_valid_claim("c1", 0.9)
    claim2 = create_valid_claim("c2", 0.7)
    event1 = create_valid_event(1000, :planned)
    event2 = create_valid_event(2000, :finalized)
    metrics = create_valid_metrics()

    %{
      run_id: "run_001",
      ir: ir,
      scores: %{},
      claims: %{top: [claim1], all: [claim1, claim2]},
      timeline: [event1, event2],
      artifacts: [],
      metrics: metrics
    }
  end

  # =============================================================================
  # new/1 Tests
  # =============================================================================

  describe "new/1" do
    test "creates valid EpRun with all valid fields" do
      attrs = create_valid_ep_run_attrs()
      assert {:ok, %EpRun{run_id: "run_001"}} = EpRun.new(attrs)
    end

    test "rejects empty run_id" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:run_id, "")
      assert {:error, {:invalid, :run_id, :empty}} = EpRun.new(attrs)
    end

    test "rejects missing run_id" do
      attrs = create_valid_ep_run_attrs() |> Map.delete(:run_id)
      assert {:error, {:invalid, :run_id, :missing}} = EpRun.new(attrs)
    end

    test "rejects non-binary run_id" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:run_id, 123)
      assert {:error, {:invalid, :run_id, :not_binary}} = EpRun.new(attrs)
    end

    test "rejects missing ir" do
      attrs = create_valid_ep_run_attrs() |> Map.delete(:ir)
      assert {:error, {:invalid, :ir, :missing}} = EpRun.new(attrs)
    end

    test "rejects invalid ir type" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:ir, "invalid")
      assert {:error, {:invalid, :ir, :invalid_type}} = EpRun.new(attrs)
    end

    test "rejects missing scores" do
      attrs = create_valid_ep_run_attrs() |> Map.delete(:scores)
      assert {:error, {:invalid, :scores, :missing}} = EpRun.new(attrs)
    end

    test "rejects non-map scores" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:scores, "invalid")
      assert {:error, {:invalid, :scores, :not_map}} = EpRun.new(attrs)
    end

    test "rejects scores with invalid type" do
      attrs = create_valid_ep_run_attrs()
             |> Map.put(:scores, %{"n1" => "invalid"})
      assert {:error, {:invalid, :scores, {:invalid_score_type, "n1"}}} = EpRun.new(attrs)
    end

    test "rejects scores with unknown node id" do
      score = create_valid_score()
      attrs = create_valid_ep_run_attrs()
             |> Map.put(:scores, %{"unknown_node" => score})
      assert {:error, {:invalid, :scores, {:unknown_node_id, "unknown_node"}}} = EpRun.new(attrs)
    end

    test "rejects missing claims" do
      attrs = create_valid_ep_run_attrs() |> Map.delete(:claims)
      assert {:error, {:invalid, :claims, :missing}} = EpRun.new(attrs)
    end

    test "rejects non-map claims" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:claims, "invalid")
      assert {:error, {:invalid, :claims, :not_map}} = EpRun.new(attrs)
    end

    test "rejects claims missing keys" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:claims, %{top: []})
      assert {:error, {:invalid, :claims, :missing_keys}} = EpRun.new(attrs)
    end

    test "rejects claims with invalid claim type" do
      attrs = create_valid_ep_run_attrs()
             |> Map.put(:claims, %{top: ["invalid"], all: ["invalid"]})
      assert {:error, {:invalid, :claims, :invalid_claim_type}} = EpRun.new(attrs)
    end

    test "rejects claims with duplicate ids" do
      claim1 = create_valid_claim("c1")
      claim2_dup = create_valid_claim("c1")  # Same id
      attrs = create_valid_ep_run_attrs()
             |> Map.put(:claims, %{top: [], all: [claim1, claim2_dup]})
      assert {:error, {:invalid, :claims, :duplicate_ids}} = EpRun.new(attrs)
    end

    test "rejects claims where top is not subset of all" do
      claim1 = create_valid_claim("c1")
      claim2 = create_valid_claim("c2")
      claim3 = create_valid_claim("c3")
      attrs = create_valid_ep_run_attrs()
             |> Map.put(:claims, %{top: [claim3], all: [claim1, claim2]})
      assert {:error, {:invalid, :claims, :top_not_subset_of_all}} = EpRun.new(attrs)
    end

    test "rejects missing timeline" do
      attrs = create_valid_ep_run_attrs() |> Map.delete(:timeline)
      assert {:error, {:invalid, :timeline, :missing}} = EpRun.new(attrs)
    end

    test "rejects non-list timeline" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:timeline, "invalid")
      assert {:error, {:invalid, :timeline, :not_list}} = EpRun.new(attrs)
    end

    test "rejects timeline with invalid event type" do
      attrs = create_valid_ep_run_attrs()
             |> Map.put(:timeline, ["invalid"])
      assert {:error, {:invalid, :timeline, :invalid_event_type}} = EpRun.new(attrs)
    end

    test "rejects missing artifacts" do
      attrs = create_valid_ep_run_attrs() |> Map.delete(:artifacts)
      assert {:error, {:invalid, :artifacts, :missing}} = EpRun.new(attrs)
    end

    test "rejects non-list artifacts" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:artifacts, "invalid")
      assert {:error, {:invalid, :artifacts, :not_list}} = EpRun.new(attrs)
    end

    test "rejects artifacts with invalid artifact type" do
      attrs = create_valid_ep_run_attrs()
             |> Map.put(:artifacts, ["invalid"])
      assert {:error, {:invalid, :artifacts, :invalid_artifact_type}} = EpRun.new(attrs)
    end

    test "rejects missing metrics" do
      attrs = create_valid_ep_run_attrs() |> Map.delete(:metrics)
      assert {:error, {:invalid, :metrics, :missing}} = EpRun.new(attrs)
    end

    test "rejects invalid metrics type" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:metrics, "invalid")
      assert {:error, {:invalid, :metrics, :invalid_type}} = EpRun.new(attrs)
    end

    test "rejects non-map input" do
      assert {:error, {:invalid, :attrs, :not_map}} = EpRun.new("invalid")
    end

    test "accepts valid scores with node ids matching ir" do
      ir = create_valid_ir()
      score = create_valid_score()
      claim1 = create_valid_claim("c1")
      event1 = create_valid_event(1000)
      event2 = create_valid_event(2000, :finalized)

      # 50% coverage (1 of 2 nodes scored) - coverage_pct uses ratio 0.0-1.0
      {:ok, metrics} = Metrics.new(%{time_to_truth_ms: 1000, confidence_drift: 0.1, coverage_pct: 0.5})

      attrs = %{
        run_id: "run_002",
        ir: ir,
        scores: %{"n1" => score},
        claims: %{top: [claim1], all: [claim1]},
        timeline: [event1, event2],
        artifacts: [],
        metrics: metrics
      }

      assert {:ok, %EpRun{scores: scores}} = EpRun.new(attrs)
      assert Map.has_key?(scores, "n1")
    end
  end

  # =============================================================================
  # create_minimal/4 Tests
  # =============================================================================

  describe "create_minimal/4" do
    test "creates minimal EpRun with derived metrics" do
      ir = create_valid_ir()
      claim1 = create_valid_claim("c1", 0.9)
      claim2 = create_valid_claim("c2", 0.7)
      event1 = create_valid_event(1000, :planned)
      event2 = create_valid_event(2000, :finalized)

      assert {:ok, %EpRun{run_id: "run_minimal"}} =
               EpRun.create_minimal("run_minimal", ir, [claim1, claim2], [event1, event2])
    end

    test "rejects invalid claims (not a list)" do
      ir = create_valid_ir()
      event1 = create_valid_event(1000)
      event2 = create_valid_event(2000, :finalized)

      assert {:error, {:invalid, :claims, :not_list}} =
               EpRun.create_minimal("run_001", ir, "invalid", [event1, event2])
    end

    test "top claims are limited to 3" do
      ir = create_valid_ir()
      claims = for i <- 1..5, do: create_valid_claim("c#{i}", 1.0 - i * 0.1)
      event1 = create_valid_event(1000, :planned)
      event2 = create_valid_event(2000, :finalized)

      assert {:ok, %EpRun{claims: %{top: top}}} =
               EpRun.create_minimal("run_001", ir, claims, [event1, event2])
      assert length(top) == 3
    end

    test "handles empty timeline" do
      ir = create_valid_ir()
      claim1 = create_valid_claim("c1")

      assert {:ok, %EpRun{metrics: %Metrics{}}} =
               EpRun.create_minimal("run_001", ir, [claim1], [])
    end

    test "handles single event timeline" do
      ir = create_valid_ir()
      claim1 = create_valid_claim("c1")
      event1 = create_valid_event(1000)

      assert {:ok, %EpRun{metrics: %Metrics{time_to_truth_ms: 0}}} =
               EpRun.create_minimal("run_001", ir, [claim1], [event1])
    end
  end

  # =============================================================================
  # add_artifact/2 Tests
  # =============================================================================

  describe "add_artifact/2" do
    test "adds artifact to run" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)
      artifact = create_valid_artifact("a1")

      assert {:ok, %EpRun{artifacts: [^artifact]}} = EpRun.add_artifact(run, artifact)
    end

    test "appends artifact to existing artifacts" do
      artifact1 = create_valid_artifact("a1")
      attrs = create_valid_ep_run_attrs() |> Map.put(:artifacts, [artifact1])
      {:ok, run} = EpRun.new(attrs)
      artifact2 = create_valid_artifact("a2")

      assert {:ok, %EpRun{artifacts: artifacts}} = EpRun.add_artifact(run, artifact2)
      assert length(artifacts) == 2
    end

    test "rejects invalid artifact type" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)

      assert {:error, {:invalid, :artifact, :invalid_type}} = EpRun.add_artifact(run, "invalid")
    end
  end

  # =============================================================================
  # update_scores/2 Tests
  # =============================================================================

  describe "update_scores/2" do
    test "updates scores and recalculates metrics" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)
      score = create_valid_score()

      assert {:ok, %EpRun{scores: scores, metrics: %Metrics{coverage_pct: coverage}}} =
               EpRun.update_scores(run, %{"n1" => score})
      assert Map.has_key?(scores, "n1")
      assert coverage == 0.5  # 1 of 2 nodes scored (ratio, not percentage)
    end

    test "rejects non-map scores" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)

      assert {:error, {:invalid, :scores, :not_map}} = EpRun.update_scores(run, "invalid")
    end

    test "rejects scores with unknown node ids" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)
      score = create_valid_score()

      assert {:error, {:invalid, :scores, {:unknown_node_id, "unknown"}}} =
               EpRun.update_scores(run, %{"unknown" => score})
    end
  end

  # =============================================================================
  # current_stage/1 Tests
  # =============================================================================

  describe "current_stage/1" do
    test "returns nil for empty timeline" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:timeline, [])
      # Need metrics with 0 coverage for empty timeline
      {:ok, metrics} = Metrics.new(%{time_to_truth_ms: 0, confidence_drift: 0.0, coverage_pct: 0.0})
      attrs = Map.put(attrs, :metrics, metrics)
      {:ok, run} = EpRun.new(attrs)

      assert nil == EpRun.current_stage(run)
    end

    test "returns last stage from timeline" do
      event1 = create_valid_event(1000, :planned)
      event2 = create_valid_event(2000, :executing)
      event3 = create_valid_event(3000, :finalized)

      attrs = create_valid_ep_run_attrs() |> Map.put(:timeline, [event1, event2, event3])
      {:ok, run} = EpRun.new(attrs)

      assert :finalized == EpRun.current_stage(run)
    end

    test "rejects non-monotonic timeline events" do
      event1 = create_valid_event(3000, :finalized)
      event2 = create_valid_event(1000, :planned)
      event3 = create_valid_event(2000, :executing)

      attrs = create_valid_ep_run_attrs() |> Map.put(:timeline, [event1, event2, event3])
      assert {:error, {:invalid, :timeline, :non_monotonic}} = EpRun.new(attrs)
    end
  end

  # =============================================================================
  # total_duration_ms/1 Tests
  # =============================================================================

  describe "total_duration_ms/1" do
    test "returns 0 for empty timeline" do
      attrs = create_valid_ep_run_attrs() |> Map.put(:timeline, [])
      {:ok, metrics} = Metrics.new(%{time_to_truth_ms: 0, confidence_drift: 0.0, coverage_pct: 0.0})
      attrs = Map.put(attrs, :metrics, metrics)
      {:ok, run} = EpRun.new(attrs)

      assert 0 == EpRun.total_duration_ms(run)
    end

    test "returns 0 for single event timeline" do
      event1 = create_valid_event(1000, :planned)
      attrs = create_valid_ep_run_attrs() |> Map.put(:timeline, [event1])
      {:ok, run} = EpRun.new(attrs)

      assert 0 == EpRun.total_duration_ms(run)
    end

    test "calculates duration between first and last events" do
      event1 = create_valid_event(1000, :planned)
      event2 = create_valid_event(2000, :executing)
      event3 = create_valid_event(5000, :finalized)

      attrs = create_valid_ep_run_attrs() |> Map.put(:timeline, [event1, event2, event3])
      {:ok, run} = EpRun.new(attrs)

      assert 4000 == EpRun.total_duration_ms(run)
    end
  end

  # =============================================================================
  # meets_quality_criteria?/2 Tests
  # =============================================================================

  describe "meets_quality_criteria?/2" do
    test "returns true when all criteria are met" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)

      criteria = %{
        min_nodes: 2,
        min_coverage: 0.0,
        max_drift: 1.0,
        min_claims: 1
      }

      assert EpRun.meets_quality_criteria?(run, criteria)
    end

    test "returns false when node count is below minimum" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)

      criteria = %{min_nodes: 10}

      refute EpRun.meets_quality_criteria?(run, criteria)
    end

    test "returns false when coverage is below minimum" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)

      criteria = %{min_coverage: 90.0}

      refute EpRun.meets_quality_criteria?(run, criteria)
    end

    test "returns false when claims count is below minimum" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)

      criteria = %{min_claims: 10}

      refute EpRun.meets_quality_criteria?(run, criteria)
    end

    test "returns false for non-EpRun struct" do
      refute EpRun.meets_quality_criteria?(%{}, %{})
    end

    test "returns false for non-map criteria" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)

      refute EpRun.meets_quality_criteria?(run, "invalid")
    end

    test "uses default values for missing criteria" do
      attrs = create_valid_ep_run_attrs()
      {:ok, run} = EpRun.new(attrs)

      # Empty criteria should use defaults
      assert EpRun.meets_quality_criteria?(run, %{})
    end
  end
end
