defmodule PrismaticVisitorIntelligence.Integration.VisitorsAPIIntegrationTest do
  @moduledoc """
  Integration tests for the Customer API with real data flow.

  Tests the complete API functionality including authentication, data retrieval,
  filtering, pagination, and real-time updates.
  """

  use ExUnit.Case, async: false
  use Phoenix.ConnTest

  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.{
    Schemas.Customer,
    Schemas.Visitor,
    Schemas.Session,
    Schemas.Event,
    Auth.APIKey
  }

  @endpoint PrismaticWeb.Endpoint

  setup do
    # Clean database
    Repo.delete_all(Event)
    Repo.delete_all(Session)
    Repo.delete_all(Visitor)
    Repo.delete_all(Customer)
    Repo.delete_all(APIKey)

    # Create test customer with API key
    {:ok, customer} = create_test_customer()
    {:ok, api_key} = create_api_key(customer)

    # Create test data
    {:ok, visitors} = create_test_visitors(customer, 25)
    {:ok, sessions} = create_test_sessions(visitors)
    {:ok, events} = create_test_events(sessions)

    on_exit(fn ->
      # Cleanup
      Repo.delete_all(Event)
      Repo.delete_all(Session)
      Repo.delete_all(Visitor)
      Repo.delete_all(Customer)
      Repo.delete_all(APIKey)
    end)

    %{
      customer: customer,
      api_key: api_key,
      visitors: visitors,
      sessions: sessions,
      events: events
    }
  end

  describe "Customer API Authentication" do
    test "valid API key authenticates successfully", %{api_key: api_key} do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 200)
      assert conn.assigns.current_customer
    end

    test "invalid API key returns 401", _context do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer invalid_key")
        |> get("/api/v1/visitors")

      assert json_response(conn, 401)["error"] == "Invalid API key"
    end

    test "missing API key returns 401", _context do
      conn = build_conn()
        |> get("/api/v1/visitors")

      assert json_response(conn, 401)["error"] == "API key required"
    end

    test "expired API key returns 401", %{api_key: api_key} do
      # Expire the key
      api_key
      |> Ecto.Changeset.change(expires_at: DateTime.add(DateTime.utc_now(), -3600, :second))
      |> Repo.update!()

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 401)["error"] == "API key expired"
    end

    test "revoked API key returns 401", %{api_key: api_key} do
      # Revoke the key
      api_key
      |> Ecto.Changeset.change(revoked: true)
      |> Repo.update!()

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 401)["error"] == "API key revoked"
    end
  end

  describe "Visitors List API" do
    test "returns paginated list of visitors", %{api_key: api_key} do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      response = json_response(conn, 200)
      assert response["data"]
      assert length(response["data"]) == 20  # Default page size
      assert response["meta"]["total"] == 25
      assert response["meta"]["page"] == 1
      assert response["meta"]["page_size"] == 20
      assert response["meta"]["total_pages"] == 2
    end

    test "supports pagination parameters", %{api_key: api_key} do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors", %{page: 2, page_size: 10})

      response = json_response(conn, 200)
      assert length(response["data"]) == 10
      assert response["meta"]["page"] == 2
      assert response["meta"]["page_size"] == 10
    end

    test "filters by date range", %{api_key: api_key} do
      from_date = DateTime.add(DateTime.utc_now(), -7 * 24 * 3600, :second)
      to_date = DateTime.utc_now()

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors", %{
          from: DateTime.to_iso8601(from_date),
          to: DateTime.to_iso8601(to_date)
        })

      response = json_response(conn, 200)
      assert response["data"]

      # All visitors should be within date range
      for visitor <- response["data"] do
        last_seen = DateTime.from_iso8601!(visitor["last_seen"])
        assert DateTime.compare(last_seen, from_date) in [:gt, :eq]
        assert DateTime.compare(last_seen, to_date) in [:lt, :eq]
      end
    end

    test "filters by company name", %{api_key: api_key} do
      # Update some visitors with company info
      [v1, v2 | _] = Repo.all(Visitor, limit: 2)
      v1 |> Ecto.Changeset.change(company_name: "Acme Corp") |> Repo.update!()
      v2 |> Ecto.Changeset.change(company_name: "Acme Corp") |> Repo.update!()

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors", %{company: "Acme Corp"})

      response = json_response(conn, 200)
      assert length(response["data"]) == 2
      assert Enum.all?(response["data"], &(&1["company_name"] == "Acme Corp"))
    end

    test "filters by identified/anonymous", %{api_key: api_key} do
      # Mark some visitors as identified
      [v1, v2 | _] = Repo.all(Visitor, limit: 2)
      v1 |> Ecto.Changeset.change(person_email: "john@example.com") |> Repo.update!()
      v2 |> Ecto.Changeset.change(person_email: "jane@example.com") |> Repo.update!()

      # Get identified visitors
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors", %{identified: true})

      response = json_response(conn, 200)
      assert length(response["data"]) == 2
      assert Enum.all?(response["data"], &(&1["person_email"] != nil))

      # Get anonymous visitors
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors", %{identified: false})

      response = json_response(conn, 200)
      assert length(response["data"]) == 23
      assert Enum.all?(response["data"], &(&1["person_email"] == nil))
    end

    test "sorts visitors by last_seen descending", %{api_key: api_key} do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors", %{sort: "last_seen", order: "desc"})

      response = json_response(conn, 200)
      dates = Enum.map(response["data"], &DateTime.from_iso8601!(&1["last_seen"]))

      # Verify descending order
      assert dates == Enum.sort(dates, {:desc, DateTime})
    end

    test "includes enrichment data when available", %{api_key: api_key} do
      # Add enrichment data to a visitor
      visitor = Repo.all(Visitor, limit: 1) |> List.first()
      visitor
      |> Ecto.Changeset.change(%{
        company_name: "Tech Corp",
        company_domain: "techcorp.com",
        company_size: "100-500",
        company_industry: "Technology",
        person_name: "John Smith",
        person_email: "john@techcorp.com",
        person_title: "CTO",
        enriched_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })
      |> Repo.update!()

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}")

      response = json_response(conn, 200)
      assert response["company_name"] == "Tech Corp"
      assert response["company_domain"] == "techcorp.com"
      assert response["person_name"] == "John Smith"
      assert response["person_email"] == "john@techcorp.com"
      assert response["enrichment_status"] == "enriched"
    end
  end

  describe "Visitor Detail API" do
    test "returns detailed visitor information", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}")

      response = json_response(conn, 200)
      assert response["visitor_id"] == visitor.visitor_id
      assert response["first_seen"]
      assert response["last_seen"]
      assert response["total_sessions"]
      assert response["total_events"]
      assert response["sessions"]
    end

    test "includes visitor sessions with events", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}")

      response = json_response(conn, 200)
      assert response["sessions"]
      assert length(response["sessions"]) > 0

      session = List.first(response["sessions"])
      assert session["session_id"]
      assert session["start_time"]
      assert session["duration"]
      assert session["events"]
      assert length(session["events"]) > 0
    end

    test "returns 404 for non-existent visitor", %{api_key: api_key} do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/non_existent_visitor")

      assert json_response(conn, 404)["error"] == "Visitor not found"
    end

    test "returns 404 for visitor from different customer", %{api_key: api_key} do
      # Create visitor for different customer
      {:ok, other_customer} = create_test_customer("other_customer")
      {:ok, other_visitor} = create_visitor(other_customer, "other_visitor")

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{other_visitor.visitor_id}")

      assert json_response(conn, 404)["error"] == "Visitor not found"
    end

    test "includes calculated metrics", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}")

      response = json_response(conn, 200)
      assert response["metrics"]["avg_session_duration"]
      assert response["metrics"]["total_page_views"]
      assert response["metrics"]["engagement_score"]
      assert response["metrics"]["last_activity"]
    end
  end

  describe "Visitor Timeline API" do
    test "returns chronological timeline of visitor events", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}/timeline")

      response = json_response(conn, 200)
      assert response["timeline"]
      assert length(response["timeline"]) > 0

      # Verify chronological order
      timestamps = Enum.map(response["timeline"], &DateTime.from_iso8601!(&1["timestamp"]))
      assert timestamps == Enum.sort(timestamps)
    end

    test "supports timeline pagination", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}/timeline", %{page_size: 5})

      response = json_response(conn, 200)
      assert length(response["timeline"]) <= 5
      assert response["meta"]["has_more"]
      assert response["meta"]["next_cursor"]
    end

    test "filters timeline by event type", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}/timeline", %{type: "pageview"})

      response = json_response(conn, 200)
      assert Enum.all?(response["timeline"], &(&1["type"] == "pageview"))
    end
  end

  describe "Visitor Enrichment API" do
    test "triggers manual enrichment for visitor", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      # Mock enrichment service
      Mox.expect(PrismaticVisitorIntelligence.MockEnrichmentClient, :enrich, fn _visitor_id ->
        {:ok, %{
          company: %{name: "Enriched Corp", domain: "enriched.com"},
          person: %{name: "Jane Doe", email: "jane@enriched.com"}
        }}
      end)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> post("/api/v1/visitors/#{visitor.visitor_id}/enrich")

      response = json_response(conn, 202)
      assert response["status"] == "enrichment_started"
      assert response["visitor_id"] == visitor.visitor_id

      # Wait for async enrichment
      Process.sleep(500)

      # Verify enrichment applied
      updated = Repo.get_by(Visitor, visitor_id: visitor.visitor_id)
      assert updated.company_name == "Enriched Corp"
      assert updated.person_email == "jane@enriched.com"
    end

    test "returns 400 for already enriched visitor", %{api_key: api_key} do
      # Create pre-enriched visitor
      visitor = Repo.all(Visitor, limit: 1) |> List.first()
      visitor
      |> Ecto.Changeset.change(%{
        company_name: "Already Enriched",
        enriched_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })
      |> Repo.update!()

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> post("/api/v1/visitors/#{visitor.visitor_id}/enrich")

      assert json_response(conn, 400)["error"] == "Visitor already enriched"
    end

    test "handles enrichment service failures gracefully", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      # Mock enrichment failure
      Mox.expect(PrismaticVisitorIntelligence.MockEnrichmentClient, :enrich, fn _visitor_id ->
        {:error, :service_unavailable}
      end)

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> post("/api/v1/visitors/#{visitor.visitor_id}/enrich")

      assert json_response(conn, 503)["error"] == "Enrichment service unavailable"
    end
  end

  describe "Visitor Export API" do
    test "exports visitor data as CSV", %{api_key: api_key} do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("accept", "text/csv")
        |> get("/api/v1/visitors/export")

      assert response(conn, 200)
      assert get_resp_header(conn, "content-type") == ["text/csv; charset=utf-8"]

      csv_data = response(conn, 200)
      lines = String.split(csv_data, "\n")

      # Check CSV header
      assert List.first(lines) =~ "visitor_id,first_seen,last_seen"
      # Check we have data rows (25 visitors + 1 header)
      assert length(lines) >= 26
    end

    test "exports visitor data as JSON", %{api_key: api_key} do
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> put_req_header("accept", "application/json")
        |> get("/api/v1/visitors/export")

      response = json_response(conn, 200)
      assert response["visitors"]
      assert length(response["visitors"]) == 25
      assert response["export_date"]
      assert response["customer_id"]
    end

    test "applies filters to export", %{api_key: api_key} do
      # Mark some visitors as identified
      [v1, v2 | _] = Repo.all(Visitor, limit: 2)
      v1 |> Ecto.Changeset.change(person_email: "export1@test.com") |> Repo.update!()
      v2 |> Ecto.Changeset.change(person_email: "export2@test.com") |> Repo.update!()

      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/export", %{identified: true})

      response = json_response(conn, 200)
      assert length(response["visitors"]) == 2
      assert Enum.all?(response["visitors"], &(&1["person_email"] != nil))
    end
  end

  describe "Real-time Updates via WebSocket" do
    test "receives real-time visitor updates", %{api_key: api_key, customer: customer} do
      # Connect to WebSocket
      {:ok, socket} = Phoenix.ChannelTest.connect(
        PrismaticWeb.UserSocket,
        %{"api_key" => api_key.key},
        %{}
      )

      # Join visitor channel
      {:ok, _, socket} = Phoenix.ChannelTest.subscribe_and_join(
        socket,
        "visitors:#{customer.id}",
        %{}
      )

      # Create new visitor event
      visitor = create_visitor(customer, "realtime_visitor")
      event = %{
        visitor_id: visitor.visitor_id,
        type: "pageview",
        page_url: "https://example.com/realtime",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Broadcast event
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitors:#{customer.id}",
        {:new_event, event}
      )

      # Assert we receive the update
      assert_push "visitor_update", payload
      assert payload["visitor_id"] == visitor.visitor_id
      assert payload["event"]["type"] == "pageview"
    end

    test "customer isolation in real-time updates", %{api_key: api_key, customer: customer} do
      # Create another customer
      {:ok, other_customer} = create_test_customer("other_customer")

      # Connect to WebSocket with our API key
      {:ok, socket} = Phoenix.ChannelTest.connect(
        PrismaticWeb.UserSocket,
        %{"api_key" => api_key.key},
        %{}
      )

      # Join our customer's channel
      {:ok, _, socket} = Phoenix.ChannelTest.subscribe_and_join(
        socket,
        "visitors:#{customer.id}",
        %{}
      )

      # Try to join other customer's channel (should fail)
      assert {:error, %{reason: "unauthorized"}} =
        Phoenix.ChannelTest.subscribe_and_join(
          socket,
          "visitors:#{other_customer.id}",
          %{}
        )

      # Broadcast to other customer's channel
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitors:#{other_customer.id}",
        {:new_event, %{visitor_id: "other_visitor"}}
      )

      # Should not receive the message
      refute_push "visitor_update", _, 100
    end
  end

  describe "API Performance and Load Testing" do
    test "handles concurrent API requests", %{api_key: api_key} do
      # Launch 50 concurrent requests
      tasks = for _ <- 1..50 do
        Task.async(fn ->
          conn = build_conn()
            |> put_req_header("authorization", "Bearer #{api_key.key}")
            |> get("/api/v1/visitors")

          {conn.status, json_response(conn, 200)}
        end)
      end

      results = Task.await_many(tasks, 10000)

      # All requests should succeed
      assert Enum.all?(results, fn {status, _} -> status == 200 end)

      # All should return same data
      data_counts = Enum.map(results, fn {_, response} -> length(response["data"]) end)
      assert Enum.uniq(data_counts) == [20]  # All return same page size
    end

    test "respects rate limits per API key", %{api_key: api_key} do
      # Configure aggressive rate limit for test
      Application.put_env(:prismatic_visitor_intelligence, :api_rate_limit, 5)

      # Make requests up to limit
      for _ <- 1..5 do
        conn = build_conn()
          |> put_req_header("authorization", "Bearer #{api_key.key}")
          |> get("/api/v1/visitors")

        assert json_response(conn, 200)
      end

      # Next request should be rate limited
      conn = build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors")

      assert json_response(conn, 429)["error"] == "Rate limit exceeded"

      # Reset rate limit
      Application.put_env(:prismatic_visitor_intelligence, :api_rate_limit, 1000)
    end

    test "caches frequently accessed data", %{api_key: api_key, visitors: visitors} do
      visitor = List.first(visitors)

      # First request (cache miss)
      {time1, conn1} = :timer.tc(fn ->
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}")
      end)

      assert json_response(conn1, 200)

      # Second request (cache hit, should be faster)
      {time2, conn2} = :timer.tc(fn ->
        build_conn()
        |> put_req_header("authorization", "Bearer #{api_key.key}")
        |> get("/api/v1/visitors/#{visitor.visitor_id}")
      end)

      assert json_response(conn2, 200)

      # Cache hit should be significantly faster (at least 2x)
      assert time2 < time1 / 2
    end
  end

  # Helper Functions

  defp create_test_customer(name \\ "test_customer") do
    %Customer{}
    |> Customer.changeset(%{
      name: name,
      domain: "#{name}.com",
      settings: %{},
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Repo.insert()
  end

  defp create_api_key(customer) do
    %APIKey{}
    |> APIKey.changeset(%{
      customer_id: customer.id,
      name: "Test API Key",
      key: :crypto.strong_rand_bytes(32) |> Base.encode64(),
      scopes: ["read", "write"],
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      expires_at: DateTime.add(DateTime.utc_now(), 30 * 24 * 3600, :second) |> DateTime.truncate(:second)
    })
    |> Repo.insert()
  end

  defp create_test_visitors(customer, count) do
    visitors = for i <- 1..count do
      create_visitor(customer, "visitor_#{i}")
    end
    {:ok, visitors}
  end

  defp create_visitor(customer, visitor_id) do
    %Visitor{}
    |> Visitor.changeset(%{
      customer_id: customer.id,
      visitor_id: visitor_id,
      first_seen: DateTime.add(DateTime.utc_now(), -7 * 24 * 3600, :second) |> DateTime.truncate(:second),
      last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
      page_views: :rand.uniform(20),
      sessions_count: :rand.uniform(5)
    })
    |> Repo.insert!()
  end

  defp create_test_sessions(visitors) do
    sessions = Enum.flat_map(visitors, fn visitor ->
      for i <- 1..2 do
        %Session{}
        |> Session.changeset(%{
          visitor_id: visitor.id,
          session_id: "session_#{visitor.visitor_id}_#{i}",
          start_time: DateTime.add(DateTime.utc_now(), -i * 3600, :second) |> DateTime.truncate(:second),
          end_time: DateTime.add(DateTime.utc_now(), -i * 3600 + 1800, :second) |> DateTime.truncate(:second),
          page_views: :rand.uniform(10),
          duration: 1800
        })
        |> Repo.insert!()
      end
    end)
    {:ok, sessions}
  end

  defp create_test_events(sessions) do
    events = Enum.flat_map(sessions, fn session ->
      for i <- 1..3 do
        %Event{}
        |> Event.changeset(%{
          session_id: session.id,
          visitor_id: session.visitor_id,
          event_id: "event_#{session.session_id}_#{i}",
          type: Enum.random(["pageview", "click", "form_submit"]),
          page_url: "https://example.com/page#{i}",
          timestamp: DateTime.add(session.start_time, i * 300, :second) |> DateTime.truncate(:second)
        })
        |> Repo.insert!()
      end
    end)
    {:ok, events}
  end
end