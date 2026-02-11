defmodule AppAiDriftWeb.EpistemicStateControllerTest do
  @moduledoc """
  Integration tests for Epistemic Engine output exposure (STEP 2).

  **CANONICAL SPECIFICATION**:
  - EPISTEMIC_ENGINE_CANONICAL_OUTPUT_EXPOSURE_2026-02-09.md
  - EPISTEMIC_ENGINE_CANONICAL_OUTPUT_EXPOSURE_HOTFIX_2026-02-10.md

  **TEST COVERAGE**:
  - Happy path (index, show)
  - Empty results
  - Tenant isolation enforcement
  - Invalid parameters (400)
  - Missing tenant_id (400)
  - Not found (404)
  - Field mapping verification (canonical field names)
  """

  use AppAiDriftWeb.ConnCase
  import Ecto.Query

  alias AppAiDrift.Repo
  alias AppAiDrift.Epistemic.State

  # Helper to bypass APIAuth middleware in tests using dev token
  # APIAuth plug provides "dev-token-123" in dev/test with tenant_id="default"
  defp bypass_auth(conn, _tenant_id \\ "default") do
    conn
    |> Plug.Conn.put_req_header("authorization", "Bearer dev-token-123")
  end

  setup do
    # Clean up epistemic states table before each test
    Repo.delete_all(State)

    # Create test data with default tenant (matches dev-token-123)
    state1 =
      Repo.insert!(%State{
        tenant_id: "default",
        system_id: "system-a",
        state_id: "state-1",
        state_type: "nominal",
        confidence: 0.95,
        uncertainty: 0.05,
        entropy: 0.1,
        coherence: 0.9,
        state_vector: [1.0, 2.0, 3.0],
        state_dimensions: 3,
        evidence_count: 10,
        signal_strength: 0.8,
        bucket_start: ~U[2026-02-10 10:00:00.000000Z],
        bucket_size_sec: 60,
        engine_version: "1.0.0",
        ruleset_hash: "test-hash",
        observed_at: ~U[2026-02-10 10:00:15.000000Z],
        last_event_at: ~U[2026-02-10 10:00:15.000000Z]
      })

    state2 =
      Repo.insert!(%State{
        tenant_id: "default",
        system_id: "system-b",
        state_id: "state-2",
        state_type: "bifurcating",
        confidence: 0.65,
        uncertainty: 0.35,
        entropy: 0.5,
        coherence: 0.6,
        state_vector: [4.0, 5.0, 6.0],
        state_dimensions: 3,
        evidence_count: 5,
        signal_strength: 0.5,
        bucket_start: ~U[2026-02-10 10:01:00.000000Z],
        bucket_size_sec: 60,
        engine_version: "1.0.0",
        ruleset_hash: "test-hash",
        observed_at: ~U[2026-02-10 10:01:20.000000Z],
        last_event_at: ~U[2026-02-10 10:01:20.000000Z]
      })

    state3 =
      Repo.insert!(%State{
        tenant_id: "other-tenant",
        system_id: "system-c",
        state_id: "state-3",
        state_type: "nominal",
        confidence: 0.88,
        uncertainty: 0.12,
        entropy: 0.2,
        coherence: 0.85,
        state_vector: [7.0, 8.0, 9.0],
        state_dimensions: 3,
        evidence_count: 8,
        signal_strength: 0.75,
        bucket_start: ~U[2026-02-10 10:02:00.000000Z],
        bucket_size_sec: 60,
        engine_version: "1.0.0",
        ruleset_hash: "test-hash",
        observed_at: ~U[2026-02-10 10:02:10.000000Z],
        last_event_at: ~U[2026-02-10 10:02:10.000000Z]
      })

    {:ok, state1: state1, state2: state2, state3: state3}
  end

  describe "GET /api/v1/epistemic/states" do
    test "returns epistemic states for valid tenant_id", %{
      conn: conn,
      state1: state1,
      state2: state2
    } do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "default"})

      assert json = json_response(conn, 200)
      assert %{"data" => data, "pagination" => pagination} = json
      assert length(data) == 2
      assert pagination["total"] == 2
      assert pagination["limit"] == 100
      assert pagination["offset"] == 0

      # Verify first state (ordered by inserted_at ASC)
      assert hd(data)["tenant_id"] == state1.tenant_id
      assert hd(data)["system_id"] == state1.system_id

      # Verify canonical field mapping (2026-02-10 hotfix)
      first_state = hd(data)
      assert Map.has_key?(first_state, "epistemic_status")
      assert Map.has_key?(first_state, "confidence_score")
      assert Map.has_key?(first_state, "uncertainty_score")
      assert Map.has_key?(first_state, "bifurcation_detected")

      assert first_state["epistemic_status"] == "nominal"
      assert first_state["confidence_score"] == 0.95
      assert first_state["uncertainty_score"] == 0.05
      assert first_state["bifurcation_detected"] == false
    end

    test "returns bifurcation_detected=true for bifurcating state", %{conn: conn, state2: state2} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "default", "system_id" => "system-b"})

      assert json = json_response(conn, 200)
      assert %{"data" => [state_data]} = json

      # Verify bifurcation detection computation
      assert state_data["epistemic_status"] == "bifurcating"
      assert state_data["bifurcation_detected"] == true
    end

    test "returns empty data for non-existent tenant", %{conn: conn} do
      conn =
        conn
        |> bypass_auth("non-existent")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "non-existent"})

      assert json = json_response(conn, 200)
      assert %{"data" => [], "pagination" => %{"total" => 0}} = json
    end

    test "enforces tenant isolation", %{conn: conn, state3: state3} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "default"})

      assert json = json_response(conn, 200)
      assert %{"data" => data} = json

      # Verify tenant-2 state is NOT included
      tenant_ids = Enum.map(data, & &1["tenant_id"])
      refute "other-tenant" in tenant_ids
      # Only tenant-1 states
      assert length(data) == 2
    end

    test "returns 400 for missing tenant_id", %{conn: conn} do
      conn = conn |> bypass_auth("default") |> get("/api/v1/epistemic/states")

      assert json = json_response(conn, 400)
      assert %{"error" => %{"code" => "invalid_parameters", "message" => message}} = json
      assert message =~ "tenant_id"
    end

    test "filters by system_id", %{conn: conn, state1: state1} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "default", "system_id" => "system-a"})

      assert json = json_response(conn, 200)
      assert %{"data" => [state_data], "pagination" => %{"total" => 1}} = json
      assert state_data["system_id"] == "system-a"
    end

    test "respects pagination limit", %{conn: conn} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "default", "limit" => "1"})

      assert json = json_response(conn, 200)
      assert %{"data" => data, "pagination" => pagination} = json
      assert length(data) == 1
      assert pagination["limit"] == 1
      assert pagination["total"] == 2
    end

    test "respects pagination offset", %{conn: conn, state2: state2} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "default", "offset" => "1"})

      assert json = json_response(conn, 200)
      assert %{"data" => [state_data]} = json
      assert state_data["system_id"] == state2.system_id
    end

    test "caps limit at max 1000", %{conn: conn} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "default", "limit" => "9999"})

      assert json = json_response(conn, 200)
      assert %{"pagination" => %{"limit" => 1000}} = json
    end
  end

  describe "GET /api/v1/epistemic/states/:id" do
    test "returns specific epistemic state by ID", %{conn: conn, state1: state1} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states/#{state1.id}")

      assert json = json_response(conn, 200)
      assert json["tenant_id"] == state1.tenant_id
      assert json["system_id"] == state1.system_id

      # Verify canonical field mapping
      assert json["epistemic_status"] == "nominal"
      assert json["confidence_score"] == 0.95
      assert json["uncertainty_score"] == 0.05
      assert json["bifurcation_detected"] == false
    end

    test "returns 404 for non-existent ID", %{conn: conn} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states/#{Ecto.UUID.generate()}")

      assert json = json_response(conn, 404)
      assert %{"error" => %{"code" => "not_found"}} = json
    end

    test "returns 400 for invalid UUID format", %{conn: conn} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states/invalid-uuid")

      assert json = json_response(conn, 400)
      assert %{"error" => %{"code" => "invalid_parameters"}} = json
    end
  end

  describe "canonical field mapping verification" do
    test "all 11 canonical fields are present in response", %{conn: conn, state1: state1} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "default"})

      assert json = json_response(conn, 200)
      assert %{"data" => data} = json
      state_data = hd(data)

      # Verify all 11 canonical fields from 2026-02-09 + 2026-02-10
      required_fields = [
        "tenant_id",
        "system_id",
        "bucket_start",
        "bucket_size_sec",
        "engine_version",
        "ruleset_hash",
        "epistemic_status",
        "confidence_score",
        "uncertainty_score",
        "bifurcation_detected",
        "observed_at",
        "last_event_at",
        "inserted_at"
      ]

      state_data = hd(json["data"])

      for field <- required_fields do
        assert Map.has_key?(state_data, field), "Missing canonical field: #{field}"
      end
    end

    test "no extra fields beyond canonical specification", %{conn: conn} do
      conn =
        conn
        |> bypass_auth("default")
        |> get("/api/v1/epistemic/states", %{"tenant_id" => "default"})

      assert json = json_response(conn, 200)
      state_data = hd(json["data"])

      # Count fields (should be exactly 13 canonical fields)
      assert map_size(state_data) == 13
    end
  end
end
