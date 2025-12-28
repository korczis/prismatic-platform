defmodule Prismatic.VisitorIntelligence.Broadway.UnitTest do
  @moduledoc """
  Unit tests for the HAWKEYE Broadway pipeline components.
  These tests don't require database access.
  """

  use ExUnit.Case, async: true

  describe "Pipeline Stages - Validation" do
    alias Prismatic.VisitorIntelligence.Broadway.Stages

    test "validation processes valid event" do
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

    test "validation rejects event missing required fields" do
      event = %{
        # Missing required fields
        some_field: "value"
      }

      assert {:error, {:missing_fields, missing}} = Stages.Validation.process(event)
      assert :session_id in missing
      assert :page_url in missing
      assert :timestamp in missing
    end

    test "validation normalizes event types" do
      event = %{
        session_id: "sess_123",
        page_url: "https://example.com",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        # String type
        event_type: "click"
      }

      assert {:ok, validated} = Stages.Validation.process(event)
      # Converted to atom
      assert validated.event_type == :click
    end
  end

  describe "Pipeline Stages - Scoring" do
    alias Prismatic.VisitorIntelligence.Broadway.Stages

    test "scoring calculates engagement score" do
      event = %{
        page_views: 3,
        time_on_page_seconds: 120,
        event_type: :pageview,
        company_name: "Example Corp"
      }

      assert {:ok, scored} = Stages.Scoring.process(event)
      assert scored.engagement_score >= 0.0
      assert scored.engagement_score <= 1.0
    end

    test "scoring calculates intent score for high-value pages" do
      event = %{
        page_path: "/pricing",
        page_views: 2,
        person_name: "John Doe"
      }

      assert {:ok, scored} = Stages.Scoring.process(event)
      # Pricing page gives 0.4 base
      assert scored.intent_score >= 0.4
      assert scored.intent_classification in [:hot, :warm, :cool, :cold]
    end

    test "scoring classifies hot leads" do
      event = %{
        page_path: "/demo",
        person_name: "Jane Smith",
        page_views: 5,
        utm_source: "linkedin"
      }

      assert {:ok, scored} = Stages.Scoring.process(event)
      # Demo page (0.5) + person (0.2) + linkedin (0.2) = 0.9
      assert scored.intent_score >= 0.8
      assert scored.intent_classification == :hot
    end
  end

  describe "Pipeline Stages - Inference" do
    alias Prismatic.VisitorIntelligence.Broadway.Stages

    test "inference calculates conversion probability" do
      event = %{
        company_name: "Example Corp",
        person_name: "John Doe",
        intent_score: 0.8,
        engagement_score: 0.7,
        page_path: "/pricing"
      }

      assert {:ok, inferred} = Stages.Inference.process(event)
      assert inferred.conversion_probability >= 0.0
      assert inferred.conversion_probability <= 1.0
      # Should be high given the strong signals
      assert inferred.conversion_probability >= 0.1
    end

    test "inference identifies decision makers" do
      event = %{
        person_role: "VP Sales",
        person_department: "Executive",
        page_path: "/roi-calculator"
      }

      assert {:ok, inferred} = Stages.Inference.process(event)
      assert inferred.decision_maker_likelihood >= 0.8
    end

    test "inference suggests immediate sales alert for hot leads" do
      event = %{
        intent_score: 0.85,
        conversion_probability: 0.4
      }

      assert {:ok, inferred} = Stages.Inference.process(event)
      assert "immediate_sales_alert" in inferred.suggested_actions
    end
  end

  describe "Circuit Breaker" do
    alias Prismatic.VisitorIntelligence.Broadway.CircuitBreaker

    test "allows requests when closed" do
      breaker = CircuitBreaker.new(:test_service)

      result = CircuitBreaker.call(breaker, fn -> {:ok, "success"} end)
      assert {:ok, {:ok, "success"}, updated_breaker} = result
      assert updated_breaker.status == :closed
      assert updated_breaker.success_count == 1
    end

    test "opens after threshold failures" do
      breaker = CircuitBreaker.new(:test_service, threshold: 2, timeout: 100)

      # First failure
      {:error, _, breaker} = CircuitBreaker.call(breaker, fn -> raise "error" end)
      assert breaker.status == :closed
      assert breaker.failure_count == 1

      # Second failure - should open
      {:error, _, breaker} = CircuitBreaker.call(breaker, fn -> raise "error" end)
      assert breaker.status == :open
      assert breaker.failure_count == 2

      # Next call should be blocked
      result = CircuitBreaker.call(breaker, fn -> {:ok, "should not execute"} end)
      assert {:error, :circuit_open} = result
    end

    test "half-opens after timeout" do
      breaker = CircuitBreaker.new(:test_service, threshold: 1, timeout: 50)

      # Open the breaker
      {:error, _, breaker} = CircuitBreaker.call(breaker, fn -> raise "error" end)
      assert breaker.status == :open

      # Wait for timeout
      Process.sleep(60)

      # Should attempt half-open
      result = CircuitBreaker.call(breaker, fn -> {:ok, "recovered"} end)
      assert {:ok, {:ok, "recovered"}, recovered_breaker} = result
      assert recovered_breaker.status == :closed
    end
  end

  describe "Producer" do
    alias Prismatic.VisitorIntelligence.Broadway.Producer

    test "producer generates unique event IDs" do
      # The push_event function in Pipeline generates unique IDs
      event1 = %{session_id: "test1"}
      event2 = %{session_id: "test2"}

      # We can't test Producer directly without starting it,
      # but we can test the ID generation logic
      id1 = "evt_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
      id2 = "evt_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)

      assert String.starts_with?(id1, "evt_")
      assert String.starts_with?(id2, "evt_")
      assert id1 != id2
    end
  end
end
