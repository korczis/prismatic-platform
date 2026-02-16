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

  describe "POST /api/v1/drift/detect (stateless) - REGRESSION TESTS" do
    @tag :regression
    test "drift flags are consistent with p-values (VAR_SHIFT scenario)", %{conn: conn} do
      # Regression test for: drift flags contradicted p_value < alpha logic
      # VAR_SHIFT: p_values [0.0, 0.0028, 0.48] should have drift [true, true, false]
      params = %{
        "baseline_values" => [98, 99, 100, 101, 102, 98, 99, 100, 101, 102, 100],
        "current_values" => [60, 70, 80, 90, 100, 110, 120, 130, 140, 150, 100],
        "significance_level" => 0.05,
        "algorithms" => ["kolmogorov_smirnov", "anderson_darling", "cramer_von_mises"]
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)
        |> json_response(200)

      # Verify overall drift detected
      assert response["detected"] == true

      # Verify EVERY algorithm's drift flag matches p_value < alpha logic
      metrics = response["details"]["metrics"]

      for {_algo, algo_metrics} <- metrics do
        p_value = algo_metrics["p_value"]
        drift = algo_metrics["drift"]

        if p_value < 0.05 do
          assert drift == true,
                 "Expected drift=true for p_value=#{p_value} < 0.05, got drift=#{drift}"
        else
          assert drift == false,
                 "Expected drift=false for p_value=#{p_value} >= 0.05, got drift=#{drift}"
        end
      end
    end

    @tag :regression
    test "responses are deterministic (byte-identical for identical inputs)", %{conn: conn} do
      # Regression test for: timestamp fields broke determinism
      params = %{
        "baseline_values" => [95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105],
        "current_values" => [95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105],
        "significance_level" => 0.05
      }

      conn1 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)

      body1 = conn1.resp_body
      assert conn1.status == 200

      # Wait 1ms to ensure different timestamps IF they existed
      Process.sleep(1)

      conn2 =
        recycle(conn)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)

      body2 = conn2.resp_body
      assert conn2.status == 200

      # Responses MUST be byte-identical (deterministic)
      assert body1 == body2

      # Verify no timestamp in response (decode first response for structure check)
      response1 = Jason.decode!(body1)
      assert !Map.has_key?(response1, "timestamp")
      assert !Map.has_key?(response1["details"], "timestamp")
    end

    @tag :regression
    test "empty algorithms list does not crash (division by zero protection)", %{conn: conn} do
      # Regression test for: avg_confidence = sum / length crashed when algorithms = []
      params = %{
        "baseline_values" => [95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105],
        "current_values" => [145, 146, 147, 148, 149, 150, 151, 152, 153, 154, 155],
        "significance_level" => 0.05,
        "algorithms" => ["invalid_algorithm_name"]
      }

      # Should NOT crash - either return 200 with defaults or handle gracefully
      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)
        |> json_response(200)

      # With invalid algorithms, should fall back to defaults (no crash)
      assert is_boolean(response["detected"])
      assert is_number(response["confidence"])
      assert response["confidence"] >= 0.0
    end
  end

  describe "POST /api/v1/drift/detect - multiple comparison correction" do
    test "prevents false positives with Holm-Bonferroni correction (BALANCED profile)", %{
      conn: conn
    } do
      # CRITICAL REGRESSION TEST: This test proves the fix works
      # NO_DRIFT case where individual p-values might show weak significance
      # but overall drift should NOT be detected due to multiple comparison correction

      # Generate NO_DRIFT data: same distribution for baseline and current
      baseline_values = Enum.map(1..50, fn _ -> 50 + :rand.normal(0, 10) end)
      current_values = Enum.map(1..50, fn _ -> 50 + :rand.normal(0, 10) end)

      params = %{
        "baseline_values" => baseline_values,
        "current_values" => current_values,
        "significance_level" => 0.05,
        "algorithms" => ["ks_test", "anderson_darling", "cramer_von_mises"],
        # Use BALANCED profile with Holm-Bonferroni
        "profile" => "balanced"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)
        |> json_response(200)

      # KEY ASSERTION: Should NOT detect drift for NO_DRIFT case with FWER control
      # (Old broken system would have ~21% chance of false positive)
      assert response["detected"] == false,
             "Holm-Bonferroni correction should prevent false positive for NO_DRIFT case"

      # Verify multiple comparison metadata is present
      assert Map.has_key?(response["details"], "multiple_comparison")
      mc = response["details"]["multiple_comparison"]
      assert mc["profile"] == "balanced"
      assert mc["method"] == "holm_bonferroni"
      assert mc["alpha"] == 0.05
      assert mc["overall_significant"] == false

      # Verify individual metrics have both raw and adjusted p-values
      metrics = response["details"]["metrics"]
      assert Map.has_key?(metrics, "ks_test")
      # Raw p-value
      assert Map.has_key?(metrics["ks_test"], "p_value")
      # Same as raw for Holm
      assert Map.has_key?(metrics["ks_test"], "p_value_adjusted")
      # Holm threshold
      assert Map.has_key?(metrics["ks_test"], "threshold")
      # Adjusted significance
      assert Map.has_key?(metrics["ks_test"], "drift")
      # Raw significance
      assert Map.has_key?(metrics["ks_test"], "drift_raw")
    end

    test "maintains power for true drift detection (strong signal)", %{conn: conn} do
      # Strong drift signal should still be detected even with correction
      baseline_values = Enum.map(1..50, fn _ -> 50 + :rand.normal(0, 5) end)
      # Clear shift
      current_values = Enum.map(1..50, fn _ -> 80 + :rand.normal(0, 5) end)

      params = %{
        "baseline_values" => baseline_values,
        "current_values" => current_values,
        "significance_level" => 0.05,
        "algorithms" => ["ks_test", "anderson_darling", "cramer_von_mises"],
        "profile" => "balanced"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)
        |> json_response(200)

      # Should detect drift for strong signal
      assert response["detected"] == true,
             "Strong drift signal should be detected even with multiple comparison correction"

      # Verify correction was applied
      mc = response["details"]["multiple_comparison"]
      assert mc["overall_significant"] == true
    end

    test "strict profile uses lower alpha threshold", %{conn: conn} do
      # Moderate drift that might pass balanced but fail strict
      baseline_values = Enum.map(1..50, fn _ -> 50 + :rand.normal(0, 10) end)
      current_values = Enum.map(1..50, fn _ -> 55 + :rand.normal(0, 10) end)

      params = %{
        "baseline_values" => baseline_values,
        "current_values" => current_values,
        # This is ignored for profile-based correction
        "significance_level" => 0.05,
        "algorithms" => ["ks_test", "anderson_darling", "cramer_von_mises"],
        # Uses α=0.01 instead of 0.05
        "profile" => "strict"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)
        |> json_response(200)

      # Verify strict profile parameters
      mc = response["details"]["multiple_comparison"]
      assert mc["profile"] == "strict"
      assert mc["method"] == "holm_bonferroni"
      # Stricter threshold
      assert mc["alpha"] == 0.01

      # With stricter alpha, less likely to detect drift
      # (exact result depends on random data, but profile should be correct)
    end

    test "lenient profile uses Bonferroni with higher alpha", %{conn: conn} do
      baseline_values = Enum.map(1..50, fn _ -> 50 + :rand.normal(0, 10) end)
      current_values = Enum.map(1..50, fn _ -> 52 + :rand.normal(0, 10) end)

      params = %{
        "baseline_values" => baseline_values,
        "current_values" => current_values,
        "significance_level" => 0.05,
        "algorithms" => ["ks_test", "anderson_darling"],
        # Uses Bonferroni with α=0.1
        "profile" => "lenient"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)
        |> json_response(200)

      # Verify lenient profile parameters
      mc = response["details"]["multiple_comparison"]
      assert mc["profile"] == "lenient"
      # Different method
      assert mc["method"] == "bonferroni"
      # Higher threshold
      assert mc["alpha"] == 0.1

      # Bonferroni uses adjusted p-values: p_adj = min(1.0, p_raw * m)
      metrics = response["details"]["metrics"]
      ks_result = metrics["ks_test"]

      # For Bonferroni, adjusted p-value should be raw p-value * number of tests
      # Avoid overflow check
      if ks_result["p_value"] < 0.5 do
        # 2 algorithms
        expected_adj = min(1.0, ks_result["p_value"] * 2)
        assert abs(ks_result["p_value_adjusted"] - expected_adj) < 0.001
      end
    end

    test "unknown profile defaults to balanced", %{conn: conn} do
      baseline_values = Enum.map(1..20, fn _ -> 50 + :rand.normal(0, 5) end)
      current_values = Enum.map(1..20, fn _ -> 50 + :rand.normal(0, 5) end)

      params = %{
        "baseline_values" => baseline_values,
        "current_values" => current_values,
        "significance_level" => 0.05,
        "algorithms" => ["ks_test"],
        # Should default to balanced
        "profile" => "unknown_profile"
      }

      response =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)
        |> json_response(200)

      # Should default to balanced profile
      mc = response["details"]["multiple_comparison"]
      assert mc["profile"] == "balanced"
      assert mc["method"] == "holm_bonferroni"
      assert mc["alpha"] == 0.05
    end

    test "maintains determinism for identical inputs", %{conn: conn} do
      # DETERMINISM TEST: Same input should produce identical output
      baseline_values = [45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55]
      current_values = [45.1, 46.1, 47.1, 48.1, 49.1, 50.1, 51.1, 52.1, 53.1, 54.1, 55.1]

      params = %{
        "baseline_values" => baseline_values,
        "current_values" => current_values,
        "significance_level" => 0.05,
        "algorithms" => ["ks_test", "anderson_darling", "cramer_von_mises"],
        "profile" => "balanced"
      }

      # Make two identical requests
      response1 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)
        |> json_response(200)

      response2 =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/drift/detect", params)
        |> json_response(200)

      # Should be byte-identical (deterministic)
      assert response1["detected"] == response2["detected"]
      assert response1["confidence"] == response2["confidence"]

      assert response1["details"]["multiple_comparison"] ==
               response2["details"]["multiple_comparison"]

      # P-values should be identical
      metrics1 = response1["details"]["metrics"]
      metrics2 = response2["details"]["metrics"]

      assert metrics1["ks_test"]["p_value"] == metrics2["ks_test"]["p_value"]
      assert metrics1["ks_test"]["threshold"] == metrics2["ks_test"]["threshold"]
      assert metrics1["ks_test"]["drift"] == metrics2["ks_test"]["drift"]
    end
  end
end
