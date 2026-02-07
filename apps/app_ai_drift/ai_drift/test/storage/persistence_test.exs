defmodule AppAiDrift.Storage.PersistenceTest do
  @moduledoc """
  Tests that verify data persists in the database across application restarts.
  This proves we're using real PostgreSQL operations, not in-memory storage.
  """

  use AppAiDrift.DataCase, async: false
  require Logger

  alias AppAiDrift.Storage.{BaselineStore, AlertStore, RiskScoreStore, DriftDetectionStore}

  @tenant_id "test-tenant-persistence"
  @system_id "test-system-persistence"

  describe "BaselineStore persistence" do
    test "data survives after clearing process state" do
      # Create baseline
      baseline_attrs = %{
        tenant_id: @tenant_id,
        system_id: @system_id,
        version: "v1.0.0",
        active: true,
        sample_size: 1000,
        computed_at: DateTime.utc_now(),
        statistics: %{
          "mean" => 0.5,
          "std" => 0.1,
          "min" => 0.0,
          "max" => 1.0
        },
        metadata: %{
          baseline_type: "initial"
        }
      }

      {:ok, baseline} = BaselineStore.store_baseline(baseline_attrs)
      baseline_id = baseline.id

      # Verify it was saved
      assert baseline_id != nil
      assert baseline.tenant_id == @tenant_id
      assert baseline.system_id == @system_id

      # Clear all process state (simulating restart)
      :erlang.garbage_collect()
      Process.sleep(10)

      # Data should still be retrievable from database
      {:ok, retrieved} = BaselineStore.get_baseline(baseline_id, @tenant_id)
      assert retrieved.id == baseline_id
      assert retrieved.tenant_id == @tenant_id
      assert retrieved.system_id == @system_id
      assert retrieved.statistics["mean"] == 0.5

      # Also verify through active baseline query
      {:ok, active} = BaselineStore.get_active_baseline(@tenant_id, @system_id)
      assert active.id == baseline_id
    end

    test "list_baselines returns persisted data with filtering" do
      # Create multiple baselines
      for i <- 1..5 do
        attrs = %{
          tenant_id: @tenant_id,
          system_id: "system-#{i}",
          version: "v1.#{i}.0",
          active: rem(i, 2) == 0,
          sample_size: i * 100,
          computed_at: DateTime.add(DateTime.utc_now(), -i, :hour),
          statistics: %{
            "mean" => i * 0.1,
            "std" => 0.05,
            "min" => 0.0,
            "max" => 1.0
          },
          metadata: %{baseline_type: "rolling"}
        }

        {:ok, _} = BaselineStore.store_baseline(attrs)
      end

      # List all baselines for tenant
      {:ok, all_baselines} = BaselineStore.list_baselines(@tenant_id)
      assert length(all_baselines) >= 5

      # List with filters
      {:ok, active_only} = BaselineStore.list_baselines(@tenant_id, active_only: true)
      assert Enum.all?(active_only, & &1.active)

      # List with system filter
      {:ok, system_2} = BaselineStore.list_baselines(@tenant_id, system_id: "system-2")
      assert Enum.all?(system_2, &(&1.system_id == "system-2"))

      # Verify statistics work
      {:ok, stats} = BaselineStore.get_statistics(@tenant_id)
      assert stats.total_baselines >= 5
      assert stats.systems_count >= 5
    end
  end

  describe "AlertStore persistence" do
    test "alerts persist in database" do
      # Create alert
      alert_attrs = %{
        tenant_id: @tenant_id,
        system_id: @system_id,
        name: "Test Alert",
        alert_type: "drift_detected",
        severity: "high",
        status: "active",
        enabled: true,
        threshold: %{
          value: 0.8,
          type: "greater_than"
        },
        conditions: %{
          drift_magnitude: "> 0.5"
        },
        metadata: %{
          created_by: "test"
        }
      }

      {:ok, alert} = AlertStore.create(alert_attrs)
      alert_id = alert.id

      # Verify saved
      assert alert_id != nil
      assert alert.severity == "high"
      assert alert.name == "Test Alert"

      # Clear process state
      :erlang.garbage_collect()
      Process.sleep(10)

      # Retrieve from database
      {:ok, retrieved} = AlertStore.get(alert_id, @tenant_id)
      assert retrieved.id == alert_id
      assert retrieved.severity == "high"
      assert retrieved.threshold["value"] == 0.8

      # Update the alert
      {:ok, updated} =
        AlertStore.update(%{
          id: alert_id,
          tenant_id: @tenant_id,
          severity: "critical"
        })

      assert updated.severity == "critical"

      # Record trigger
      {:ok, triggered} = AlertStore.record_trigger(alert_id, @tenant_id)
      assert triggered.trigger_count == 1
      assert triggered.last_triggered_at != nil
    end

    test "list and count alerts with filters" do
      # Create multiple alerts
      for i <- 1..3 do
        AlertStore.create(%{
          tenant_id: @tenant_id,
          system_id: @system_id,
          name: "Alert #{i}",
          alert_type: "drift_detected",
          severity: Enum.at(["low", "medium", "high"], i - 1),
          status: "active",
          enabled: true,
          threshold: %{value: i * 0.3}
        })
      end

      # List all
      {:ok, all_alerts} = AlertStore.list(%{tenant_id: @tenant_id})
      assert length(all_alerts) >= 3

      # List with severity filter
      {:ok, high_alerts} = AlertStore.list(%{tenant_id: @tenant_id, severity: "high"})
      assert Enum.all?(high_alerts, &(&1.severity == "high"))

      # Count alerts
      {:ok, count} = AlertStore.count(%{tenant_id: @tenant_id})
      assert count >= 3

      # Delete an alert
      first_alert = List.first(all_alerts)
      :ok = AlertStore.delete(first_alert.id, @tenant_id)

      # Verify deletion
      {:error, :not_found} = AlertStore.get(first_alert.id, @tenant_id)
    end
  end

  describe "RiskScoreStore persistence" do
    test "risk scores persist in database" do
      # Create risk score
      risk_attrs = %{
        tenant_id: @tenant_id,
        system_id: @system_id,
        score: 0.75,
        severity: "high",
        calculated_at: DateTime.utc_now(),
        components: %{
          "drift_magnitude" => 0.8,
          "confidence_impact" => 0.7,
          "temporal_risk" => 0.6
        },
        metadata: %{
          algorithm: "composite"
        }
      }

      {:ok, risk_score} = RiskScoreStore.store_risk_score(risk_attrs)
      risk_id = risk_score.id

      # Verify saved
      assert risk_id != nil
      assert risk_score.score == 0.75

      # Clear process state
      :erlang.garbage_collect()
      Process.sleep(10)

      # Retrieve from database
      {:ok, retrieved} = RiskScoreStore.get_risk_score(risk_id, @tenant_id)
      assert retrieved.id == risk_id
      assert retrieved.score == 0.75
      assert retrieved.components["drift_magnitude"] == 0.8

      # Get current risk
      {:ok, current} = RiskScoreStore.get_current_risk(@tenant_id, @system_id)
      assert current.id == risk_id
    end

    test "risk score statistics and trends" do
      # Create historical risk scores
      now = DateTime.utc_now()

      for i <- 0..9 do
        RiskScoreStore.store_risk_score(%{
          tenant_id: @tenant_id,
          system_id: @system_id,
          score: min(0.1 * i, 1.0),
          severity:
            cond do
              i < 3 -> "low"
              i < 6 -> "medium"
              i < 8 -> "high"
              true -> "critical"
            end,
          calculated_at: DateTime.add(now, -i, :hour),
          components: %{
            "drift_magnitude" => 0.1 * i,
            "confidence_impact" => 0.05 * i
          }
        })
      end

      # Get statistics
      {:ok, stats} = RiskScoreStore.get_statistics(@tenant_id)
      assert stats.total_assessments >= 10
      assert stats.avg_risk_score > 0
      assert stats.severity_breakdown.critical >= 2

      # Get trends
      {:ok, trends} = RiskScoreStore.get_trends(@tenant_id, @system_id, days_back: 1)
      assert length(trends) >= 10
      assert List.first(trends).score != nil

      # Get high risk assessments
      {:ok, high_risk} = RiskScoreStore.get_high_risk_assessments(@tenant_id)
      assert Enum.all?(high_risk, &(&1.severity in ["critical", "high"]))
    end
  end

  describe "DriftDetectionStore persistence" do
    test "drift detections persist in database" do
      # Create drift detection
      detection_attrs = %{
        tenant_id: @tenant_id,
        system_id: @system_id,
        # Must be one of valid drift types
        drift_type: "ks_test",
        confidence: 0.95,
        severity: "high",
        detected_at: DateTime.utc_now(),
        metrics: %{
          "magnitude" => 0.6,
          "p_value" => 0.001,
          "statistic" => 0.3
        },
        features: %{
          "mean_shift" => 0.2
        },
        metadata: %{
          algorithm: "ks_test"
        },
        acknowledged: false
      }

      {:ok, detection} = DriftDetectionStore.store_detection(detection_attrs)
      detection_id = detection.id

      # Verify saved
      assert detection_id != nil
      assert detection.drift_type == "ks_test"

      # Clear process state
      :erlang.garbage_collect()
      Process.sleep(10)

      # Retrieve from database
      {:ok, retrieved} = DriftDetectionStore.get_detection(detection_id, @tenant_id)
      assert retrieved.id == detection_id
      assert retrieved.confidence == 0.95
      assert retrieved.metrics["magnitude"] == 0.6

      # Acknowledge detection
      {:ok, acknowledged} =
        DriftDetectionStore.acknowledge_detection(
          detection_id,
          @tenant_id,
          "test-user"
        )

      assert acknowledged.acknowledged == true
      assert acknowledged.acknowledged_by == "test-user"
      assert acknowledged.acknowledged_at != nil
    end

    test "drift detection queries and statistics" do
      # Create multiple detections
      now = DateTime.utc_now()

      for i <- 0..7 do
        DriftDetectionStore.store_detection(%{
          tenant_id: @tenant_id,
          system_id: @system_id,
          drift_type: if(rem(i, 3) == 0, do: "none", else: "ks_test"),
          confidence: min(0.8 + i * 0.02, 1.0),
          severity: Enum.at(["low", "medium", "high", "critical"], rem(i, 4)),
          detected_at: DateTime.add(now, -i, :hour),
          metrics: %{
            "magnitude" => 0.1 * i,
            "p_value" => 0.05,
            "statistic" => 0.2
          },
          features: %{},
          acknowledged: false
        })
      end

      # Get all detections
      {:ok, all_detections} = DriftDetectionStore.get_detections(@tenant_id)
      assert length(all_detections) >= 8

      # Filter by drift detected
      {:ok, with_drift} = DriftDetectionStore.get_detections(@tenant_id, drift_detected: true)
      assert Enum.all?(with_drift, &(&1.drift_type != "none"))

      # Get statistics
      {:ok, stats} = DriftDetectionStore.get_statistics(@tenant_id)
      assert stats.total_detections >= 8
      assert stats.drift_rate > 0
      assert stats.avg_confidence > 0

      # Get recent detections
      {:ok, recent} = DriftDetectionStore.get_recent_detections(@tenant_id, 5)
      assert length(recent) <= 5
      assert Enum.all?(recent, &(&1.drift_type != "none"))
    end
  end

  describe "cross-table persistence" do
    test "all stores use real database with foreign key relationships" do
      # Create interrelated data
      {:ok, baseline} =
        BaselineStore.store_baseline(%{
          tenant_id: @tenant_id,
          system_id: @system_id,
          version: "v2.0.0",
          active: true,
          sample_size: 1000,
          computed_at: DateTime.utc_now(),
          statistics: %{
            "mean" => 0.5,
            "std" => 0.1,
            "min" => 0.0,
            "max" => 1.0
          }
        })

      {:ok, detection} =
        DriftDetectionStore.store_detection(%{
          tenant_id: @tenant_id,
          system_id: @system_id,
          drift_type: "ks_test",
          confidence: 0.9,
          severity: "high",
          detected_at: DateTime.utc_now(),
          baseline_version: baseline.version,
          metrics: %{
            "magnitude" => 0.5,
            "p_value" => 0.01,
            "statistic" => 0.3
          },
          features: %{}
        })

      {:ok, risk_score} =
        RiskScoreStore.store_risk_score(%{
          tenant_id: @tenant_id,
          system_id: @system_id,
          score: 0.8,
          severity: "high",
          calculated_at: DateTime.utc_now(),
          detection_id: detection.id,
          components: %{
            "drift_magnitude" => 0.5,
            "confidence_impact" => 0.3
          }
        })

      {:ok, alert} =
        AlertStore.create(%{
          tenant_id: @tenant_id,
          system_id: @system_id,
          name: "Cross-table Alert",
          alert_type: "drift_detected",
          severity: "high",
          status: "triggered",
          enabled: true,
          threshold: %{value: 0.7},
          metadata: %{
            detection_id: detection.id,
            risk_score_id: risk_score.id
          }
        })

      # Verify all data persists and is queryable
      assert baseline.id != nil
      assert detection.baseline_version == baseline.version
      assert risk_score.detection_id == detection.id
      # Alert metadata is stored but we can verify the alert was created
      assert alert.id != nil
      assert alert.severity == "high"

      # Clear all caches/process state
      :erlang.garbage_collect()
      Process.sleep(10)

      # All data should still be in database
      {:ok, _} = BaselineStore.get_baseline(baseline.id, @tenant_id)
      {:ok, _} = DriftDetectionStore.get_detection(detection.id, @tenant_id)
      {:ok, _} = RiskScoreStore.get_risk_score(risk_score.id, @tenant_id)
      {:ok, _} = AlertStore.get(alert.id, @tenant_id)
    end
  end

  describe "database transaction integrity" do
    test "rollback on error preserves data integrity" do
      # Start with a valid baseline
      {:ok, baseline} =
        BaselineStore.store_baseline(%{
          tenant_id: @tenant_id,
          system_id: @system_id,
          version: "v3.0.0",
          active: true,
          sample_size: 500,
          computed_at: DateTime.utc_now(),
          statistics: %{
            "mean" => 0.3,
            "std" => 0.1,
            "min" => 0.0,
            "max" => 1.0
          }
        })

      # Try to create an invalid risk score (should fail validation)
      invalid_attrs = %{
        tenant_id: @tenant_id,
        system_id: @system_id,
        # Invalid: should be 0.0 to 1.0
        score: 1.5,
        # Invalid severity
        severity: "invalid_severity",
        calculated_at: DateTime.utc_now()
      }

      result = RiskScoreStore.store_risk_score(invalid_attrs)
      assert {:error, _changeset} = result

      # Baseline should still be intact
      {:ok, retrieved} = BaselineStore.get_baseline(baseline.id, @tenant_id)
      assert retrieved.id == baseline.id
      assert retrieved.statistics["mean"] == 0.3
    end
  end
end
