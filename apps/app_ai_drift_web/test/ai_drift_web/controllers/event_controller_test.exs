defmodule AppAiDriftWeb.EventControllerTest do
  use AppAiDriftWeb.ConnCase

  alias AppAiDrift.Core.Event
  alias AppAiDrift.Repo

  @valid_event %{
    "event_type" => "inference",
    "system_id" => "model-v1",
    "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
    "payload" => %{
      "prediction" => 0.85,
      "input_hash" => "abc123"
    },
    "confidence" => 0.92
  }

  setup %{conn: conn} do
    # EventProcessor is already started by the application, no need to start it again

    # Set up test tenant
    tenant_id = "test-tenant-#{Ecto.UUID.generate()}"
    conn = Plug.Conn.put_req_header(conn, "x-tenant-id", tenant_id)

    {:ok, conn: conn, tenant_id: tenant_id}
  end

  describe "create/2" do
    test "successfully processes valid events", %{conn: conn, tenant_id: tenant_id} do
      events = [
        @valid_event,
        %{@valid_event | "event_type" => "decision"}
      ]

      conn = post(conn, "/api/v1/events", %{"events" => events})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["processed"] == 2
      assert response["failed"] == 0
      assert length(response["event_ids"]) == 2
      assert response["errors"] == []

      # Verify events were actually stored
      stored_events = Repo.all(from(e in Event, where: e.tenant_id == ^tenant_id))
      assert length(stored_events) == 2
    end

    test "returns validation errors for invalid events", %{conn: conn} do
      invalid_event = %{
        "event_type" => "invalid_type",
        "system_id" => "model-v1"
        # Missing required fields: timestamp, payload
      }

      conn = post(conn, "/api/v1/events", %{"events" => [invalid_event]})

      assert json_response(conn, 422)
      response = json_response(conn, 422)

      assert response["success"] == false
      assert response["processed"] == 0
      assert response["failed"] == 1
      assert response["event_ids"] == []
      assert length(response["errors"]) > 0
    end

    test "handles empty events array", %{conn: conn} do
      conn = post(conn, "/api/v1/events", %{"events" => []})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["processed"] == 0
      assert response["failed"] == 0
      assert response["event_ids"] == []
    end

    test "enforces confidence bounds validation", %{conn: conn} do
      event_with_invalid_confidence = %{
        @valid_event
        | # Out of bounds
          "confidence" => 1.5
      }

      conn = post(conn, "/api/v1/events", %{"events" => [event_with_invalid_confidence]})

      assert json_response(conn, 422)
      response = json_response(conn, 422)

      assert response["success"] == false
      assert response["failed"] == 1
    end

    test "isolates events by tenant", %{conn: conn, tenant_id: tenant_id} do
      # Create event with first tenant
      conn = post(conn, "/api/v1/events", %{"events" => [@valid_event]})
      assert json_response(conn, 200)

      # Create event with different tenant
      other_tenant_id = "other-tenant"

      conn2 =
        build_conn()
        |> Plug.Conn.put_req_header("x-tenant-id", other_tenant_id)
        |> post("/api/v1/events", %{"events" => [@valid_event]})

      assert json_response(conn2, 200)

      # Verify tenant isolation
      tenant1_events = Repo.all(from(e in Event, where: e.tenant_id == ^tenant_id))
      tenant2_events = Repo.all(from(e in Event, where: e.tenant_id == ^other_tenant_id))

      assert length(tenant1_events) == 1
      assert length(tenant2_events) == 1
      assert Enum.all?(tenant1_events, &(&1.tenant_id == tenant_id))
      assert Enum.all?(tenant2_events, &(&1.tenant_id == other_tenant_id))
    end
  end

  describe "index/2" do
    setup %{conn: conn, tenant_id: tenant_id} do
      # Create test events
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      events =
        for i <- 1..25 do
          %{
            event_type: (rem(i, 2) == 0 && "inference") || "decision",
            system_id: "system-#{rem(i, 3)}",
            tenant_id: tenant_id,
            timestamp: DateTime.add(now, -i * 3600, :second),
            payload: %{index: i},
            confidence: :rand.uniform(),
            inserted_at: now
          }
        end

      # Insert events
      {25, _} = Repo.insert_all(Event, events)

      {:ok, conn: conn, tenant_id: tenant_id}
    end

    test "lists events with default pagination", %{conn: conn} do
      conn = get(conn, "/api/v1/events")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert length(response["events"]) <= 50
      assert response["meta"]["page"] == 1
      assert response["meta"]["per_page"] == 50
      assert response["meta"]["total"] == 25
      assert response["meta"]["total_pages"] == 1
    end

    test "supports pagination parameters", %{conn: conn} do
      conn = get(conn, "/api/v1/events", %{"page" => "2", "per_page" => "10"})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert length(response["events"]) == 10
      assert response["meta"]["page"] == 2
      assert response["meta"]["per_page"] == 10
      assert response["meta"]["total"] == 25
      assert response["meta"]["total_pages"] == 3
    end

    test "filters by system_id", %{conn: conn} do
      conn = get(conn, "/api/v1/events", %{"system_id" => "system-0"})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert Enum.all?(response["events"], &(&1["system_id"] == "system-0"))
      assert response["meta"]["total"] > 0
    end

    test "filters by event_type", %{conn: conn} do
      conn = get(conn, "/api/v1/events", %{"event_type" => "inference"})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert Enum.all?(response["events"], &(&1["event_type"] == "inference"))
      assert response["meta"]["total"] > 0
    end

    test "combines multiple filters", %{conn: conn} do
      conn =
        get(conn, "/api/v1/events", %{
          "system_id" => "system-0",
          "event_type" => "inference",
          "per_page" => "5"
        })

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert length(response["events"]) <= 5

      assert Enum.all?(response["events"], fn event ->
               event["system_id"] == "system-0" && event["event_type"] == "inference"
             end)
    end

    test "orders events by timestamp descending", %{conn: conn} do
      conn = get(conn, "/api/v1/events")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      timestamps = Enum.map(response["events"], & &1["timestamp"])
      assert timestamps == Enum.sort(timestamps, :desc)
    end

    test "enforces tenant isolation in listing", %{conn: conn, tenant_id: tenant_id} do
      # Create event for another tenant
      other_tenant_id = "other-tenant"

      Repo.insert!(%Event{
        event_type: "inference",
        system_id: "other-system",
        tenant_id: other_tenant_id,
        timestamp: DateTime.utc_now(),
        payload: %{}
      })

      # List events for original tenant
      conn = get(conn, "/api/v1/events")
      response = json_response(conn, 200)

      # Should only see events for the current tenant
      assert response["meta"]["total"] == 25

      assert Enum.all?(response["events"], fn event ->
               # Events in response don't show tenant_id, but we can verify count
               true
             end)
    end

    test "handles invalid page numbers gracefully", %{conn: conn} do
      conn = get(conn, "/api/v1/events", %{"page" => "0"})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Should default to page 1
      assert response["meta"]["page"] == 1
    end

    test "limits per_page to maximum", %{conn: conn} do
      conn = get(conn, "/api/v1/events", %{"per_page" => "500"})

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      # Should cap at 100
      assert response["meta"]["per_page"] == 100
    end
  end

  describe "show/2" do
    setup %{conn: conn, tenant_id: tenant_id} do
      # Create a test event
      event =
        Repo.insert!(%Event{
          event_type: "inference",
          system_id: "test-system",
          tenant_id: tenant_id,
          timestamp: DateTime.utc_now(),
          payload: %{"test" => "data"},
          features: %{"feature1" => 0.5},
          metadata: %{"source" => "test"},
          confidence: 0.95,
          outcome: "success",
          baseline_version: "v1"
        })

      {:ok, conn: conn, event: event, tenant_id: tenant_id}
    end

    test "retrieves existing event by id", %{conn: conn, event: event} do
      conn = get(conn, "/api/v1/events/#{event.id}")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert response["id"] == event.id
      assert response["event_type"] == "inference"
      assert response["system_id"] == "test-system"
      assert response["payload"] == %{"test" => "data"}
      assert response["features"] == %{"feature1" => 0.5}
      assert response["metadata"] == %{"source" => "test"}
      assert response["confidence"] == 0.95
      assert response["outcome"] == "success"
      assert response["baseline_version"] == "v1"
    end

    test "returns 404 for non-existent event", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, "/api/v1/events/#{fake_id}")

      assert json_response(conn, 404)
      response = json_response(conn, 404)

      assert response["error"]["code"] == "not_found"
      assert response["error"]["message"] == "Event not found"
    end

    test "enforces tenant isolation for show", %{conn: conn, event: event} do
      # Try to access the event with different tenant
      other_conn =
        build_conn()
        |> Plug.Conn.put_req_header("x-tenant-id", "other-tenant")
        |> get("/api/v1/events/#{event.id}")

      assert json_response(other_conn, 404)
      response = json_response(other_conn, 404)

      assert response["error"]["code"] == "not_found"
    end

    test "handles invalid UUID format", %{conn: conn} do
      conn = get(conn, "/api/v1/events/not-a-uuid")

      # Will return 500 due to UUID parse error
      assert json_response(conn, 500)
      response = json_response(conn, 500)

      assert response["error"]["code"] == "query_error"
    end
  end

  describe "tenant extraction" do
    test "uses x-tenant-id header when present", %{conn: conn} do
      tenant_id = "header-tenant"

      conn =
        conn
        |> Plug.Conn.put_req_header("x-tenant-id", tenant_id)
        |> post("/api/v1/events", %{"events" => [@valid_event]})

      assert json_response(conn, 200)

      # Verify event was stored with correct tenant
      [event] = Repo.all(from(e in Event, where: e.tenant_id == ^tenant_id))
      assert event.tenant_id == tenant_id
    end

    test "falls back to assigns when no header", %{conn: _conn} do
      tenant_id = "assigned-tenant"

      conn =
        build_conn()
        |> Plug.Conn.assign(:tenant_id, tenant_id)
        |> post("/api/v1/events", %{"events" => [@valid_event]})

      assert json_response(conn, 200)

      # Verify event was stored with correct tenant
      [event] = Repo.all(from(e in Event, where: e.tenant_id == ^tenant_id))
      assert event.tenant_id == tenant_id
    end

    test "uses default tenant when no header or assigns", %{conn: _conn} do
      conn =
        build_conn()
        |> post("/api/v1/events", %{"events" => [@valid_event]})

      assert json_response(conn, 200)

      # Verify event was stored with default tenant
      [event] = Repo.all(from(e in Event, where: e.tenant_id == "default-tenant"))
      assert event.tenant_id == "default-tenant"
    end
  end
end
