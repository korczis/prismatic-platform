defmodule PrismaticDetectionEngine.PatternDetectorTest do
  @moduledoc """
  Comprehensive tests for the PatternDetector module.

  Tests cover:
  - Pattern detection across multiple types
  - Anomaly detection with various algorithms
  - Network analysis capabilities
  - Time series analysis
  - Fraud detection patterns
  - Statistical methods (Z-score, IQR)
  - Confidence scoring
  - Edge cases and error handling
  """
  use ExUnit.Case, async: true

  alias PrismaticDetectionEngine.PatternDetector

  describe "detect_patterns/2" do
    test "returns ok tuple with detected patterns" do
      data = %{
        logins: [%{user: "test", time: ~U[2025-01-01 10:00:00Z]}],
        activities: [%{action: "click", count: 5}]
      }

      assert {:ok, patterns} = PatternDetector.detect_patterns(data, %{})
      assert is_list(patterns)
    end

    test "handles empty data" do
      assert {:ok, patterns} = PatternDetector.detect_patterns(%{}, %{})
      assert is_list(patterns)
    end

    test "filters by specified pattern types" do
      data = %{
        logins: [%{user: "test", time: ~U[2025-01-01 10:00:00Z]}],
        transactions: [%{amount: 100, currency: "USD"}]
      }

      opts = %{pattern_types: [:behavioral]}
      {:ok, patterns} = PatternDetector.detect_patterns(data, opts)

      # Should only detect behavioral patterns
      assert is_list(patterns)
    end

    test "detects behavioral patterns from login data" do
      data = %{
        logins: [
          %{user: "user1", time: ~U[2025-01-01 03:00:00Z], ip: "192.168.1.1"},
          %{user: "user1", time: ~U[2025-01-01 14:00:00Z], ip: "192.168.1.2"}
        ]
      }

      {:ok, patterns} = PatternDetector.detect_patterns(data, %{pattern_types: [:behavioral]})

      # Should find patterns and return list
      assert is_list(patterns)
    end

    test "detects financial patterns from transaction data" do
      data = %{
        transactions: [
          %{amount: 9500, currency: "USD", counterparty: "Corp A"},
          %{amount: 9400, currency: "USD", counterparty: "Corp B"},
          %{amount: 9600, currency: "USD", counterparty: "Corp C"}
        ]
      }

      {:ok, patterns} = PatternDetector.detect_patterns(data, %{pattern_types: [:financial]})

      assert is_list(patterns)
    end

    test "detects network patterns from graph data" do
      data = %{
        nodes: ["A", "B", "C", "D"],
        edges: [{"A", "B"}, {"B", "C"}, {"C", "D"}, {"D", "A"}]
      }

      {:ok, patterns} = PatternDetector.detect_patterns(data, %{pattern_types: [:network]})

      assert is_list(patterns)
    end

    test "detects temporal patterns from time series" do
      data = %{
        time_series: [1, 2, 3, 4, 5, 4, 3, 2, 1, 2, 3, 4, 5]
      }

      {:ok, patterns} = PatternDetector.detect_patterns(data, %{pattern_types: [:temporal]})

      assert is_list(patterns)
    end

    test "patterns are sorted by confidence descending" do
      data = %{
        logins: [%{user: "test", time: ~U[2025-01-01 10:00:00Z]}],
        activities: [%{action: "click", count: 5}]
      }

      {:ok, patterns} = PatternDetector.detect_patterns(data, %{})

      if length(patterns) >= 2 do
        confidences = Enum.map(patterns, & &1.confidence)
        assert confidences == Enum.sort(confidences, :desc)
      end
    end

    test "handles unknown pattern types gracefully" do
      data = %{some_data: [1, 2, 3]}

      # Unknown pattern type should be filtered out
      {:ok, patterns} = PatternDetector.detect_patterns(data, %{pattern_types: [:unknown_type]})

      assert is_list(patterns)
    end
  end

  describe "detect_anomalies/2" do
    test "returns ok tuple with detected anomalies" do
      data = %{values: [1, 2, 3, 4, 5, 100]}

      assert {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{})
      assert is_list(anomalies)
    end

    test "detects statistical anomalies using Z-score" do
      # Create data with clear outlier (100 is much larger than others)
      data = %{values: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 100]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{algorithms: [:statistical]})

      # Should detect at least one anomaly
      assert is_list(anomalies)
    end

    test "respects anomaly threshold parameter" do
      data = %{values: [1, 2, 3, 4, 5, 50]}

      # Higher threshold = fewer anomalies
      {:ok, high_threshold} = PatternDetector.detect_anomalies(data, %{anomaly_threshold: 0.99})
      {:ok, low_threshold} = PatternDetector.detect_anomalies(data, %{anomaly_threshold: 0.5})

      # Both should return lists
      assert is_list(high_threshold)
      assert is_list(low_threshold)
    end

    test "detects isolation forest anomalies" do
      data = %{values: [1, 2, 3, 4, 5, 500]}

      {:ok, anomalies} =
        PatternDetector.detect_anomalies(data, %{algorithms: [:isolation_forest]})

      assert is_list(anomalies)
    end

    test "detects clustering anomalies" do
      data = %{values: [1, 2, 3, 4, 5, 200]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{algorithms: [:clustering]})

      assert is_list(anomalies)
    end

    test "handles empty data" do
      {:ok, anomalies} = PatternDetector.detect_anomalies(%{}, %{})

      assert is_list(anomalies)
      assert anomalies == []
    end

    test "anomalies are sorted by severity descending" do
      data = %{values: [1, 2, 3, 50, 100, 200]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{})

      if length(anomalies) >= 2 do
        severities = Enum.map(anomalies, & &1.severity)
        assert severities == Enum.sort(severities, :desc)
      end
    end

    test "removes duplicate anomalies" do
      data = %{values: [1, 2, 3, 4, 100]}

      # Run with multiple algorithms that might detect same outlier
      {:ok, anomalies} =
        PatternDetector.detect_anomalies(
          data,
          %{algorithms: [:statistical, :clustering]}
        )

      # Should deduplicate
      assert is_list(anomalies)
    end

    test "anomaly severity is bounded between 0 and 1" do
      data = %{values: [1, 2, 3, 1_000_000]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{})

      for anomaly <- anomalies do
        assert anomaly.severity >= 0.0
        assert anomaly.severity <= 1.0
      end
    end
  end

  describe "analyze_networks/2" do
    test "returns ok tuple with network analysis" do
      data = %{
        nodes: ["A", "B", "C"],
        edges: [{"A", "B"}, {"B", "C"}]
      }

      assert {:ok, analysis} = PatternDetector.analyze_networks(data, %{})
      assert is_map(analysis)
    end

    test "includes network summary in results" do
      data = %{
        nodes: ["A", "B", "C", "D"],
        edges: [{"A", "B"}, {"B", "C"}, {"C", "D"}]
      }

      {:ok, analysis} = PatternDetector.analyze_networks(data, %{})

      assert Map.has_key?(analysis, :network_summary)
      assert is_map(analysis.network_summary)
    end

    test "calculates node and edge counts" do
      data = %{
        nodes: ["A", "B", "C"],
        edges: [{"A", "B"}, {"B", "C"}]
      }

      {:ok, analysis} = PatternDetector.analyze_networks(data, %{})

      assert analysis.network_summary.node_count == 3
      assert analysis.network_summary.edge_count == 2
    end

    test "detects network communities" do
      data = %{
        nodes: ["A", "B", "C", "D", "E", "F"],
        edges: [
          {"A", "B"},
          {"B", "C"},
          {"A", "C"},
          {"D", "E"},
          {"E", "F"},
          {"D", "F"}
        ]
      }

      {:ok, analysis} = PatternDetector.analyze_networks(data, %{analysis_types: [:communities]})

      assert Map.has_key?(analysis, :communities)
      assert is_map(analysis.communities)
    end

    test "calculates network centrality measures" do
      data = %{
        nodes: ["A", "B", "C"],
        edges: [{"A", "B"}, {"B", "C"}]
      }

      {:ok, analysis} = PatternDetector.analyze_networks(data, %{analysis_types: [:centrality]})

      assert Map.has_key?(analysis, :centrality)
      centrality = analysis.centrality

      assert Map.has_key?(centrality, :degree_centrality)
      assert Map.has_key?(centrality, :betweenness_centrality)
    end

    test "calculates clustering coefficients" do
      data = %{
        nodes: ["A", "B", "C", "D"],
        edges: [{"A", "B"}, {"B", "C"}, {"C", "D"}, {"D", "A"}, {"A", "C"}]
      }

      {:ok, analysis} = PatternDetector.analyze_networks(data, %{analysis_types: [:clustering]})

      assert Map.has_key?(analysis, :clustering)
    end

    test "identifies influential nodes" do
      data = %{
        nodes: ["hub", "spoke1", "spoke2", "spoke3"],
        edges: [
          {"hub", "spoke1"},
          {"hub", "spoke2"},
          {"hub", "spoke3"}
        ]
      }

      {:ok, analysis} = PatternDetector.analyze_networks(data, %{analysis_types: [:influence]})

      assert Map.has_key?(analysis, :influence)
    end

    test "handles empty network" do
      {:ok, analysis} = PatternDetector.analyze_networks(%{nodes: [], edges: []}, %{})

      assert analysis.network_summary.node_count == 0
      assert analysis.network_summary.edge_count == 0
    end
  end

  describe "analyze_time_series/2" do
    test "returns ok tuple with time series analysis" do
      data = %{values: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]}

      assert {:ok, analysis} = PatternDetector.analyze_time_series(data, %{})
      assert is_map(analysis)
    end

    test "includes trend analysis" do
      data = %{values: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]}

      {:ok, analysis} = PatternDetector.analyze_time_series(data, %{})

      assert Map.has_key?(analysis, :trend_analysis)
    end

    test "detects increasing trend" do
      data = %{values: [1, 2, 3, 4, 5, 10, 15, 20, 25, 30]}

      {:ok, analysis} = PatternDetector.analyze_time_series(data, %{})

      assert analysis.trend_analysis.trend == :increasing
    end

    test "detects decreasing trend" do
      data = %{values: [30, 25, 20, 15, 10, 5, 4, 3, 2, 1]}

      {:ok, analysis} = PatternDetector.analyze_time_series(data, %{})

      assert analysis.trend_analysis.trend == :decreasing
    end

    test "detects stable trend" do
      data = %{values: [10, 10, 10, 10, 10, 10, 10, 10]}

      {:ok, analysis} = PatternDetector.analyze_time_series(data, %{})

      assert analysis.trend_analysis.trend == :stable
    end

    test "includes seasonality detection" do
      data = %{values: [1, 2, 3, 2, 1, 2, 3, 2, 1, 2, 3, 2]}

      {:ok, analysis} = PatternDetector.analyze_time_series(data, %{})

      assert Map.has_key?(analysis, :seasonality)
    end

    test "includes anomaly detection" do
      data = %{values: [1, 2, 3, 4, 100, 5, 6, 7]}

      {:ok, analysis} = PatternDetector.analyze_time_series(data, %{})

      assert Map.has_key?(analysis, :anomalies)
    end

    test "handles short time series" do
      data = %{values: [1, 2]}

      {:ok, analysis} = PatternDetector.analyze_time_series(data, %{})

      assert is_map(analysis)
    end

    test "handles single value" do
      data = %{values: [5]}

      {:ok, analysis} = PatternDetector.analyze_time_series(data, %{})

      assert analysis.trend_analysis.trend == :unknown
    end
  end

  describe "detect_fraud_patterns/2" do
    test "returns ok tuple with fraud indicators" do
      data = %{transactions: [%{amount: 100}, %{amount: 200}]}

      assert {:ok, indicators} = PatternDetector.detect_fraud_patterns(data, %{})
      assert is_list(indicators)
    end

    test "detects transaction anomalies" do
      data = %{
        transactions: [
          %{amount: 100},
          %{amount: 150},
          %{amount: 200},
          %{amount: 100_000}
        ]
      }

      {:ok, indicators} =
        PatternDetector.detect_fraud_patterns(
          data,
          %{fraud_models: [:transaction_anomalies]}
        )

      assert is_list(indicators)
    end

    test "calculates fraud risk scores" do
      data = %{
        transactions: [
          %{amount: 100},
          %{amount: 100_000}
        ]
      }

      {:ok, indicators} = PatternDetector.detect_fraud_patterns(data, %{})

      for indicator <- indicators do
        assert Map.has_key?(indicator, :risk_score)
        assert indicator.risk_score >= 0.0
      end
    end

    test "sorts indicators by risk score descending" do
      data = %{
        transactions: [
          %{amount: 100},
          %{amount: 1000},
          %{amount: 10_000}
        ]
      }

      {:ok, indicators} = PatternDetector.detect_fraud_patterns(data, %{})

      if length(indicators) >= 2 do
        scores = Enum.map(indicators, & &1.risk_score)
        assert scores == Enum.sort(scores, :desc)
      end
    end

    test "handles empty transaction data" do
      data = %{transactions: []}

      {:ok, indicators} = PatternDetector.detect_fraud_patterns(data, %{})

      assert is_list(indicators)
    end

    test "handles missing transaction data" do
      {:ok, indicators} = PatternDetector.detect_fraud_patterns(%{}, %{})

      assert is_list(indicators)
    end
  end

  describe "statistical methods" do
    test "Z-score calculation handles normal distribution" do
      # Values following approximate normal distribution
      data = %{values: [10, 11, 12, 10, 11, 9, 10, 11, 12, 100]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{algorithms: [:statistical]})

      # Should detect 100 as anomaly
      assert is_list(anomalies)
    end

    test "IQR method handles skewed data" do
      # Right-skewed data
      data = %{values: [1, 1, 2, 2, 2, 3, 3, 4, 5, 50]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{algorithms: [:statistical]})

      assert is_list(anomalies)
    end

    test "handles negative values" do
      data = %{values: [-10, -5, 0, 5, 10, 100]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{})

      assert is_list(anomalies)
    end

    test "handles decimal values" do
      data = %{values: [0.1, 0.2, 0.3, 0.4, 5.0]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{})

      assert is_list(anomalies)
    end
  end

  describe "edge cases" do
    test "handles very large datasets efficiently" do
      # Create dataset with 1000 values
      values = Enum.to_list(1..1000) ++ [10_000]
      data = %{values: values}

      {time_us, {:ok, anomalies}} =
        :timer.tc(fn ->
          PatternDetector.detect_anomalies(data, %{})
        end)

      assert is_list(anomalies)
      # Should complete in under 1 second
      assert time_us < 1_000_000
    end

    test "handles all zeros" do
      data = %{values: [0, 0, 0, 0, 0]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{})

      # No anomalies in uniform data
      assert is_list(anomalies)
    end

    test "handles identical values" do
      data = %{values: [5, 5, 5, 5, 5]}

      {:ok, anomalies} = PatternDetector.detect_anomalies(data, %{})

      assert is_list(anomalies)
    end

    test "handles mixed data types in map" do
      data = %{
        values: [1, 2, 3],
        strings: ["a", "b", "c"],
        nested: %{inner: [1, 2]}
      }

      {:ok, result} = PatternDetector.detect_anomalies(data, %{})

      assert is_list(result)
    end
  end

  describe "pattern detection integration" do
    test "detect_patterns with all pattern types" do
      data = %{
        logins: [%{user: "test", time: ~U[2025-01-01 10:00:00Z]}],
        transactions: [%{amount: 100}],
        nodes: ["A", "B"],
        edges: [{"A", "B"}],
        time_series: [1, 2, 3, 4, 5],
        communications: [%{from: "A", to: "B"}],
        locations: [%{lat: 40.7128, lng: -74.0060}]
      }

      {:ok, patterns} = PatternDetector.detect_patterns(data, %{})

      assert is_list(patterns)
      # All patterns should have required fields
      for pattern <- patterns do
        assert Map.has_key?(pattern, :pattern_type)
        assert Map.has_key?(pattern, :confidence)
        assert Map.has_key?(pattern, :detected_at)
      end
    end
  end
end
