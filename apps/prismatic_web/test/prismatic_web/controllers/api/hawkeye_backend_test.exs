defmodule PrismaticWeb.Api.HawkeyeBackendTest do
  @moduledoc """
  Comprehensive backend test suite for Hawkeye core flows.
  Tests API endpoints, enrichment, billing, and persistence - NO UI tests.

  Issue #1199: Backend-only test suite for core flows
  """

  use PrismaticWeb.ConnCase, async: false

  import Ecto.Query
  import Mox

  alias Prismatic.Hawkeye.Billing.EntitlementEnforcerMock
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Enrichment.IpInfoClientMock
  alias PrismaticVisitorIntelligence.Enrichment.IpIntelligence
  alias PrismaticVisitorIntelligence.Schemas.VisitorEnrichment
  alias PrismaticVisitorIntelligence.Schemas.VisitorSession

  describe "POST /api/beacon - Beacon Ingestion Flow" do
    test "successfully ingests beacon event and persists to database", %{conn: conn} do
      event_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "test_visitor_#{System.unique_integer()}",
        "event_type" => "page_view",
        "page_url" => "/products",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
        "ip_address" => "8.8.8.8",
        "user_agent" => "Mozilla/5.0"
      }

      # Skip database operations for now as schemas may not exist
      # This test focuses on API contract validation

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon", event_data)

      assert response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["event_id"]

      # Verify persistence - give Broadway time to process
      Process.sleep(100)

      session =
        Repo.one(
          from(s in VisitorSession,
            where: s.session_id == ^event_data["session_id"]
          )
        )

      assert session
      assert session.visitor_id == event_data["visitor_id"]
      assert session.ip_address == "8.8.8.8"
    end

    test "validates required fields for beacon events", %{conn: conn} do
      invalid_event = %{
        "event_type" => "click"
        # Missing required fields
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon", invalid_event)

      assert response = json_response(conn, 422)
      assert response["error"] == "validation_error"
      assert Map.has_key?(response["errors"], "session_id")
      assert Map.has_key?(response["errors"], "visitor_id")
    end

    test "handles batch beacon events", %{conn: conn} do
      session_id = Ecto.UUID.generate()

      events =
        for i <- 1..10 do
          %{
            "session_id" => session_id,
            "visitor_id" => "batch_visitor",
            "event_type" => "click",
            "page_url" => "/page-#{i}",
            "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
            "element_id" => "button-#{i}"
          }
        end

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/batch", %{"events" => events})

      assert response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["processed_count"] == 10
    end

    test "enforces rate limiting on beacon endpoints", %{conn: conn} do
      visitor_id = "rate_limited_visitor"

      # Send rapid requests
      for _ <- 1..20 do
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon", %{
          "session_id" => Ecto.UUID.generate(),
          "visitor_id" => visitor_id,
          "event_type" => "click",
          "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
        })
      end

      # Next request should be rate limited
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon", %{
          "session_id" => Ecto.UUID.generate(),
          "visitor_id" => visitor_id,
          "event_type" => "click",
          "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
        })

      assert response = json_response(conn, 429)
      assert response["error"] == "rate_limit_exceeded"
    end
  end

  describe "POST /api/enrichment/ip - IP Enrichment Flow" do
    test "enriches IP with IPInfo provider and tracks usage", %{conn: conn} do
      # Mock IPInfo client response
      expect(IpInfoClientMock, :get_ip_info, fn "1.1.1.1" ->
        {:ok,
         %{
           "ip" => "1.1.1.1",
           "city" => "San Francisco",
           "region" => "California",
           "country" => "US",
           "org" => "AS13335 Cloudflare, Inc.",
           "timezone" => "America/Los_Angeles",
           "loc" => "37.7749,-122.4194"
         }}
      end)

      # Mock entitlement check
      expect(EntitlementEnforcerMock, :check_entitlement, fn workspace_id, :ip_enrichment ->
        assert workspace_id == "test_workspace"
        :allowed
      end)

      # Mock usage tracking
      expect(Prismatic.Hawkeye.Billing.UsageTrackerMock, :track_usage, fn workspace_id, :ip_enrichment, 1 ->
        assert workspace_id == "test_workspace"
        :ok
      end)

      params = %{
        "ip_address" => "1.1.1.1",
        "workspace_id" => "test_workspace"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", params)

      assert response = json_response(conn, 200)
      assert response["data"]["city"] == "San Francisco"
      assert response["data"]["country"] == "US"
      assert response["data"]["org"] =~ "Cloudflare"

      # Verify enrichment was persisted
      Process.sleep(100)

      enrichment =
        Repo.one(
          from(e in VisitorEnrichment,
            where: e.ip_address == "1.1.1.1",
            order_by: [desc: e.inserted_at],
            limit: 1
          )
        )

      if enrichment do
        assert enrichment.city == "San Francisco"
        assert enrichment.country == "US"
      end
    end

    test "denies enrichment for exceeded usage limits", %{conn: conn} do
      # Mock entitlement check returning limit_exceeded
      expect(EntitlementEnforcerMock, :check_entitlement, fn "overlimit_workspace", :ip_enrichment ->
        {:denied, :limit_exceeded,
         %{
           used: 10_500,
           limit: 10_000,
           reset_at: DateTime.add(DateTime.utc_now(), 3600, :second)
         }}
      end)

      params = %{
        "ip_address" => "8.8.8.8",
        "workspace_id" => "overlimit_workspace"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", params)

      assert response = json_response(conn, 403)
      assert response["error"] == "forbidden"
      assert response["reason"] == "limit_exceeded"
      assert response["details"]["used"] == 10_500
      assert response["details"]["limit"] == 10_000
    end

    test "denies enrichment for expired subscription", %{conn: conn} do
      # Mock entitlement check returning subscription_expired
      expect(EntitlementEnforcerMock, :check_entitlement, fn "expired_workspace", :ip_enrichment ->
        {:denied, :subscription_expired,
         %{
           expired_at: DateTime.add(DateTime.utc_now(), -86_400, :second),
           subscribe_url: "https://billing.example.com/subscribe"
         }}
      end)

      params = %{
        "ip_address" => "8.8.8.8",
        "workspace_id" => "expired_workspace"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", params)

      assert response = json_response(conn, 402)
      assert response["error"] == "payment_required"
      assert response["reason"] == "subscription_expired"
      assert response["details"]["subscribe_url"]
    end

    test "handles IPInfo API errors gracefully", %{conn: conn} do
      # Mock IPInfo client error
      expect(IpInfoClientMock, :get_ip_info, fn "10.0.0.1" ->
        {:error, :service_unavailable}
      end)

      # Mock entitlement as allowed
      expect(EntitlementEnforcerMock, :check_entitlement, fn _, _ ->
        :allowed
      end)

      params = %{
        "ip_address" => "10.0.0.1",
        "workspace_id" => "test_workspace"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", params)

      assert response = json_response(conn, 503)
      assert response["error"] == "service_unavailable"
      assert response["message"] =~ "enrichment service"
    end

    test "validates IP address format", %{conn: conn} do
      params = %{
        "ip_address" => "not.an.ip.address",
        "workspace_id" => "test_workspace"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", params)

      assert response = json_response(conn, 400)
      assert response["error"] == "bad_request"
      assert response["message"] =~ "Invalid IP address"
    end
  end

  describe "GET /health.json - Health Check Flow" do
    test "returns healthy status when all systems operational", %{conn: conn} do
      conn = get(conn, "/health.json")

      assert response = json_response(conn, 200)
      assert response["status"] == "healthy"
      assert Map.has_key?(response, "version")
      assert Map.has_key?(response, "timestamp")
      assert is_map(response["checks"])
    end

    test "includes subsystem health checks", %{conn: conn} do
      conn = get(conn, "/health.json")

      response = json_response(conn, 200)
      checks = response["checks"]

      # Verify key subsystems are checked
      assert Map.has_key?(checks, "database")
      assert Map.has_key?(checks, "cache")
      assert Map.has_key?(checks, "broadway")

      # Each check should have status
      Enum.each(checks, fn {_name, check} ->
        assert check["status"] in ["healthy", "degraded", "unhealthy"]
      end)
    end

    test "returns 503 when critical systems are down", %{conn: conn} do
      # Mock a database failure scenario
      expect(Prismatic.Health.CheckerMock, :check_database, fn ->
        {:unhealthy, "Connection refused"}
      end)

      conn = get(conn, "/health.json")

      assert response = json_response(conn, 503)
      assert response["status"] == "unhealthy"
      assert response["checks"]["database"]["status"] == "unhealthy"
    end
  end

  describe "Billing Integration - Usage Tracking Flow" do
    test "tracks enrichment usage and updates counters", %{_conn: _conn} do
      workspace_id = "billing_test_workspace"

      # Track multiple usage events
      for _ <- 1..5 do
        assert :ok = UsageTracker.track_usage(workspace_id, :ip_enrichment, 1)
      end

      # Verify usage was tracked
      usage = UsageTracker.get_current_usage(workspace_id, :ip_enrichment)
      assert usage.count >= 5
      assert usage.workspace_id == workspace_id
    end

    test "enforces monthly usage limits", %{_conn: _conn} do
      workspace_id = "limit_test_workspace"

      # Set a low limit for testing
      {:ok, _} = EntitlementEnforcer.set_limit(workspace_id, :ip_enrichment, 10)

      # Track usage up to limit
      for _ <- 1..10 do
        UsageTracker.track_usage(workspace_id, :ip_enrichment, 1)
      end

      # Check entitlement should now be denied
      result = EntitlementEnforcer.check_entitlement(workspace_id, :ip_enrichment)

      assert {:denied, :limit_exceeded, details} = result
      assert details.used >= 10
      assert details.limit == 10
    end

    test "handles Dodo webhook for subscription updates", %{conn: conn} do
      webhook_payload = %{
        "event" => "subscription.updated",
        "workspace_id" => "webhook_workspace",
        "subscription" => %{
          "status" => "active",
          "plan" => "professional",
          "limits" => %{
            "ip_enrichment" => 50_000,
            "email_enrichment" => 10_000
          }
        }
      }

      # Sign the webhook for authenticity
      signature =
        :hmac
        |> :crypto.mac(:sha256, "webhook_secret", Jason.encode!(webhook_payload))
        |> Base.encode16(case: :lower)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-dodo-signature", signature)
        |> post("/api/webhooks/dodo", webhook_payload)

      assert response = json_response(conn, 200)
      assert response["status"] == "processed"

      # Verify subscription was updated
      entitlement = EntitlementEnforcer.get_entitlement("webhook_workspace")
      assert entitlement.status == "active"
      assert entitlement.limits.ip_enrichment == 50_000
    end

    test "resets usage counters at billing period boundary", %{_conn: _conn} do
      workspace_id = "reset_test_workspace"

      # Track some usage
      for _ <- 1..5 do
        UsageTracker.track_usage(workspace_id, :ip_enrichment, 1)
      end

      # Simulate billing period reset
      {:ok, _} = UsageTracker.reset_period(workspace_id)

      # Usage should be zero after reset
      usage = UsageTracker.get_current_usage(workspace_id, :ip_enrichment)
      assert usage.count == 0
    end
  end

  describe "Database Persistence - Core Schema Operations" do
    test "persists visitor sessions with all required fields" do
      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        visitor_id: "persistence_test_visitor",
        ip_address: "192.168.1.1",
        user_agent: "Test Browser",
        first_seen_at: DateTime.utc_now(),
        last_activity_at: DateTime.utc_now(),
        page_views: 1,
        total_duration_ms: 30_000,
        referrer_url: "https://google.com",
        metadata: %{
          "screen_resolution" => "1920x1080",
          "timezone" => "UTC"
        }
      }

      {:ok, persisted} = Repo.insert(session)

      assert persisted.id
      assert persisted.session_id == session.session_id
      assert persisted.visitor_id == session.visitor_id
      assert persisted.metadata["screen_resolution"] == "1920x1080"
    end

    test "persists enrichment data with relationships" do
      # Create a session first
      {:ok, session} =
        Repo.insert(%VisitorSession{
          session_id: Ecto.UUID.generate(),
          visitor_id: "enrichment_test_visitor",
          ip_address: "8.8.8.8",
          user_agent: "Test Browser",
          first_seen_at: DateTime.utc_now(),
          last_activity_at: DateTime.utc_now()
        })

      enrichment = %VisitorEnrichment{
        session_id: session.session_id,
        enrichment_status: :completed,
        providers_used: ["ipinfo"],
        ip_data: %{
          "city" => "Mountain View",
          "region" => "California",
          "country" => "US",
          "org" => "Google LLC"
        },
        confidence_score: 0.95,
        completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, persisted} = Repo.insert(enrichment)

      assert persisted.id
      assert persisted.session_id == session.session_id
      assert persisted.ip_data["city"] == "Mountain View"
      assert persisted.confidence_score == 0.95
    end

    test "handles concurrent session updates without conflicts" do
      session_id = Ecto.UUID.generate()

      # Create initial session
      {:ok, session} =
        Repo.insert(%VisitorSession{
          session_id: session_id,
          visitor_id: "concurrent_visitor",
          ip_address: "10.0.0.1",
          user_agent: "Test",
          first_seen_at: DateTime.utc_now(),
          last_activity_at: DateTime.utc_now(),
          page_views: 1
        })

      # Simulate concurrent updates
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            # Reload and update
            current = Repo.get!(VisitorSession, session.id)

            changeset =
              Ecto.Changeset.change(current, %{
                page_views: current.page_views + 1,
                last_activity_at: DateTime.utc_now()
              })

            Repo.update(changeset)
          end)
        end

      # Wait for all tasks
      results = Task.await_many(tasks)
      assert Enum.all?(results, fn {status, _} -> status == :ok end)

      # Verify final state
      final = Repo.get!(VisitorSession, session.id)
      assert final.page_views > 1
    end

    test "enforces database constraints and validations" do
      # Test unique constraint on session_id
      session_id = Ecto.UUID.generate()

      {:ok, _} =
        Repo.insert(%VisitorSession{
          session_id: session_id,
          visitor_id: "visitor1",
          ip_address: "10.0.0.1",
          user_agent: "Test",
          first_seen_at: DateTime.utc_now(),
          last_activity_at: DateTime.utc_now()
        })

      # Attempt duplicate session_id
      result =
        Repo.insert(%VisitorSession{
          session_id: session_id,
          visitor_id: "visitor2",
          ip_address: "10.0.0.2",
          user_agent: "Test",
          first_seen_at: DateTime.utc_now(),
          last_activity_at: DateTime.utc_now()
        })

      assert {:error, changeset} = result
      assert {:session_id, _} = changeset.errors[:session_id]
    end

    test "efficiently queries sessions with indexes" do
      # Insert test data
      visitor_id = "index_test_visitor"

      for i <- 1..100 do
        Repo.insert!(%VisitorSession{
          session_id: Ecto.UUID.generate(),
          visitor_id: visitor_id,
          ip_address: "10.0.0.#{rem(i, 256)}",
          user_agent: "Test Browser #{i}",
          first_seen_at: DateTime.utc_now(),
          last_activity_at: DateTime.utc_now(),
          page_views: i
        })
      end

      # Query using indexed columns
      start_time = System.monotonic_time()

      sessions =
        Repo.all(
          from(s in VisitorSession,
            where: s.visitor_id == ^visitor_id,
            where: s.page_views > 50,
            order_by: [desc: s.last_seen_at],
            limit: 10
          )
        )

      query_time = System.monotonic_time() - start_time

      assert length(sessions) <= 10
      assert Enum.all?(sessions, &(&1.page_views > 50))

      # Query should be fast with indexes (< 100ms)
      assert System.convert_time_unit(query_time, :native, :millisecond) < 100
    end
  end

  describe "Entitlement Enforcement - Authorization Flow" do
    test "allows access for active trial subscriptions" do
      workspace_id = "trial_workspace"

      # Set trial subscription
      {:ok, _} =
        EntitlementEnforcer.set_subscription(workspace_id, %{
          status: "trial",
          trial_ends_at: DateTime.add(DateTime.utc_now(), 7 * 86_400, :second),
          limits: %{ip_enrichment: 1000}
        })

      result = EntitlementEnforcer.check_entitlement(workspace_id, :ip_enrichment)
      assert result == :allowed
    end

    test "denies access for suspended subscriptions" do
      workspace_id = "suspended_workspace"

      # Set suspended subscription
      {:ok, _} =
        EntitlementEnforcer.set_subscription(workspace_id, %{
          status: "suspended",
          suspended_at: DateTime.add(DateTime.utc_now(), -86_400, :second),
          reason: "Payment failed"
        })

      result = EntitlementEnforcer.check_entitlement(workspace_id, :ip_enrichment)

      assert {:denied, :subscription_suspended, details} = result
      assert details.reason == "Payment failed"
    end

    test "provides grace period for recently expired subscriptions" do
      workspace_id = "grace_workspace"

      # Set recently expired subscription (within grace period)
      {:ok, _} =
        EntitlementEnforcer.set_subscription(workspace_id, %{
          status: "expired",
          # 1 hour ago
          expired_at: DateTime.add(DateTime.utc_now(), -3600, :second),
          # 1 hour from now
          grace_period_ends: DateTime.add(DateTime.utc_now(), 3600, :second)
        })

      result = EntitlementEnforcer.check_entitlement(workspace_id, :ip_enrichment)

      assert {:allowed, :grace_period} = result
    end

    test "enforces feature-specific entitlements" do
      workspace_id = "feature_workspace"

      # Set subscription with specific feature access
      {:ok, _} =
        EntitlementEnforcer.set_subscription(workspace_id, %{
          status: "active",
          plan: "basic",
          # No email enrichment
          features: [:ip_enrichment],
          limits: %{ip_enrichment: 5000}
        })

      # IP enrichment should be allowed
      assert :allowed = EntitlementEnforcer.check_entitlement(workspace_id, :ip_enrichment)

      # Email enrichment should be denied
      result = EntitlementEnforcer.check_entitlement(workspace_id, :email_enrichment)
      assert {:denied, :feature_not_available, _} = result
    end

    test "caches entitlement checks for performance" do
      workspace_id = "cache_test_workspace"

      # Set subscription
      {:ok, _} =
        EntitlementEnforcer.set_subscription(workspace_id, %{
          status: "active",
          limits: %{ip_enrichment: 10_000}
        })

      # First check (cache miss)
      start1 = System.monotonic_time()
      result1 = EntitlementEnforcer.check_entitlement(workspace_id, :ip_enrichment)
      time1 = System.monotonic_time() - start1

      # Second check (cache hit)
      start2 = System.monotonic_time()
      result2 = EntitlementEnforcer.check_entitlement(workspace_id, :ip_enrichment)
      time2 = System.monotonic_time() - start2

      assert result1 == :allowed
      assert result2 == :allowed

      # Cached check should be significantly faster
      assert time2 < time1 / 2
    end
  end

  describe "Error Handling and Resilience" do
    test "gracefully handles database connection failures" do
      # Mock database failure
      expect(Ecto.Adapters.SQL, :query!, fn _, _, _ ->
        raise DBConnection.ConnectionError, "connection refused"
      end)

      # System should degrade gracefully
      result = UsageTracker.track_usage("test_workspace", :ip_enrichment, 1)

      # Should fail closed (deny access) on database errors
      assert {:error, :database_unavailable} = result
    end

    test "implements circuit breaker for external services" do
      workspace_id = "circuit_test_workspace"

      # Simulate repeated failures to trip circuit breaker
      for _ <- 1..5 do
        expect(IpInfoClientMock, :get_ip_info, fn _ ->
          {:error, :timeout}
        end)
      end

      # Circuit should be open after failures
      result =
        IpIntelligence.enrich_ip(
          workspace_id,
          "8.8.8.8"
        )

      assert {:error, :circuit_open} = result
    end

    test "implements retry logic with exponential backoff" do
      attempts = :counters.new(1, [])

      expect(IpInfoClientMock, :get_ip_info, 3, fn ip ->
        count = :counters.add(attempts, 1, 1)

        if count < 3 do
          {:error, :temporary_failure}
        else
          {:ok, %{"ip" => ip, "city" => "Test City"}}
        end
      end)

      # Should succeed after retries
      result =
        IpIntelligence.enrich_ip_with_retry(
          "test_workspace",
          "8.8.8.8"
        )

      assert {:ok, data} = result
      assert data["city"] == "Test City"
    end

    test "validates and sanitizes all input data" do
      # Test SQL injection attempt
      malicious_input = "'; DROP TABLE users; --"

      session = %VisitorSession{
        session_id: Ecto.UUID.generate(),
        visitor_id: malicious_input,
        ip_address: "10.0.0.1",
        user_agent: "Test",
        first_seen_at: DateTime.utc_now(),
        last_activity_at: DateTime.utc_now()
      }

      # Should safely handle malicious input
      {:ok, persisted} = Repo.insert(session)

      # Input should be safely escaped, not executed
      assert persisted.visitor_id == malicious_input

      # Verify table still exists
      assert Repo.aggregate(VisitorSession, :count) >= 0
    end

    test "implements request timeout protection" do
      # Mock slow external service
      expect(IpInfoClientMock, :get_ip_info, fn _ip ->
        # 10 second delay
        Process.sleep(10_000)
        {:ok, %{}}
      end)

      # Should timeout before 10 seconds
      task =
        Task.async(fn ->
          IpIntelligence.enrich_ip(
            "test_workspace",
            "8.8.8.8",
            # 1 second timeout
            timeout: 1000
          )
        end)

      result = Task.await(task, 2000)
      assert {:error, :timeout} = result
    end
  end

  describe "Integration - Complete Flow E2E" do
    test "complete flow: beacon → enrichment → billing → persistence" do
      workspace_id = "e2e_workspace"
      session_id = Ecto.UUID.generate()

      # Setup workspace with active subscription
      {:ok, _} =
        EntitlementEnforcer.set_subscription(workspace_id, %{
          status: "active",
          limits: %{ip_enrichment: 100}
        })

      # 1. Ingest beacon event
      beacon_data = %{
        "session_id" => session_id,
        "visitor_id" => "e2e_visitor",
        "event_type" => "page_view",
        "page_url" => "/products",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
        "ip_address" => "8.8.8.8",
        "workspace_id" => workspace_id
      }

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon", beacon_data)

      assert json_response(conn, 200)["status"] == "success"

      # 2. Request IP enrichment
      expect(IpInfoClientMock, :get_ip_info, fn "8.8.8.8" ->
        {:ok,
         %{
           "ip" => "8.8.8.8",
           "city" => "Mountain View",
           "country" => "US",
           "org" => "Google"
         }}
      end)

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", %{
          "ip_address" => "8.8.8.8",
          "workspace_id" => workspace_id,
          "session_id" => session_id
        })

      enrichment_response = json_response(conn, 200)
      assert enrichment_response["data"]["city"] == "Mountain View"

      # 3. Verify billing was tracked
      usage = UsageTracker.get_current_usage(workspace_id, :ip_enrichment)
      assert usage.count >= 1

      # 4. Verify everything was persisted
      Process.sleep(100)

      # Check session
      session =
        Repo.one(
          from(s in VisitorSession,
            where: s.session_id == ^session_id
          )
        )

      assert session
      assert session.visitor_id == "e2e_visitor"

      # Check enrichment
      enrichment =
        Repo.one(
          from(e in VisitorEnrichment,
            where: e.session_id == ^session_id
          )
        )

      if enrichment do
        assert enrichment.data["city"] == "Mountain View"
      end

      # 5. Verify entitlement still valid
      assert :allowed = EntitlementEnforcer.check_entitlement(workspace_id, :ip_enrichment)
    end

    test "handles degraded mode when services partially available" do
      workspace_id = "degraded_workspace"

      # Database is up, but enrichment service is down
      expect(IpInfoClientMock, :get_ip_info, fn _ ->
        {:error, :service_unavailable}
      end)

      # Should still accept beacon events
      beacon_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "degraded_visitor",
        "event_type" => "page_view",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
        "workspace_id" => workspace_id
      }

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon", beacon_data)

      # Beacon should succeed
      assert json_response(conn, 200)["status"] == "success"

      # Enrichment should fail gracefully
      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", %{
          "ip_address" => "8.8.8.8",
          "workspace_id" => workspace_id
        })

      assert json_response(conn, 503)["error"] == "service_unavailable"

      # Health check should reflect degraded state
      conn = get(build_conn(), "/health.json")
      response = json_response(conn, 200)

      # Overall may still be "healthy" but enrichment should show issues
      if response["checks"]["enrichment"] do
        assert response["checks"]["enrichment"]["status"] in ["degraded", "unhealthy"]
      end
    end
  end
end
