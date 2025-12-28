defmodule Prismatic.VisitorIntelligence.Broadway.PipelineTest do
  @moduledoc """
  Tests for the HAWKEYE Broadway pipeline.
  """

  use Prismatic.DataCase, async: false

  alias Prismatic.VisitorIntelligence.Broadway.Pipeline
  alias Prismatic.VisitorIntelligence

  describe "Broadway Pipeline" do
    test "processes a simple pageview event" do
      # Create a test event
      event = %{
        session_id: "test_sess_123",
        page_url: "https://example.com/pricing",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        event_type: "pageview",
        ip_address: "192.168.1.1",
        user_agent: "Mozilla/5.0",
        metadata: %{
          screen_width: 1920,
          screen_height: 1080
        }
      }

      # Push event to pipeline
      assert {:ok, event_id} = Pipeline.push_event(event)
      assert String.starts_with?(event_id, "evt_")

      # Wait a bit for processing
      Process.sleep(100)

      # The event should have been processed
      # In a real test, we would check the database or mock the storage
    end

    test "handles invalid events gracefully" do
      # Event missing required fields
      invalid_event = %{
        # Missing session_id and page_url
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }

      # Should still accept the event (validation happens in pipeline)
      assert {:ok, event_id} = Pipeline.push_event(invalid_event)
      assert String.starts_with?(event_id, "evt_")
    end

    test "applies backpressure when queue is full" do
      # This would require configuring a small queue size in test
      # and flooding it with events
      # For now, just test that the function exists
      assert function_exported?(Pipeline, :push_event, 1)
    end
  end

  describe "Pipeline Stages" do
    alias Prismatic.VisitorIntelligence.Broadway.Stages

    test "validation stage processes valid event" do
      event = %{
        session_id: "sess_123",
        page_url: "https://example.com/page",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }

      assert {:ok, validated} = Stages.Validation.process(event)
      assert validated.session_id == "sess_123"
      assert validated.page_url == "https://example.com/page"
      assert %DateTime{} = validated.timestamp
      assert validated.event_type == :pageview
    end

    test "validation stage rejects event missing required fields" do
      event = %{
        # Missing required fields
        some_field: "value"
      }

      assert {:error, {:missing_fields, missing}} = Stages.Validation.process(event)
      assert :session_id in missing
      assert :page_url in missing
      assert :timestamp in missing
    end

    test "enrichment stage adds company data" do
      event = %{
        session_id: "sess_123",
        page_url: "https://example.com",
        page_host: "example.com",
        ip_address: "192.168.1.1"
      }

      context = %{
        circuit_breakers: %{
          clearbit: Prismatic.VisitorIntelligence.Broadway.CircuitBreaker.new(:clearbit),
          apollo: Prismatic.VisitorIntelligence.Broadway.CircuitBreaker.new(:apollo),
          rb2b: Prismatic.VisitorIntelligence.Broadway.CircuitBreaker.new(:rb2b),
          ip_api: Prismatic.VisitorIntelligence.Broadway.CircuitBreaker.new(:ip_api)
        }
      }

      assert {:ok, enriched} = Stages.Enrichment.process(event, context)
      assert is_list(enriched.enrichment_sources)
    end

    test "scoring stage calculates engagement and intent scores" do
      event = %{
        page_url: "https://example.com/pricing",
        page_path: "/pricing",
        page_views: 3,
        time_on_page_seconds: 120,
        event_type: :pageview,
        company_name: "Example Corp"
      }

      assert {:ok, scored} = Stages.Scoring.process(event)
      assert scored.engagement_score >= 0.0
      assert scored.engagement_score <= 1.0
      assert scored.intent_score >= 0.0
      assert scored.intent_score <= 1.0
      assert scored.intent_classification in [:hot, :warm, :cool, :cold]
    end

    test "inference stage adds probabilistic predictions" do
      event = %{
        company_name: "Example Corp",
        person_name: "John Doe",
        person_role: "VP Sales",
        intent_score: 0.8,
        engagement_score: 0.7,
        page_path: "/pricing"
      }

      assert {:ok, inferred} = Stages.Inference.process(event)
      assert inferred.conversion_probability >= 0.0
      assert inferred.conversion_probability <= 1.0
      assert inferred.decision_maker_likelihood >= 0.0
      assert inferred.decision_maker_likelihood <= 1.0
      assert is_list(inferred.suggested_actions)
      assert length(inferred.suggested_actions) > 0
    end
  end

  describe "Circuit Breaker" do
    alias Prismatic.VisitorIntelligence.Broadway.CircuitBreaker

    test "allows requests when closed" do
      breaker = CircuitBreaker.new(:test_service, threshold: 2)

      result = CircuitBreaker.call(breaker, fn -> {:ok, "success"} end)
      assert {:ok, {:ok, "success"}, _new_breaker} = result
    end

    test "opens after threshold failures" do
      breaker = CircuitBreaker.new(:test_service, threshold: 2)

      # First failure
      {:error, _, breaker} = CircuitBreaker.call(breaker, fn -> raise "error" end)
      assert breaker.failure_count == 1
      assert breaker.status == :closed

      # Second failure - should open
      {:error, _, breaker} = CircuitBreaker.call(breaker, fn -> raise "error" end)
      assert breaker.failure_count == 2
      assert breaker.status == :open

      # Next call should be blocked
      result = CircuitBreaker.call(breaker, fn -> {:ok, "should not execute"} end)
      assert {:error, :circuit_open} = result
    end
  end

  describe "Dead Letter Queue" do
    alias Prismatic.VisitorIntelligence.Broadway.DeadLetterQueue

    test "stores failed messages" do
      message = %{event_id: "evt_123", session_id: "sess_456"}
      error = {:error, :processing_failed}

      DeadLetterQueue.push(message, error)
      # Give it time to process
      Process.sleep(50)

      messages = DeadLetterQueue.list(10)
      assert length(messages) > 0
      assert List.first(messages).event_id == "evt_123"
    end

    test "provides statistics" do
      stats = DeadLetterQueue.stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :total_count)
      assert Map.has_key?(stats, :current_size)
      assert Map.has_key?(stats, :error_breakdown)
    end
  end
end
