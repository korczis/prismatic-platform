defmodule AppAiDrift.Storage.DriftDetectionStoreTest do
  use AppAiDrift.DataCase

  alias AppAiDrift.Storage.DriftDetectionStore
  alias AppAiDrift.Core.DriftDetection

  setup do
    tenant_id = "test-tenant-#{System.unique_integer()}"
    system_id = "test-system-#{System.unique_integer()}"

    {:ok, tenant_id: tenant_id, system_id: system_id}
  end

  describe "store_detection/1" do
    test "stores a drift detection successfully", %{tenant_id: tenant_id, system_id: system_id} do
      attrs = %{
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

      assert {:ok, detection} = DriftDetectionStore.store_detection(attrs)
      assert detection.system_id == system_id
      assert detection.tenant_id == tenant_id
      assert detection.drift_type == "ks_test"
      assert detection.confidence == 0.85
      assert detection.severity == "high"
    end

    test "validates required fields", %{tenant_id: tenant_id} do
      attrs = %{
        tenant_id: tenant_id,
        # Missing required fields
        drift_type: "ks_test"
      }

      assert {:error, changeset} = DriftDetectionStore.store_detection(attrs)
      assert %{system_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates confidence range", %{tenant_id: tenant_id, system_id: system_id} do
      attrs = %{
        system_id: system_id,
        tenant_id: tenant_id,
        drift_type: "ks_test",
        # Invalid: > 1.0
        confidence: 1.5,
        severity: "high",
        detected_at: DateTime.utc_now(),
        metrics: %{}
      }

      assert {:error, changeset} = DriftDetectionStore.store_detection(attrs)
      assert %{confidence: ["must be less than or equal to 1.0"]} = errors_on(changeset)
    end
  end

  describe "get_detections/2" do
    test "retrieves detections for a tenant", %{tenant_id: tenant_id, system_id: system_id} do
      # Store a detection first
      attrs = build_detection_attrs(tenant_id, system_id, "ks_test", 0.75)
      {:ok, stored} = DriftDetectionStore.store_detection(attrs)

      # Retrieve it
      {:ok, detections} = DriftDetectionStore.get_detections(tenant_id)

      assert length(detections) > 0
      assert Enum.any?(detections, fn d -> d.id == stored.id end)
    end

    test "filters by system_id", %{tenant_id: tenant_id, system_id: system_id} do
      other_system = "other-system-#{System.unique_integer()}"

      # Store detections for multiple systems
      {:ok, detection1} =
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, system_id, "ks_test", 0.85)
        )

      {:ok, _detection2} =
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, other_system, "psi", 0.65)
        )

      # Filter by system_id
      {:ok, detections} = DriftDetectionStore.get_detections(tenant_id, system_id: system_id)

      assert length(detections) == 1
      assert List.first(detections).id == detection1.id
    end

    test "filters by drift_detected status", %{tenant_id: tenant_id, system_id: system_id} do
      # Store detections with and without drift
      {:ok, drift_detection} =
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, system_id, "ks_test", 0.85)
        )

      {:ok, _no_drift} =
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, system_id, "none", 0.15)
        )

      # Get only drift detections
      {:ok, detections} = DriftDetectionStore.get_detections(tenant_id, drift_detected: true)

      assert length(detections) == 1
      assert List.first(detections).id == drift_detection.id
      assert List.first(detections).drift_type == "ks_test"
    end

    test "applies limit and offset", %{tenant_id: tenant_id, system_id: system_id} do
      # Store multiple detections
      for i <- 1..5 do
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, system_id, "ks_test", 0.5 + i * 0.1)
        )
      end

      # Get with limit
      {:ok, limited} = DriftDetectionStore.get_detections(tenant_id, limit: 2)
      assert length(limited) == 2

      # Get with offset
      {:ok, offset_detections} =
        DriftDetectionStore.get_detections(tenant_id, limit: 2, offset: 2)

      assert length(offset_detections) == 2

      # Ensure different results
      refute Enum.map(limited, & &1.id) == Enum.map(offset_detections, & &1.id)
    end
  end

  describe "get_detection/2" do
    test "retrieves a specific detection", %{tenant_id: tenant_id, system_id: system_id} do
      attrs = build_detection_attrs(tenant_id, system_id, "ks_test", 0.75)
      {:ok, stored} = DriftDetectionStore.store_detection(attrs)

      {:ok, retrieved} = DriftDetectionStore.get_detection(stored.id, tenant_id)

      assert retrieved.id == stored.id
      assert retrieved.confidence == 0.75
    end

    test "returns error for non-existent detection", %{tenant_id: tenant_id} do
      non_existent_id = Ecto.UUID.generate()

      assert {:error, :not_found} = DriftDetectionStore.get_detection(non_existent_id, tenant_id)
    end

    test "respects tenant isolation", %{tenant_id: tenant_id, system_id: system_id} do
      other_tenant = "other-tenant-#{System.unique_integer()}"

      # Store detection for tenant
      attrs = build_detection_attrs(tenant_id, system_id, "ks_test", 0.75)
      {:ok, stored} = DriftDetectionStore.store_detection(attrs)

      # Try to retrieve with different tenant
      assert {:error, :not_found} = DriftDetectionStore.get_detection(stored.id, other_tenant)
    end
  end

  describe "acknowledge_detection/3" do
    test "acknowledges a detection", %{tenant_id: tenant_id, system_id: system_id} do
      # Store a detection
      attrs = build_detection_attrs(tenant_id, system_id, "ks_test", 0.85)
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

    test "returns error for non-existent detection", %{tenant_id: tenant_id} do
      non_existent_id = Ecto.UUID.generate()

      assert {:error, :not_found} =
               DriftDetectionStore.acknowledge_detection(
                 non_existent_id,
                 tenant_id,
                 "test-user"
               )
    end
  end

  describe "get_statistics/2" do
    test "calculates statistics correctly", %{tenant_id: tenant_id, system_id: system_id} do
      # Store multiple detections with varying severities
      DriftDetectionStore.store_detection(
        build_detection_attrs(tenant_id, system_id, "ks_test", 0.95, "critical")
      )

      DriftDetectionStore.store_detection(
        build_detection_attrs(tenant_id, system_id, "psi", 0.75, "high")
      )

      DriftDetectionStore.store_detection(
        build_detection_attrs(tenant_id, system_id, "none", 0.15, "negligible")
      )

      {:ok, stats} = DriftDetectionStore.get_statistics(tenant_id)

      assert stats.total_detections == 3
      # ks_test and psi
      assert stats.drift_detected_count == 2
      # 2/3 * 100, rounded
      assert stats.drift_rate == 66.67
      assert is_float(stats.avg_confidence)
      assert stats.severity_breakdown.critical == 1
      assert stats.severity_breakdown.high == 1
    end

    test "returns default statistics when no detections exist", %{tenant_id: tenant_id} do
      {:ok, stats} = DriftDetectionStore.get_statistics(tenant_id)

      assert stats.total_detections == 0
      assert stats.drift_detected_count == 0
      assert stats.drift_rate == 0.0
      assert stats.avg_confidence == 0.0
    end

    test "filters statistics by system_id", %{tenant_id: tenant_id, system_id: system_id} do
      other_system = "other-system-#{System.unique_integer()}"

      # Store detections for different systems
      DriftDetectionStore.store_detection(
        build_detection_attrs(tenant_id, system_id, "ks_test", 0.85)
      )

      DriftDetectionStore.store_detection(
        build_detection_attrs(tenant_id, other_system, "psi", 0.65)
      )

      # Get statistics for specific system
      {:ok, stats} = DriftDetectionStore.get_statistics(tenant_id, system_id: system_id)

      assert stats.total_detections == 1
    end
  end

  describe "get_recent_detections/2" do
    test "retrieves recent drift detections", %{tenant_id: tenant_id, system_id: system_id} do
      # Store detections
      {:ok, _} =
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, system_id, "ks_test", 0.85)
        )

      {:ok, _} =
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, system_id, "psi", 0.65)
        )

      {:ok, _} =
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, system_id, "none", 0.15)
        )

      {:ok, recent} = DriftDetectionStore.get_recent_detections(tenant_id, 10)

      # Should only include actual drift detections (not "none")
      assert length(recent) == 2
      assert Enum.all?(recent, fn d -> d.drift_type != "none" end)
    end

    test "orders by detected_at descending", %{tenant_id: tenant_id, system_id: system_id} do
      now = DateTime.utc_now()

      # Store detections with different timestamps
      {:ok, newer} =
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, system_id, "ks_test", 0.85)
          |> Map.put(:detected_at, now)
        )

      {:ok, older} =
        DriftDetectionStore.store_detection(
          build_detection_attrs(tenant_id, system_id, "psi", 0.65)
          |> Map.put(:detected_at, DateTime.add(now, -3600, :second))
        )

      {:ok, recent} = DriftDetectionStore.get_recent_detections(tenant_id, 10)

      # Newer should come first
      assert List.first(recent).id == newer.id
      assert List.last(recent).id == older.id
    end
  end

  # Helper functions

  defp build_detection_attrs(tenant_id, system_id, drift_type, confidence, severity \\ nil) do
    %{
      system_id: system_id,
      tenant_id: tenant_id,
      drift_type: drift_type,
      confidence: confidence,
      severity: severity || DriftDetection.calculate_severity(confidence) |> to_string(),
      detected_at: DateTime.utc_now(),
      metrics: %{
        "test_statistic" => confidence,
        "p_value" => 1.0 - confidence
      }
    }
  end
end
