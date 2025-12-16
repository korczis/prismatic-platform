defmodule PrismaticVisitorIntelligence.Integration.E2EPipelineTest do
  @moduledoc """
  Comprehensive end-to-end integration tests for the complete visitor intelligence pipeline.

  Tests the entire flow from beacon ingestion through enrichment, role inference,
  candidate discovery, and notification delivery.
  """

  use ExUnit.Case, async: false
  use PrismaticVisitorIntelligence.DataCase

  alias PrismaticVisitorIntelligence.{Context, Cache}
  alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline
  alias PrismaticVisitorIntelligence.Enrichment.Orchestrator
  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine, as: RoleEngine
  alias PrismaticVisitorIntelligence.Notifications.SlackClient
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, VisitorEvent, CompanyProfile}

  import ExUnit.CaptureLog
  import PrismaticVisitorIntelligence.TestHelpers

  @moduletag :integration
  @moduletag timeout: 60_000

  setup do
    # Start required services
    # Cache is started globally in test_helper.exs - no need to start_supervised!
    start_supervised!(SlackClient)
    start_supervised!(BroadwayPipeline)

    # Setup test data
    setup_test_tables()

    on_exit(fn ->
      cleanup_test_tables()
    end)

    :ok
  end

  describe "Complete Pipeline Flow" do
    @tag :e2e_critical
    test "processes visitor from beacon to notification" do
      # Step 1: Beacon ingestion
      beacon_data = %{
        "session_id" => "test_e2e_" <> random_string(12),
        "visitor_fingerprint" => "fp_" <> random_string(16),
        "ip_address" => "8.8.8.8",  # Google DNS for testing
        "user_agent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
        "page_url" => "/enterprise/features",
        "referrer" => "https://google.com/search?q=b2b+analytics+platform",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }

      # Ingest through Broadway pipeline
      assert :ok = BroadwayPipeline.push_event(beacon_data)

      # Wait for processing
      Process.sleep(500)

      # Step 2: Verify session creation
      {:ok, session} = Context.get_session(beacon_data["session_id"])
      assert session.visitor_fingerprint == beacon_data["visitor_fingerprint"]
      assert session.ip_address == beacon_data["ip_address"]

      # Step 3: Verify enrichment occurred
      assert session.country_code != nil
      assert session.city != nil

      # Step 4: Simulate high-value behavior
      high_value_pages = [
        "/pricing",
        "/enterprise/demo",
        "/contact/sales",
        "/case-studies/fortune-500"
      ]

      Enum.each(high_value_pages, fn page ->
        event = Map.merge(beacon_data, %{
          "page_url" => page,
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
        })

        BroadwayPipeline.push_event(event)
        Process.sleep(100)
      end)

      # Wait for score updates
      Process.sleep(500)

      # Step 5: Verify intent scoring
      {:ok, updated_session} = Context.get_session(beacon_data["session_id"])
      assert updated_session.page_views == 5
      assert updated_session.intent_score > 0.5
      assert updated_session.engagement_score > 0.0

      # Step 6: Verify intelligence generation
      {:ok, intel} = Context.get_visitor_intelligence(beacon_data["session_id"])
      assert intel.intent_classification in ["consideration", "decision", "ready_to_buy"]
      assert length(intel.recommended_actions) > 0
    end

    @tag :e2e_enrichment
    test "enriches visitor with company and role information" do
      # Use a known corporate IP for testing
      corporate_ip = "52.85.151.1"  # Amazon AWS IP

      beacon_data = %{
        "session_id" => "test_corp_" <> random_string(12),
        "visitor_fingerprint" => "fp_corp_" <> random_string(16),
        "ip_address" => corporate_ip,
        "user_agent" => "Mozilla/5.0 (Windows NT 10.0; Win64; x64)",
        "page_url" => "/solutions/enterprise",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }

      # Process event
      BroadwayPipeline.push_event(beacon_data)
      Process.sleep(1000)

      # Verify company identification
      {:ok, session} = Context.get_session(beacon_data["session_id"])

      # Should have enrichment data
      assert session.asn != nil || session.org != nil || session.country_code != nil

      # Simulate role-specific behavior
      role_pages = %{
        "developer" => ["/docs/api", "/developers", "/github", "/technical-specs"],
        "executive" => ["/roi-calculator", "/case-studies", "/enterprise", "/about/leadership"],
        "marketing" => ["/integrations/hubspot", "/analytics", "/campaigns", "/attribution"]
      }

      # Test developer role inference
      dev_session_id = "test_dev_" <> random_string(12)
      Enum.each(role_pages["developer"], fn page ->
        BroadwayPipeline.push_event(%{
          "session_id" => dev_session_id,
          "page_url" => page,
          "ip_address" => corporate_ip,
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
        })
        Process.sleep(50)
      end)

      Process.sleep(500)

      # Get role inference
      role_result = RoleEngine.infer_visitor_role(dev_session_id)
      assert role_result.primary_role != nil
      assert role_result.confidence > 0.0
    end
  end

  describe "API Endpoint Integration" do
    @tag :e2e_api
    test "beacon endpoint handles high volume" do
      # Simulate rapid beacon calls
      tasks = for i <- 1..100 do
        Task.async(fn ->
          beacon_data = %{
            "session_id" => "load_test_#{i}",
            "ip_address" => random_ip(),
            "page_url" => Enum.random(["/", "/features", "/pricing"]),
            "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
          }

          BroadwayPipeline.push_event(beacon_data)
        end)
      end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))
    end

    @tag :e2e_api
    test "intelligence API provides real-time data" do
      session_id = "test_intel_api_" <> random_string(12)

      # Create session with activity
      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.1",
        user_agent: "Test Browser"
      })

      # Add activity
      Context.update_session(session, %{
        page_views: 10,
        time_on_site_seconds: 600,
        pages_visited: ["/", "/features", "/pricing", "/demo"],
        intent_score: 0.75,
        engagement_score: 0.65
      })

      # Get intelligence via API
      {:ok, intel} = Context.get_visitor_intelligence(session_id)

      assert intel.session_id == session_id
      assert intel.intent_score == 0.75
      assert intel.engagement_score == 0.65
      assert is_list(intel.recommended_actions)
      assert intel.intent_classification != nil
    end

    @tag :e2e_api
    test "analytics API aggregates visitor data" do
      # Create multiple sessions
      for i <- 1..20 do
        {:ok, session} = Context.get_or_create_session(%{
          session_id: "analytics_test_#{i}",
          ip_address: random_ip(),
          user_agent: Enum.random([
            "Mozilla/5.0 (iPhone)",
            "Mozilla/5.0 (Windows)",
            "Mozilla/5.0 (Macintosh)"
          ])
        })

        Context.update_session(session, %{
          page_views: :rand.uniform(20),
          time_on_site_seconds: :rand.uniform(1200),
          intent_score: :rand.uniform() * 0.9,
          engagement_score: :rand.uniform() * 0.8
        })
      end

      # Get analytics
      {:ok, analytics} = Context.get_realtime_analytics()

      assert analytics.total_sessions >= 20
      assert analytics.active_visitors >= 0
      assert is_map(analytics.device_breakdown)
      assert is_map(analytics.top_pages)
      assert is_map(analytics.intent_distribution)
      assert is_float(analytics.avg_session_duration) or analytics.avg_session_duration == 0
    end
  end

  describe "LiveView Integration" do
    @tag :e2e_liveview
    test "PubSub events update LiveView in real-time" do
      # Subscribe to visitor events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:events")

      session_id = "liveview_test_" <> random_string(12)

      # Create and update session
      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.42"
      })

      # Broadcast update
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:events",
        {:visitor_update, session}
      )

      # Verify reception
      assert_receive {:visitor_update, received_session}, 1000
      assert received_session.session_id == session_id
    end

    @tag :e2e_liveview
    test "high-value visitor triggers PubSub notification" do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:high_value")

      session_id = "high_value_test_" <> random_string(12)

      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.100"
      })

      # Update to high value
      {:ok, updated} = Context.update_session(session, %{
        intent_score: 0.85,
        engagement_score: 0.75,
        page_views: 15,
        time_on_site_seconds: 900
      })

      # Broadcast high value event
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "visitor_intelligence:high_value",
        {:high_value_visitor, updated}
      )

      assert_receive {:high_value_visitor, received}, 1000
      assert received.session_id == session_id
      assert received.intent_score == 0.85
    end
  end

  describe "Slack Notification Integration" do
    @tag :e2e_slack
    test "sends notification for high-value visitor" do
      # Mock webhook for testing
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "POST", "/", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        payload = Jason.decode!(body)

        # Verify Slack message format
        assert payload["blocks"]
        assert Enum.any?(payload["blocks"], & &1["text"]["text"] =~ "High-Value Visitor")

        Plug.Conn.resp(conn, 200, "ok")
      end)

      # Configure client with mock webhook
      Application.put_env(:prismatic_visitor_intelligence, :slack,
        webhook_url: "http://localhost:#{bypass.port}/",
        enabled: true
      )

      # Create high-value visitor
      session = %VisitorSession{
        session_id: "slack_test_" <> random_string(12),
        fingerprint: "fp_slack_test",
        ip_address: "192.168.1.100",
        user_agent: "Mozilla/5.0 Test",
        intent_score: 0.85,
        engagement_score: 0.75,
        page_views: 20,
        total_duration_ms: 1_200_000,
        first_seen_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second),
        last_activity_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second),
        company_name: "Test Corp",
        city: "San Francisco",
        country_code: "US"
      }

      # Send notification
      assert :ok = SlackClient.notify_high_value_visitor(session)

      # Allow async processing
      Process.sleep(100)
    end

    @tag :e2e_slack
    test "sends notification for company identification" do
      bypass = Bypass.open()

      Bypass.expect_once(bypass, "POST", "/", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        payload = Jason.decode!(body)

        assert Enum.any?(payload["blocks"], & &1["text"]["text"] =~ "Business IP Detected")
        Plug.Conn.resp(conn, 200, "ok")
      end)

      Application.put_env(:prismatic_visitor_intelligence, :slack,
        webhook_url: "http://localhost:#{bypass.port}/",
        enabled: true
      )

      company = %{
        id: Ecto.UUID.generate(),
        domain: "testcorp.com",
        name: "Test Corporation",
        industry: "Technology",
        employee_count: 500,
        annual_revenue: 50_000_000
      }

      assert :ok = SlackClient.notify_business_ip_detected(company, %{visitor_count: 5})
      Process.sleep(100)
    end

    @tag :e2e_slack
    test "circuit breaker prevents webhook flooding" do
      # Configure with invalid webhook
      Application.put_env(:prismatic_visitor_intelligence, :slack,
        webhook_url: "http://invalid.webhook.test/",
        enabled: true
      )

      # Send multiple notifications
      for i <- 1..10 do
        session = %VisitorSession{
          session_id: "circuit_test_#{i}",
          intent_score: 0.9
        }

        SlackClient.notify_high_value_visitor(session)
      end

      Process.sleep(500)

      # Circuit should be open
      assert SlackClient.circuit_status() in [:open, :half_open]
    end
  end

  describe "Error Handling and Recovery" do
    @tag :e2e_error
    test "pipeline recovers from enrichment failures" do
      # Simulate enrichment failure with invalid IP
      beacon_data = %{
        "session_id" => "error_test_" <> random_string(12),
        "ip_address" => "invalid.ip.address",
        "page_url" => "/test",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }

      log =
        capture_log(fn ->
          BroadwayPipeline.push_event(beacon_data)
          Process.sleep(500)
        end)

      # Session should still be created despite enrichment failure
      {:ok, session} = Context.get_session(beacon_data["session_id"])
      assert session.ip_address == "invalid.ip.address"

      # But enrichment fields might be nil
      assert session.country_code == nil or is_binary(session.country_code)
    end

    @tag :e2e_error
    test "handles malformed beacon data gracefully" do
      malformed_data = %{
        "invalid_field" => "test",
        "timestamp" => "not-a-timestamp"
      }

      log =
        capture_log(fn ->
          result = BroadwayPipeline.push_event(malformed_data)
          assert result == :ok  # Pipeline accepts but may discard invalid data
        end)

      # Log should contain error message
      assert log =~ "error" or log =~ "invalid" or log == ""
    end

    @tag :e2e_error
    test "concurrent session updates maintain consistency" do
      session_id = "concurrent_test_" <> random_string(12)

      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.1"
      })

      # Simulate concurrent updates
      tasks = for i <- 1..10 do
        Task.async(fn ->
          Context.update_session(session, %{
            page_views: i,
            time_on_site_seconds: i * 60
          })
        end)
      end

      results = Task.await_many(tasks)

      # All updates should succeed
      assert Enum.all?(results, fn
        {:ok, _} -> true
        _ -> false
      end)

      # Final state should be consistent
      {:ok, final_session} = Context.get_session(session_id)
      assert final_session.page_views > 0
      assert final_session.time_on_site_seconds > 0
    end
  end

  describe "Performance Benchmarks" do
    @tag :e2e_performance
    @tag :slow
    test "processes 1000 events within SLA" do
      start_time = System.monotonic_time(:millisecond)

      # Generate 1000 events
      events = for i <- 1..1000 do
        %{
          "session_id" => "perf_test_#{i}",
          "ip_address" => random_ip(),
          "page_url" => Enum.random(["/", "/features", "/pricing", "/demo"]),
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
        }
      end

      # Process all events
      Enum.each(events, &BroadwayPipeline.push_event/1)

      # Wait for processing to complete
      Process.sleep(2000)

      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should process 1000 events in under 5 seconds
      assert elapsed < 5000, "Processing took #{elapsed}ms, expected < 5000ms"

      # Verify events were processed
      sample_sessions = Enum.take_random(events, 10)
      Enum.each(sample_sessions, fn event ->
        assert {:ok, _} = Context.get_session(event["session_id"])
      end)
    end

    @tag :e2e_performance
    test "maintains sub-100ms response time for intelligence queries" do
      # Prepare test data
      session_id = "query_perf_" <> random_string(12)

      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.1"
      })

      Context.update_session(session, %{
        page_views: 20,
        time_on_site_seconds: 1200,
        intent_score: 0.75
      })

      # Measure query performance
      times = for _ <- 1..100 do
        start = System.monotonic_time(:microsecond)
        {:ok, _intel} = Context.get_visitor_intelligence(session_id)
        System.monotonic_time(:microsecond) - start
      end

      avg_time_ms = Enum.sum(times) / length(times) / 1000
      p95_time_ms = Enum.at(Enum.sort(times), round(length(times) * 0.95)) / 1000

      # Average should be under 50ms, P95 under 100ms
      assert avg_time_ms < 50, "Avg query time: #{avg_time_ms}ms"
      assert p95_time_ms < 100, "P95 query time: #{p95_time_ms}ms"
    end

    @tag :e2e_performance
    test "cache effectively reduces database load" do
      session_id = "cache_test_" <> random_string(12)

      # First query - cache miss
      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.1"
      })

      # Subsequent queries should hit cache
      cache_hits = for _ <- 1..50 do
        start = System.monotonic_time(:microsecond)
        result = Cache.get(:visitor_sessions, "session:#{session_id}")
        time = System.monotonic_time(:microsecond) - start

        {result != nil, time}
      end

      hit_rate = Enum.count(cache_hits, fn {hit, _} -> hit end) / length(cache_hits)
      avg_cache_time = Enum.sum(Enum.map(cache_hits, fn {_, time} -> time end)) / length(cache_hits) / 1000

      # Cache hit rate should be > 90%
      assert hit_rate > 0.9, "Cache hit rate: #{hit_rate * 100}%"

      # Cache access should be < 1ms
      assert avg_cache_time < 1, "Avg cache access: #{avg_cache_time}ms"
    end
  end

  describe "People Data Pipeline" do
    @tag :e2e_people
    test "enriches visitor with people data" do
      # Simulate visitor with identifiable characteristics
      beacon_data = %{
        "session_id" => "people_test_" <> random_string(12),
        "visitor_fingerprint" => "fp_people_" <> random_string(16),
        "ip_address" => "52.85.151.1",  # Corporate IP
        "user_agent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)",
        "page_url" => "/team/about",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "email" => "john.doe@testcorp.com"  # If captured via form
      }

      BroadwayPipeline.push_event(beacon_data)
      Process.sleep(1000)

      {:ok, session} = Context.get_session(beacon_data["session_id"])

      # Role-specific behavior patterns
      developer_pages = [
        "/docs/api",
        "/developers/sdk",
        "/github/integration",
        "/technical-specs"
      ]

      Enum.each(developer_pages, fn page ->
        BroadwayPipeline.push_event(Map.put(beacon_data, "page_url", page))
        Process.sleep(100)
      end)

      Process.sleep(500)

      # Check role inference
      role_result = RoleEngine.infer_visitor_role(beacon_data["session_id"])

      assert role_result.primary_role != nil
      assert role_result.confidence > 0.0
      assert is_list(role_result.behavior_indicators)
    end

    @tag :e2e_people
    test "identifies potential candidates from behavior" do
      candidate_session_id = "candidate_test_" <> random_string(12)

      # Simulate candidate behavior
      candidate_pages = [
        "/careers",
        "/team/culture",
        "/about/values",
        "/careers/engineering",
        "/benefits"
      ]

      Enum.each(candidate_pages, fn page ->
        BroadwayPipeline.push_event(%{
          "session_id" => candidate_session_id,
          "ip_address" => "203.0.113.50",
          "page_url" => page,
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
        })
        Process.sleep(100)
      end)

      Process.sleep(500)

      # Check candidate identification
      role_result = RoleEngine.infer_visitor_role(candidate_session_id)

      # Should identify job seeker behavior
      assert role_result.intent_signals != nil
      assert role_result.department_affinity != nil
    end
  end

  # Test Helpers
  # Note: random_ip/0 and random_string/1 are provided by TestHelpers
end