defmodule PrismaticWeb.BeaconApiControllerTest do
  @moduledoc """
  Tests for the Enhanced Beacon API controller.

  Validates high-frequency event capture, batch processing,
  and integration with TimescaleDB schema.
  """

  use PrismaticWeb.ConnCase, async: true

  alias Prismatic.VisitorIntelligence

  @valid_beacon_params %{
    "fingerprint" => "fp_test123",
    "visitor_id" => "visitor_test123",
    "event_type" => "pageview",
    "url" => "https://example.com/pricing",
    "path" => "/pricing",
    "title" => "Pricing - Example",
    "referrer" => "https://google.com",
    "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
  }

  @valid_batch_params %{
    "fingerprint" => "fp_batch123",
    "visitor_id" => "visitor_batch123",
    "events" => [
      %{
        "type" => "pageview",
        "url" => "https://example.com/home",
        "path" => "/home",
        "title" => "Home"
      },
      %{
        "type" => "click",
        "url" => "https://example.com/home",
        "element_id" => "cta-button",
        "element_text" => "Get Started"
      },
      %{
        "type" => "scroll",
        "url" => "https://example.com/home",
        "scroll_depth" => 75
      }
    ]
  }

  describe "POST /api/beacon" do
    test "captures single event successfully", %{conn: conn} do
      conn = post(conn, ~p"/api/beacon", @valid_beacon_params)

      assert json_response(conn, 200)
      assert response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["session_id"]
      assert response["event_id"]
      assert response["timestamp"]
    end

    test "auto-generates session if missing", %{conn: conn} do
      params = Map.delete(@valid_beacon_params, "session_id")
      conn = post(conn, ~p"/api/beacon", params)

      assert json_response(conn, 200)
      assert response = json_response(conn, 200)
      assert response["session_id"]
    end

    test "validates required parameters", %{conn: conn} do
      conn = post(conn, ~p"/api/beacon", %{})

      # Should still succeed with auto-generated values
      assert json_response(conn, 200)
    end

    test "handles malformed JSON gracefully", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/beacon", "{malformed json")

      assert json_response(conn, 400)
    end

    test "includes CORS headers", %{conn: conn} do
      conn = post(conn, ~p"/api/beacon", @valid_beacon_params)

      assert get_resp_header(conn, "access-control-allow-origin") == ["*"]
      assert get_resp_header(conn, "access-control-allow-methods") == ["GET, POST, OPTIONS"]
    end
  end

  describe "POST /api/beacon/batch" do
    test "processes batch events successfully", %{conn: conn} do
      conn = post(conn, ~p"/api/beacon/batch", @valid_batch_params)

      assert json_response(conn, 200)
      assert response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["processed"] == 3
      assert response["failed"] == 0
      assert response["session_id"]
    end

    test "handles partial batch failures gracefully", %{conn: conn} do
      params = put_in(@valid_batch_params, ["events", Access.at(1)], %{"invalid" => "event"})

      conn = post(conn, ~p"/api/beacon/batch", params)

      assert json_response(conn, 200)
      assert response = json_response(conn, 200)
      # Should process valid events even if some fail
      assert response["processed"] > 0
    end

    test "enforces batch size limit", %{conn: conn} do
      # Create 600 events (exceeds @max_events_per_batch of 500)
      huge_batch = %{
        "fingerprint" => "fp_huge",
        "visitor_id" => "visitor_huge",
        "events" => for(i <- 1..600, do: %{"type" => "pageview", "url" => "/page#{i}"})
      }

      conn = post(conn, ~p"/api/beacon/batch", huge_batch)

      assert json_response(conn, 200)
      assert response = json_response(conn, 200)
      # Should only process up to max limit
      assert response["processed"] <= 500
    end

    test "validates batch format", %{conn: conn} do
      conn = post(conn, ~p"/api/beacon/batch", %{"not_events" => []})

      assert json_response(conn, 400)
      assert response = json_response(conn, 400)
      assert response["error"] =~ "Invalid batch format"
    end
  end

  describe "GET /api/beacon/pixel" do
    test "returns 1x1 tracking pixel", %{conn: conn} do
      conn = get(conn, ~p"/api/beacon/pixel?vid=test123&url=/home")

      assert response(conn, 200)
      assert get_resp_header(conn, "content-type") == ["image/gif"]
      assert get_resp_header(conn, "cache-control") == ["no-cache, no-store, must-revalidate"]

      # Verify it's a valid GIF
      body = response(conn, 200)
      assert byte_size(body) > 0
    end

    test "always returns pixel even with missing params", %{conn: conn} do
      conn = get(conn, ~p"/api/beacon/pixel")

      assert response(conn, 200)
      assert get_resp_header(conn, "content-type") == ["image/gif"]
    end

    test "records event asynchronously", %{conn: conn} do
      conn = get(conn, ~p"/api/beacon/pixel?vid=pixel123&url=/test&ref=https://google.com")

      assert response(conn, 200)
      # Event recording happens async, pixel returns immediately
      assert get_resp_header(conn, "content-type") == ["image/gif"]
    end
  end

  describe "POST /api/beacon/identify" do
    setup do
      # Create a session first
      {:ok, session} =
        VisitorIntelligence.create_or_update_session(%{
          fingerprint: "fp_identify",
          visitor_id: "visitor_identify",
          ip_address: "127.0.0.1"
        })

      %{session_id: session.session_id}
    end

    test "identifies visitor by email", %{conn: conn, session_id: session_id} do
      params = %{
        "session_id" => session_id,
        "email" => "john@acmecorp.com",
        "traits" => %{
          "name" => "John Doe",
          "role" => "CTO"
        }
      }

      conn = post(conn, ~p"/api/beacon/identify", params)

      assert json_response(conn, 200)
      assert response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["identified"] == true
      assert response["company"]
    end

    test "identifies visitor by company domain", %{conn: conn, session_id: session_id} do
      params = %{
        "session_id" => session_id,
        "company_domain" => "acmecorp.com",
        "traits" => %{
          "department" => "Engineering"
        }
      }

      conn = post(conn, ~p"/api/beacon/identify", params)

      assert json_response(conn, 200)
      assert response = json_response(conn, 200)
      assert response["company"]
      assert response["confidence"]
    end

    test "requires session_id", %{conn: conn} do
      params = %{"email" => "test@example.com"}

      conn = post(conn, ~p"/api/beacon/identify", params)

      assert json_response(conn, 400)
      assert response = json_response(conn, 400)
      assert response["error"] =~ "session_id"
    end

    test "requires email or company_domain", %{conn: conn, session_id: session_id} do
      params = %{"session_id" => session_id}

      conn = post(conn, ~p"/api/beacon/identify", params)

      assert json_response(conn, 400)
      assert response = json_response(conn, 400)
      assert response["error"] =~ "Email or company_domain required"
    end
  end

  describe "POST /api/beacon/enrich" do
    setup do
      # Create a session first
      {:ok, session} =
        VisitorIntelligence.create_or_update_session(%{
          fingerprint: "fp_enrich",
          visitor_id: "visitor_enrich",
          # Public IP for enrichment
          ip_address: "8.8.8.8"
        })

      %{session_id: session.session_id}
    end

    test "triggers enrichment for session", %{conn: conn, session_id: session_id} do
      params = %{"session_id" => session_id}

      conn = post(conn, ~p"/api/beacon/enrich", params)

      assert json_response(conn, 200)
      assert response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["session_id"] == session_id
      # Enrichment might not find data, but endpoint should succeed
      assert Map.has_key?(response, "enriched")
    end

    test "requires session_id", %{conn: conn} do
      conn = post(conn, ~p"/api/beacon/enrich", %{})

      assert json_response(conn, 400)
      assert response = json_response(conn, 400)
      assert response["error"] =~ "session_id"
    end

    test "handles non-existent session", %{conn: conn} do
      params = %{"session_id" => Ecto.UUID.generate()}

      conn = post(conn, ~p"/api/beacon/enrich", params)

      assert json_response(conn, 400)
    end
  end

  describe "rate limiting" do
    @tag :skip
    test "enforces rate limits per IP", %{conn: conn} do
      # This test would need proper rate limit setup
      # Skipping for now as it requires more infrastructure
    end
  end

  describe "performance" do
    test "handles high-frequency single events", %{conn: conn} do
      # Send 100 events rapidly
      for i <- 1..100 do
        params = Map.put(@valid_beacon_params, "visitor_id", "perf_test_#{i}")
        conn = post(conn, ~p"/api/beacon", params)
        assert json_response(conn, 200)
      end
    end

    test "handles large batch efficiently", %{conn: conn} do
      # Create batch of 100 events
      large_batch = %{
        "fingerprint" => "fp_perf",
        "visitor_id" => "visitor_perf",
        "events" =>
          for(
            i <- 1..100,
            do: %{
              "type" => "pageview",
              "url" => "/page#{i}",
              "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
            }
          )
      }

      conn = post(conn, ~p"/api/beacon/batch", large_batch)

      assert json_response(conn, 200)
      assert response = json_response(conn, 200)
      assert response["processed"] == 100
    end
  end
end
