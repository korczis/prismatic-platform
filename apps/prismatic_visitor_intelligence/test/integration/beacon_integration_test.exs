defmodule PrismaticVisitorIntelligence.Integration.BeaconIntegrationTest do
  @moduledoc """
  End-to-end integration test for beacon → pipeline → database flow.

  Tests the complete visitor journey from beacon event ingestion through
  the Broadway pipeline to final storage in the database with enrichment.
  """

  use ExUnit.Case, async: false
  # use Phoenix.ConnTest # Not available in this app

  import ExUnit.CaptureLog
  import Ecto.Query

  alias PrismaticVisitorIntelligence.{
    Ingestion.Endpoint,
    Pipeline.BroadwayPipeline,
    Cache,
    Compliance.DecisionEngine
  }
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Schemas.{Visitor, Session, Event}

  @endpoint PrismaticWeb.Endpoint
  @test_site_id "test_site_integration"
  @test_secret "test_secret_key"

  setup do
    # Clean database
    Repo.delete_all(Event)
    Repo.delete_all(Session)
    Repo.delete_all(Visitor)

    # Configure test secrets
    Application.put_env(:prismatic_visitor_intelligence, :site_secrets, %{
      @test_site_id => @test_secret
    })

    # Ensure pipeline is running
    ensure_pipeline_started()

    # Clear caches
    Cache.clear(:visitor_rate_limits)
    Cache.clear(:visitor_enrichment)

    on_exit(fn ->
      # Cleanup after test
      Repo.delete_all(Event)
      Repo.delete_all(Session)
      Repo.delete_all(Visitor)
    end)

    :ok
  end

  describe "beacon → pipeline → database integration" do
    test "successful beacon event flows through entire pipeline to database" do
      # Generate test event
      event_data = generate_beacon_event()

      # Create valid HMAC signature
      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(event_data, timestamp, @test_secret)

      # Send beacon event
      conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events", event_data)

      # Assert accepted
      assert json_response(conn, 202)["status"] == "accepted"
      event_id = json_response(conn, 202)["event_id"]
      assert event_id

      # Wait for pipeline processing (Broadway is async)
      Process.sleep(500)

      # Verify event stored in database
      event = Repo.get_by(Event, event_id: event_id)
      assert event
      assert event.type == event_data["type"]
      assert event.page_url == event_data["url"]
      assert event.visitor_id == event_data["visitor_id"]

      # Verify visitor created/updated
      visitor = Repo.get_by(Visitor, visitor_id: event_data["visitor_id"])
      assert visitor
      assert visitor.first_seen
      assert visitor.last_seen

      # Verify session created
      session = Repo.get_by(Session, session_id: event_data["session_id"])
      assert session
      assert session.visitor_id == visitor.id
      assert session.start_time
    end

    test "batch beacon events are processed in parallel" do
      # Generate batch of events
      events = for i <- 1..10, do: generate_beacon_event(i)
      batch_data = %{
        "site_id" => @test_site_id,
        "events" => events
      }

      # Create valid HMAC signature
      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(batch_data, timestamp, @test_secret)

      # Send batch
      conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events/batch", batch_data)

      # Assert batch accepted
      response = json_response(conn, 202)
      assert response["status"] == "accepted"
      assert response["accepted"] == 10
      assert response["total"] == 10

      # Wait for parallel processing
      Process.sleep(1000)

      # Verify all events stored
      for event <- events do
        stored = Repo.get_by(Event, visitor_id: event["visitor_id"])
        assert stored
      end

      # Verify correct visitor count
      visitor_count = Repo.aggregate(Visitor, :count)
      assert visitor_count == 10
    end

    test "invalid signature rejects beacon event" do
      event_data = generate_beacon_event()

      conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", "invalid_signature")
        |> put_req_header("x-timestamp", to_string(System.system_time(:millisecond)))
        |> post("/api/v1/visitor-intelligence/events", event_data)

      assert json_response(conn, 401)["error"] == "Invalid signature"

      # Verify no data stored
      Process.sleep(200)
      assert Repo.aggregate(Event, :count) == 0
    end

    test "rate limiting prevents excessive beacon events" do
      # Configure aggressive rate limit for test
      Application.put_env(:prismatic_visitor_intelligence, :rate_limit_per_ip, 3)

      timestamp = System.system_time(:millisecond) |> to_string()

      # Send events up to limit
      for i <- 1..3 do
        event_data = generate_beacon_event(i)
        signature = generate_hmac_signature(event_data, timestamp, @test_secret)

        conn = build_conn()
          |> put_req_header("content-type", "application/json")
          |> put_req_header("x-signature-256", signature)
          |> put_req_header("x-timestamp", timestamp)
          |> post("/api/v1/visitor-intelligence/events", event_data)

        assert json_response(conn, 202)["status"] == "accepted"
      end

      # Next request should be rate limited
      event_data = generate_beacon_event(4)
      signature = generate_hmac_signature(event_data, timestamp, @test_secret)

      conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events", event_data)

      assert json_response(conn, 429)["error"] == "Rate limit exceeded"

      # Reset rate limit config
      Application.put_env(:prismatic_visitor_intelligence, :rate_limit_per_ip, 100)
    end

    test "enrichment occurs during pipeline processing" do
      # Mock enrichment response
      enrichment_data = %{
        company: %{
          name: "Acme Corp",
          domain: "acme.com",
          size: "100-500",
          industry: "Technology"
        },
        person: %{
          name: "John Doe",
          email: "john@acme.com",
          title: "Software Engineer"
        }
      }

      # Configure mock enrichment
      Mox.expect(PrismaticVisitorIntelligence.MockEnrichmentClient, :enrich, fn _event ->
        {:ok, enrichment_data}
      end)

      event_data = generate_beacon_event()
      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(event_data, timestamp, @test_secret)

      conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events", event_data)

      assert json_response(conn, 202)["status"] == "accepted"
      event_id = json_response(conn, 202)["event_id"]

      # Wait for enrichment
      Process.sleep(1000)

      # Verify enrichment data stored
      visitor = Repo.get_by(Visitor, visitor_id: event_data["visitor_id"])
      assert visitor.company_name == "Acme Corp"
      assert visitor.company_domain == "acme.com"
      assert visitor.person_name == "John Doe"
      assert visitor.person_email == "john@acme.com"
    end

    test "compliance filtering blocks non-consented events" do
      # Configure compliance to block
      Mox.expect(PrismaticVisitorIntelligence.MockComplianceEngine, :check_consent, fn _event ->
        {:error, :no_consent}
      end)

      event_data = generate_beacon_event()
      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(event_data, timestamp, @test_secret)

      conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events", event_data)

      assert json_response(conn, 451)["error"] == "Consent required for processing"

      # Verify no data stored
      Process.sleep(200)
      assert Repo.aggregate(Event, :count) == 0
    end

    test "pipeline handles malformed events gracefully" do
      # Missing required fields
      invalid_event = %{
        "site_id" => @test_site_id,
        "visitor_id" => "visitor_bad"
        # Missing: type, url, timestamp
      }

      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(invalid_event, timestamp, @test_secret)

      conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events", invalid_event)

      response = json_response(conn, 400)
      assert response["error"] == "Invalid event"
      assert response["details"] =~ "Missing fields"

      # Verify no data stored
      Process.sleep(200)
      assert Repo.aggregate(Event, :count) == 0
    end

    test "pipeline recovers from temporary database failure" do
      # Simulate database failure
      Mox.expect(PrismaticVisitorIntelligence.MockRepo, :insert, 2, fn _changeset ->
        {:error, %Ecto.Changeset{errors: [db: {"connection refused", []}]}}
      end)

      # Then recover
      Mox.expect(PrismaticVisitorIntelligence.MockRepo, :insert, 1, fn changeset ->
        {:ok, changeset.data}
      end)

      event_data = generate_beacon_event()
      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(event_data, timestamp, @test_secret)

      # First attempt - should accept but fail to store
      log = capture_log(fn ->
        conn = build_conn()
          |> put_req_header("content-type", "application/json")
          |> put_req_header("x-signature-256", signature)
          |> put_req_header("x-timestamp", timestamp)
          |> post("/api/v1/visitor-intelligence/events", event_data)

        # Event accepted (async processing)
        assert json_response(conn, 202)["status"] == "accepted"
        Process.sleep(500)
      end)

      # Should log database error
      assert log =~ "Database error"

      # Retry should succeed after recovery
      new_timestamp = System.system_time(:millisecond) |> to_string()
      new_signature = generate_hmac_signature(event_data, new_timestamp, @test_secret)

      conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", new_signature)
        |> put_req_header("x-timestamp", new_timestamp)
        |> post("/api/v1/visitor-intelligence/events", event_data)

      assert json_response(conn, 202)["status"] == "accepted"

      # Wait for processing
      Process.sleep(500)

      # Should eventually store (after retry logic)
      visitor = Repo.get_by(Visitor, visitor_id: event_data["visitor_id"])
      assert visitor
    end

    test "concurrent beacon events maintain data consistency" do
      visitor_id = "concurrent_visitor"

      # Send 20 concurrent events for same visitor
      tasks = for i <- 1..20 do
        Task.async(fn ->
          event_data = generate_beacon_event(i) |> Map.put("visitor_id", visitor_id)
          timestamp = System.system_time(:millisecond) |> to_string()
          signature = generate_hmac_signature(event_data, timestamp, @test_secret)

          conn = build_conn()
            |> put_req_header("content-type", "application/json")
            |> put_req_header("x-signature-256", signature)
            |> put_req_header("x-timestamp", timestamp)
            |> post("/api/v1/visitor-intelligence/events", event_data)

          json_response(conn, 202)
        end)
      end

      # Wait for all tasks
      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1["status"] == "accepted"))

      # Wait for pipeline processing
      Process.sleep(2000)

      # Verify data consistency
      visitor = Repo.get_by(Visitor, visitor_id: visitor_id)
      assert visitor

      events = Repo.all(from e in Event, where: e.visitor_id == ^visitor_id)
      assert length(events) == 20

      # Verify no duplicate event IDs
      event_ids = Enum.map(events, & &1.event_id)
      assert length(event_ids) == length(Enum.uniq(event_ids))
    end
  end

  describe "health monitoring during integration" do
    test "health endpoint reports pipeline status" do
      conn = build_conn()
        |> get("/api/v1/visitor-intelligence/health")

      response = json_response(conn, 200)
      assert response["status"] == "healthy"
      assert response["pipeline"] == "running"
      assert response["timestamp"]
    end

    test "telemetry events are emitted during processing" do
      # Attach telemetry handler
      :telemetry.attach(
        "test-beacon-telemetry",
        [:visitor_intelligence, :pipeline, :event, :processed],
        fn _name, measurements, metadata, _config ->
          send(self(), {:telemetry, measurements, metadata})
        end,
        nil
      )

      event_data = generate_beacon_event()
      timestamp = System.system_time(:millisecond) |> to_string()
      signature = generate_hmac_signature(event_data, timestamp, @test_secret)

      conn = build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", signature)
        |> put_req_header("x-timestamp", timestamp)
        |> post("/api/v1/visitor-intelligence/events", event_data)

      assert json_response(conn, 202)["status"] == "accepted"

      # Wait for telemetry
      assert_receive {:telemetry, measurements, metadata}, 2000
      assert measurements[:duration]
      assert metadata[:event_id]
      assert metadata[:visitor_id] == event_data["visitor_id"]

      # Cleanup
      :telemetry.detach("test-beacon-telemetry")
    end
  end

  # Helper Functions

  defp ensure_pipeline_started do
    unless Process.whereis(BroadwayPipeline) do
      {:ok, _} = BroadwayPipeline.start_link([])
      Process.sleep(100)
    end
  end

  defp generate_beacon_event(index \\ 1) do
    %{
      "site_id" => @test_site_id,
      "type" => "pageview",
      "url" => "https://example.com/page-#{index}",
      "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
      "visitor_id" => "visitor_#{index}",
      "session_id" => "session_#{index}",
      "user_agent" => "Mozilla/5.0 Test Browser",
      "referrer" => "https://google.com",
      "ip_address" => "192.168.1.#{rem(index, 255)}",
      "utm_source" => "test",
      "utm_campaign" => "integration_test"
    }
  end

  defp generate_hmac_signature(data, timestamp, secret) do
    payload = "#{timestamp}.#{Jason.encode!(data)}"
    mac = :crypto.mac(:hmac, :sha256, secret, payload) |> Base.encode16(case: :lower)
    "sha256=#{mac}"
  end
end