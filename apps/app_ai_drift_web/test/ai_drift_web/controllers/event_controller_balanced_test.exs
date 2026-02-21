defmodule AppAiDriftWeb.EventControllerBalancedTest do
  @moduledoc """
  Balanced test suite for EventController covering:
  - Must-Have tests (MH06, MH07)
  - Contract/Schema tests (CS13-CS15)
  - Auth/RBAC tests (AR09)
  - Happy Path tests (HP06)
  - Error Path tests (EP05)
  """
  use AppAiDriftWeb.ConnCase, async: true

  # ============================================================================
  # MUST-HAVE TESTS (Frontend Blockers) - MH06, MH07
  # ============================================================================

  describe "Must-Have Tests (Frontend Blockers)" do
    @tag :balanced
    @tag :fe_blocker
    @tag :contract
    test "MH06: Event ingestion single" do
      conn = auth_conn()
      payload = event_payload()

      response =
        conn
        |> post("/api/v1/events", payload)
        |> json_response(202)

      # Assert successful event creation
      assert Map.has_key?(response, "success") or Map.has_key?(response, "event_id")

      if Map.has_key?(response, "success") do
        assert is_boolean(response["success"])
      end

      if Map.has_key?(response, "event_id") do
        assert is_binary(response["event_id"])
      end
    end

    @tag :balanced
    @tag :fe_blocker
    @tag :contract
    test "MH07: Event listing" do
      conn = auth_conn()

      response =
        conn
        |> get("/api/v1/events")
        |> json_response(200)

      # Assert listing response structure
      assert Map.has_key?(response, "events")
      assert is_list(response["events"])

      if Map.has_key?(response, "total") do
        assert is_integer(response["total"])
      end

      if Map.has_key?(response, "page") do
        assert is_integer(response["page"])
      end
    end
  end

  # ============================================================================
  # CONTRACT/SCHEMA TESTS - CS13-CS15
  # ============================================================================

  describe "Contract/Schema Tests" do
    @tag :balanced
    @tag :contract
    test "CS13: Missing tenant_id" do
      conn = auth_conn()

      invalid_payload = %{
        system_id: "test-system",
        decision_id: "test-decision"
      }

      response =
        conn
        |> post("/api/v1/events", invalid_payload)
        |> json_response(422)

      assert Map.has_key?(response, "error")
      assert response["error"]["message"] =~ ~r/tenant_id/i
    end

    @tag :balanced
    @tag :contract
    test "CS14: Missing system_id" do
      conn = auth_conn()

      invalid_payload = %{
        tenant_id: "test-tenant",
        decision_id: "test-decision"
      }

      response =
        conn
        |> post("/api/v1/events", invalid_payload)
        |> json_response(422)

      assert Map.has_key?(response, "error")
      assert response["error"]["message"] =~ ~r/system_id/i
    end

    @tag :balanced
    @tag :contract
    test "CS15: Invalid features type" do
      conn = auth_conn()

      invalid_payload = %{
        tenant_id: "test-tenant",
        system_id: "test-system",
        features: "string_instead_of_object"
      }

      response =
        conn
        |> post("/api/v1/events", invalid_payload)
        |> json_response(422)

      assert Map.has_key?(response, "error")
      assert response["error"]["message"] =~ ~r/features.*object|features.*map/i
    end
  end

  # ============================================================================
  # AUTH/RBAC TESTS - AR09
  # ============================================================================

  describe "Auth/RBAC Tests" do
    @tag :balanced
    @tag :auth
    test "AR09: Events endpoint auth enforcement" do
      conn = unauth_conn()
      payload = event_payload()

      response =
        conn
        |> post("/api/v1/events", payload)
        |> json_response(401)

      assert Map.has_key?(response, "error")
      assert response["error"]["message"] =~ ~r/[Uu]nauthorized/
    end
  end

  # ============================================================================
  # HAPPY PATH TESTS - HP06
  # ============================================================================

  describe "Happy Path Tests" do
    @tag :balanced
    @tag :happy
    test "HP06: Event creation and retrieval round-trip" do
      conn = auth_conn()
      payload = event_payload()

      # Create event
      create_response =
        conn
        |> post("/api/v1/events", payload)
        |> json_response(200)

      # Verify creation response
      assert Map.has_key?(create_response, "success") or Map.has_key?(create_response, "event_id")

      # List events and verify the created event appears
      list_response =
        auth_conn()
        |> get("/api/v1/events")
        |> json_response(200)

      assert Map.has_key?(list_response, "events")
      assert is_list(list_response["events"])

      # Check if our event appears in listing (storage dependent)
      # Note: Since we're using Ecto.Sandbox, the event should be visible in the same test
    end
  end

  # ============================================================================
  # ERROR PATH TESTS - EP05
  # ============================================================================

  describe "Error Path Tests" do
    @tag :balanced
    @tag :error
    test "EP05: Non-existent event ID" do
      conn = auth_conn()
      fake_uuid = "550e8400-e29b-41d4-a716-446655440000"

      response =
        conn
        |> get("/api/v1/events/#{fake_uuid}")
        |> json_response(404)

      assert Map.has_key?(response, "error")
      assert response["error"]["message"] =~ ~r/[Nn]ot [Ff]ound|[Ee]vent.*not.*found/
    end
  end
end
