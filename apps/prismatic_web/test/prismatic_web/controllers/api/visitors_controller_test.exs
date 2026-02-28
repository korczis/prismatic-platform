defmodule PrismaticWeb.Api.VisitorsControllerTest do
  use PrismaticWeb.ConnCase

  import PrismaticWeb.Factory

  alias Prismatic.VisitorIntelligence

  describe "GET /api/visitors/sessions - workspace isolation" do
    setup [:register_and_log_in_user]

    test "returns only sessions for authenticated user's workspace", %{conn: conn, user: user} do
      # Create sessions for user's workspace
      my_session1 = insert(:visitor_session, metadata: %{"workspace_id" => user.workspace_id})
      my_session2 = insert(:visitor_session, metadata: %{"workspace_id" => user.workspace_id})

      # Create sessions for other workspace (should not be visible)
      _other_session = insert(:visitor_session, metadata: %{"workspace_id" => "other-workspace"})

      conn = get(conn, "/api/visitors/sessions")
      response = json_response(conn, 200)

      assert is_list(response["sessions"])
      session_ids = Enum.map(response["sessions"], & &1["session_id"])

      # Should include user's sessions
      assert my_session1.session_id in session_ids
      assert my_session2.session_id in session_ids

      # Should not include other workspace's sessions
      assert length(session_ids) == 2
    end

    test "returns empty list when no sessions exist for workspace", %{conn: conn, user: user} do
      # Create session for different workspace
      _other_session = insert(:visitor_session, metadata: %{"workspace_id" => "other-workspace"})

      conn = get(conn, "/api/visitors/sessions")
      response = json_response(conn, 200)

      assert response["sessions"] == []
      assert response["total"] == 0
    end

    test "supports pagination", %{conn: conn, user: user} do
      # Create 15 sessions
      Enum.each(1..15, fn i ->
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          visitor_id: "v_#{i}"
        )
      end)

      # First page
      conn1 = get(conn, "/api/visitors/sessions", %{"page" => 1, "page_size" => 10})
      response1 = json_response(conn1, 200)

      assert length(response1["sessions"]) == 10
      assert response1["total"] == 15
      assert response1["page"] == 1
      assert response1["page_size"] == 10

      # Second page
      conn2 = get(conn, "/api/visitors/sessions", %{"page" => 2, "page_size" => 10})
      response2 = json_response(conn2, 200)

      assert length(response2["sessions"]) == 5
      assert response2["page"] == 2
    end

    test "supports filtering by date range", %{conn: conn, user: user} do
      # Create sessions with different timestamps
      recent_session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          first_seen_at: DateTime.truncate(DateTime.utc_now(), :second)
        )

      old_session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          first_seen_at: DateTime.utc_now() |> DateTime.add(-30, :day) |> DateTime.truncate(:second)
        )

      # Filter for recent sessions (last 7 days)
      from_date = DateTime.utc_now() |> DateTime.add(-7, :day) |> DateTime.to_iso8601()
      conn = get(conn, "/api/visitors/sessions", %{"from" => from_date})
      response = json_response(conn, 200)

      session_ids = Enum.map(response["sessions"], & &1["session_id"])

      assert recent_session.session_id in session_ids
      refute old_session.session_id in session_ids
    end

    test "supports filtering by active status", %{conn: conn, user: user} do
      active_session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          is_active: true
        )

      inactive_session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          is_active: false
        )

      # Filter for active sessions only
      conn = get(conn, "/api/visitors/sessions", %{"active" => "true"})
      response = json_response(conn, 200)

      session_ids = Enum.map(response["sessions"], & &1["session_id"])

      assert active_session.session_id in session_ids
      refute inactive_session.session_id in session_ids
    end

    test "sorts sessions by last_activity_at desc by default", %{conn: conn, user: user} do
      session1 =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          last_activity_at: DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.truncate(:second),
          visitor_id: "v_older"
        )

      session2 =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          last_activity_at: DateTime.truncate(DateTime.utc_now(), :second),
          visitor_id: "v_newer"
        )

      conn = get(conn, "/api/visitors/sessions")
      response = json_response(conn, 200)

      session_ids = Enum.map(response["sessions"], & &1["session_id"])

      # Newer session should come first
      assert session_ids == [session2.session_id, session1.session_id]
    end

    test "requires authentication", %{conn: conn} do
      # Create unauthenticated connection
      conn = build_conn()
      conn = get(conn, "/api/visitors/sessions")

      assert conn.status == 401
    end
  end

  describe "GET /api/visitors/sessions/:id" do
    setup [:register_and_log_in_user]

    test "returns session details with events", %{conn: conn, user: user} do
      session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          visitor_id: "v_detail_test"
        )

      # Create events for session
      event1 = insert(:session_event, session_id: session.session_id, event_type: "pageview")
      event2 = insert(:session_event, session_id: session.session_id, event_type: "click")

      conn = get(conn, "/api/visitors/sessions/#{session.session_id}")
      response = json_response(conn, 200)

      assert response["session"]["session_id"] == session.session_id
      assert response["session"]["visitor_id"] == "v_detail_test"
      assert is_list(response["events"])
      assert length(response["events"]) == 2

      event_types = Enum.map(response["events"], & &1["event_type"])
      assert "pageview" in event_types
      assert "click" in event_types
    end

    test "returns 404 for session from different workspace", %{conn: conn, user: user} do
      # Create session for different workspace
      other_session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => "other-workspace"}
        )

      conn = get(conn, "/api/visitors/sessions/#{other_session.session_id}")

      assert json_response(conn, 404)
    end

    test "returns 404 for non-existent session", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, "/api/visitors/sessions/#{fake_id}")

      assert json_response(conn, 404)
    end

    test "includes engagement metrics", %{conn: conn, user: user} do
      session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          page_views: 10,
          total_duration_ms: 300_000,
          engagement_score: 0.75,
          intent_score: 0.85,
          intent_classification: "high"
        )

      conn = get(conn, "/api/visitors/sessions/#{session.session_id}")
      response = json_response(conn, 200)

      assert response["session"]["page_views"] == 10
      assert response["session"]["total_duration_ms"] == 300_000
      assert response["session"]["engagement_score"] == 0.75
      assert response["session"]["intent_score"] == 0.85
      assert response["session"]["intent_classification"] == "high"
    end

    test "includes company and person identification if available", %{conn: conn, user: user} do
      session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          company_name: "Example Corp",
          company_domain: "example.com",
          person_email: "john@example.com",
          person_name: "John Doe"
        )

      conn = get(conn, "/api/visitors/sessions/#{session.session_id}")
      response = json_response(conn, 200)

      assert response["session"]["company_name"] == "Example Corp"
      assert response["session"]["company_domain"] == "example.com"
      assert response["session"]["person_email"] == "john@example.com"
      assert response["session"]["person_name"] == "John Doe"
    end
  end

  describe "GET /api/visitors/events" do
    setup [:register_and_log_in_user]

    test "returns events for workspace", %{conn: conn, user: user} do
      # Create session and events for user's workspace
      session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id}
        )

      event1 = insert(:session_event, session_id: session.session_id)
      event2 = insert(:session_event, session_id: session.session_id)

      # Create event for different workspace (should not appear)
      other_session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => "other-workspace"}
        )

      _other_event = insert(:session_event, session_id: other_session.session_id)

      conn = get(conn, "/api/visitors/events")
      response = json_response(conn, 200)

      assert is_list(response["events"])
      assert length(response["events"]) == 2
    end

    test "supports filtering by session_id", %{conn: conn, user: user} do
      session1 =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id}
        )

      session2 =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id}
        )

      event1 = insert(:session_event, session_id: session1.session_id)
      _event2 = insert(:session_event, session_id: session2.session_id)

      conn = get(conn, "/api/visitors/events", %{"session_id" => session1.session_id})
      response = json_response(conn, 200)

      assert length(response["events"]) == 1
      assert hd(response["events"])["id"] == event1.id
    end

    test "supports filtering by event type", %{conn: conn, user: user} do
      session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id}
        )

      _pageview = insert(:session_event, session_id: session.session_id, event_type: "pageview")
      click = insert(:session_event, session_id: session.session_id, event_type: "click")

      conn = get(conn, "/api/visitors/events", %{"event_type" => "click"})
      response = json_response(conn, 200)

      assert length(response["events"]) == 1
      assert hd(response["events"])["event_type"] == "click"
    end
  end

  describe "GET /api/visitors/stats" do
    setup [:register_and_log_in_user]

    test "returns workspace statistics", %{conn: conn, user: user} do
      # Create test data for workspace
      Enum.each(1..5, fn i ->
        session =
          insert(:visitor_session,
            metadata: %{"workspace_id" => user.workspace_id},
            page_views: i * 2,
            is_active: i <= 3
          )

        Enum.each(1..3, fn j ->
          insert(:session_event, session_id: session.session_id)
        end)
      end)

      conn = get(conn, "/api/visitors/stats")
      response = json_response(conn, 200)

      assert response["total_sessions"] == 5
      assert response["active_sessions"] == 3
      assert response["total_events"] == 15
      # 2+4+6+8+10
      assert response["total_page_views"] == 30
      assert response["avg_page_views_per_session"] == 6.0
    end

    test "returns zero stats for workspace without data", %{conn: conn} do
      conn = get(conn, "/api/visitors/stats")
      response = json_response(conn, 200)

      assert response["total_sessions"] == 0
      assert response["active_sessions"] == 0
      assert response["total_events"] == 0
      assert response["total_page_views"] == 0
      assert response["avg_page_views_per_session"] == 0
    end

    test "includes time range stats when requested", %{conn: conn, user: user} do
      # Create sessions with different timestamps
      recent =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          first_seen_at: DateTime.truncate(DateTime.utc_now(), :second)
        )

      old =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          first_seen_at: DateTime.utc_now() |> DateTime.add(-30, :day) |> DateTime.truncate(:second)
        )

      # Request stats for last 7 days
      from_date = DateTime.utc_now() |> DateTime.add(-7, :day) |> DateTime.to_iso8601()
      conn = get(conn, "/api/visitors/stats", %{"from" => from_date})
      response = json_response(conn, 200)

      # Only recent session
      assert response["total_sessions"] == 1
      assert response["time_range"]["from"] == from_date
      assert response["time_range"]["to"]
    end
  end

  describe "GET /api/visitors/export" do
    setup [:register_and_log_in_user]

    test "exports sessions as CSV", %{conn: conn, user: user} do
      # Create test sessions
      insert(:visitor_session,
        metadata: %{"workspace_id" => user.workspace_id},
        visitor_id: "v_export_1",
        page_views: 5
      )

      insert(:visitor_session,
        metadata: %{"workspace_id" => user.workspace_id},
        visitor_id: "v_export_2",
        page_views: 10
      )

      conn = get(conn, "/api/visitors/export", %{"format" => "csv"})

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["text/csv"]
      assert get_resp_header(conn, "content-disposition")

      # Verify CSV content
      csv_content = conn.resp_body
      assert csv_content =~ "session_id"
      assert csv_content =~ "visitor_id"
      assert csv_content =~ "v_export_1"
      assert csv_content =~ "v_export_2"
    end

    test "exports sessions as JSON", %{conn: conn, user: user} do
      insert(:visitor_session,
        metadata: %{"workspace_id" => user.workspace_id},
        visitor_id: "v_json_export"
      )

      conn = get(conn, "/api/visitors/export", %{"format" => "json"})

      assert conn.status == 200
      data = json_response(conn, 200)
      assert is_list(data["sessions"])
      assert length(data["sessions"]) == 1
    end

    test "only exports data for authenticated workspace", %{conn: conn, user: user} do
      # User's session
      my_session =
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          visitor_id: "my_visitor"
        )

      # Other workspace's session
      _other =
        insert(:visitor_session,
          metadata: %{"workspace_id" => "other-workspace"},
          visitor_id: "other_visitor"
        )

      conn = get(conn, "/api/visitors/export", %{"format" => "json"})
      data = json_response(conn, 200)

      visitor_ids = Enum.map(data["sessions"], & &1["visitor_id"])
      assert "my_visitor" in visitor_ids
      refute "other_visitor" in visitor_ids
    end
  end

  describe "authentication requirements" do
    test "all endpoints require authentication" do
      # Test each endpoint without auth
      endpoints = [
        {"/api/visitors/sessions", :get},
        {"/api/visitors/sessions/#{Ecto.UUID.generate()}", :get},
        {"/api/visitors/events", :get},
        {"/api/visitors/stats", :get},
        {"/api/visitors/export", :get}
      ]

      for {path, method} <- endpoints do
        conn = build_conn()

        conn =
          case method do
            :get -> get(conn, path)
            :post -> post(conn, path, %{})
          end

        assert conn.status == 401,
               "Expected 401 for unauthenticated #{method} #{path}, got #{conn.status}"
      end
    end
  end

  describe "performance and pagination" do
    setup [:register_and_log_in_user]

    test "handles large datasets efficiently", %{conn: conn, user: user} do
      # Create 100 sessions
      Enum.each(1..100, fn i ->
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id},
          visitor_id: "v_perf_#{i}"
        )
      end)

      # Should default to reasonable page size
      conn = get(conn, "/api/visitors/sessions")
      response = json_response(conn, 200)

      # Default page size should be reasonable (e.g., 20 or 50)
      assert length(response["sessions"]) <= 50
      assert response["total"] == 100
      assert response["page"] == 1
    end

    test "respects max page size limit", %{conn: conn, user: user} do
      # Create some sessions
      Enum.each(1..10, fn i ->
        insert(:visitor_session,
          metadata: %{"workspace_id" => user.workspace_id}
        )
      end)

      # Request huge page size
      conn = get(conn, "/api/visitors/sessions", %{"page_size" => "10000"})
      response = json_response(conn, 200)

      # Should cap at reasonable max (e.g., 100)
      assert length(response["sessions"]) <= 100
    end
  end
end
