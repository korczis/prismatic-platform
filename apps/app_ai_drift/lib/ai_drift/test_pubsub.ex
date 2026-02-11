defmodule AppAiDrift.TestPubSub do
  @moduledoc """
  Test module to demonstrate real-time PubSub updates.
  Run these functions to trigger events that will update dashboards in real-time.
  """

  # These aliases are commented out as we're simulating broadcasts directly
  # In production, you would use these modules
  # alias AppAiDrift.Detection.DriftDetector
  # alias AppAiDrift.Alerting.AlertManager
  # alias AppAiDrift.Risk.RiskScorer

  @doc """
  Simulates a drift detection event and broadcasts it.
  This will trigger real-time updates in the dashboard.

  ## Example:
      iex> AppAiDrift.TestPubSub.trigger_drift_event()
  """
  def trigger_drift_event(tenant_id \\ "default") do
    # Create a sample drift event
    drift_event = %{
      drift_detected: true,
      drift_type: :ensemble,
      confidence: 0.87,
      metrics: %{
        ks_test: %{score: 0.82, drift: true},
        psi: %{score: 0.65, drift: true},
        js_divergence: %{score: 0.71, drift: true}
      },
      timestamp: DateTime.utc_now(),
      system_id: "model_v#{:rand.uniform(3)}"
    }

    # Broadcast directly (simulating what DriftDetector would do)
    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "drift:#{tenant_id}",
      {:drift_detected, drift_event}
    )

    # Also broadcast metrics update
    metrics = %{
      kl_divergence: drift_event.metrics.ks_test.score,
      psi: drift_event.metrics.psi.score,
      wasserstein: drift_event.metrics.js_divergence.score
    }

    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "drift:metrics:#{tenant_id}",
      {:drift_metrics_updated, metrics}
    )

    IO.puts("✅ Drift event broadcast to drift:#{tenant_id}")
    {:ok, drift_event}
  end

  @doc """
  Simulates an alert being triggered.
  This will update the alert dashboard in real-time.

  ## Example:
      iex> AppAiDrift.TestPubSub.trigger_alert()
  """
  def trigger_alert(tenant_id \\ "default") do
    alert_data = %{
      alert_id: "alert_#{:rand.uniform(1000)}",
      alert_type: "drift_detected",
      severity: Enum.random([:low, :medium, :high, :critical]),
      system_id: "model_v#{:rand.uniform(3)}",
      tenant_id: tenant_id,
      message: "Model drift detected - confidence dropped by #{:rand.uniform(30)}%",
      timestamp: DateTime.utc_now()
    }

    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "alerts:#{tenant_id}",
      {:alert_triggered, alert_data}
    )

    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "drift:#{tenant_id}",
      {:alert_triggered, alert_data}
    )

    IO.puts("✅ Alert broadcast to alerts:#{tenant_id}")
    {:ok, alert_data}
  end

  @doc """
  Simulates a risk score update.
  This will update risk displays in real-time.

  ## Example:
      iex> AppAiDrift.TestPubSub.trigger_risk_update()
  """
  def trigger_risk_update(tenant_id \\ "default") do
    risk_data = %{
      score: :rand.uniform(),
      severity: Enum.random([:negligible, :low, :medium, :high, :critical]),
      components: %{
        drift_magnitude: :rand.uniform(),
        confidence_impact: :rand.uniform(),
        temporal_risk: :rand.uniform(),
        business_impact: :rand.uniform(),
        data_quality: :rand.uniform()
      },
      recommendations: [
        "Monitor closely for further drift",
        "Review recent model changes",
        "Consider baseline update"
      ],
      timestamp: DateTime.utc_now(),
      system_id: "model_v#{:rand.uniform(3)}"
    }

    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "risk:#{tenant_id}",
      {:risk_updated, risk_data}
    )

    if risk_data.severity in [:critical, :high] do
      Phoenix.PubSub.broadcast(
        AppAiDrift.PubSub,
        "drift:#{tenant_id}",
        {:risk_updated, risk_data}
      )
    end

    IO.puts("✅ Risk update broadcast to risk:#{tenant_id}")
    {:ok, risk_data}
  end

  @doc """
  Simulates metrics update.
  This will update metrics displays in real-time.

  ## Example:
      iex> AppAiDrift.TestPubSub.trigger_metrics_update()
  """
  def trigger_metrics_update(tenant_id \\ "default") do
    metrics = %{
      active_systems: :rand.uniform(10),
      drift_events_24h: :rand.uniform(100),
      avg_risk_score: :rand.uniform(),
      critical_alerts: :rand.uniform(5)
    }

    Phoenix.PubSub.broadcast(
      AppAiDrift.PubSub,
      "drift:#{tenant_id}",
      {:metrics_updated, metrics}
    )

    IO.puts("✅ Metrics broadcast to drift:#{tenant_id}")
    {:ok, metrics}
  end

  @doc """
  Triggers a series of events to demonstrate real-time updates.
  Watch the dashboard update in real-time as events are triggered!

  ## Example:
      iex> AppAiDrift.TestPubSub.demo_real_time()
  """
  def demo_real_time(tenant_id \\ "default") do
    IO.puts("\n🚀 Starting real-time demo for tenant: #{tenant_id}")
    IO.puts("Open the dashboard at http://localhost:4002/ai-drift to see updates!\n")

    # Trigger events with delays to see them appear one by one
    IO.puts("1. Triggering drift detection...")
    trigger_drift_event(tenant_id)

    receive do
    after
      2000 -> :ok
    end

    IO.puts("\n2. Updating risk scores...")
    trigger_risk_update(tenant_id)

    receive do
    after
      2000 -> :ok
    end

    IO.puts("\n3. Triggering alert...")
    trigger_alert(tenant_id)

    receive do
    after
      2000 -> :ok
    end

    IO.puts("\n4. Updating metrics...")
    trigger_metrics_update(tenant_id)

    IO.puts("\n✨ Demo complete! Check your dashboard for real-time updates.")
    :ok
  end

  @doc """
  Starts a continuous stream of events for stress testing.
  Events are triggered every second.

  ## Example:
      iex> AppAiDrift.TestPubSub.stress_test()

  Stop with Ctrl+C
  """
  def stress_test(tenant_id \\ "default") do
    IO.puts("🔥 Starting stress test - events every second...")
    IO.puts("Press Ctrl+C to stop\n")

    Stream.iterate(1, &(&1 + 1))
    |> Stream.each(fn i ->
      case rem(i, 4) do
        0 -> trigger_drift_event(tenant_id)
        1 -> trigger_risk_update(tenant_id)
        2 -> trigger_alert(tenant_id)
        3 -> trigger_metrics_update(tenant_id)
      end

      IO.write("\rEvents sent: #{i}")

      receive do
      after
        1000 -> :ok
      end
    end)
    |> Stream.run()
  end
end
