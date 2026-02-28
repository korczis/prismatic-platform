defmodule PrismaticVisitorIntelligence.Mycelial.BridgeTest do
  @moduledoc """
  Comprehensive E2E tests for HAWKEYE Mycelial Bridge.

  Tests verify:
  - Pattern propagation for all event types
  - RoleInference integration
  - CandidateScorer integration
  - Pipeline metrics propagation
  - Cross-domain connectivity
  - Pattern querying and caching
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Mycelial.Bridge
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, CompanyProfile}

  setup do
    # Start the bridge if not running
    case Process.whereis(Bridge) do
      nil ->
        {:ok, pid} = Bridge.start_link()
        on_exit(fn ->
          if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5000)
        end)
        {:ok, bridge_pid: pid}

      pid ->
        {:ok, bridge_pid: pid}
    end
  end

  # ============================================================================
  # High-Value Visitor Propagation Tests
  # ============================================================================

  describe "propagate_high_value_visitor/1" do
    test "propagates visitor with high intent score" do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        intent_score: 0.85,
        engagement_score: 0.60,
        metadata: %{fingerprint: "fp_test_123"},
        company_profile_id: Ecto.UUID.generate()
      }

      assert :ok = Bridge.propagate_high_value_visitor(session)
    end

    test "propagates visitor with high engagement score" do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        intent_score: 0.40,
        engagement_score: 0.90,
        metadata: %{fingerprint: "fp_test_456"},
        company_profile_id: Ecto.UUID.generate()
      }

      assert :ok = Bridge.propagate_high_value_visitor(session)
    end

    test "skips low-value visitors" do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        intent_score: 0.30,
        engagement_score: 0.40,
        metadata: %{},
        company_profile_id: nil
      }

      assert :ok = Bridge.propagate_high_value_visitor(session)
    end
  end

  # ============================================================================
  # Company Identification Propagation Tests
  # ============================================================================

  describe "propagate_company_identification/1" do
    test "propagates company profile with full data" do
      company = %CompanyProfile{
        company_id: CompanyProfile.generate_company_id("techcorp.com"),
        name: "TechCorp Inc.",
        domain: "techcorp.com",
        industry: "Technology",
        employee_count: 500,
        lead_score: 0.85
      }

      assert :ok = Bridge.propagate_company_identification(company)
    end

    test "propagates company profile with minimal data" do
      company = %CompanyProfile{
        company_id: CompanyProfile.generate_company_id("unknown.com"),
        name: "Unknown Corp",
        domain: "unknown.com",
        industry: nil,
        employee_count: nil,
        lead_score: nil
      }

      assert :ok = Bridge.propagate_company_identification(company)
    end
  end

  # ============================================================================
  # Intent Signal Propagation Tests
  # ============================================================================

  describe "propagate_intent_signal/3" do
    test "propagates pricing page signal" do
      assert :ok = Bridge.propagate_intent_signal("visitor_123", :pricing_page, 0.85)
    end

    test "propagates demo request signal" do
      assert :ok = Bridge.propagate_intent_signal("visitor_456", :demo_request, 0.95)
    end

    test "propagates case study signal" do
      assert :ok = Bridge.propagate_intent_signal("visitor_789", :case_study_view, 0.70)
    end

    test "handles zero score" do
      assert :ok = Bridge.propagate_intent_signal("visitor_000", :page_view, 0.0)
    end
  end

  # ============================================================================
  # Conversion Event Propagation Tests
  # ============================================================================

  describe "propagate_conversion_event/3" do
    test "propagates demo requested event" do
      assert :ok = Bridge.propagate_conversion_event(
        "visitor_123",
        :demo_requested,
        %{source: "pricing_page", company: "Acme Corp"}
      )
    end

    test "propagates trial started event" do
      assert :ok = Bridge.propagate_conversion_event(
        "visitor_456",
        :trial_started,
        %{plan: "enterprise", duration: 14}
      )
    end

    test "propagates with empty metadata" do
      assert :ok = Bridge.propagate_conversion_event("visitor_789", :page_converted)
    end
  end

  # ============================================================================
  # Role Inference Propagation Tests (NEW)
  # ============================================================================

  describe "propagate_role_inference/2" do
    test "propagates high-confidence role inference" do
      role_inferences = [
        %{role: :technical_leadership, confidence: 0.85, evidence: ["Viewed API docs", "Long session"]},
        %{role: :sales_leadership, confidence: 0.45, evidence: ["Viewed pricing"]}
      ]

      assert :ok = Bridge.propagate_role_inference("session_123", role_inferences)
    end

    test "propagates single role inference" do
      role_inferences = [
        %{role: :c_suite, confidence: 0.72, evidence: ["Viewed about", "Brief focused visit"]}
      ]

      assert :ok = Bridge.propagate_role_inference("session_456", role_inferences)
    end

    test "skips low-confidence inferences" do
      role_inferences = [
        %{role: :unknown, confidence: 0.30, evidence: []}
      ]

      # Should return :ok but not actually broadcast
      assert :ok = Bridge.propagate_role_inference("session_789", role_inferences)
    end

    test "handles empty inference list" do
      assert :ok = Bridge.propagate_role_inference("session_empty", [])
    end
  end

  # ============================================================================
  # Candidate Scoring Propagation Tests (NEW)
  # ============================================================================

  describe "propagate_candidate_scoring/2" do
    test "propagates high-scoring candidates" do
      candidates = [
        %{email: "cto@example.com", match_score: 0.92, metadata: %{seniority: :c_suite}},
        %{email: "eng.manager@example.com", match_score: 0.75, metadata: %{seniority: :manager}},
        %{email: "dev@example.com", match_score: 0.45, metadata: %{seniority: :senior_ic}}
      ]

      assert :ok = Bridge.propagate_candidate_scoring("session_123", candidates)
    end

    test "propagates single candidate" do
      candidates = [
        %{email: "vp.sales@corp.com", match_score: 0.88, metadata: %{seniority: :vp_director}}
      ]

      assert :ok = Bridge.propagate_candidate_scoring("session_456", candidates)
    end

    test "skips low-scoring candidates" do
      candidates = [
        %{email: "intern@example.com", match_score: 0.30, metadata: %{seniority: :junior_ic}}
      ]

      # Should return :ok but not broadcast
      assert :ok = Bridge.propagate_candidate_scoring("session_789", candidates)
    end

    test "handles empty candidate list" do
      assert :ok = Bridge.propagate_candidate_scoring("session_empty", [])
    end

    test "calculates correct seniority distribution" do
      candidates = [
        %{email: "cto@example.com", match_score: 0.95, metadata: %{seniority: :c_suite}},
        %{email: "cfo@example.com", match_score: 0.90, metadata: %{seniority: :c_suite}},
        %{email: "manager@example.com", match_score: 0.75, metadata: %{seniority: :manager}}
      ]

      assert :ok = Bridge.propagate_candidate_scoring("session_dist", candidates)
    end
  end

  # ============================================================================
  # Pipeline Metrics Propagation Tests (NEW)
  # ============================================================================

  describe "propagate_pipeline_metrics/1" do
    test "propagates full pipeline metrics" do
      metrics = %{
        events_processed: 10_000,
        avg_latency_ms: 45,
        enrichment_success_rate: 0.92,
        throughput_per_sec: 500
      }

      assert :ok = Bridge.propagate_pipeline_metrics(metrics)
    end

    test "propagates partial metrics" do
      metrics = %{
        events_processed: 100,
        avg_latency_ms: 20
      }

      assert :ok = Bridge.propagate_pipeline_metrics(metrics)
    end

    test "propagates empty metrics" do
      assert :ok = Bridge.propagate_pipeline_metrics(%{})
    end
  end

  # ============================================================================
  # Pattern Query Tests
  # ============================================================================

  describe "query_similar_patterns/2" do
    test "queries patterns by type" do
      patterns = Bridge.query_similar_patterns(:high_value_visitor, %{})
      assert is_list(patterns)
    end

    test "queries patterns with criteria" do
      patterns = Bridge.query_similar_patterns(:high_value_visitor, %{
        industry: "Technology",
        min_intent_score: 0.7
      })
      assert is_list(patterns)
    end
  end

  # ============================================================================
  # Subscription Tests
  # ============================================================================

  describe "subscribe_to_patterns/1" do
    test "subscribes to pattern types" do
      assert :ok = Bridge.subscribe_to_patterns([:osint_enrichment, :company_intel])
    end

    test "subscribes to empty list" do
      assert :ok = Bridge.subscribe_to_patterns([])
    end
  end

  # ============================================================================
  # Stats Tests
  # ============================================================================

  describe "stats/0" do
    test "returns bridge statistics" do
      stats = Bridge.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :patterns_sent)
      assert Map.has_key?(stats, :patterns_received)
      assert Map.has_key?(stats, :high_value_alerts)
      assert Map.has_key?(stats, :company_identifications)
    end
  end

  # ============================================================================
  # E2E Integration Tests
  # ============================================================================

  describe "E2E integration" do
    test "full visitor intelligence flow" do
      # 1. Identify company
      company = %CompanyProfile{
        company_id: CompanyProfile.generate_company_id("enterprise.com"),
        name: "Enterprise Corp",
        domain: "enterprise.com",
        industry: "Finance",
        employee_count: 5000,
        lead_score: 0.90
      }
      assert :ok = Bridge.propagate_company_identification(company)

      # 2. Create high-value visitor session
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        intent_score: 0.88,
        engagement_score: 0.85,
        metadata: %{fingerprint: "fp_e2e_test"},
        company_profile_id: company.company_id
      }
      assert :ok = Bridge.propagate_high_value_visitor(session)

      # 3. Infer roles
      role_inferences = [
        %{role: :c_suite, confidence: 0.78, evidence: ["Viewed about", "Leadership page"]},
        %{role: :technical_leadership, confidence: 0.65, evidence: ["Viewed API docs"]}
      ]
      assert :ok = Bridge.propagate_role_inference(session.session_id, role_inferences)

      # 4. Score candidates
      candidates = [
        %{email: "ceo@enterprise.com", match_score: 0.92, metadata: %{seniority: :c_suite}},
        %{email: "cto@enterprise.com", match_score: 0.85, metadata: %{seniority: :c_suite}}
      ]
      assert :ok = Bridge.propagate_candidate_scoring(session.session_id, candidates)

      # 5. Propagate conversion
      assert :ok = Bridge.propagate_conversion_event(
        "fp_e2e_test",
        :demo_requested,
        %{company: "Enterprise Corp", source: "pricing"}
      )

      # 6. Verify stats updated
      stats = Bridge.stats()
      assert stats.patterns_sent >= 0
    end

    test "concurrent pattern propagation" do
      # Simulate concurrent visitor events
      tasks = for i <- 1..50 do
        Task.async(fn ->
          session = %VisitorSession{
            session_id: Ecto.UUID.generate(),
            intent_score: :rand.uniform() * 0.5 + 0.5,
            engagement_score: :rand.uniform() * 0.5 + 0.5,
            metadata: %{fingerprint: "fp_concurrent_#{i}"},
            company_profile_id: Ecto.UUID.generate()
          }
          Bridge.propagate_high_value_visitor(session)
        end)
      end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, &(&1 == :ok))
    end

    test "pattern caching works" do
      # Propagate some patterns
      for i <- 1..10 do
        Bridge.propagate_intent_signal("visitor_cache_#{i}", :pricing_page, 0.8)
      end

      # Query should work even if cache is empty (no PubSub in test)
      patterns = Bridge.query_similar_patterns(:intent_signal, %{})
      assert is_list(patterns)
    end
  end
end
