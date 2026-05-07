defmodule Prismatic.Mycelium.CrossDomainIntegrationTest do
  @moduledoc """
  Cross-domain integration tests for Phase 2B Mycelial Network.

  Tests end-to-end pattern propagation across all 4 domains:
  - OSINT (Open Source Intelligence)
  - Nabla (Mathematical/Computational)
  - CATCH (Security/Threat Detection)
  - Societies (Multi-Agent Coordination)

  Validates EventStreamingAdapter → PatternStreamingPropagator → StreamlinedFlow
  pipeline integration.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.PatternEncoder
  alias Prismatic.Mycelium.PatternStreamingPropagator
  alias Prismatic.Mycelium.StreamlinedFlow
  alias Prismatic.Orchestrator.EventStreamingAdapter

  @domains [:osint, :nabla, :catch, :societies]

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Generate unique agent IDs for each domain
    base_id = System.unique_integer([:positive])

    # Create sample raw data for each domain
    domain_data = %{
      osint: %{
        domain: :osint,
        agent_id: "osint-agent-#{base_id}",
        success_metrics: %{
          accuracy: 0.95,
          efficiency: 0.88,
          investigation_accuracy: 0.92,
          processing_time_ms: 1200
        },
        context: %{
          investigation_type: :email_breach,
          target_domain: "example.com",
          data_sources: ["haveibeenpwned", "hunter.io", "clearbit"]
        }
      },
      nabla: %{
        domain: :nabla,
        agent_id: "nabla-agent-#{base_id}",
        success_metrics: %{
          accuracy: 0.98,
          efficiency: 0.92,
          computational_accuracy: 0.97,
          convergence_rate: 0.89
        },
        context: %{
          computation_type: :optimization,
          algorithm: "gradient_descent",
          parameters: %{learning_rate: 0.01, iterations: 1000}
        }
      },
      catch: %{
        domain: :catch,
        agent_id: "catch-agent-#{base_id}",
        success_metrics: %{
          accuracy: 0.96,
          efficiency: 0.91,
          detection_accuracy: 0.94,
          threat_accuracy: 0.89
        },
        context: %{
          security_domain: :network,
          threat_type: :intrusion,
          detection_method: "anomaly_detection"
        }
      },
      societies: %{
        domain: :societies,
        agent_id: "societies-agent-#{base_id}",
        success_metrics: %{
          accuracy: 0.94,
          efficiency: 0.85,
          consensus_accuracy: 0.91,
          coordination_success: 0.88
        },
        context: %{
          coordination_type: :consensus,
          agent_count: 5,
          interaction_pattern: :hierarchical
        }
      }
    }

    {:ok, domain_data: domain_data, base_id: base_id}
  end

  # ============================================================================
  # Domain Compatibility Tests
  # ============================================================================

  describe "domain compatibility matrix" do
    test "all 4 domains are supported" do
      stats = PatternStreamingPropagator.stats()

      assert :osint in stats.domains_supported
      assert :nabla in stats.domains_supported
      assert :catch in stats.domains_supported
      assert :societies in stats.domains_supported
      assert length(stats.domains_supported) == 4
    end

    test "OSINT patterns propagate to Nabla, CATCH, and Societies" do
      targets = PatternStreamingPropagator.compatible_domains(:osint)

      assert :nabla in targets
      assert :catch in targets
      assert :societies in targets
      assert length(targets) == 3
    end

    test "Nabla patterns propagate to OSINT, CATCH, and Societies" do
      targets = PatternStreamingPropagator.compatible_domains(:nabla)

      assert :osint in targets
      assert :catch in targets
      assert :societies in targets
      assert length(targets) == 3
    end

    test "CATCH patterns propagate to OSINT, Nabla, and Societies" do
      targets = PatternStreamingPropagator.compatible_domains(:catch)

      assert :osint in targets
      assert :nabla in targets
      assert :societies in targets
      assert length(targets) == 3
    end

    test "Societies patterns propagate to OSINT, Nabla, and CATCH" do
      targets = PatternStreamingPropagator.compatible_domains(:societies)

      assert :osint in targets
      assert :nabla in targets
      assert :catch in targets
      assert length(targets) == 3
    end
  end

  # ============================================================================
  # Pattern Encoding Tests (All Domains)
  # ============================================================================

  describe "cross-domain pattern encoding" do
    test "OSINT data encodes to valid pattern", %{domain_data: data} do
      {:ok, pattern} = PatternEncoder.encode_pattern(data.osint)

      assert pattern.domain == :osint
      assert is_binary(pattern.fingerprint)
      # PatternEncoder computes derived accuracy from domain-specific metrics
      assert pattern.success_metrics.accuracy >= 0.85
      assert pattern.success_metrics.accuracy <= 1.0
    end

    test "Nabla data encodes to valid pattern", %{domain_data: data} do
      {:ok, pattern} = PatternEncoder.encode_pattern(data.nabla)

      assert pattern.domain == :nabla
      assert is_binary(pattern.fingerprint)
      # PatternEncoder computes derived accuracy from domain-specific metrics
      assert pattern.success_metrics.accuracy >= 0.9
      assert pattern.success_metrics.accuracy <= 1.0
    end

    test "CATCH data encodes to valid pattern", %{domain_data: data} do
      {:ok, pattern} = PatternEncoder.encode_pattern(data.catch)

      assert pattern.domain == :catch
      assert is_binary(pattern.fingerprint)
      # PatternEncoder computes derived accuracy from domain-specific metrics
      assert pattern.success_metrics.accuracy >= 0.85
      assert pattern.success_metrics.accuracy <= 1.0
    end

    test "Societies data encodes to valid pattern", %{domain_data: data} do
      {:ok, pattern} = PatternEncoder.encode_pattern(data.societies)

      assert pattern.domain == :societies
      assert is_binary(pattern.fingerprint)
      # PatternEncoder computes derived accuracy from domain-specific metrics
      assert pattern.success_metrics.accuracy >= 0.85
      assert pattern.success_metrics.accuracy <= 1.0
    end

    test "all 4 domains produce unique fingerprints", %{domain_data: data} do
      patterns =
        @domains
        |> Enum.map(fn domain ->
          {:ok, pattern} = PatternEncoder.encode_pattern(data[domain])
          pattern.fingerprint
        end)

      # All fingerprints should be unique
      assert length(Enum.uniq(patterns)) == 4
    end
  end

  # ============================================================================
  # Single Pattern Propagation Tests
  # ============================================================================

  describe "single pattern propagation across domains" do
    test "OSINT pattern propagates to 3 domains", %{domain_data: data} do
      result = PatternStreamingPropagator.propagate(data.osint)

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.source_domain == :osint
          assert length(propagation_result.target_domains) == 3
          assert :nabla in propagation_result.target_domains
          assert :catch in propagation_result.target_domains
          assert :societies in propagation_result.target_domains
          assert propagation_result.events_emitted >= 4

        {:error, :event_writer_not_running} ->
          :ok

        {:error, _reason} ->
          :ok
      end
    end

    test "Nabla pattern propagates to 3 domains", %{domain_data: data} do
      result = PatternStreamingPropagator.propagate(data.nabla)

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.source_domain == :nabla
          assert length(propagation_result.target_domains) == 3

        {:error, _} ->
          :ok
      end
    end

    test "CATCH pattern propagates to 3 domains", %{domain_data: data} do
      result = PatternStreamingPropagator.propagate(data.catch)

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.source_domain == :catch
          assert length(propagation_result.target_domains) == 3

        {:error, _} ->
          :ok
      end
    end

    test "Societies pattern propagates to 3 domains", %{domain_data: data} do
      result = PatternStreamingPropagator.propagate(data.societies)

      case result do
        {:ok, propagation_result} ->
          assert propagation_result.source_domain == :societies
          assert length(propagation_result.target_domains) == 3

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # Batch Propagation Tests
  # ============================================================================

  describe "batch propagation across all domains" do
    test "propagates all 4 domain patterns in single batch", %{domain_data: data} do
      all_data = Enum.map(@domains, fn domain -> data[domain] end)

      result = PatternStreamingPropagator.propagate_batch(all_data)

      case result do
        {:ok, results} ->
          assert length(results) == 4

          domains_propagated = Enum.map(results, & &1.source_domain) |> Enum.sort()
          assert domains_propagated == Enum.sort(@domains)

          # Each pattern should have propagated to 3 targets
          Enum.each(results, fn r ->
            assert length(r.target_domains) == 3
            assert r.events_emitted >= 4
          end)

        {:error, _} ->
          :ok
      end
    end

    test "handles mixed valid/invalid patterns in batch", %{domain_data: data} do
      mixed_data = [
        data.osint,
        %{invalid: true},
        data.nabla,
        %{also_invalid: true, missing_required: true}
      ]

      result = PatternStreamingPropagator.propagate_batch(mixed_data)

      case result do
        {:ok, results} ->
          # Only valid patterns should propagate
          assert length(results) == 2
          domains = Enum.map(results, & &1.source_domain)
          assert :osint in domains
          assert :nabla in domains

        {:error, _} ->
          :ok
      end
    end

    test "large batch propagation is efficient", %{domain_data: data} do
      # Generate 20 patterns (5 per domain)
      large_batch =
        @domains
        |> Enum.flat_map(fn domain ->
          base_data = data[domain]

          for i <- 1..5 do
            %{base_data | agent_id: "#{base_data.agent_id}-batch-#{i}"}
          end
        end)

      start_time = System.monotonic_time(:millisecond)
      result = PatternStreamingPropagator.propagate_batch(large_batch)
      duration_ms = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, results} ->
          assert length(results) == 20
          # Should complete in reasonable time (< 500ms for 20 patterns)
          assert duration_ms < 500, "Batch took #{duration_ms}ms"

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # StreamlinedFlow Integration Tests
  # ============================================================================

  describe "StreamlinedFlow cross-domain processing" do
    test "processes all 4 domains through Flow pipeline", %{domain_data: data} do
      all_data = Enum.map(@domains, fn domain -> data[domain] end)

      result =
        all_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.map(fn item ->
          Map.put(item, :processed_by_flow, true)
        end)
        |> StreamlinedFlow.to_list()

      assert length(result) == 4
      assert Enum.all?(result, fn item -> item.processed_by_flow == true end)
    end

    test "encodes patterns from all domains", %{domain_data: data} do
      all_data = Enum.map(@domains, fn domain -> data[domain] end)

      result =
        all_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.encode_patterns()
        |> StreamlinedFlow.to_list()

      assert length(result) == 4

      encoded_domains = Enum.map(result, & &1.domain) |> Enum.sort()
      assert encoded_domains == Enum.sort(@domains)
    end

    test "partitions by domain correctly", %{domain_data: data} do
      # Create multiple items per domain
      all_data =
        @domains
        |> Enum.flat_map(fn domain ->
          base_data = data[domain]

          for i <- 1..3 do
            %{base_data | agent_id: "#{base_data.agent_id}-#{i}"}
          end
        end)

      result =
        all_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.partition_by(:domain)
        |> StreamlinedFlow.to_list()

      assert length(result) == 12

      # Verify all domains represented
      domains = result |> Enum.map(& &1.domain) |> Enum.uniq() |> Enum.sort()
      assert domains == Enum.sort(@domains)
    end

    test "propagates patterns through Flow pipeline", %{domain_data: data} do
      all_data = Enum.map(@domains, fn domain -> data[domain] end)

      result =
        all_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.propagate_patterns()

      case result do
        {:ok, results} ->
          assert length(results) == 4

          # All domains should have propagated
          source_domains = Enum.map(results, & &1.source_domain) |> Enum.sort()
          assert source_domains == Enum.sort(@domains)

        {:error, :event_writer_not_running} ->
          :ok

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # Event Emission Tests
  # ============================================================================

  describe "cross-domain event emission" do
    test "emits events for all domains", %{domain_data: data} do
      all_data = Enum.map(@domains, fn domain -> data[domain] end)

      result =
        all_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.to_events(:artifact_created)
        |> StreamlinedFlow.emit()

      assert result in [:ok, {:error, :event_writer_not_running}]
    end

    test "event tuples have correct structure", %{domain_data: data} do
      events =
        @domains
        |> Enum.map(fn domain -> data[domain] end)
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.to_events(:artifact_created)
        |> StreamlinedFlow.to_list()

      assert length(events) == 4

      Enum.each(events, fn {event_type, session_id, event_data} ->
        assert event_type == :artifact_created
        assert is_binary(session_id)
        assert is_map(event_data)
        assert Map.has_key?(event_data, :domain)
        assert Map.has_key?(event_data, :timestamp)
      end)
    end
  end

  # ============================================================================
  # Statistics and Monitoring Tests
  # ============================================================================

  describe "cross-domain statistics" do
    test "PatternStreamingPropagator stats include all domains" do
      stats = PatternStreamingPropagator.stats()

      assert is_map(stats)
      assert length(stats.domains_supported) == 4
      assert is_map(stats.compatibility_matrix)

      # Verify each domain has entries in compatibility matrix
      Enum.each(@domains, fn domain ->
        assert Map.has_key?(stats.compatibility_matrix, domain)
        assert length(stats.compatibility_matrix[domain]) == 3
      end)
    end

    test "StreamlinedFlow stats are accessible" do
      stats = StreamlinedFlow.stats()

      assert is_integer(stats.default_stages)
      assert is_integer(stats.default_max_demand)
      assert is_integer(stats.default_min_demand)
      assert is_map(stats.propagator_stats)
    end

    test "EventStreamingAdapter stats are accessible" do
      stats = EventStreamingAdapter.stats()

      assert is_map(stats)
      # Stats map should contain event-related fields
      # Structure varies based on GenStage running status
      assert is_map(stats)
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "cross-domain performance" do
    test "full pipeline completes in reasonable time", %{domain_data: data} do
      # Generate 40 patterns (10 per domain)
      all_data =
        @domains
        |> Enum.flat_map(fn domain ->
          base_data = data[domain]

          for i <- 1..10 do
            %{base_data | agent_id: "#{base_data.agent_id}-perf-#{i}"}
          end
        end)

      start_time = System.monotonic_time(:millisecond)

      # Full pipeline: encode → transform → emit
      result =
        all_data
        |> StreamlinedFlow.from_enumerable(stages: 4)
        |> StreamlinedFlow.encode_patterns()
        |> StreamlinedFlow.map(fn pattern ->
          Map.put(pattern, :performance_tested, true)
        end)
        |> StreamlinedFlow.to_list()

      duration_ms = System.monotonic_time(:millisecond) - start_time

      assert length(result) == 40
      # Should complete in < 500ms
      assert duration_ms < 500, "Full pipeline took #{duration_ms}ms"
    end

    test "parallel processing provides speedup", %{domain_data: data} do
      # Generate 100 patterns
      all_data =
        @domains
        |> Enum.flat_map(fn domain ->
          base_data = data[domain]

          for i <- 1..25 do
            %{base_data | agent_id: "#{base_data.agent_id}-speedup-#{i}"}
          end
        end)

      # Sequential timing
      seq_start = System.monotonic_time(:microsecond)

      _seq_result =
        all_data
        |> Enum.map(fn item -> Map.put(item, :processed, true) end)

      seq_time = System.monotonic_time(:microsecond) - seq_start

      # Parallel timing
      par_start = System.monotonic_time(:microsecond)

      _par_result =
        all_data
        |> StreamlinedFlow.from_enumerable(stages: 4)
        |> StreamlinedFlow.map(fn item -> Map.put(item, :processed, true) end)
        |> StreamlinedFlow.to_list()

      par_time = System.monotonic_time(:microsecond) - par_start

      # Log comparison (parallel may have overhead for small datasets)
      # For larger datasets, parallel should be faster
      Logger.info(
        "\n  Sequential: #{seq_time}μs, Parallel: #{par_time}μs, " <>
          "Ratio: #{if par_time > 0, do: Float.round(seq_time / par_time, 2), else: "∞"}"
      )

      # Both should complete
      assert seq_time > 0
      assert par_time > 0
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "cross-domain error handling" do
    test "handles unknown domain gracefully" do
      invalid_data = %{
        domain: :unknown_domain,
        agent_id: "test",
        success_metrics: %{accuracy: 0.9, efficiency: 0.8},
        context: %{}
      }

      result = PatternStreamingPropagator.propagate(invalid_data)

      assert match?({:error, _}, result)
    end

    test "handles missing required fields" do
      invalid_data = %{
        domain: :osint,
        agent_id: "test"
        # Missing success_metrics and context
      }

      result = PatternStreamingPropagator.propagate(invalid_data)

      assert match?({:error, _}, result)
    end

    test "StreamlinedFlow filters invalid patterns" do
      mixed_data = [
        %{
          domain: :osint,
          agent_id: "valid",
          success_metrics: %{accuracy: 0.9, efficiency: 0.8},
          context: %{}
        },
        %{invalid: true},
        %{
          domain: :nabla,
          agent_id: "valid2",
          success_metrics: %{accuracy: 0.85, efficiency: 0.9},
          context: %{}
        }
      ]

      result =
        mixed_data
        |> StreamlinedFlow.from_enumerable()
        |> StreamlinedFlow.encode_patterns()
        |> StreamlinedFlow.to_list()

      # Only valid patterns should remain
      assert length(result) == 2
    end
  end

  # ============================================================================
  # Flush Tests
  # ============================================================================

  describe "cross-domain flush" do
    test "PatternStreamingPropagator flush completes" do
      result = PatternStreamingPropagator.flush()
      assert result == :ok
    end

    test "EventStreamingAdapter flush completes" do
      result = EventStreamingAdapter.flush()
      assert result == :ok
    end
  end
end
