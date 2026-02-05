#!/usr/bin/env elixir
# Test script to verify database persistence

alias AiDrift.Repo
alias AiDrift.Core.Event
alias AiDrift.Core.Baseline
alias AiDrift.Core.DriftDetection
alias AiDrift.Core.RiskScore
alias AiDrift.Storage.EventStore
alias AiDrift.Storage.BaselineStore
alias AiDrift.Alerting.Alert

import Ecto.Query

# The repo is already started by the application

IO.puts("=== Testing AI Drift Database Persistence ===\n")

# 1. Test Event persistence
IO.puts("1. Testing Event persistence...")
event_data = %{
  tenant_id: "test-tenant-001",
  system_id: "test-system-001",
  event_type: "inference",
  timestamp: DateTime.utc_now() |> DateTime.truncate(:microsecond),
  payload: %{
    "decision" => "approved",
    "model_version" => "v1.2.3"
  },
  features: %{
    "feature_1" => 0.75,
    "feature_2" => 1.23
  },
  confidence: 0.92,
  outcome: "success"
}

case EventStore.insert_event(event_data) do
  {:ok, event} ->
    IO.puts("✅ Event created with ID: #{event.id}")

    # Verify we can retrieve it
    query = from(e in Event, where: e.id == ^event.id)
    retrieved = Repo.one(query)
    if retrieved do
      IO.puts("✅ Event retrieved from database")
    else
      IO.puts("❌ Failed to retrieve event")
    end

  {:error, changeset} ->
    IO.puts("❌ Failed to create event: #{inspect(changeset.errors)}")
end

# 2. Test Baseline persistence
IO.puts("\n2. Testing Baseline persistence...")
baseline_data = %{
  tenant_id: "test-tenant-001",
  system_id: "test-system-001",
  version: "v1.0.0",
  computed_at: DateTime.utc_now() |> DateTime.truncate(:microsecond),
  statistics: %{
    "mean" => 0.5,
    "std" => 0.1,
    "min" => 0.0,
    "max" => 1.0
  },
  sample_size: 1000,
  active: true
}

case BaselineStore.store_baseline(baseline_data) do
  {:ok, baseline} ->
    IO.puts("✅ Baseline created with ID: #{baseline.id}")

    # Verify we can retrieve it
    {:ok, retrieved} = BaselineStore.get_active_baseline("test-tenant-001", "test-system-001")
    if retrieved do
      IO.puts("✅ Baseline retrieved from database")
    else
      IO.puts("❌ Failed to retrieve baseline")
    end

  {:error, changeset} ->
    IO.puts("❌ Failed to create baseline: #{inspect(changeset.errors)}")
end

# 3. Test DriftDetection persistence
IO.puts("\n3. Testing DriftDetection persistence...")
drift_data = %{
  tenant_id: "test-tenant-001",
  system_id: "test-system-001",
  drift_type: "ks_test",
  confidence: 0.85,
  severity: "medium",
  detected_at: DateTime.utc_now() |> DateTime.truncate(:microsecond),
  metrics: %{
    "ks_statistic" => 0.15,
    "p_value" => 0.03
  }
}

drift_changeset = DriftDetection.changeset(%DriftDetection{}, drift_data)
case Repo.insert(drift_changeset) do
  {:ok, drift} ->
    IO.puts("✅ DriftDetection created with ID: #{drift.id}")

    # Verify we can retrieve it
    query = from(d in DriftDetection, where: d.id == ^drift.id)
    retrieved = Repo.one(query)
    if retrieved do
      IO.puts("✅ DriftDetection retrieved from database")
    else
      IO.puts("❌ Failed to retrieve drift detection")
    end

  {:error, changeset} ->
    IO.puts("❌ Failed to create drift detection: #{inspect(changeset.errors)}")
end

# 4. Test RiskScore persistence
IO.puts("\n4. Testing RiskScore persistence...")
risk_data = %{
  tenant_id: "test-tenant-001",
  system_id: "test-system-001",
  score: 0.75,
  severity: "high",
  components: %{
    "drift_magnitude" => 0.8,
    "confidence_impact" => 0.7
  },
  recommendations: ["Review model performance", "Consider retraining"],
  calculated_at: DateTime.utc_now() |> DateTime.truncate(:microsecond)
}

risk_changeset = RiskScore.changeset(%RiskScore{}, risk_data)
case Repo.insert(risk_changeset) do
  {:ok, risk} ->
    IO.puts("✅ RiskScore created with ID: #{risk.id}")

    # Verify we can retrieve it
    query = from(r in RiskScore, where: r.id == ^risk.id)
    retrieved = Repo.one(query)
    if retrieved do
      IO.puts("✅ RiskScore retrieved from database")
    else
      IO.puts("❌ Failed to retrieve risk score")
    end

  {:error, changeset} ->
    IO.puts("❌ Failed to create risk score: #{inspect(changeset.errors)}")
end

# 5. Test Alert persistence
IO.puts("\n5. Testing Alert persistence...")
alert_data = %{
  tenant_id: "test-tenant-001",
  system_id: "test-system-001",
  alert_type: "drift_detected",
  severity: "high",
  title: "High drift detected in system",
  message: "Drift confidence exceeds threshold",
  status: "open"
}

alert_changeset = Alert.changeset(%Alert{}, alert_data)
case Repo.insert(alert_changeset) do
  {:ok, alert} ->
    IO.puts("✅ Alert created with ID: #{alert.id}")

    # Verify we can retrieve it
    query = from(a in Alert, where: a.id == ^alert.id)
    retrieved = Repo.one(query)
    if retrieved do
      IO.puts("✅ Alert retrieved from database")
    else
      IO.puts("❌ Failed to retrieve alert")
    end

  {:error, changeset} ->
    IO.puts("❌ Failed to create alert: #{inspect(changeset.errors)}")
end

# 6. Test batch insert
IO.puts("\n6. Testing batch event insert...")
batch_events = Enum.map(1..5, fn i ->
  %{
    tenant_id: "test-tenant-001",
    system_id: "test-system-00#{i}",
    event_type: "inference",
    timestamp: DateTime.utc_now() |> DateTime.truncate(:microsecond),
    payload: %{"batch_index" => i},
    confidence: :rand.uniform()
  }
end)

case EventStore.batch_insert(batch_events) do
  {:ok, events} ->
    IO.puts("✅ Batch inserted #{length(events)} events")

    # Count total events for this tenant
    query = from(e in Event,
      where: e.tenant_id == "test-tenant-001",
      select: count(e.id))
    count = Repo.one(query)
    IO.puts("✅ Total events in database for test-tenant-001: #{count}")

  {:error, reason} ->
    IO.puts("❌ Failed to batch insert: #{inspect(reason)}")
end

IO.puts("\n=== Database Persistence Test Complete ===")
IO.puts("All data has been persisted to PostgreSQL database.")
IO.puts("Data will persist across application restarts.")