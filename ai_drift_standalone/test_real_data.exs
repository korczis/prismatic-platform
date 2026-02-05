#!/usr/bin/env elixir

# Test script to verify real database queries are working
# Run with: mix run test_real_data.exs

alias AiDrift.Repo
alias AiDrift.Core.{EventSchema, DriftDetection, RiskScore}
alias AiDrift.Alerting.Alert

IO.puts("\n=== Testing Real Database Queries ===\n")

tenant_id = "test_tenant"
system_id = "test_system"
now = DateTime.utc_now()

# 1. Create test event
IO.puts("1. Creating test event...")
event = %EventSchema{
  event_type: :inference,
  system_id: system_id,
  tenant_id: tenant_id,
  timestamp: now,
  payload: %{
    "input" => [1.0, 2.0, 3.0],
    "output" => 0.85,
    "model_version" => "v1.0"
  },
  confidence: 0.95,
  metadata: %{"source" => "test"}
}

case Repo.insert(EventSchema.changeset(%EventSchema{}, Map.from_struct(event))) do
  {:ok, inserted_event} ->
    IO.puts("  ✅ Event created: #{inserted_event.id}")
  {:error, changeset} ->
    IO.puts("  ❌ Failed to create event: #{inspect(changeset.errors)}")
end

# 2. Create test drift detection
IO.puts("\n2. Creating test drift detection...")
drift = %DriftDetection{
  system_id: system_id,
  tenant_id: tenant_id,
  drift_type: "ks_test",
  confidence: 0.78,
  severity: "high",
  detected_at: now,
  metrics: %{
    "ks_statistic" => 0.45,
    "p_value" => 0.001,
    "threshold" => 0.05
  },
  metadata: %{"test" => true}
}

case Repo.insert(DriftDetection.changeset(%DriftDetection{}, Map.from_struct(drift))) do
  {:ok, inserted_drift} ->
    IO.puts("  ✅ Drift detection created: #{inserted_drift.id}")

    # 3. Create associated risk score
    IO.puts("\n3. Creating test risk score...")
    risk = %RiskScore{
      system_id: system_id,
      tenant_id: tenant_id,
      detection_id: inserted_drift.id,
      score: 0.72,
      severity: "high",
      components: %{
        "drift_magnitude" => 0.78,
        "confidence_impact" => 0.65,
        "business_impact" => 0.80
      },
      calculated_at: now,
      recommendations: ["Review model parameters", "Check data quality"],
      metadata: %{"test" => true}
    }

    case Repo.insert(RiskScore.changeset(%RiskScore{}, Map.from_struct(risk))) do
      {:ok, inserted_risk} ->
        IO.puts("  ✅ Risk score created: #{inserted_risk.id}")

        # 4. Create test alert
        IO.puts("\n4. Creating test alert...")
        alert = %Alert{
          detection_id: inserted_drift.id,
          risk_score_id: inserted_risk.id,
          system_id: system_id,
          tenant_id: tenant_id,
          alert_type: "drift_detected",
          severity: "high",
          title: "High drift detected in #{system_id}",
          message: "Significant drift detected with confidence #{drift.confidence}",
          status: "open",
          metadata: %{"test" => true}
        }

        case Repo.insert(Alert.changeset(%Alert{}, Map.from_struct(alert))) do
          {:ok, inserted_alert} ->
            IO.puts("  ✅ Alert created: #{inserted_alert.id}")
          {:error, changeset} ->
            IO.puts("  ❌ Failed to create alert: #{inspect(changeset.errors)}")
        end

      {:error, changeset} ->
        IO.puts("  ❌ Failed to create risk score: #{inspect(changeset.errors)}")
    end

  {:error, changeset} ->
    IO.puts("  ❌ Failed to create drift detection: #{inspect(changeset.errors)}")
end

# 5. Test queries
IO.puts("\n5. Testing dashboard queries...")

# Count events
event_count = Repo.aggregate(EventSchema, :count, :id)
IO.puts("  📊 Total events: #{event_count}")

# Count drift detections
drift_count = Repo.aggregate(DriftDetection, :count, :id)
IO.puts("  📊 Total drift detections: #{drift_count}")

# Count alerts
alert_count = Repo.aggregate(Alert, :count, :id)
IO.puts("  📊 Total alerts: #{alert_count}")

# Get recent drifts
import Ecto.Query
recent_drifts =
  from(d in DriftDetection,
    where: d.tenant_id == ^tenant_id,
    order_by: [desc: d.detected_at],
    limit: 5,
    select: %{
      id: d.id,
      system_id: d.system_id,
      drift_type: d.drift_type,
      confidence: d.confidence,
      severity: d.severity
    }
  )
  |> Repo.all()

IO.puts("\n  📋 Recent drifts:")
Enum.each(recent_drifts, fn drift ->
  IO.puts("     - #{drift.system_id}: #{drift.drift_type} (#{drift.confidence})")
end)

IO.puts("\n✅ Test complete! Dashboard should now show real data.\n")
IO.puts("Visit http://localhost:4000/dashboard to see the results.")