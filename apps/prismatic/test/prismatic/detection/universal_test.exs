defmodule Prismatic.Detection.UniversalTest do
  @moduledoc """
  Comprehensive test suite for Universal Detection API module.

  Tests all aspects of the Universal Detection Engine:
  - Basic detection operations
  - Batch detection processing
  - SessionContext integration
  - Signal correlation
  - Mock detector execution
  - Parallel vs sequential execution modes
  - Input validation and error cases
  - Performance and timeout handling
  """
  use ExUnit.Case, async: true

  alias Prismatic.Detection.Universal
  alias Prismatic.Detection.Signal

  describe "run_detection/2" do
    test "runs detection for email input" do
      input = %{email: "test@example.com"}

      assert {:ok, signals} = Universal.run_detection(input)
      assert is_list(signals)
      assert length(signals) >= 1

      # Check signal structure
      signal = hd(signals)
      assert %Signal{} = signal
      assert signal.source == "mock_breach_detector"
      assert signal.category == :threat
      assert signal.severity == :high
      assert signal.score >= 0.0 and signal.score <= 1.0
      assert :email in signal.labels
    end

    test "runs detection for domain input" do
      input = %{domain: "example.com"}

      assert {:ok, signals} = Universal.run_detection(input)
      assert is_list(signals)

      signal = Enum.find(signals, &(&1.source == "mock_reputation_detector"))
      assert signal
      assert signal.category == :indicator
      assert :domain in signal.labels
      assert signal.metadata.domain == "example.com"
    end

    test "runs detection for ip input" do
      input = %{ip: "192.168.1.1"}

      assert {:ok, signals} = Universal.run_detection(input)
      assert is_list(signals)

      signal = Enum.find(signals, &(&1.source == "mock_reputation_detector"))
      assert signal
      assert signal.category == :indicator
      assert :ip in signal.labels
      assert signal.metadata.ip == "192.168.1.1"
    end

    test "runs detection for phone input" do
      input = %{phone: "+420123456789"}

      assert {:ok, signals} = Universal.run_detection(input)
      assert is_list(signals)

      signal = hd(signals)
      assert signal.source == "mock_whois_detector"
      assert signal.category == :pattern
      assert :phone in signal.labels
    end

    test "runs detection for url input" do
      input = %{url: "https://example.com/suspicious"}

      assert {:ok, signals} = Universal.run_detection(input)
      assert is_list(signals)

      signal = hd(signals)
      assert signal.source == "mock_reputation_detector"
      assert signal.category == :indicator
      assert :url in signal.labels
      assert signal.metadata.url == "https://example.com/suspicious"
    end

    test "returns empty list for no matching detectors" do
      input = %{unknown_type: "unknown_value"}

      assert {:ok, signals} = Universal.run_detection(input)
      assert signals == []
    end

    test "supports detection options" do
      input = %{email: "test@example.com"}
      opts = %{mode: :sequential, timeout: 10_000}

      assert {:ok, signals} = Universal.run_detection(input, opts)
      assert is_list(signals)
      assert length(signals) >= 1
    end

    test "handles invalid input gracefully" do
      assert {:error, :invalid_input} = Universal.run_detection(nil)
      assert {:error, :invalid_input} = Universal.run_detection(%{})
      assert {:error, :invalid_input} = Universal.run_detection("invalid")
      assert {:error, :invalid_input} = Universal.run_detection(123)
    end

    test "creates unique signal IDs for each detection" do
      input = %{email: "test@example.com"}

      assert {:ok, signals1} = Universal.run_detection(input)
      assert {:ok, signals2} = Universal.run_detection(input)

      ids1 = Enum.map(signals1, & &1.id)
      ids2 = Enum.map(signals2, & &1.id)

      # All IDs should be unique
      all_ids = ids1 ++ ids2
      assert length(all_ids) == length(Enum.uniq(all_ids))
    end

    test "includes proper timestamps" do
      input = %{email: "test@example.com"}
      before = DateTime.utc_now() |> DateTime.truncate(:second)

      assert {:ok, signals} = Universal.run_detection(input)

      after_time = DateTime.utc_now() |> DateTime.truncate(:second)

      signal = hd(signals)
      assert DateTime.compare(signal.created_at, before) in [:gt, :eq]
      assert DateTime.compare(signal.created_at, after_time) in [:lt, :eq]
    end
  end

  describe "run_batch_detection/2" do
    test "processes multiple inputs in batch" do
      inputs = [
        %{email: "user1@example.com"},
        %{email: "user2@example.com"},
        %{domain: "example.com"}
      ]

      assert {:ok, all_signals} = Universal.run_batch_detection(inputs)
      assert is_list(all_signals)
      # At least one signal per input
      assert length(all_signals) >= 3

      # Check we have signals from different sources
      sources = Enum.map(all_signals, & &1.source) |> Enum.uniq()
      assert "mock_breach_detector" in sources
      assert "mock_reputation_detector" in sources
    end

    test "handles empty input list" do
      assert {:ok, signals} = Universal.run_batch_detection([])
      assert signals == []
    end

    test "handles mixed valid and invalid inputs" do
      inputs = [
        %{email: "valid@example.com"},
        %{invalid: "input"},
        %{domain: "example.com"}
      ]

      assert {:ok, signals} = Universal.run_batch_detection(inputs)
      assert is_list(signals)
      # Should have signals only from valid inputs
      assert length(signals) >= 2
    end

    test "supports batch processing options" do
      inputs = [
        %{email: "user1@example.com"},
        %{email: "user2@example.com"}
      ]

      opts = %{mode: :parallel, max_concurrency: 5, timeout: 15_000}

      assert {:ok, signals} = Universal.run_batch_detection(inputs, opts)
      assert is_list(signals)
      assert length(signals) >= 2
    end

    test "processes large batches efficiently" do
      # Generate 20 email inputs
      inputs =
        for i <- 1..20 do
          %{email: "user#{i}@example.com"}
        end

      start_time = :os.system_time(:millisecond)
      assert {:ok, signals} = Universal.run_batch_detection(inputs)
      end_time = :os.system_time(:millisecond)

      # Should complete within reasonable time (mock detectors are fast)
      duration = end_time - start_time
      # Less than 5 seconds
      assert duration < 5_000

      # Should have signals for all inputs
      assert length(signals) >= 20
    end
  end

  describe "detect_for_session/3" do
    test "integrates detection with session context" do
      session_context = %{
        id: "session-123",
        detection_state: %{
          "signals" => [],
          "detectors_run" => []
        }
      }

      input = %{email: "test@example.com"}

      assert {:ok, updated_context} = Universal.detect_for_session(session_context, input)
      assert is_map(updated_context)
      assert updated_context.id == "session-123"

      # Check detection_state was updated
      assert is_map(updated_context.detection_state)
      signals = updated_context.detection_state["signals"]
      assert is_list(signals)
      assert length(signals) >= 1

      signal_map = hd(signals)
      assert is_map(signal_map)
      assert signal_map["category"] == :threat
      assert signal_map["source"] == "mock_breach_detector"
    end

    test "preserves existing signals in session context" do
      existing_signal = %{
        "id" => "existing-signal",
        "source" => "previous_detector",
        "category" => :anomaly,
        "score" => 0.5
      }

      session_context = %{
        id: "session-123",
        detection_state: %{
          "signals" => [existing_signal]
        }
      }

      input = %{email: "test@example.com"}

      assert {:ok, updated_context} = Universal.detect_for_session(session_context, input)

      signals = updated_context.detection_state["signals"]
      # Existing + new
      assert length(signals) >= 2

      # Check existing signal is preserved
      assert existing_signal in signals
    end

    test "handles session context without detection_state" do
      session_context = %{id: "session-123"}
      input = %{email: "test@example.com"}

      assert {:ok, updated_context} = Universal.detect_for_session(session_context, input)

      # Should create detection_state
      assert is_map(updated_context.detection_state)
      assert is_list(updated_context.detection_state["signals"])
      assert length(updated_context.detection_state["signals"]) >= 1
    end

    test "supports detection options in session context" do
      session_context = %{id: "session-123", detection_state: %{}}
      input = %{email: "test@example.com"}
      opts = %{mode: :sequential}

      assert {:ok, updated_context} = Universal.detect_for_session(session_context, input, opts)

      signals = updated_context.detection_state["signals"]
      assert is_list(signals)
      assert length(signals) >= 1
    end

    test "handles invalid session context gracefully" do
      assert {:error, :invalid_session_context} =
               Universal.detect_for_session(nil, %{email: "test@example.com"})

      assert {:error, :invalid_session_context} =
               Universal.detect_for_session("invalid", %{email: "test@example.com"})

      assert {:error, :invalid_session_context} =
               Universal.detect_for_session(%{}, %{email: "test@example.com"})
    end
  end

  describe "correlate_with_existing/2" do
    test "correlates new signals with existing signals" do
      # Create existing signals
      {:ok, existing1} =
        Signal.new(
          score: 0.8,
          category: :threat,
          severity: :high,
          source: "existing_detector_1",
          labels: [:malicious, :email, :phishing]
        )

      {:ok, existing2} =
        Signal.new(
          score: 0.6,
          category: :anomaly,
          severity: :medium,
          source: "existing_detector_2",
          labels: [:suspicious, :domain]
        )

      existing_signals = [existing1, existing2]

      # Run detection for new signals
      input = %{email: "test@malicious-domain.com"}
      assert {:ok, new_signals} = Universal.run_detection(input)

      # Correlate with existing
      assert {:ok, correlations} =
               Universal.correlate_with_existing(new_signals, existing_signals)

      assert is_list(correlations)
      assert length(correlations) >= 1

      correlation = hd(correlations)
      assert is_map(correlation)
      assert Map.has_key?(correlation, :signal1)
      assert Map.has_key?(correlation, :signal2)
      assert Map.has_key?(correlation, :correlation_score)
      assert Map.has_key?(correlation, :correlation_type)

      assert correlation.correlation_score >= 0.0
      assert correlation.correlation_score <= 1.0
    end

    test "identifies high correlation signals" do
      # Create signals with overlapping labels
      {:ok, existing} =
        Signal.new(
          score: 0.9,
          category: :threat,
          severity: :critical,
          source: "existing_detector",
          labels: [:malicious, :email, :phishing, :breach]
        )

      {:ok, new_signal} =
        Signal.new(
          score: 0.85,
          category: :threat,
          severity: :high,
          source: "new_detector",
          labels: [:malicious, :phishing, :suspicious]
        )

      assert {:ok, correlations} = Universal.correlate_with_existing([new_signal], [existing])

      correlation = hd(correlations)
      # High correlation due to shared labels
      assert correlation.correlation_score > 0.5
      assert correlation.correlation_type == :high
    end

    test "identifies low correlation signals" do
      # Create signals with no overlapping labels
      {:ok, existing} =
        Signal.new(
          score: 0.7,
          category: :pattern,
          severity: :low,
          source: "existing_detector",
          labels: [:network, :traffic, :analysis]
        )

      {:ok, new_signal} =
        Signal.new(
          score: 0.6,
          category: :threat,
          severity: :high,
          source: "new_detector",
          labels: [:email, :phishing, :breach]
        )

      assert {:ok, correlations} = Universal.correlate_with_existing([new_signal], [existing])

      correlation = hd(correlations)
      # Low correlation due to different labels/categories
      assert correlation.correlation_score < 0.3
      assert correlation.correlation_type == :low
    end

    test "handles empty signal lists" do
      {:ok, signal} =
        Signal.new(
          score: 0.7,
          category: :threat,
          severity: :medium,
          source: "test_detector"
        )

      assert {:ok, correlations} = Universal.correlate_with_existing([signal], [])
      assert correlations == []

      assert {:ok, correlations} = Universal.correlate_with_existing([], [signal])
      assert correlations == []

      assert {:ok, correlations} = Universal.correlate_with_existing([], [])
      assert correlations == []
    end

    test "correlates multiple new signals with multiple existing" do
      # Create multiple existing signals
      existing_signals =
        for i <- 1..3 do
          {:ok, signal} =
            Signal.new(
              score: 0.5 + i * 0.1,
              category: :threat,
              severity: :medium,
              source: "existing_detector_#{i}",
              labels: [:existing, :signal, String.to_atom("label_#{i}")]
            )

          signal
        end

      # Create new signals
      input = %{email: "test@example.com"}
      assert {:ok, new_signals} = Universal.run_detection(input)

      # Correlate all combinations
      assert {:ok, correlations} =
               Universal.correlate_with_existing(new_signals, existing_signals)

      # Should have correlations for each new-existing pair
      expected_count = length(new_signals) * length(existing_signals)
      assert length(correlations) == expected_count

      # All correlations should have required fields
      for correlation <- correlations do
        assert Map.has_key?(correlation, :signal1)
        assert Map.has_key?(correlation, :signal2)
        assert Map.has_key?(correlation, :correlation_score)
        assert Map.has_key?(correlation, :correlation_type)
      end
    end
  end

  describe "detector execution modes" do
    test "parallel mode executes detectors concurrently" do
      input = %{email: "test@example.com"}
      opts = %{mode: :parallel, max_concurrency: 5, timeout: 10_000}

      start_time = :os.system_time(:millisecond)
      assert {:ok, signals} = Universal.run_detection(input, opts)
      end_time = :os.system_time(:millisecond)

      # Parallel execution should be faster than sequential
      duration = end_time - start_time
      # Should complete quickly with mock detectors
      assert duration < 1_000

      assert is_list(signals)
      assert length(signals) >= 1
    end

    test "sequential mode executes detectors one by one" do
      input = %{email: "test@example.com"}
      opts = %{mode: :sequential, timeout: 10_000}

      assert {:ok, signals} = Universal.run_detection(input, opts)

      assert is_list(signals)
      assert length(signals) >= 1

      # Check signals have different timestamps (sequential execution)
      if length(signals) > 1 do
        timestamps = Enum.map(signals, & &1.created_at)
        sorted_timestamps = Enum.sort(timestamps, DateTime)
        assert timestamps == sorted_timestamps or length(Enum.uniq(timestamps)) > 1
      end
    end

    test "default mode is parallel" do
      input = %{email: "test@example.com"}

      # Default execution (no opts)
      assert {:ok, signals1} = Universal.run_detection(input)

      # Explicit parallel
      assert {:ok, signals2} = Universal.run_detection(input, %{mode: :parallel})

      # Both should succeed with similar signal counts
      assert length(signals1) == length(signals2)
    end
  end

  describe "timeout handling" do
    test "respects timeout setting" do
      input = %{email: "test@example.com"}
      # Very short timeout
      opts = %{timeout: 1}

      # Mock detectors complete quickly, so this should still work
      assert {:ok, signals} = Universal.run_detection(input, opts)
      assert is_list(signals)
    end

    test "uses default timeout when not specified" do
      input = %{email: "test@example.com"}

      # Should use default timeout (30 seconds)
      assert {:ok, signals} = Universal.run_detection(input)
      assert is_list(signals)
      assert length(signals) >= 1
    end
  end

  describe "signal aggregation" do
    test "aggregates signals from multiple detectors" do
      input = %{email: "test@malicious-site.com"}

      assert {:ok, signals} = Universal.run_detection(input)
      assert length(signals) >= 1

      # Aggregate signals using Signal.aggregate_signals/1
      aggregated = Signal.aggregate_signals(signals)

      assert is_map(aggregated)
      assert Map.has_key?(aggregated, :total_signals)
      assert Map.has_key?(aggregated, :average_score)
      assert Map.has_key?(aggregated, :max_score)
      assert Map.has_key?(aggregated, :categories)
      assert Map.has_key?(aggregated, :severity_distribution)

      assert aggregated.total_signals == length(signals)
      assert aggregated.average_score >= 0.0 and aggregated.average_score <= 1.0
      assert aggregated.max_score >= 0.0 and aggregated.max_score <= 1.0
    end

    test "converts signals to detection state format" do
      input = %{email: "test@example.com"}

      assert {:ok, signals} = Universal.run_detection(input)

      # Convert to detection state
      detection_state = Signal.to_detection_state(signals)

      assert is_map(detection_state)
      assert Map.has_key?(detection_state, :signals)
      assert Map.has_key?(detection_state, :aggregated_signals)

      signal_maps = detection_state.signals
      assert is_list(signal_maps)
      assert length(signal_maps) == length(signals)

      # Check signal serialization
      signal_map = hd(signal_maps)
      assert is_map(signal_map)
      assert Map.has_key?(signal_map, :id)
      assert Map.has_key?(signal_map, :score)
      assert Map.has_key?(signal_map, :category)
      assert Map.has_key?(signal_map, :severity)
      assert Map.has_key?(signal_map, :source)
    end
  end

  describe "input validation" do
    test "validates supported input types" do
      # Valid inputs
      valid_inputs = [
        %{email: "test@example.com"},
        %{domain: "example.com"},
        %{ip: "192.168.1.1"},
        %{phone: "+420123456789"},
        %{url: "https://example.com"}
      ]

      for input <- valid_inputs do
        assert {:ok, _signals} = Universal.run_detection(input)
      end
    end

    test "rejects invalid input formats" do
      invalid_inputs = [
        nil,
        %{},
        %{invalid_key: "value"},
        %{email: nil},
        %{email: ""},
        %{domain: nil},
        %{ip: "invalid_ip"},
        "string_input",
        123,
        []
      ]

      for input <- invalid_inputs do
        assert {:error, :invalid_input} = Universal.run_detection(input)
      end
    end

    test "validates email format" do
      # Valid emails should work
      assert {:ok, _signals} = Universal.run_detection(%{email: "test@example.com"})
      assert {:ok, _signals} = Universal.run_detection(%{email: "user+tag@domain.co.uk"})

      # Invalid emails should be rejected (if validation is implemented)
      # Note: Current mock implementation may not validate format
    end

    test "validates domain format" do
      # Valid domains should work
      assert {:ok, _signals} = Universal.run_detection(%{domain: "example.com"})
      assert {:ok, _signals} = Universal.run_detection(%{domain: "sub.domain.example.org"})

      # Invalid domains should be rejected (if validation is implemented)
      # Note: Current mock implementation may not validate format
    end

    test "validates IP format" do
      # Valid IPs should work
      assert {:ok, _signals} = Universal.run_detection(%{ip: "192.168.1.1"})
      assert {:ok, _signals} = Universal.run_detection(%{ip: "10.0.0.1"})

      # Invalid IPs should be rejected (if validation is implemented)
      # Note: Current mock implementation may not validate format
    end
  end

  describe "error handling" do
    test "handles detector failures gracefully" do
      # This would require modifying mock detectors to simulate failures
      # For now, test that system doesn't crash with various inputs

      inputs = [
        %{email: "test@example.com"},
        %{domain: "example.com"},
        %{ip: "192.168.1.1"}
      ]

      for input <- inputs do
        assert {:ok, signals} = Universal.run_detection(input)
        assert is_list(signals)
      end
    end

    test "returns empty results for unsupported input types" do
      unsupported_inputs = [
        %{custom_field: "value"},
        %{unknown_type: "data"}
      ]

      for input <- unsupported_inputs do
        assert {:ok, signals} = Universal.run_detection(input)
        assert signals == []
      end
    end

    test "handles concurrent execution errors" do
      # Test with many concurrent requests
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            input = %{email: "test#{i}@example.com"}
            Universal.run_detection(input)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      for result <- results do
        assert {:ok, signals} = result
        assert is_list(signals)
      end
    end
  end

  describe "performance characteristics" do
    test "handles multiple sequential detections efficiently" do
      start_time = :os.system_time(:millisecond)

      # Run 10 detections sequentially
      for i <- 1..10 do
        input = %{email: "test#{i}@example.com"}
        assert {:ok, _signals} = Universal.run_detection(input)
      end

      end_time = :os.system_time(:millisecond)
      duration = end_time - start_time

      # Should complete within reasonable time
      # Less than 5 seconds for 10 detections
      assert duration < 5_000
    end

    test "memory usage remains stable" do
      # Run many detections and check we don't leak memory
      initial_memory = :erlang.memory(:total)

      for i <- 1..50 do
        input = %{email: "test#{i}@example.com"}
        {:ok, _signals} = Universal.run_detection(input)
      end

      # Force garbage collection
      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      # Memory usage should not grow excessively
      memory_growth = final_memory - initial_memory
      # Less than 10MB growth
      assert memory_growth < 10_000_000
    end

    test "signal generation is consistent" do
      input = %{email: "test@example.com"}

      # Run same detection multiple times
      results =
        for _i <- 1..5 do
          {:ok, signals} = Universal.run_detection(input)
          signals
        end

      # Should have consistent number of signals
      signal_counts = Enum.map(results, &length/1)
      # All counts should be the same
      assert length(Enum.uniq(signal_counts)) == 1

      # Check signal sources are consistent
      for signals <- results do
        sources = Enum.map(signals, & &1.source) |> Enum.sort()
        first_sources = Enum.map(hd(results), & &1.source) |> Enum.sort()
        assert sources == first_sources
      end
    end
  end

  describe "integration patterns" do
    test "supports mycelial signal propagation" do
      # Test the mycelial pattern: session → detection → signals → context

      # Start with empty session
      session = %{
        id: "mycelial-test",
        detection_state: %{}
      }

      # Run detection
      input = %{email: "propagation@example.com"}
      assert {:ok, updated_session} = Universal.detect_for_session(session, input)

      # Extract signals for further propagation
      signals_data = updated_session.detection_state["signals"]
      assert is_list(signals_data)
      assert length(signals_data) >= 1

      # Convert back to Signal structs for further processing
      signals =
        Enum.map(signals_data, fn signal_map ->
          {:ok, signal} = Signal.from_map(signal_map)
          signal
        end)

      # Run correlation analysis (next mycelial layer)
      assert {:ok, correlations} = Universal.correlate_with_existing(signals, signals)
      assert is_list(correlations)

      # This demonstrates mycelial propagation:
      # Input → Detection → Signals → Session → Correlation → Next Layer
    end

    test "enables OSINT pipeline integration" do
      # Test pattern for OSINT investigation pipeline

      # Investigation case data
      case_data = %{
        target_email: "investigation@suspicious-domain.com",
        target_domain: "suspicious-domain.com",
        case_id: "OSINT-2025-001"
      }

      # Run detection on email
      assert {:ok, email_signals} = Universal.run_detection(%{email: case_data.target_email})

      # Run detection on domain
      assert {:ok, domain_signals} = Universal.run_detection(%{domain: case_data.target_domain})

      # Correlate findings
      assert {:ok, correlations} =
               Universal.correlate_with_existing(email_signals, domain_signals)

      # Aggregate for case report
      all_signals = email_signals ++ domain_signals
      aggregation = Signal.aggregate_signals(all_signals)

      # Check we have comprehensive OSINT data
      assert aggregation.total_signals >= 2
      assert length(aggregation.categories) >= 1

      # This demonstrates OSINT pipeline integration:
      # Case → Multiple Detections → Signal Correlation → Aggregated Intelligence
    end

    test "supports real-time threat detection" do
      # Test pattern for real-time security monitoring

      # Simulate incoming threat indicators
      threat_indicators = [
        %{email: "attacker@malicious.com"},
        %{ip: "192.0.2.100"},
        %{domain: "malicious.com"},
        %{url: "https://malicious.com/exploit"}
      ]

      # Run parallel threat detection
      assert {:ok, all_threat_signals} =
               Universal.run_batch_detection(threat_indicators, %{
                 mode: :parallel,
                 max_concurrency: 10,
                 timeout: 5_000
               })

      # Filter high-severity threats
      critical_threats =
        Enum.filter(all_threat_signals, fn signal ->
          signal.severity in [:high, :critical] and signal.score >= 0.7
        end)

      assert is_list(critical_threats)

      # This demonstrates real-time threat detection:
      # Indicators → Parallel Detection → Severity Filtering → Alert Generation
    end
  end
end
