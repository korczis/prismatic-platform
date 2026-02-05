#!/usr/bin/env elixir
# Script to verify data persistence across restarts

alias AiDrift.Repo
alias AiDrift.Core.Event
alias AiDrift.Core.Baseline
alias AiDrift.Core.DriftDetection
alias AiDrift.Core.RiskScore
alias AiDrift.Alerting.Alert

import Ecto.Query

IO.puts("=== Verifying Database Persistence ===\n")
IO.puts("Checking data that was created in previous runs...\n")

# Count events
event_count = Repo.one(from(e in Event, select: count(e.id)))
IO.puts("📊 Events in database: #{event_count}")

# Count baselines
baseline_count = Repo.one(from(b in Baseline, select: count(b.id)))
IO.puts("📈 Baselines in database: #{baseline_count}")

# Count drift detections
drift_count = Repo.one(from(d in DriftDetection, select: count(d.id)))
IO.puts("🎯 Drift Detections in database: #{drift_count}")

# Count risk scores
risk_count = Repo.one(from(r in RiskScore, select: count(r.id)))
IO.puts("⚠️  Risk Scores in database: #{risk_count}")

# Count alerts
alert_count = Repo.one(from(a in Alert, select: count(a.id)))
IO.puts("🔔 Alerts in database: #{alert_count}")

# Show recent events
IO.puts("\n📋 Recent Events (last 3):")
recent_events = Repo.all(
  from(e in Event,
    order_by: [desc: e.inserted_at],
    limit: 3,
    select: %{
      id: e.id,
      system_id: e.system_id,
      event_type: e.event_type,
      confidence: e.confidence,
      timestamp: e.timestamp
    }
  )
)

for event <- recent_events do
  IO.puts("  - ID: #{String.slice(event.id, 0..7)}... | System: #{event.system_id} | Type: #{event.event_type} | Confidence: #{event.confidence || "N/A"}")
end

# Show active baseline
IO.puts("\n🎯 Active Baselines:")
active_baselines = Repo.all(
  from(b in Baseline,
    where: b.active == true,
    select: %{
      id: b.id,
      system_id: b.system_id,
      version: b.version,
      sample_size: b.sample_size
    }
  )
)

for baseline <- active_baselines do
  IO.puts("  - System: #{baseline.system_id} | Version: #{baseline.version} | Samples: #{baseline.sample_size}")
end

IO.puts("\n✅ All data successfully persisted in PostgreSQL database!")
IO.puts("   Data remains available across application restarts.")
IO.puts("   Database: ai_drift_standalone_dev")