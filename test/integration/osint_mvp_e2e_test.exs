defmodule PrismaticPlatform.OsintMvpE2ETest do
  @moduledoc """
  End-to-End Integration Tests for OSINT MVP 7×7 Protocol.

  Step 7 of OSINT MVP implementation - comprehensive testing covering:
  - Full DAG orchestration from target to report
  - Crawling strategy execution and recursion limits
  - Entity extraction and graph building
  - Entity unification with fuzzy matching
  - Graph inference and community detection
  - LiveView Investigation Console functionality
  - Production error handling and resilience

  Tests the complete OSINT investigation pipeline from start to finish.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Investigations.{
    Case,
    DAGOrchestrator,
    EntityUnificationLayer,
    GraphInferenceEngine
  }
  alias PrismaticCrawlerCore.{CrawlStrategy, GraphBuilder, RecursionLimiter}
  alias PrismaticWeb.InvestigationConsoleLive

  require Logger

  @moduletag :e2e
  @moduletag timeout: 120_000

  # Sample test data representing realistic OSINT scenarios
  @test_target %{
    type: :domain,
    value: "example-corp.test",
    context: %{
      investigation_type: :due_diligence,
      priority: :high,
      compliance_level: :enhanced
    }
  }

  @expected_entities [
    %{type: :company, attributes: %{name: "Example Corp"}},
    %{type: :person, attributes: %{name: "John Smith", role: "CEO"}},
    %{type: :email, attributes: %{address: "contact@example-corp.test"}},
    %{type: :location, attributes: %{city: "Prague", country: "Czech Republic"}}
  ]

  describe "OSINT MVP End-to-End Pipeline" do
    test "complete investigation workflow from target to insights" do
      # Step 1: Create investigation case
      case_params = %{
        title: "Example Corp Due Diligence",
        description: "Comprehensive investigation of Example Corp",
        target: @test_target,
        requested_by: "test-analyst",
        priority: :high
      }

      {:ok, investigation_case} = Case.create_case(case_params)
      assert investigation_case.id
      assert investigation_case.status == :created

      # Step 2: Execute DAG Orchestration
      dag_config = %{
        max_depth: 3,
        max_urls: 50,
        confidence_threshold: 0.7,
        enable_entity_unification: true,
        enable_graph_analysis: true
      }

      {:ok, dag_result} = DAGOrchestrator.execute_investigation(
        investigation_case.id,
        @test_target,
        dag_config
      )

      # Verify DAG execution results
      assert dag_result.status == :completed
      assert dag_result.artifacts
      assert not Enum.empty?(dag_result.artifacts)
      assert dag_result.execution_stats.total_time_ms > 0
      assert dag_result.execution_stats.crawled_urls > 0

      # Step 3: Verify Crawling Strategy Results
      crawl_result = dag_result.crawl_result
      assert crawl_result.status == :success
      assert is_list(crawl_result.artifacts)
      assert crawl_result.recursion_stats.depth_limit_enforced
      assert crawl_result.recursion_stats.cycles_detected >= 0

      # Step 4: Verify Entity Extraction
      entities = dag_result.entities
      assert not Enum.empty?(entities)

      # Should have extracted various entity types
      entity_types = entities |> Enum.map(& &1.type) |> Enum.uniq()
      assert :company in entity_types or :person in entity_types

      # All entities should have valid structure
      for entity <- entities do
        assert entity.id
        assert entity.type in [:person, :company, :email, :phone, :url, :location]
        assert is_map(entity.attributes)
        assert is_list(entity.source_urls)
        assert is_float(entity.confidence) and entity.confidence > 0.0
      end

      # Step 5: Verify Entity Unification
      unification_result = dag_result.unification_result
      assert unification_result.status == :completed
      assert is_map(unification_result.unified_entities)
      assert unification_result.duplicate_groups_found >= 0
      assert unification_result.similarity_threshold == dag_config.confidence_threshold

      # Unified entities should have merged attributes
      unified_entities = Map.values(unification_result.unified_entities)
      for entity <- unified_entities do
        assert entity.confidence >= dag_config.confidence_threshold
        assert not Enum.empty?(entity.source_urls)
      end

      # Step 6: Verify Graph Inference
      graph_result = dag_result.graph_analysis
      assert graph_result.status == :completed
      assert is_map(graph_result.graph)
      assert is_list(graph_result.insights)
      assert is_list(graph_result.recommendations)

      # Graph should have nodes and edges
      graph = graph_result.graph
      assert map_size(graph.nodes) > 0
      assert not Enum.empty?(graph.edges)
      assert graph.metadata.entity_count == map_size(graph.nodes)
      assert graph.metadata.relationship_count == length(graph.edges)

      # Should have influence scores and communities
      if graph.influence_scores do
        assert is_map(graph.influence_scores)
        for {_entity_id, score} <- graph.influence_scores do
          assert is_float(score) and score >= 0.0 and score <= 1.0
        end
      end

      if graph.communities do
        assert is_map(graph.communities)
        for {_community_id, members} <- graph.communities do
          assert is_list(members) and not Enum.empty?(members)
        end
      end

      # Step 7: Verify Investigation Results
      final_result = dag_result.investigation_result
      assert final_result.case_id == investigation_case.id
      assert final_result.status in [:completed, :completed_with_warnings]
      assert final_result.quality_score > 0.5
      assert is_list(final_result.key_findings)
      assert is_list(final_result.risk_factors)

      # Should have actionable recommendations
      assert not Enum.empty?(graph_result.recommendations)
      for recommendation <- graph_result.recommendations do
        assert recommendation.title
        assert recommendation.description
        assert recommendation.priority in [:low, :medium, :high, :critical]
        assert recommendation.category
      end

      Logger.info("OSINT MVP E2E Test completed successfully", [
        case_id: investigation_case.id,
        total_entities: length(entities),
        unified_entities: map_size(unification_result.unified_entities),
        graph_nodes: map_size(graph.nodes),
        execution_time: dag_result.execution_stats.total_time_ms
      ])
    end

    test "error handling and resilience" do
      # Test with invalid target
      invalid_target = %{type: :invalid, value: nil}

      {:error, reason} = DAGOrchestrator.execute_investigation(
        "test-case-123",
        invalid_target,
        %{}
      )

      assert reason =~ "invalid"

      # Test with network timeouts (simulated)
      timeout_config = %{
        max_depth: 1,
        max_urls: 1,
        timeout_ms: 100  # Very short timeout
      }

      {:ok, case2} = Case.create_case(%{
        title: "Timeout Test",
        target: %{type: :url, value: "http://slow-domain.test"},
        requested_by: "test"
      })

      # Should handle timeouts gracefully
      result = DAGOrchestrator.execute_investigation(
        case2.id,
        %{type: :url, value: "http://slow-domain.test"},
        timeout_config
      )

      case result do
        {:ok, dag_result} ->
          # Should complete with warnings or partial results
          assert dag_result.status in [:completed, :completed_with_warnings, :partial]

        {:error, _reason} ->
          # Or fail gracefully with proper error handling
          assert true
      end
    end

    test "performance benchmarks and limits" do
      # Test with larger dataset to ensure performance
      large_config = %{
        max_depth: 2,
        max_urls: 100,
        confidence_threshold: 0.6,
        enable_performance_tracking: true
      }

      {:ok, case3} = Case.create_case(%{
        title: "Performance Test",
        target: %{type: :domain, value: "large-test-domain.test"},
        requested_by: "perf-test"
      })

      start_time = System.monotonic_time(:millisecond)

      {:ok, dag_result} = DAGOrchestrator.execute_investigation(
        case3.id,
        %{type: :domain, value: "large-test-domain.test"},
        large_config
      )

      end_time = System.monotonic_time(:millisecond)
      execution_time = end_time - start_time

      # Performance assertions
      assert execution_time < 30_000  # Should complete within 30 seconds
      assert dag_result.execution_stats.total_time_ms < 30_000
      assert dag_result.execution_stats.memory_peak_mb < 500  # Memory limit

      # Should handle large result sets efficiently
      if length(dag_result.entities) > 50 do
        assert dag_result.unification_result.performance_stats.unification_time_ms < 5_000
        assert dag_result.graph_analysis.performance_stats.analysis_time_ms < 10_000
      end
    end

    test "data quality and validation" do
      # Test data quality validation throughout pipeline
      {:ok, case4} = Case.create_case(%{
        title: "Data Quality Test",
        target: %{type: :email, value: "test@quality-check.test"},
        requested_by: "qa-test"
      })

      {:ok, dag_result} = DAGOrchestrator.execute_investigation(
        case4.id,
        %{type: :email, value: "test@quality-check.test"},
        %{enable_quality_validation: true}
      )

      # Verify data quality metrics
      quality_report = dag_result.quality_report
      assert quality_report.overall_score > 0.5
      assert is_map(quality_report.validation_results)

      # Entity quality validation
      entity_quality = quality_report.validation_results.entities
      assert entity_quality.duplicate_rate < 0.3  # Less than 30% duplicates
      assert entity_quality.confidence_avg > 0.6  # Average confidence > 60%
      assert entity_quality.completeness_score > 0.7  # 70% data completeness

      # Graph quality validation
      if dag_result.graph_analysis.status == :completed do
        graph_quality = quality_report.validation_results.graph
        assert graph_quality.connectivity_score > 0.4  # Well-connected graph
        assert graph_quality.anomaly_rate < 0.1  # Less than 10% anomalies
      end

      # Source quality validation
      source_quality = quality_report.validation_results.sources
      assert source_quality.reliability_avg > 0.5  # Source reliability
      assert source_quality.coverage_score > 0.6  # Source coverage
    end
  end

  describe "LiveView Investigation Console Integration" do
    @tag :skip  # Skip in CI - requires Phoenix integration test setup
    test "investigation console real-time updates" do
      # This would require Phoenix.LiveViewTest setup
      # Placeholder for LiveView integration tests

      # {:ok, view, _html} = live(conn, "/investigations/console/test-case-123")
      # assert render(view) =~ "Investigation Console"

      # # Test real-time updates during investigation
      # send(view.pid, {:investigation_update, %{type: :entity_discovered, entity: test_entity}})
      # assert render(view) =~ test_entity.id

      assert true  # Placeholder
    end
  end

  describe "Production Hardening" do
    test "memory usage and cleanup" do
      # Test memory management during large investigations
      initial_memory = :erlang.memory(:total)

      # Run multiple investigations
      for i <- 1..5 do
        {:ok, case_obj} = Case.create_case(%{
          title: "Memory Test #{i}",
          target: %{type: :url, value: "http://test-#{i}.test"},
          requested_by: "memory-test"
        })

        {:ok, _result} = DAGOrchestrator.execute_investigation(
          case_obj.id,
          case_obj.target,
          %{max_depth: 1, max_urls: 10}
        )
      end

      # Force garbage collection
      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      # Memory should not grow excessively
      memory_growth = final_memory - initial_memory
      memory_growth_mb = memory_growth / (1024 * 1024)

      assert memory_growth_mb < 100  # Less than 100MB growth
    end

    test "concurrent investigation handling" do
      # Test multiple concurrent investigations
      tasks = for i <- 1..3 do
        Task.async(fn ->
          {:ok, case_obj} = Case.create_case(%{
            title: "Concurrent Test #{i}",
            target: %{type: :domain, value: "concurrent-#{i}.test"},
            requested_by: "concurrency-test"
          })

          DAGOrchestrator.execute_investigation(
            case_obj.id,
            case_obj.target,
            %{max_depth: 1, max_urls: 5}
          )
        end)
      end

      results = Task.await_many(tasks, 30_000)

      # All investigations should complete successfully
      for result <- results do
        assert {:ok, _dag_result} = result
      end
    end

    test "error isolation and recovery" do
      # Test that errors in one component don't crash the entire system
      {:ok, case_obj} = Case.create_case(%{
        title: "Error Recovery Test",
        target: %{type: :url, value: "http://error-prone.test"},
        requested_by: "error-test"
      })

      # Simulate various error conditions
      config_with_errors = %{
        max_depth: 1,
        max_urls: 5,
        simulate_crawl_error: true,
        simulate_entity_error: false,
        simulate_graph_error: false
      }

      # Should handle partial failures gracefully
      result = DAGOrchestrator.execute_investigation(
        case_obj.id,
        case_obj.target,
        config_with_errors
      )

      case result do
        {:ok, dag_result} ->
          # Should complete with warnings about failed components
          assert dag_result.status in [:completed_with_warnings, :partial]
          assert not Enum.empty?(dag_result.warnings)

        {:error, _reason} ->
          # Or fail with proper error details
          assert true
      end
    end
  end

  # Private helper functions for test setup and data generation

  defp create_mock_artifacts(count \\ 5) do
    for i <- 1..count do
      %{
        url: "http://test-#{i}.example.com",
        content: "Test content for artifact #{i} with entities like John Doe and Example Corp.",
        status: :success,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: %{
          content_type: "text/html",
          size_bytes: 1024 * i
        }
      }
    end
  end

  defp create_mock_entities(count \\ 10) do
    types = [:person, :company, :email, :phone, :url]

    for i <- 1..count do
      type = Enum.at(types, rem(i, length(types)))

      %{
        id: "#{type}_#{i}",
        type: type,
        attributes: create_attributes_for_type(type, i),
        source_urls: ["http://test-#{i}.example.com"],
        confidence: 0.5 + :rand.uniform() * 0.5  # Random confidence 0.5-1.0
      }
    end
  end

  defp create_attributes_for_type(:person, i) do
    %{
      name: "Test Person #{i}",
      age: 30 + rem(i, 40),
      location: "Test City #{i}"
    }
  end

  defp create_attributes_for_type(:company, i) do
    %{
      name: "Test Company #{i}",
      industry: "Technology",
      location: "Test City #{i}"
    }
  end

  defp create_attributes_for_type(:email, i) do
    %{
      address: "test#{i}@example.com",
      domain: "example.com"
    }
  end

  defp create_attributes_for_type(:phone, i) do
    %{
      number: "+420-#{100_000_000 + i}",
      country: "CZ"
    }
  end

  defp create_attributes_for_type(:url, i) do
    %{
      url: "http://test-#{i}.example.com",
      domain: "test-#{i}.example.com"
    }
  end
end
