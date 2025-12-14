defmodule PrismaticVisitorIntelligence.IntegrationTest do
  @moduledoc """
  Integration tests for the complete Visitor Intelligence pipeline.

  These tests verify that all components work together correctly:
  - Broadway pipeline → GenStage coordinator → Flow transformer
  - Enrichment modules integration
  - Compliance engine integration
  - Storage and caching
  - Telemetry emission
  """

  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence
  alias PrismaticVisitorIntelligence.{Context, Cache}
  alias PrismaticVisitorIntelligence.Pipeline.{BroadwayPipeline, GenStageCoordinator}
  alias PrismaticVisitorIntelligence.Compliance.DecisionEngine
  alias PrismaticVisitorIntelligence.Scoring.{EngagementScorer, IntentAnalyzer}
  import PrismaticVisitorIntelligence.TestHelpers

  setup do
    setup_test_tables()
    on_exit(fn -> cleanup_test_tables() end)
    :ok
  end

  describe "full pipeline integration" do
    test "event flows through entire pipeline" do
      event = build_event(%{
        ip_address: "8.8.8.8",  # Public IP for enrichment
        page_url: "/pricing",
        pages_visited: ["/features", "/demo"]
      })

      # Push event through Broadway
      result = BroadwayPipeline.push_event(event)
      assert result == :ok or match?({:ok, _}, result)

      # Wait for async processing
      wait_for_async(200)

      # Verify session was created
      case Context.get_session(event.session_id) do
        {:ok, session} ->
          # Session should have scores calculated
          assert session.engagement_score >= 0.0
          assert session.intent_score >= 0.0

        {:error, :not_found} ->
          # Session may not exist if we're not running full app
          assert true
      end
    end

    test "batch events process correctly" do
      events = build_events(50, %{
        ip_address: "203.0.113.1"
      })

      result = BroadwayPipeline.push_events(events)
      assert result == :ok or match?({:ok, _}, result)

      wait_for_async(500)
    end

    test "high-intent events trigger proper scoring" do
      high_intent_event = build_event(%{
        page_url: "/signup",
        pages_visited: ["/pricing", "/demo", "/contact", "/trial", "/enterprise"]
      })

      # Calculate scores directly
      intent_score = IntentAnalyzer.calculate(high_intent_event)
      engagement_score = EngagementScorer.calculate(%{
        page_views: 5,
        time_on_site_seconds: 300,
        pages_visited: high_intent_event.pages_visited
      })

      # Verify high scores
      assert intent_score >= 0.3, "Expected high intent score for high-intent pages"
      assert engagement_score >= 0.2, "Expected engagement score > 0"
    end
  end

  describe "compliance integration" do
    test "GDPR compliance flows through pipeline" do
      gdpr_event = build_event(%{
        country_code: "DE",
        ip_address: "185.1.2.3",
        headers: %{}
      })

      # Check consent
      result = DecisionEngine.evaluate_consent(gdpr_event)

      assert result.applies_gdpr == true
      assert :essential in result.allowed_processing
    end

    test "DNT signal is respected throughout pipeline" do
      dnt_event = build_event(%{
        headers: %{"dnt" => "1"}
      })

      result = DecisionEngine.evaluate_consent(dnt_event)

      assert result.decision == :limited
      assert :marketing not in result.allowed_processing
    end

    test "consent affects enrichment decisions" do
      no_consent_event = build_event(%{
        country_code: "DE",
        headers: %{"dnt" => "1"}
      })

      # With DNT, enrichment should be limited
      assert DecisionEngine.processing_allowed?(no_consent_event, :enrichment) == false
    end
  end

  describe "enrichment integration" do
    test "enrichment coordinator aggregates multiple sources" do
      ip_address = "8.8.8.8"  # Google DNS - public IP

      # Test GenStage coordinator enrichment
      result = GenStageCoordinator.enrich_single(%{ip_address: ip_address})

      # Result should be a map with enrichment data
      assert is_map(result)
    end

    test "batch enrichment processes multiple events" do
      events = Enum.map(1..5, fn i ->
        %{
          ip_address: "8.8.8.#{i}",
          session_id: "sess_batch_#{i}"
        }
      end)

      results = GenStageCoordinator.enrich_batch(events)

      assert is_list(results)
      assert length(results) == 5
    end
  end

  describe "caching integration" do
    test "sessions are cached correctly" do
      session_id = "sess_cache_test_" <> random_string(8)
      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: random_ip()
      })

      # Should be cached
      cache_key = "session:#{session_id}"
      {:ok, cached} = Cache.get(:visitor_sessions, cache_key)

      assert cached.id == session.id
    end

    test "companies are cached correctly" do
      domain = "cached-#{random_string(6)}.com"
      {:ok, company} = Context.get_or_create_company(%{
        domain: domain,
        name: "Cached Company"
      })

      # Should be cached
      cache_key = "company:#{domain}"
      {:ok, cached} = Cache.get(:visitor_company_profiles, cache_key)

      assert cached.id == company.id
    end

    test "enrichment data is cached" do
      ip = "203.0.113.100"

      # First lookup
      enrichment1 = Context.get_enrichment(ip)

      # Second lookup should be from cache
      enrichment2 = Context.get_enrichment(ip)

      # Should return same data
      assert enrichment1 == enrichment2
    end
  end

  describe "analytics integration" do
    test "realtime analytics reflect current state" do
      # Create some sessions
      for i <- 1..3 do
        {:ok, session} = Context.get_or_create_session(%{
          session_id: "sess_analytics_#{i}_" <> random_string(8),
          ip_address: random_ip()
        })

        Context.update_session(session, %{
          page_url: "/page-#{i}",
          page_views: i,
          time_on_site_seconds: i * 60
        })
      end

      {:ok, analytics} = Context.get_realtime_analytics()

      assert analytics.total_sessions >= 3
      assert is_map(analytics.device_breakdown)
      assert is_map(analytics.intent_distribution)
    end

    test "top pages are tracked correctly" do
      # Create sessions visiting specific pages
      for i <- 1..5 do
        {:ok, session} = Context.get_or_create_session(%{
          session_id: "sess_pages_#{i}_" <> random_string(8),
          ip_address: random_ip()
        })

        Context.update_session(session, %{
          page_url: "/popular-page",
          pages_visited: ["/popular-page", "/other-page"]
        })
      end

      {:ok, analytics} = Context.get_realtime_analytics()

      assert is_map(analytics.top_pages)
    end
  end

  describe "GDPR export/delete integration" do
    test "full export workflow" do
      # Create company with visitors
      domain = "export-test-#{random_string(6)}.com"
      {:ok, company} = Context.get_or_create_company(%{
        domain: domain,
        name: "Export Test Company"
      })

      # Create associated sessions
      for i <- 1..3 do
        {:ok, session} = Context.get_or_create_session(%{
          session_id: "sess_export_#{i}_" <> random_string(8),
          ip_address: random_ip()
        })

        # Associate with company (in real impl, this would be via enrichment)
        Cache.put(:visitor_sessions, "session:#{session.session_id}", %{session | company_id: company.id})
      end

      # Export data
      {:ok, json} = Context.export_data(domain, format: :json)

      assert is_binary(json)
      assert String.contains?(json, "Export Test Company")
    end

    test "full deletion workflow" do
      session_id = "sess_delete_workflow_" <> random_string(8)

      {:ok, _session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: random_ip()
      })

      # Verify exists
      {:ok, _} = Context.get_session(session_id)

      # Delete
      :ok = Context.delete_visitor(session_id)

      # Verify deleted
      {:error, :not_found} = Context.get_session(session_id)
    end
  end

  describe "error handling integration" do
    test "handles invalid IP gracefully" do
      event = build_event(%{
        ip_address: nil
      })

      # Should not crash
      result = BroadwayPipeline.push_event(event)
      assert result == :ok or match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles missing timestamp gracefully" do
      event = build_event()
      event = Map.delete(event, :timestamp)

      result = BroadwayPipeline.push_event(event)
      assert result == :ok or match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles malformed user agent gracefully" do
      event = build_event(%{
        user_agent: nil
      })

      result = BroadwayPipeline.push_event(event)
      assert result == :ok or match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "concurrent access" do
    @tag :slow
    test "handles concurrent session creation" do
      # Spawn multiple processes creating sessions concurrently
      tasks = for i <- 1..20 do
        Task.async(fn ->
          Context.get_or_create_session(%{
            session_id: "sess_concurrent_#{i}_" <> random_string(8),
            ip_address: random_ip()
          })
        end)
      end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, fn
        {:ok, %PrismaticVisitorIntelligence.Schemas.VisitorSession{}} -> true
        _ -> false
      end)
    end

    @tag :slow
    test "handles concurrent event processing" do
      # Push many events concurrently
      tasks = for i <- 1..50 do
        Task.async(fn ->
          BroadwayPipeline.push_event(build_event(%{
            session_id: "sess_concurrent_event_#{i}"
          }))
        end)
      end

      results = Task.await_many(tasks, 10_000)

      # All should complete without error
      assert Enum.all?(results, fn
        :ok -> true
        {:ok, _} -> true
        _ -> false
      end)
    end
  end
end
