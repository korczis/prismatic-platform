defmodule PrismaticDetectionEngine.UniversalDetectorTest do
  use ExUnit.Case, async: true
  
  alias PrismaticDetectionEngine.UniversalDetector
  
  describe "detect_all/2" do
    test "returns structured results for entity detection" do
      search_params = %{
        entity_name: "Test Company",
        identifiers: %{},
        correlation_threshold: 0.7,
        domains: [:czech_legal]
      }

      result = UniversalDetector.detect_all(search_params, vectors: [:entity])

      assert {:ok, results} = result
      assert is_map(results)
      assert Map.has_key?(results, :unified_analysis)
    end

    test "handles single vector gracefully" do
      search_params = %{
        entity_name: "Test",
        domains: [:czech_legal]
      }

      result = UniversalDetector.detect_all(search_params, vectors: [:entity])

      assert {:ok, results} = result
      assert is_map(results)
    end
  end
  
  describe "detect_entities/1" do
    test "returns entity correlation results with proper params" do
      search_params = %{
        entity_name: "Test Company",
        identifiers: %{},
        correlation_threshold: 0.7,
        domains: [:czech_legal, :eu_institutions]
      }

      result = UniversalDetector.detect_entities(search_params)

      assert {:ok, entity_response} = result
      assert is_map(entity_response)
      assert Map.has_key?(entity_response, :correlations)
      assert is_list(entity_response.correlations)
    end

    test "handles empty domain list" do
      search_params = %{
        entity_name: "Test",
        identifiers: %{},
        domains: []
      }

      result = UniversalDetector.detect_entities(search_params)

      assert {:ok, entity_response} = result
      assert is_map(entity_response)
      assert Map.has_key?(entity_response, :correlations)
      assert is_list(entity_response.correlations)
    end
  end
  
  describe "detect_threats/1" do
    test "returns threat analysis results with IP indicator" do
      threat_params = %{
        indicators: ["192.168.1.1", "malicious-site.com"],
        behavior_data: %{
          network_activity: [],
          process_behavior: []
        },
        severity_threshold: :low,
        analysis_depth: :standard
      }

      result = UniversalDetector.detect_threats(threat_params)

      assert {:ok, threats} = result
      assert is_map(threats)
    end
  end
  
  describe "validate_data_quality/1" do
    test "returns quality validation results" do
      quality_params = %{
        dataset: %{
          source_a: [
            %{name: "Test", email: "test@example.com", age: 30},
            %{name: "Test2", email: "test2@example.com", age: 25}
          ]
        }
      }

      result = UniversalDetector.validate_data_quality(quality_params)

      assert {:ok, quality} = result
      assert is_map(quality)
    end
  end
  
  describe "detect_anomalies/1" do
    test "returns pattern detection results" do
      pattern_params = %{
        data: [1, 2, 3, 4, 5, 10, 11, 12, 100],
        anomaly_threshold: 0.8,
        algorithms: [:statistical]
      }

      result = UniversalDetector.detect_anomalies(pattern_params)

      assert {:ok, anomaly_response} = result
      assert is_map(anomaly_response)
      assert Map.has_key?(anomaly_response, :anomalies)
      assert is_list(anomaly_response.anomalies)
    end
  end
  
  describe "analyze_competitive_landscape/1" do
    test "returns competitive analysis results" do
      competitive_params = %{
        focus_company: "Test Corp",
        market_context: %{
          industry: "technology",
          geographic_scope: :global,
          time_horizon: :strategic
        },
        analysis_types: [:market_landscape]
      }
      
      result = UniversalDetector.analyze_competitive_landscape(competitive_params)
      
      assert {:ok, analysis} = result
      assert is_map(analysis)
    end
  end
  
  describe "integration test with multiple vectors" do
    test "runs all detection vectors successfully" do
      # Entity detection params
      entity_params = %{
        entity_name: "ACME Corp",
        identifiers: %{ico: "12345678"},
        domains: [:czech_legal]
      }

      # Quality validation params
      quality_params = %{
        dataset: %{
          source_a: [%{name: "Test", score: 0.9}]
        }
      }

      # Run entity detection
      {:ok, entity_results} = UniversalDetector.detect_entities(entity_params)
      assert is_map(entity_results)
      assert Map.has_key?(entity_results, :correlations)

      # Run quality validation
      {:ok, quality_results} = UniversalDetector.validate_data_quality(quality_params)
      assert is_map(quality_results)
    end
  end
end
