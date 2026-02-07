defmodule AppAiDriftWeb.DriftControllerTest do
  use AppAiDriftWeb.ConnCase

  alias AppAiDrift.Core.DriftDetection
  alias AppAiDrift.Repo

  setup do
    tenant_id = "test-tenant-#{System.unique_integer()}"
    system_id = "test-system-#{System.unique_integer()}"

    {:ok, tenant_id: tenant_id, system_id: system_id}
  end

  describe "GET /api/v1/drift/detections" do
    test "returns empty list when no detections exist", %{conn: conn} do
      tenant_id = "new-tenant-#{System.unique_integer()}"

      response =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}")
        |> json_response(200)

      assert response["detections"] == []
    end

    test "returns drift detections for tenant", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create a detection directly in the database
      detection_attrs = %{
        system_id: system_id,
        tenant_id: tenant_id,
        drift_type: "ks_test",
        confidence: 0.85,
        severity: "high",
        detected_at: DateTime.utc_now(),
        metrics: %{"ks_statistic" => 0.45}
      }

      {:ok, detection} =
        %DriftDetection{}
        |> DriftDetection.changeset(detection_attrs)
        |> Repo.insert()

      response =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}")
        |> json_response(200)

      assert length(response["detections"]) == 1
      [first] = response["detections"]
      assert first["id"] == detection.id
      assert first["system_id"] == system_id
      assert first["confidence"] == 0.85
      assert first["detected"] == true
    end

    test "filters by detected status", %{conn: conn, tenant_id: tenant_id, system_id: system_id} do
      # Create two detections: one with drift, one without
      drift_attrs = %{
        system_id: system_id,
        tenant_id: tenant_id,
        drift_type: "ks_test",
        confidence: 0.85,
        severity: "high",
        detected_at: DateTime.utc_now(),
        metrics: %{}
      }

      no_drift_attrs = %{
        system_id: system_id,
        tenant_id: tenant_id,
        drift_type: "none",
        confidence: 0.15,
        severity: "negligible",
        detected_at: DateTime.utc_now(),
        metrics: %{}
      }

      {:ok, _} = %DriftDetection{} |> DriftDetection.changeset(drift_attrs) |> Repo.insert()
      {:ok, _} = %DriftDetection{} |> DriftDetection.changeset(no_drift_attrs) |> Repo.insert()

      # Get only drift detections
      response =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}&detected=true")
        |> json_response(200)

      assert length(response["detections"]) == 1
      assert List.first(response["detections"])["drift_type"] == "ks_test"
    end

    test "paginates results", %{conn: conn, tenant_id: tenant_id, system_id: system_id} do
      # Create multiple detections
      for i <- 1..5 do
        attrs = %{
          system_id: system_id,
          tenant_id: tenant_id,
          drift_type: "ks_test",
          confidence: 0.5 + i * 0.1,
          severity: "medium",
          detected_at: DateTime.add(DateTime.utc_now(), -i * 60, :second),
          metrics: %{}
        }

        %DriftDetection{} |> DriftDetection.changeset(attrs) |> Repo.insert!()
      end

      # First page
      response1 =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}&limit=2")
        |> json_response(200)

      assert length(response1["detections"]) == 2

      # Second page
      response2 =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}&limit=2&offset=2")
        |> json_response(200)

      assert length(response2["detections"]) == 2

      # Verify different results
      ids1 = Enum.map(response1["detections"], & &1["id"])
      ids2 = Enum.map(response2["detections"], & &1["id"])
      assert ids1 != ids2
    end

    test "returns error when tenant_id is missing", %{conn: conn} do
      response =
        conn
        |> get("/api/v1/drift/detections")
        |> json_response(400)

      assert response["error"] =~ "tenant_id is required"
    end

    test "uses tenant_id from header", %{conn: conn, tenant_id: tenant_id, system_id: system_id} do
      # Create a detection
      attrs = %{
        system_id: system_id,
        tenant_id: tenant_id,
        drift_type: "ks_test",
        confidence: 0.75,
        severity: "high",
        detected_at: DateTime.utc_now(),
        metrics: %{}
      }

      {:ok, _} = %DriftDetection{} |> DriftDetection.changeset(attrs) |> Repo.insert()

      response =
        conn
        |> put_req_header("x-tenant-id", tenant_id)
        |> get("/api/v1/drift/detections")
        |> json_response(200)

      assert length(response["detections"]) == 1
    end
  end

  describe "POST /api/v1/drift/analyze" do
    test "returns error with missing required fields", %{conn: conn} do
      params = %{
        "system_id" => "test-system"
        # Missing tenant_id
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/analyze", params)
        |> json_response(422)

      assert response["error"] != nil
    end

    test "handles analyze request with minimal params", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Note: This will fail with "no baseline" error, which is expected
      # without proper setup of events and baselines
      params = %{
        "system_id" => system_id,
        "tenant_id" => tenant_id
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/analyze", params)
        |> json_response(422)

      # Should get an error about no baseline (expected without setup)
      assert response["error"] =~ "baseline" || response["error"] =~ "data"
    end
  end
end
