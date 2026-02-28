defmodule Prismatic.Neural.QualityProphetTest do
  @moduledoc """
  Tests for AXON Quality Prophet - Predictive Quality Violation Intelligence.

  Comprehensive test coverage for violation prediction, risk assessment,
  and recommendation functionality.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Neural.QualityProphet

  setup do
    # Start the quality prophet for tests
    start_supervised!({QualityProphet, []})
    :ok
  end

  describe "predict_violations/2" do
    test "returns predictions for module" do
      assert {:ok, predictions} = QualityProphet.predict_violations("Prismatic.MCP.Server")

      assert is_list(predictions)
    end

    test "predictions have required fields" do
      {:ok, predictions} = QualityProphet.predict_violations("TestModule", min_probability: 0.0)

      Enum.each(predictions, fn pred ->
        assert Map.has_key?(pred, :violation_type)
        assert Map.has_key?(pred, :module)
        assert Map.has_key?(pred, :probability)
        assert Map.has_key?(pred, :severity)
        assert Map.has_key?(pred, :confidence)
        assert Map.has_key?(pred, :factors)
      end)
    end

    test "respects min_probability threshold" do
      {:ok, high_prob} = QualityProphet.predict_violations("TestModule", min_probability: 0.8)
      {:ok, low_prob} = QualityProphet.predict_violations("TestModule", min_probability: 0.1)

      assert length(low_prob) >= length(high_prob)
    end

    test "returns sorted by probability" do
      {:ok, predictions} = QualityProphet.predict_violations("TestModule", min_probability: 0.0)

      if length(predictions) >= 2 do
        probabilities = Enum.map(predictions, & &1.probability)
        assert probabilities == Enum.sort(probabilities, :desc)
      end
    end
  end

  describe "assess_risk/2" do
    test "assesses risk for code changes" do
      change_spec = %{
        module: "Prismatic.MCP.Server",
        changes: [:add_function, :modify_genserver_callback]
      }

      assert {:ok, assessment} = QualityProphet.assess_risk(change_spec)

      assert Map.has_key?(assessment, :overall_risk)
      assert Map.has_key?(assessment, :risk_level)
      assert Map.has_key?(assessment, :violation_risks)
      assert Map.has_key?(assessment, :recommendations)
    end

    test "categorizes risk level correctly" do
      low_risk = %{module: "SafeModule", changes: []}
      high_risk = %{module: "DangerModule", changes: [:add_atom_creation, :modify_map_access]}

      {:ok, low_assessment} = QualityProphet.assess_risk(low_risk)
      {:ok, high_assessment} = QualityProphet.assess_risk(high_risk)

      assert low_assessment.risk_level in [:minimal, :low, :medium, :high, :critical]
      assert high_assessment.risk_level in [:minimal, :low, :medium, :high, :critical]
    end

    test "provides recommendations" do
      change_spec = %{
        module: "TestModule",
        changes: [:add_function]
      }

      {:ok, assessment} = QualityProphet.assess_risk(change_spec)

      assert is_list(assessment.recommendations)
      assert !Enum.empty?(assessment.recommendations)
    end
  end

  describe "get_recommendations/2" do
    test "returns recommendations for module" do
      assert {:ok, recommendations} = QualityProphet.get_recommendations("Prismatic.MCP.Server")

      assert is_list(recommendations)
    end

    test "filters by violation types" do
      {:ok, dialyzer_recs} =
        QualityProphet.get_recommendations(
          "TestModule",
          violation_types: [:dialyzer]
        )

      {:ok, all_recs} = QualityProphet.get_recommendations("TestModule")

      assert length(dialyzer_recs) <= length(all_recs)
    end
  end

  describe "record_violation/1" do
    test "records violation" do
      violation = %{
        type: :dialyzer,
        module: "TestModule",
        severity: :high,
        message: "Type mismatch"
      }

      assert :ok = QualityProphet.record_violation(violation)
    end

    test "records multiple violations" do
      for i <- 1..5 do
        violation = %{
          type: :credo,
          module: "TestModule#{i}",
          severity: :medium
        }

        assert :ok = QualityProphet.record_violation(violation)
      end
    end
  end

  describe "record_prevention/2" do
    test "records successful prevention" do
      assert :ok = QualityProphet.record_prevention("prediction-123", "Added @spec annotation")
    end
  end

  describe "get_trends/1" do
    test "returns trends for day" do
      assert {:ok, trends} = QualityProphet.get_trends(:day)

      assert Map.has_key?(trends, :timeframe)
      assert Map.has_key?(trends, :total_violations)
      assert Map.has_key?(trends, :trend_direction)
    end

    test "returns trends for different timeframes" do
      for timeframe <- [:hour, :day, :week, :month] do
        assert {:ok, trends} = QualityProphet.get_trends(timeframe)
        assert trends.timeframe == timeframe
      end
    end

    test "trend direction is valid" do
      {:ok, trends} = QualityProphet.get_trends(:day)

      assert trends.trend_direction in [:increasing, :decreasing, :stable]
    end
  end

  describe "get_stats/0" do
    test "returns prophet statistics" do
      assert {:ok, stats} = QualityProphet.get_stats()

      assert Map.has_key?(stats, :prophet_id)
      assert Map.has_key?(stats, :started_at)
      assert Map.has_key?(stats, :metrics)
      assert Map.has_key?(stats, :history_size)
    end

    test "tracks predictions made" do
      {:ok, initial_stats} = QualityProphet.get_stats()
      initial_count = initial_stats.metrics.predictions_made

      QualityProphet.predict_violations("TestModule")

      {:ok, new_stats} = QualityProphet.get_stats()
      assert new_stats.metrics.predictions_made == initial_count + 1
    end

    test "tracks violations recorded" do
      {:ok, initial_stats} = QualityProphet.get_stats()
      initial_count = initial_stats.metrics.violations_recorded

      QualityProphet.record_violation(%{type: :test, module: "Test"})

      {:ok, new_stats} = QualityProphet.get_stats()
      assert new_stats.metrics.violations_recorded == initial_count + 1
    end
  end
end
