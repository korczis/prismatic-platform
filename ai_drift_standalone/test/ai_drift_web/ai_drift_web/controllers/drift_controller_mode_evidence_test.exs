defmodule AiDriftWeb.DriftControllerModeEvidenceTest do
  @moduledoc """
  Integration test to verify API exposes mode evidence and OFF≠ON behavior.
  CRITICAL: Must FAIL if multivariate flag produces identical responses.
  """

  use AiDriftWeb.ConnCase
  use ExUnit.Case

  import AiDriftWeb.AuthHelpers

  alias AiDrift.Detection.DriftDetector

  # Deterministic test data - correlation flip scenario
  @baseline_payload %{
    "system_id" => "mode_evidence_test",
    "tenant_id" => "test",
    "baseline_data" => [
      %{"dim0" => 0.1, "dim1" => 0.1}, # y = x (positive correlation)
      %{"dim0" => 0.2, "dim1" => 0.2},
      %{"dim0" => 0.3, "dim1" => 0.3},
      %{"dim0" => 0.4, "dim1" => 0.4},
      %{"dim0" => 0.5, "dim1" => 0.5},
      %{"dim0" => 0.6, "dim1" => 0.6},
      %{"dim0" => 0.7, "dim1" => 0.7},
      %{"dim0" => 0.8, "dim1" => 0.8},
      %{"dim0" => 0.9, "dim1" => 0.9}
    ]
  }

  @detection_payload %{
    "system_id" => "mode_evidence_test",
    "tenant_id" => "test",
    "events" => [
      %{"dim0" => 0.1, "dim1" => 0.9}, # y = 1-x (negative correlation)
      %{"dim0" => 0.2, "dim1" => 0.8},
      %{"dim0" => 0.3, "dim1" => 0.7},
      %{"dim0" => 0.4, "dim1" => 0.6},
      %{"dim0" => 0.5, "dim1" => 0.5},
      %{"dim0" => 0.6, "dim1" => 0.4},
      %{"dim0" => 0.7, "dim1" => 0.3},
      %{"dim0" => 0.8, "dim1" => 0.2},
      %{"dim0" => 0.9, "dim1" => 0.1}
    ]
  }

  setup %{conn: conn} do
    # Clean environment between tests
    System.delete_env("AI_DRIFT_MULTIVARIATE")

    # Ensure DriftDetector is available
    case GenServer.whereis(DriftDetector) do
      nil -> start_supervised!(DriftDetector)
      _ -> :ok
    end

    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("content-type", "application/json")
      |> authenticate()

    %{conn: conn}
  end

  @tag :fe_blocker
  test "API exposes mode evidence in detection response", %{conn: conn} do
    # Set multivariate ON
    System.put_env("AI_DRIFT_MULTIVARIATE", "1")

    # Restart DriftDetector to pick up env change
    DriftDetector |> Process.whereis() |> Process.exit(:kill)
    start_supervised!(DriftDetector)

    # Setup baseline
    conn = post(conn, Routes.baseline_path(conn, :create), @baseline_payload)
    assert conn.status == 201

    # Test detection
    conn = post(conn, Routes.drift_path(conn, :analyze), @detection_payload)
    assert conn.status == 200

    response = json_response(conn, 200)

    # CRITICAL: API must expose details field
    assert Map.has_key?(response["detection"], "details"), "API missing details field"

    details = response["detection"]["details"]

    # Mode evidence must be present
    assert Map.has_key?(details, "mode"), "Missing mode field"
    assert Map.has_key?(details, "algorithms"), "Missing algorithms field"
    assert Map.has_key?(details, "algorithm_count"), "Missing algorithm_count field"
    assert Map.has_key?(details, "multivariate_enabled"), "Missing multivariate_enabled field"

    # Verify ON mode values
    assert details["mode"] == "multivariate"
    assert details["multivariate_enabled"] == true
    assert details["algorithm_count"] == 4
    assert length(details["algorithms"]) == 4
    assert "correlation_delta" in details["algorithms"]
    assert "cramer_von_mises" in details["algorithms"]
  end

  @tag :fe_blocker
  test "OFF and ON modes produce different API responses", %{conn: conn} do
    # Test OFF mode
    System.put_env("AI_DRIFT_MULTIVARIATE", "0")
    DriftDetector |> Process.whereis() |> Process.exit(:kill)
    start_supervised!(DriftDetector)

    # Setup baseline for OFF
    conn = post(conn, Routes.baseline_path(conn, :create), @baseline_payload)
    assert conn.status == 201

    # Test detection OFF
    conn = post(conn, Routes.drift_path(conn, :analyze), @detection_payload)
    assert conn.status == 200
    off_response = json_response(conn, 200)

    # Test ON mode
    System.put_env("AI_DRIFT_MULTIVARIATE", "1")
    DriftDetector |> Process.whereis() |> Process.exit(:kill)
    start_supervised!(DriftDetector)

    # Setup baseline for ON (new system_id to avoid conflicts)
    on_baseline = Map.put(@baseline_payload, "system_id", "mode_evidence_test_on")
    conn = post(build_conn(), Routes.baseline_path(conn, :create), on_baseline)
    |> put_req_header("accept", "application/json")
    |> put_req_header("content-type", "application/json")
    |> authenticate()
    assert conn.status == 201

    # Test detection ON
    on_detection = Map.put(@detection_payload, "system_id", "mode_evidence_test_on")
    conn = post(conn, Routes.drift_path(conn, :analyze), on_detection)
    assert conn.status == 200
    on_response = json_response(conn, 200)

    # Extract mode evidence
    off_details = off_response["detection"]["details"]
    on_details = on_response["detection"]["details"]

    # STOP-THE-LINE: Mode evidence must differ
    refute off_details["mode"] == on_details["mode"],
      "REGRESSION: OFF and ON modes identical (#{off_details["mode"]})"

    refute off_details["algorithms"] == on_details["algorithms"],
      "REGRESSION: OFF and ON algorithms identical"

    refute off_details["algorithm_count"] == on_details["algorithm_count"],
      "REGRESSION: OFF and ON algorithm_count identical (#{off_details["algorithm_count"]})"

    # Specific expectations
    assert off_details["mode"] == "univariate"
    assert on_details["mode"] == "multivariate"
    assert off_details["algorithm_count"] == 2
    assert on_details["algorithm_count"] == 4
    assert off_details["multivariate_enabled"] == false
    assert on_details["multivariate_enabled"] == true
  end
end