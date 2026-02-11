defmodule AppAiTransparency.MetricsTest do
  use ExUnit.Case, async: true

  alias AppAiTransparency.Metrics

  setup do
    AppAiTransparency.DataProvenance.init()
    AppAiTransparency.DecisionAudit.init()
    :ok
  end

  defp unique_id(prefix \\ "metric") do
    "#{prefix}_#{System.unique_integer([:positive])}"
  end

  describe "metric_types/0" do
    test "returns all supported metric types" do
      types = Metrics.metric_types()
      assert :data_coverage in types
      assert :decision_explainability in types
      assert :audit_completeness in types
      assert :reporting_frequency in types
      assert :provenance_depth in types
      assert length(types) == 5
    end
  end

  describe "define/1" do
    test "defines a valid metric" do
      assert {:ok, metric} = Metrics.define(%{name: :data_coverage})
      assert metric.name == :data_coverage
      assert is_float(metric.threshold)
      assert metric.weight == 1.0
      assert %DateTime{} = metric.defined_at
    end

    test "defines metric with custom threshold" do
      assert {:ok, metric} = Metrics.define(%{name: :data_coverage, threshold: 0.9})
      assert metric.threshold == 0.9
    end

    test "defines metric with custom weight" do
      assert {:ok, metric} = Metrics.define(%{name: :data_coverage, weight: 2.0})
      assert metric.weight == 2.0
    end

    test "defines metric with description" do
      assert {:ok, metric} =
               Metrics.define(%{name: :audit_completeness, description: "Custom desc"})

      assert metric.description == "Custom desc"
    end

    test "rejects missing name" do
      assert {:error, :missing_name} = Metrics.define(%{})
    end

    test "rejects non-atom name" do
      assert {:error, :invalid_name} = Metrics.define(%{name: "string_name"})
    end

    test "rejects unknown metric type" do
      assert {:error, :unknown_metric_type} = Metrics.define(%{name: :nonexistent})
    end

    test "rejects invalid threshold" do
      assert {:error, :invalid_threshold} =
               Metrics.define(%{name: :data_coverage, threshold: 1.5})
    end

    test "rejects negative threshold" do
      assert {:error, :invalid_threshold} =
               Metrics.define(%{name: :data_coverage, threshold: -0.1})
    end

    test "rejects invalid weight" do
      assert {:error, :invalid_weight} = Metrics.define(%{name: :data_coverage, weight: -1.0})
    end
  end

  describe "compute/1" do
    test "computes metrics for entity with provenance" do
      eid = unique_id()

      {:ok, _} =
        AppAiTransparency.DataProvenance.track(%{
          entity_id: eid,
          source: :sensor,
          transformations: [%{type: :normalize}],
          metadata: %{version: "1"}
        })

      assert {:ok, result} = Metrics.compute(%{entity_id: eid})
      assert result.entity_id == eid
      assert is_map(result.metrics)
      assert is_float(result.overall_score)
      assert Map.has_key?(result.metrics, :data_coverage)
      assert result.metrics.data_coverage > 0.0
      assert %DateTime{} = result.computed_at
    end

    test "computes low metrics for unknown entity" do
      eid = unique_id("nonexistent")
      assert {:ok, result} = Metrics.compute(%{entity_id: eid})
      assert result.metrics.data_coverage == 0.0
      assert result.metrics.decision_explainability == 0.0
    end

    test "computes only requested metric types" do
      eid = unique_id()
      assert {:ok, result} = Metrics.compute(%{entity_id: eid, metric_types: [:data_coverage]})
      assert Map.has_key?(result.metrics, :data_coverage)
      assert map_size(result.metrics) == 1
    end

    test "includes threshold check results" do
      eid = unique_id()
      assert {:ok, result} = Metrics.compute(%{entity_id: eid})
      assert is_map(result.thresholds_met)
      assert is_boolean(result.all_thresholds_met)
    end

    test "rejects non-map input" do
      assert {:error, :invalid_spec} = Metrics.compute("invalid")
    end
  end

  describe "compute_single/2" do
    test "data_coverage returns 0 for missing entity" do
      assert 0.0 == Metrics.compute_single(:data_coverage, unique_id("missing"))
    end

    test "data_coverage returns positive for tracked entity" do
      eid = unique_id()

      {:ok, _} =
        AppAiTransparency.DataProvenance.track(%{
          entity_id: eid,
          source: :db,
          transformations: [%{type: :clean}],
          metadata: %{k: "v"}
        })

      score = Metrics.compute_single(:data_coverage, eid)
      assert score == 1.0
    end

    test "decision_explainability returns 0 for no decisions" do
      assert 0.0 == Metrics.compute_single(:decision_explainability, unique_id("no_decisions"))
    end

    test "decision_explainability returns 1 for fully explained decisions" do
      unique_sys = unique_id("explainable")

      {:ok, _} =
        AppAiTransparency.DecisionAudit.log(%{
          decision_id: unique_id("dec"),
          system_id: unique_sys,
          action: :approve,
          reasoning: "Detailed explanation",
          inputs: %{},
          outputs: %{},
          confidence: 0.9
        })

      score = Metrics.compute_single(:decision_explainability, unique_sys)
      assert score == 1.0
    end

    test "audit_completeness returns 1 for complete audits" do
      unique_sys = unique_id("complete")

      {:ok, _} =
        AppAiTransparency.DecisionAudit.log(%{
          decision_id: unique_id("dec"),
          system_id: unique_sys,
          action: :approve,
          reasoning: "Full reasoning",
          inputs: %{data: true},
          outputs: %{result: true},
          confidence: 0.95
        })

      score = Metrics.compute_single(:audit_completeness, unique_sys)
      assert score == 1.0
    end

    test "provenance_depth returns 0 for missing entity" do
      assert 0.0 == Metrics.compute_single(:provenance_depth, unique_id("missing"))
    end

    test "unknown metric type returns 0" do
      assert 0.0 == Metrics.compute_single(:unknown_metric, "any")
    end
  end

  describe "aggregate/2" do
    test "averages values by default" do
      assert {:ok, result} = Metrics.aggregate([0.8, 0.6, 1.0])
      assert_in_delta result, 0.8, 0.001
    end

    test "computes minimum" do
      assert {:ok, 0.3} = Metrics.aggregate([0.8, 0.3, 1.0], strategy: :min)
    end

    test "computes maximum" do
      assert {:ok, 1.0} = Metrics.aggregate([0.8, 0.3, 1.0], strategy: :max)
    end

    test "computes weighted average" do
      assert {:ok, result} =
               Metrics.aggregate([0.8, 0.4], strategy: :weighted, weights: [0.7, 0.3])

      assert_in_delta result, 0.68, 0.001
    end

    test "handles empty list" do
      assert {:ok, result} = Metrics.aggregate([])
      assert result == 0.0
    end

    test "rejects non-list input" do
      assert {:error, :invalid_values} = Metrics.aggregate("bad")
    end
  end

  describe "threshold/1" do
    test "returns threshold for known metric" do
      assert {:ok, threshold} = Metrics.threshold(:data_coverage)
      assert is_float(threshold)
      assert threshold > 0.0
    end

    test "returns error for unknown metric" do
      assert {:error, :unknown_metric} = Metrics.threshold(:nonexistent)
    end

    test "returns threshold for all metric types" do
      for type <- Metrics.metric_types() do
        assert {:ok, _} = Metrics.threshold(type)
      end
    end
  end
end
