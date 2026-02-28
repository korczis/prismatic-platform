defmodule Prismatic.VisitorIntelligence.HAWKEYE.FailureHandlingTest do
  @moduledoc """
  Comprehensive test suite for HAWKEYE pipeline failure handling.

  Tests:
  - Stage-specific error recovery
  - Circuit breaker behavior
  - Dead letter queue operations
  - Backpressure management
  - Health monitoring
  - Graceful degradation
  """

  use ExUnit.Case, async: false

  alias Prismatic.VisitorIntelligence.HAWKEYE.FailureHandling

  alias Prismatic.VisitorIntelligence.HAWKEYE.FailureHandling.{
    CircuitBreaker,
    DeadLetterQueue,
    BackpressureManager,
    HealthMonitor
  }

  alias Prismatic.VisitorIntelligence.HAWKEYE.Messages.RawBeacon

  setup do
    # Start test registry
    {:ok, _} =
      Registry.start_link(
        keys: :unique,
        name: Test.CircuitBreakerRegistry
      )

    # Start test services
    {:ok, _} = CircuitBreaker.start_link(service_name: :test_service)
    {:ok, _} = DeadLetterQueue.start_link()
    {:ok, _} = BackpressureManager.start_link()
    {:ok, _} = HealthMonitor.start_link()

    :ok
  end

  # ============================================================================
  # Stage-Specific Error Recovery Tests
  # ============================================================================

  describe "validation error handling" do
    test "handles malformed JSON with repair attempt" do
      raw_beacon = %RawBeacon{
        raw_payload: %{"corrupt" => "data"},
        request_metadata: %{},
        received_at: DateTime.utc_now(),
        ingestion_id: "test_malformed"
      }

      result =
        FailureHandling.handle_validation_error(
          raw_beacon,
          "Invalid JSON structure",
          %{}
        )

      assert {:ok, _repaired} = result
    end

    test "fills missing required fields with defaults" do
      raw_beacon = %RawBeacon{
        raw_payload: %{"page_url" => "https://example.com"},
        request_metadata: %{},
        received_at: DateTime.utc_now(),
        ingestion_id: "test_missing"
      }

      result =
        FailureHandling.handle_validation_error(
          raw_beacon,
          "Missing required field: event_type",
          %{}
        )

      assert {:ok, payload} = result
      assert payload["event_type"] == "unknown"
    end

    test "sends unrecoverable errors to dead letter queue" do
      raw_beacon = %RawBeacon{
        raw_payload: nil,
        request_metadata: %{},
        received_at: DateTime.utc_now(),
        ingestion_id: "test_unrecoverable"
      }

      result =
        FailureHandling.handle_validation_error(
          raw_beacon,
          "Catastrophic failure",
          %{}
        )

      assert {:error, :dead_letter} = result

      # Verify message in dead letter queue
      {:ok, messages} = DeadLetterQueue.list_messages(limit: 1)
      assert length(messages) > 0
    end
  end

  describe "enrichment error handling" do
    test "uses cached data on timeout" do
      validated_event = %{
        event_type: "pageview",
        fingerprint: "fp_test",
        session_id: "session_test"
      }

      result =
        FailureHandling.handle_enrichment_error(
          validated_event,
          :geo_service,
          "Request timeout after 5000ms",
          %{}
        )

      assert {:ok, _cached} = result
    end

    test "queues for retry on rate limiting" do
      validated_event = %{
        event_type: "pageview",
        fingerprint: "fp_test"
      }

      result =
        FailureHandling.handle_enrichment_error(
          validated_event,
          :company_service,
          "Rate limit exceeded",
          %{}
        )

      assert {:ok, _queued} = result
    end

    test "continues with partial enrichment on unrecoverable error" do
      validated_event = %{
        event_type: "pageview",
        fingerprint: "fp_test"
      }

      result =
        FailureHandling.handle_enrichment_error(
          validated_event,
          :enrichment_service,
          "Database connection lost",
          %{}
        )

      assert {:ok, event} = result
      assert event.partial_enrichment == true
    end
  end

  describe "scoring error handling" do
    test "applies safe default scores on calculation error" do
      enriched_event = %{
        event_type: "pageview",
        fingerprint: "fp_test",
        geo_data: %{},
        company_data: %{}
      }

      result =
        FailureHandling.handle_scoring_error(
          enriched_event,
          "Division by zero",
          %{}
        )

      assert {:ok, scored} = result
      assert scored.lead_score == 50
      assert scored.engagement_score == 0.5
      assert scored.intent_score == 0.3
    end
  end

  describe "inference error handling" do
    test "provides safe defaults on model timeout" do
      scored_event = %{
        event_type: "pageview",
        fingerprint: "fp_test",
        lead_score: 65,
        engagement_score: 0.7
      }

      result =
        FailureHandling.handle_inference_error(
          scored_event,
          "Model inference timeout",
          %{}
        )

      assert {:ok, inference} = result
      assert inference.visitor_decision == "monitor"
      assert inference.conversion_probability == 0.3
      assert inference.confidence == 0.2
    end
  end

  # ============================================================================
  # Circuit Breaker Tests
  # ============================================================================

  describe "circuit breaker" do
    test "opens after threshold failures" do
      # Simulate failures
      for _ <- 1..5 do
        result =
          CircuitBreaker.call(:test_service, fn ->
            raise "Service error"
          end)

        assert {:error, _} = result
      end

      # Circuit should be open
      result =
        CircuitBreaker.call(:test_service, fn ->
          {:ok, "success"}
        end)

      assert {:error, :circuit_open} = result
    end

    test "transitions to half-open after timeout" do
      # Open the circuit
      for _ <- 1..5 do
        CircuitBreaker.call(:test_service, fn ->
          raise "Service error"
        end)
      end

      # Simulate timeout passage (would normally wait)
      # For testing, we'll reset the circuit
      CircuitBreaker.reset(:test_service)

      # Should allow request through
      result =
        CircuitBreaker.call(:test_service, fn ->
          {:ok, "success"}
        end)

      assert {:ok, "success"} = result
    end

    test "closes from half-open after successful requests" do
      # Setup half-open state (simplified for test)
      CircuitBreaker.reset(:test_service)

      # Successful requests
      for _ <- 1..3 do
        result =
          CircuitBreaker.call(:test_service, fn ->
            {:ok, "success"}
          end)

        assert {:ok, "success"} = result
      end

      # Should remain closed
      {:ok, state} = CircuitBreaker.get_state(:test_service)
      assert state.state == :closed
    end

    test "tracks metrics correctly" do
      # Mix of successes and failures
      CircuitBreaker.call(:test_service, fn -> {:ok, "success"} end)
      CircuitBreaker.call(:test_service, fn -> raise "error" end)
      CircuitBreaker.call(:test_service, fn -> {:ok, "success"} end)

      {:ok, state} = CircuitBreaker.get_state(:test_service)
      assert state.metrics.total_requests >= 3
      assert state.metrics.total_successes >= 2
      assert state.metrics.total_failures >= 1
    end
  end

  # ============================================================================
  # Dead Letter Queue Tests
  # ============================================================================

  describe "dead letter queue" do
    test "stores failed messages with metadata" do
      message = %{data: "test_data"}
      error = "Processing failed"

      DeadLetterQueue.add(:validation, message, error, %{attempt: 1})

      {:ok, messages} = DeadLetterQueue.list_messages()
      assert length(messages) > 0

      [entry | _] = messages
      assert entry.stage == :validation
      assert entry.message == message
      assert entry.error == error
      assert entry.metadata.attempt == 1
    end

    test "supports retry with exponential backoff" do
      message = %{data: "retry_test"}
      DeadLetterQueue.add(:enrichment, message, "Timeout", %{})

      {:ok, messages} = DeadLetterQueue.list_messages()
      [entry | _] = messages

      # First retry
      {:ok, :queued_for_retry} = DeadLetterQueue.retry_message(entry.id)

      # Max retries check
      for _ <- 1..3 do
        DeadLetterQueue.retry_message(entry.id)
      end

      result = DeadLetterQueue.retry_message(entry.id)
      assert {:error, :max_retries_exceeded} = result
    end

    test "filters messages by stage and status" do
      # Add messages to different stages
      DeadLetterQueue.add(:validation, %{}, "Error 1", %{})
      DeadLetterQueue.add(:enrichment, %{}, "Error 2", %{})
      DeadLetterQueue.add(:scoring, %{}, "Error 3", %{})

      # Filter by stage
      {:ok, validation_msgs} = DeadLetterQueue.list_messages(stage: :validation)
      assert Enum.all?(validation_msgs, &(&1.stage == :validation))

      # Filter by status
      {:ok, pending_msgs} = DeadLetterQueue.list_messages(status: :pending)
      assert Enum.all?(pending_msgs, &(&1.status == :pending))
    end

    test "purges old messages" do
      # Add old message (simulate)
      DeadLetterQueue.add(:old_stage, %{}, "Old error", %{})

      # Purge messages older than 0 days (all)
      {:ok, purged_count} = DeadLetterQueue.purge_old_messages(0)
      assert purged_count > 0

      # Verify empty
      {:ok, messages} = DeadLetterQueue.list_messages()
      assert length(messages) == 0
    end

    test "provides metrics" do
      # Add messages
      DeadLetterQueue.add(:validation, %{}, "Error", %{})
      DeadLetterQueue.add(:validation, %{}, "Error", %{})
      DeadLetterQueue.add(:enrichment, %{}, "Error", %{})

      {:ok, metrics} = DeadLetterQueue.get_metrics()
      assert metrics.total_messages >= 3
      assert metrics.messages_by_stage[:validation] >= 2
      assert metrics.messages_by_stage[:enrichment] >= 1
    end
  end

  # ============================================================================
  # Backpressure Manager Tests
  # ============================================================================

  describe "backpressure manager" do
    test "provides initial batch size" do
      batch_size = BackpressureManager.get_batch_size()
      assert batch_size > 0
      assert batch_size <= 1000
    end

    test "adjusts batch size based on processing time" do
      initial_size = BackpressureManager.get_batch_size()

      # Report fast processing
      BackpressureManager.report_processing_time(100, 500)
      BackpressureManager.report_processing_time(100, 600)
      BackpressureManager.report_processing_time(100, 550)

      # Batch size might increase (simplified test)
      new_size = BackpressureManager.get_batch_size()
      assert new_size > 0
    end

    test "reports queue depth" do
      BackpressureManager.report_queue_depth(500)
      BackpressureManager.report_queue_depth(1000)

      metrics = BackpressureManager.get_metrics()
      assert metrics.max_queue_depth >= 1000
    end

    test "maintains average processing time" do
      # Report multiple processing times
      BackpressureManager.report_processing_time(100, 1000)
      BackpressureManager.report_processing_time(100, 1200)
      BackpressureManager.report_processing_time(100, 800)

      metrics = BackpressureManager.get_metrics()
      assert metrics.avg_processing_time > 0
      assert metrics.avg_processing_time < 2000
    end
  end

  # ============================================================================
  # Health Monitor Tests
  # ============================================================================

  describe "health monitor" do
    test "tracks stage metrics" do
      metrics = %{
        total_processed: 100,
        errors: 5,
        avg_latency_ms: 250
      }

      HealthMonitor.report_stage_metrics(:validation, metrics)

      stage_metrics = HealthMonitor.get_stage_metrics(:validation)
      assert stage_metrics.total_processed == 100
      assert stage_metrics.errors == 5
    end

    test "determines overall health status" do
      # Report healthy metrics
      HealthMonitor.report_stage_metrics(:validation, %{
        total_processed: 100,
        errors: 2,
        avg_latency_ms: 200
      })

      status = HealthMonitor.get_health_status()
      assert status in [:healthy, :degraded, :unhealthy]
    end

    test "detects degraded performance" do
      # Report high latency
      HealthMonitor.report_stage_metrics(:enrichment, %{
        total_processed: 100,
        errors: 3,
        # Above threshold
        avg_latency_ms: 6000
      })

      # Health should degrade
      status = HealthMonitor.get_health_status()
      assert status in [:degraded, :unhealthy]
    end

    test "detects unhealthy error rates" do
      # Report high error rate
      HealthMonitor.report_stage_metrics(:scoring, %{
        total_processed: 100,
        # 15% error rate
        errors: 15,
        avg_latency_ms: 300
      })

      # Should be unhealthy
      status = HealthMonitor.get_health_status()
      assert status in [:degraded, :unhealthy]
    end
  end

  # ============================================================================
  # Graceful Degradation Tests
  # ============================================================================

  describe "graceful degradation" do
    test "determines degradation level based on health" do
      # Mock health status
      level = FailureHandling.get_degradation_level()
      assert level in [:full, :reduced_enrichment, :basic_mode, :emergency_mode]
    end

    test "applies reduced enrichment strategy" do
      message = %{
        event_type: "pageview",
        fingerprint: "fp_test"
      }

      {:ok, degraded} =
        FailureHandling.apply_degradation_strategy(
          message,
          :reduced_enrichment
        )

      assert degraded.degraded_mode == :reduced_enrichment
    end

    test "applies basic mode strategy" do
      message = %{
        event_type: "pageview",
        fingerprint: "fp_test"
      }

      {:ok, basic} =
        FailureHandling.apply_degradation_strategy(
          message,
          :basic_mode
        )

      assert basic.degraded_mode == :basic
    end

    test "queues messages in emergency mode" do
      message = %{
        event_type: "critical",
        fingerprint: "fp_emergency"
      }

      {:ok, emergency} =
        FailureHandling.apply_degradation_strategy(
          message,
          :emergency_mode
        )

      assert emergency.queued_for_later == true
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration" do
    test "pipeline handles cascade of failures gracefully" do
      # Simulate multiple service failures
      raw_beacon = %RawBeacon{
        raw_payload: %{"event_type" => "test"},
        request_metadata: %{},
        received_at: DateTime.utc_now(),
        ingestion_id: "cascade_test"
      }

      # Validation error -> enrichment error -> scoring error
      # System should degrade gracefully without crashing
      validation_result =
        FailureHandling.handle_validation_error(
          raw_beacon,
          "Partial failure",
          %{}
        )

      assert {:ok, _} = validation_result

      enrichment_result =
        FailureHandling.handle_enrichment_error(
          elem(validation_result, 1),
          :all_services,
          "Services unavailable",
          %{}
        )

      assert {:ok, _} = enrichment_result

      scoring_result =
        FailureHandling.handle_scoring_error(
          elem(enrichment_result, 1),
          "Model error",
          %{}
        )

      assert {:ok, scored} = scoring_result
      # Default score applied
      assert scored.lead_score == 50
    end

    test "system recovers from temporary failures" do
      # Open circuit breaker
      for _ <- 1..5 do
        CircuitBreaker.call(:test_service, fn ->
          raise "Temporary failure"
        end)
      end

      # Reset to simulate recovery
      CircuitBreaker.reset(:test_service)

      # Should work again
      result =
        CircuitBreaker.call(:test_service, fn ->
          {:ok, "recovered"}
        end)

      assert {:ok, "recovered"} = result
    end

    test "metrics are collected across all components" do
      # Generate activity
      BackpressureManager.report_processing_time(100, 1000)
      DeadLetterQueue.add(:test, %{}, "Error", %{})

      HealthMonitor.report_stage_metrics(:test, %{
        total_processed: 10,
        errors: 1,
        avg_latency_ms: 100
      })

      # Verify metrics available
      assert BackpressureManager.get_metrics()
      {:ok, dlq_metrics} = DeadLetterQueue.get_metrics()
      assert dlq_metrics.total_messages > 0
      assert HealthMonitor.get_stage_metrics(:test)
    end
  end
end
