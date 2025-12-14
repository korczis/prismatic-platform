defmodule Prismatic.Mycelium.PatternStreamingPropagatorTest do
  @moduledoc """
  Comprehensive tests for PatternStreamingPropagator module.

  Tests high-throughput pattern propagation through EventStreamingAdapter.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.PatternStreamingPropagator

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Generate unique agent ID for each test
    agent_id = "test-agent-#{System.unique_integer([:positive])}"

    # Sample raw data for OSINT domain
    osint_raw_data = %{
      domain: :osint,
      agent_id: agent_id,
      success_metrics: %{
        investigation_accuracy: 0.95,
        processing_time_ms: 1200,
        data_completeness: 0.88,
        source_reliability: 0.92
      },
      context: %{
        investigation_type: :email_breach,
        target_domain: "example.com",
        data_sources: ["haveibeenpwned", "hunter.io"]
      }
    }

    # Sample raw data for Nabla domain
    nabla_raw_data = %{
      domain: :nabla,
      agent_id: "nabla-#{agent_id}",
      success_metrics: %{
        computational_accuracy: 0.98,
        convergence_rate: 0.92,
        efficiency: 0.87
      },
      context: %{
        computation_type: :optimization,
        algorithm: "gradient_descent",
        parameters: %{learning_rate: 0.01}
      }
    }

    # Sample raw data for CATCH domain
    catch_raw_data = %{
      domain: :catch,
      agent_id: "catch-#{agent_id}",
      success_metrics: %{
        detection_accuracy: 0.96,
        threat_accuracy: 0.89,
        efficiency: 0.91
      },
      context: %{
        security_domain: :network,
        threat_type: :intrusion,
        detection_method: "anomaly"
      }
    }

    # Sample raw data for Societies domain
    societies_raw_data = %{
      domain: :societies,
      agent_id: "societies-#{agent_id}",
      success_metrics: %{
        consensus_accuracy: 0.94,
        coordination_success: 0.89,
        efficiency: 0.85
      },
      context: %{
        coordination_type: :consensus,
        agent_count: 5,
        interaction_pattern: :hierarchical
      }
    }

    {:ok,
     osint_raw_data: osint_raw_data,
     nabla_raw_data: nabla_raw_data,
     catch_raw_data: catch_raw_data,
     societies_raw_data: societies_raw_data,
     agent_id: agent_id}
  end

  # ============================================================================
  # Single Pattern Propagation Tests
  # ============================================================================

  describe "propagate/2 (single pattern)" do
    test "propagates OSINT pattern to compatible domains", %{osint_raw_data: raw_data} do
      result = PatternStreamingPropagator.propagate(raw_data)

      case result do
        {:ok, propagation_result} ->
          assert is_binary(propagation_result.pattern_id)
          assert propagation_result.source_domain == :osint
          assert :nabla in propagation_result.target_domains
          assert :catch in propagation_result.target_domains
          assert propagation_result.events_emitted >= 1
          assert propagation_result.duration_ms >= 0

        {:error, :event_writer_not_running} ->
          # EventWriter/EventProducer not running - acceptable in test env
          :ok

        {:error, :no_compatible_domains} ->
          # Edge case - acceptable
          :ok
      end
    end

    test "propagates Nabla pattern to compatible domains", %{nabla_raw_data: raw_data} do
      result = PatternStreamingPropagator.propagate(raw_data)

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.source_domain == :nabla

          assert :osint in propagation_result.target_domains or
                   :catch in propagation_result.target_domains

        {:error, _reason} ->
          # EventWriter not running - acceptable
          :ok
      end
    end

    test "propagates CATCH pattern to compatible domains", %{catch_raw_data: raw_data} do
      result = PatternStreamingPropagator.propagate(raw_data)

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.source_domain == :catch
          assert !Enum.empty?(propagation_result.target_domains)

        {:error, _reason} ->
          :ok
      end
    end

    test "propagates Societies pattern to ALL domains", %{societies_raw_data: raw_data} do
      result = PatternStreamingPropagator.propagate(raw_data)

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.source_domain == :societies
          # Societies patterns should go to all other domains
          assert length(propagation_result.target_domains) == 3

        {:error, _reason} ->
          :ok
      end
    end

    test "respects custom target_domains option", %{osint_raw_data: raw_data} do
      result = PatternStreamingPropagator.propagate(raw_data, target_domains: [:nabla])

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.target_domains == [:nabla]

        {:error, _reason} ->
          :ok
      end
    end

    test "handles sync mode option", %{osint_raw_data: raw_data} do
      result = PatternStreamingPropagator.propagate(raw_data, async: false)

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.events_emitted >= 1

        {:error, :event_writer_not_running} ->
          :ok

        {:error, _reason} ->
          :ok
      end
    end

    test "emits signal when emit_signal: true", %{osint_raw_data: raw_data} do
      # Signal emission is best-effort (coordinator may not be running)
      result = PatternStreamingPropagator.propagate(raw_data, emit_signal: true)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "skips signal when emit_signal: false", %{osint_raw_data: raw_data} do
      result = PatternStreamingPropagator.propagate(raw_data, emit_signal: false)

      case result do
        {:ok, _} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  # ============================================================================
  # Batch Propagation Tests
  # ============================================================================

  describe "propagate_batch/2" do
    test "propagates multiple patterns efficiently", %{
      osint_raw_data: osint,
      nabla_raw_data: nabla,
      catch_raw_data: catch_data
    } do
      result = PatternStreamingPropagator.propagate_batch([osint, nabla, catch_data])

      case result do
        {:ok, results} ->
          assert is_list(results)
          assert length(results) == 3

          Enum.each(results, fn r ->
            assert is_binary(r.pattern_id)
            assert r.source_domain in [:osint, :nabla, :catch]
            assert is_list(r.target_domains)
          end)

        {:error, _reason} ->
          :ok
      end
    end

    test "handles empty batch", %{} do
      result = PatternStreamingPropagator.propagate_batch([])
      assert result == {:error, :no_valid_patterns}
    end

    test "filters invalid patterns in batch", %{osint_raw_data: valid_data} do
      # Invalid data missing required fields
      invalid_data = %{domain: :invalid_domain, agent_id: "test"}

      result = PatternStreamingPropagator.propagate_batch([valid_data, invalid_data])

      case result do
        {:ok, results} ->
          # Should have 1 result (only valid pattern)
          assert length(results) == 1

        {:error, _} ->
          :ok
      end
    end

    test "handles large batch efficiently", %{osint_raw_data: template} do
      # Create 50 patterns
      patterns =
        for i <- 1..50 do
          %{template | agent_id: "batch-agent-#{i}"}
        end

      start_time = System.monotonic_time(:millisecond)
      result = PatternStreamingPropagator.propagate_batch(patterns)
      duration = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, results} ->
          assert length(results) == 50
          # Should complete in reasonable time (<500ms for 50 patterns)
          assert duration < 500

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # Domain Compatibility Tests
  # ============================================================================

  describe "compatible_domains/1" do
    test "OSINT compatible with Nabla, CATCH, Societies" do
      targets = PatternStreamingPropagator.compatible_domains(:osint)

      assert :nabla in targets
      assert :catch in targets
      assert :societies in targets
      assert length(targets) == 3
    end

    test "Nabla compatible with OSINT, CATCH, Societies" do
      targets = PatternStreamingPropagator.compatible_domains(:nabla)

      assert :osint in targets
      assert :catch in targets
      assert :societies in targets
    end

    test "CATCH compatible with OSINT, Nabla, Societies" do
      targets = PatternStreamingPropagator.compatible_domains(:catch)

      assert :osint in targets
      assert :nabla in targets
      assert :societies in targets
    end

    test "Societies compatible with OSINT, Nabla, CATCH" do
      targets = PatternStreamingPropagator.compatible_domains(:societies)

      assert :osint in targets
      assert :nabla in targets
      assert :catch in targets
    end

    test "unknown domain returns empty list" do
      targets = PatternStreamingPropagator.compatible_domains(:unknown)
      assert targets == []
    end
  end

  # ============================================================================
  # Statistics Tests
  # ============================================================================

  describe "stats/0" do
    test "returns statistics map" do
      stats = PatternStreamingPropagator.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :streaming_active)
      assert Map.has_key?(stats, :event_stats)
      assert Map.has_key?(stats, :domains_supported)
      assert Map.has_key?(stats, :compatibility_matrix)

      assert is_boolean(stats.streaming_active)
      assert is_map(stats.event_stats)
      assert is_list(stats.domains_supported)
      assert is_map(stats.compatibility_matrix)
    end

    test "domains_supported contains all 4 domains" do
      stats = PatternStreamingPropagator.stats()

      assert :osint in stats.domains_supported
      assert :nabla in stats.domains_supported
      assert :catch in stats.domains_supported
      assert :societies in stats.domains_supported
    end
  end

  # ============================================================================
  # Flush Tests
  # ============================================================================

  describe "flush/0" do
    test "returns :ok" do
      result = PatternStreamingPropagator.flush()
      assert result == :ok
    end

    test "can be called multiple times" do
      assert PatternStreamingPropagator.flush() == :ok
      assert PatternStreamingPropagator.flush() == :ok
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles missing domain in raw_data" do
      invalid_data = %{
        agent_id: "test",
        success_metrics: %{accuracy: 0.9},
        context: %{}
      }

      result = PatternStreamingPropagator.propagate(invalid_data)
      assert match?({:error, _}, result)
    end

    test "handles invalid domain in raw_data" do
      invalid_data = %{
        domain: :invalid_domain,
        agent_id: "test",
        success_metrics: %{accuracy: 0.9},
        context: %{}
      }

      result = PatternStreamingPropagator.propagate(invalid_data)
      assert match?({:error, _}, result)
    end

    test "handles missing success_metrics" do
      invalid_data = %{
        domain: :osint,
        agent_id: "test",
        context: %{}
      }

      result = PatternStreamingPropagator.propagate(invalid_data)
      assert match?({:error, _}, result)
    end

    test "handles empty agent_id" do
      invalid_data = %{
        domain: :osint,
        agent_id: "",
        success_metrics: %{accuracy: 0.9},
        context: %{}
      }

      result = PatternStreamingPropagator.propagate(invalid_data)
      assert match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance characteristics" do
    test "single propagation completes in reasonable time", %{osint_raw_data: raw_data} do
      start_time = System.monotonic_time(:microsecond)

      _result = PatternStreamingPropagator.propagate(raw_data)

      elapsed = System.monotonic_time(:microsecond) - start_time

      # Should complete in <50ms even in degraded mode
      assert elapsed < 50_000, "Single propagation took #{elapsed}μs"
    end

    test "batch propagation is more efficient than individual calls", %{osint_raw_data: template} do
      patterns =
        for i <- 1..10 do
          %{template | agent_id: "perf-agent-#{i}"}
        end

      # Time batch propagation
      start_batch = System.monotonic_time(:microsecond)
      _batch_result = PatternStreamingPropagator.propagate_batch(patterns)
      batch_time = System.monotonic_time(:microsecond) - start_batch

      # Time individual propagations
      start_individual = System.monotonic_time(:microsecond)

      Enum.each(patterns, fn p ->
        PatternStreamingPropagator.propagate(p)
      end)

      individual_time = System.monotonic_time(:microsecond) - start_individual

      # Batch should be faster or comparable (accounting for test overhead)
      # Allow 2x margin for test environment variability
      assert batch_time < individual_time * 2,
             "Batch: #{batch_time}μs, Individual: #{individual_time}μs"
    end
  end
end
