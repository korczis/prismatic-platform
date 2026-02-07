defmodule AppAiDriftWeb.DriftControllerIntegrationTest do
  use AppAiDriftWeb.ConnCase

  alias AppAiDrift.Core.{Event, DriftDetection}
  alias AppAiDrift.Repo
  alias AppAiDrift.Detection.{DriftDetector, BaselineManager}
  alias AppAiDrift.Storage.EventStore

  setup do
    # Start required GenServers if not already started
    unless Process.whereis(DriftDetector) do
      {:ok, _} = DriftDetector.start_link([])
    end

    unless Process.whereis(BaselineManager) do
      {:ok, _} = BaselineManager.start_link([])
    end

    # Setup test data
    tenant_id = "tenant-test-#{System.unique_integer()}"
    system_id = "system-test-#{System.unique_integer()}"

    {:ok, tenant_id: tenant_id, system_id: system_id}
  end

  describe "POST /api/v1/drift/analyze" do
    test "analyzes drift when baseline and sufficient events exist", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create test events
      events = create_test_events(tenant_id, system_id, 150)
      {:ok, _} = EventStore.batch_insert(events)

      # Create baseline
      {:ok, _} = BaselineManager.update_baseline(system_id, tenant_id, [1.0, 2.0, 3.0])

      # Make request
      params = %{
        "system_id" => system_id,
        "tenant_id" => tenant_id
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/analyze", params)
        |> json_response(200)

      assert response["detection"]
      assert response["detection"]["system_id"] == system_id
      assert response["detection"]["tenant_id"] == tenant_id
      assert is_boolean(response["detection"]["detected"])
      assert is_float(response["detection"]["confidence"])
      assert is_list(response["recommendations"])
    end

    test "returns error when no baseline exists", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      params = %{
        "system_id" => system_id,
        "tenant_id" => tenant_id
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/analyze", params)
        |> json_response(422)

      assert response["error"] =~ "baseline"
    end

    test "returns error with insufficient data", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create only a few events (less than minimum)
      events = create_test_events(tenant_id, system_id, 50)
      {:ok, _} = EventStore.batch_insert(events)

      # Create baseline
      {:ok, _} = BaselineManager.update_baseline(system_id, tenant_id, [1.0, 2.0, 3.0])

      params = %{
        "system_id" => system_id,
        "tenant_id" => tenant_id
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/analyze", params)
        |> json_response(422)

      assert response["error"] =~ "Insufficient data"
    end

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

      assert response["error"]
    end
  end

  describe "GET /api/v1/drift/detections" do
    test "returns empty list when no detections exist", %{conn: conn, tenant_id: tenant_id} do
      response =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}")
        |> json_response(200)

      assert response["detections"] == []
    end

    test "returns list of drift detections", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create test detections
      detection_attrs = %{
        system_id: system_id,
        tenant_id: tenant_id,
        drift_type: "ks_test",
        confidence: 0.85,
        severity: "high",
        detected_at: DateTime.utc_now(),
        metrics: %{
          "ks_statistic" => 0.45,
          "p_value" => 0.001
        }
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
      [first_detection | _] = response["detections"]

      assert first_detection["id"] == detection.id
      assert first_detection["system_id"] == system_id
      assert first_detection["tenant_id"] == tenant_id
      assert first_detection["detected"] == true
      assert first_detection["confidence"] == 0.85
    end

    test "filters detections by system_id", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create detections for multiple systems
      other_system = "other-system-#{System.unique_integer()}"

      create_detection(tenant_id, system_id, "ks_test", 0.85)
      create_detection(tenant_id, other_system, "psi", 0.65)

      response =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}&system_id=#{system_id}")
        |> json_response(200)

      assert length(response["detections"]) == 1
      assert List.first(response["detections"])["system_id"] == system_id
    end

    test "filters detections by detected status", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create detections with drift and without
      create_detection(tenant_id, system_id, "ks_test", 0.85)
      create_detection(tenant_id, system_id, "none", 0.15)

      response =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}&detected=true")
        |> json_response(200)

      assert length(response["detections"]) == 1
      assert List.first(response["detections"])["drift_type"] == "ks_test"
    end

    test "paginates results with limit and offset", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create multiple detections
      for i <- 1..5 do
        create_detection(tenant_id, system_id, "ks_test", 0.5 + i * 0.1)
      end

      # First page
      response1 =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}&limit=2&offset=0")
        |> json_response(200)

      assert length(response1["detections"]) == 2

      # Second page
      response2 =
        conn
        |> get("/api/v1/drift/detections?tenant_id=#{tenant_id}&limit=2&offset=2")
        |> json_response(200)

      assert length(response2["detections"]) == 2

      # Ensure different results
      first_ids = Enum.map(response1["detections"], & &1["id"])
      second_ids = Enum.map(response2["detections"], & &1["id"])
      assert first_ids != second_ids
    end

    test "returns error when tenant_id is missing", %{conn: conn} do
      response =
        conn
        |> get("/api/v1/drift/detections")
        |> json_response(400)

      assert response["error"] =~ "tenant_id is required"
    end

    test "uses tenant_id from header when available", %{
      conn: conn,
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create a detection
      create_detection(tenant_id, system_id, "ks_test", 0.75)

      response =
        conn
        |> put_req_header("x-tenant-id", tenant_id)
        |> get("/api/v1/drift/detections")
        |> json_response(200)

      assert length(response["detections"]) == 1
    end
  end

  # Helper functions

  defp create_test_events(tenant_id, system_id, count) do
    now = DateTime.utc_now()

    for i <- 1..count do
      %{
        event_type: Enum.random([:inference, :decision, :feedback]),
        system_id: system_id,
        tenant_id: tenant_id,
        timestamp: DateTime.add(now, -i * 60, :second),
        payload: %{
          "prediction" => :rand.uniform(),
          "input_hash" => "hash_#{i}"
        },
        confidence: :rand.uniform(),
        metadata: %{}
      }
    end
  end

  defp create_detection(tenant_id, system_id, drift_type, confidence) do
    attrs = %{
      system_id: system_id,
      tenant_id: tenant_id,
      drift_type: drift_type,
      confidence: confidence,
      severity: DriftDetection.calculate_severity(confidence) |> to_string(),
      detected_at: DateTime.utc_now(),
      metrics: %{
        "test_statistic" => confidence,
        "p_value" => 1.0 - confidence
      }
    }

    {:ok, detection} =
      %DriftDetection{}
      |> DriftDetection.changeset(attrs)
      |> Repo.insert()

    detection
  end
end
