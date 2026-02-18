defmodule AppAiDrift.Detection.DriftDetectorIntegrationTest do
  use AppAiDrift.DataCase

  alias AppAiDrift.Detection.{DriftDetector, BaselineManager}
  alias AppAiDrift.Storage.DriftDetectionStore
  alias AppAiDrift.Core.DriftDetection

  setup do
    # Start required GenServers if not already started
    unless Process.whereis(DriftDetector) do
      {:ok, _} = DriftDetector.start_link([])
    end

    unless Process.whereis(BaselineManager) do
      {:ok, _} = BaselineManager.start_link([])
    end

    tenant_id = "test-tenant-#{System.unique_integer()}"
    system_id = "test-system-#{System.unique_integer()}"

    {:ok, tenant_id: tenant_id, system_id: system_id}
  end

  describe "detect/3 integration" do
    test "detects drift and stores result in database", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create baseline
      baseline_data = for _ <- 1..100, do: :rand.uniform()
      {:ok, _} = DriftDetector.update_baseline(system_id, tenant_id, baseline_data)

      # Create events with drift
      events = create_drifted_events(100)

      # Perform detection
      assert {:ok, result} = DriftDetector.detect(events, system_id, tenant_id)

      # Verify result structure
      assert is_map(result)
      assert Map.has_key?(result, :drift_detected)
      assert Map.has_key?(result, :drift_type)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :metrics)

      # If drift was detected, verify it was stored
      if Map.get(result, :detection_id) do
        assert {:ok, stored_detection} =
                 DriftDetectionStore.get_detection(result.detection_id, tenant_id)

        assert stored_detection.system_id == system_id
        assert stored_detection.tenant_id == tenant_id
        assert stored_detection.confidence == result.confidence
      end
    end

    test "returns error when no baseline exists", %{tenant_id: tenant_id, system_id: system_id} do
      events = create_normal_events(100)

      assert {:error, :no_baseline} = DriftDetector.detect(events, system_id, tenant_id)
    end

    test "updates detection statistics after detection", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create baseline
      baseline_data = for _ <- 1..100, do: :rand.uniform()
      {:ok, _} = DriftDetector.update_baseline(system_id, tenant_id, baseline_data)

      # Get initial stats
      initial_stats = DriftDetector.get_stats()

      # Create events
      events = create_normal_events(100)

      # Perform detection
      {:ok, _result} = DriftDetector.detect(events, system_id, tenant_id)

      # Get updated stats
      updated_stats = DriftDetector.get_stats()

      # Verify stats were updated
      assert updated_stats.detections_performed == initial_stats.detections_performed + 1
      assert updated_stats.last_detection != nil
    end

    test "handles ensemble detection with multiple algorithms", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Create baseline
      baseline_data = for _ <- 1..100, do: :rand.uniform()
      {:ok, _} = DriftDetector.update_baseline(system_id, tenant_id, baseline_data)

      # Create events
      events = create_normal_events(100)

      # Perform detection
      {:ok, result} = DriftDetector.detect(events, system_id, tenant_id)

      # Verify multiple algorithms were used
      assert is_map(result.metrics)
      # Should have results from multiple algorithms
      assert map_size(result.metrics) > 0
    end
  end

  describe "DriftDetectionStore integration" do
    test "stores and retrieves drift detections", %{tenant_id: tenant_id, system_id: system_id} do
      # Store a detection
      attrs = %{
        system_id: system_id,
        tenant_id: tenant_id,
        drift_type: "ks_test",
        confidence: 0.95,
        severity: "critical",
        detected_at: DateTime.utc_now(),
        metrics: %{
          "ks_statistic" => 0.45,
          "p_value" => 0.001
        }
      }

      {:ok, stored} = DriftDetectionStore.store_detection(attrs)

      # Retrieve detections
      {:ok, detections} = DriftDetectionStore.get_detections(tenant_id, system_id: system_id)

      assert length(detections) == 1
      [detection] = detections
      assert detection.id == stored.id
      assert detection.confidence == 0.95
    end

    test "filters detections by drift_detected status", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Store detections with and without drift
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

      {:ok, _} = DriftDetectionStore.store_detection(drift_attrs)
      {:ok, _} = DriftDetectionStore.store_detection(no_drift_attrs)

      # Get only drift detections
      {:ok, drift_detections} =
        DriftDetectionStore.get_detections(tenant_id, drift_detected: true)

      assert length(drift_detections) == 1
      assert List.first(drift_detections).drift_type == "ks_test"

      # Get only non-drift detections
      {:ok, no_drift_detections} =
        DriftDetectionStore.get_detections(tenant_id, drift_detected: false)

      assert length(no_drift_detections) == 1
      assert List.first(no_drift_detections).drift_type == "none"
    end

    test "calculates drift statistics correctly", %{tenant_id: tenant_id, system_id: system_id} do
      # Store multiple detections
      for i <- 1..5 do
        attrs = %{
          system_id: system_id,
          tenant_id: tenant_id,
          drift_type: if(i <= 3, do: "ks_test", else: "none"),
          confidence: i * 0.2,
          severity: DriftDetection.calculate_severity(i * 0.2) |> to_string(),
          detected_at: DateTime.utc_now(),
          metrics: %{}
        }

        {:ok, _} = DriftDetectionStore.store_detection(attrs)
      end

      # Get statistics
      {:ok, stats} = DriftDetectionStore.get_statistics(tenant_id)

      assert stats.total_detections == 5
      assert stats.drift_detected_count == 3
      assert stats.drift_rate == 60.0
      assert is_float(stats.avg_confidence)
      assert is_map(stats.severity_breakdown)
    end

    test "acknowledges drift detection", %{tenant_id: tenant_id, system_id: system_id} do
      # Store a detection
      attrs = %{
        system_id: system_id,
        tenant_id: tenant_id,
        drift_type: "ks_test",
        confidence: 0.85,
        severity: "high",
        detected_at: DateTime.utc_now(),
        metrics: %{}
      }

      {:ok, detection} = DriftDetectionStore.store_detection(attrs)
      assert detection.acknowledged == false

      # Acknowledge it
      {:ok, ack_detection} =
        DriftDetectionStore.acknowledge_detection(
          detection.id,
          tenant_id,
          "test-user"
        )

      assert ack_detection.acknowledged == true
      assert ack_detection.acknowledged_by == "test-user"
      assert ack_detection.acknowledged_at != nil
    end
  end

  describe "load_baseline/3 validation" do
    test "rejects baseline without distribution key", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      invalid_baseline = %{mean: 0.5, std: 0.1}

      assert {:error, :invalid_baseline} =
               DriftDetector.load_baseline(system_id, tenant_id, invalid_baseline)

      # GenServer must still be alive and functional
      assert is_map(DriftDetector.get_stats())
    end

    test "rejects baseline with empty distribution values", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      invalid_baseline = %{distribution: %{"values" => []}, mean: 0.5, std: 0.1}

      assert {:error, :invalid_baseline} =
               DriftDetector.load_baseline(system_id, tenant_id, invalid_baseline)

      # GenServer must still be alive and functional
      assert is_map(DriftDetector.get_stats())
    end

    test "rejects baseline with nil distribution values", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      invalid_baseline = %{distribution: %{"values" => nil}, mean: 0.5, std: 0.1}

      assert {:error, :invalid_baseline} =
               DriftDetector.load_baseline(system_id, tenant_id, invalid_baseline)

      # GenServer must still be alive and functional
      assert is_map(DriftDetector.get_stats())
    end

    test "rejects baseline with distribution missing values key", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      invalid_baseline = %{distribution: %{"buckets" => [1, 2, 3]}, mean: 0.5}

      assert {:error, :invalid_baseline} =
               DriftDetector.load_baseline(system_id, tenant_id, invalid_baseline)

      # GenServer must still be alive and functional
      assert is_map(DriftDetector.get_stats())
    end

    test "does not store invalid baseline - detect still returns no_baseline", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      # Attempt to load invalid baseline
      invalid_baseline = %{mean: 0.5, std: 0.1}

      assert {:error, :invalid_baseline} =
               DriftDetector.load_baseline(system_id, tenant_id, invalid_baseline)

      # Subsequent detect should return :no_baseline, not crash
      events = create_normal_events(10)
      assert {:error, :no_baseline} = DriftDetector.detect(events, system_id, tenant_id)
    end

    test "does not increment baselines_updated on invalid baseline", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      stats_before = DriftDetector.get_stats()

      invalid_baseline = %{distribution: %{}, mean: 0.5}

      assert {:error, :invalid_baseline} =
               DriftDetector.load_baseline(system_id, tenant_id, invalid_baseline)

      stats_after = DriftDetector.get_stats()
      assert stats_after.baselines_updated == stats_before.baselines_updated
    end

    test "accepts valid baseline with distribution.values", %{
      tenant_id: tenant_id,
      system_id: system_id
    } do
      valid_baseline = %{
        distribution: %{"values" => [1.0, 2.0, 3.0, 4.0, 5.0]},
        mean: 3.0,
        std: 1.41
      }

      assert :ok = DriftDetector.load_baseline(system_id, tenant_id, valid_baseline)

      # GenServer accepted it - stats should reflect the update
      stats = DriftDetector.get_stats()
      assert stats.baselines_updated > 0
    end
  end

  # Helper functions

  defp create_normal_events(count) do
    for i <- 1..count do
      %{
        id: Ecto.UUID.generate(),
        event_type: :inference,
        system_id: "test-system",
        tenant_id: "test-tenant",
        timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
        payload: %{
          "value" => :rand.normal(0.5, 0.1)
        },
        confidence: :rand.uniform(),
        metadata: %{}
      }
    end
  end

  defp create_drifted_events(count) do
    for i <- 1..count do
      %{
        id: Ecto.UUID.generate(),
        event_type: :inference,
        system_id: "test-system",
        tenant_id: "test-tenant",
        timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
        payload: %{
          # Shifted distribution to simulate drift
          "value" => :rand.normal(0.8, 0.15)
        },
        # Higher confidence values
        confidence: :rand.uniform() * 0.7 + 0.3,
        metadata: %{}
      }
    end
  end
end
