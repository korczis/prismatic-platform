defmodule AppAiDrift.PubSubIntegrationTest do
  @moduledoc """
  Integration tests for real-time PubSub updates.
  """
  use ExUnit.Case
  alias Phoenix.PubSub

  setup do
    tenant_id = "test_tenant_#{:rand.uniform(1000)}"
    {:ok, tenant_id: tenant_id}
  end

  describe "PubSub broadcasting" do
    test "drift detection broadcasts to correct channels", %{tenant_id: tenant_id} do
      # Subscribe to drift channel
      PubSub.subscribe(AppAiDrift.PubSub, "drift:#{tenant_id}")

      # Simulate drift detection broadcast
      drift_event = %{
        drift_detected: true,
        drift_type: :ks_test,
        confidence: 0.85,
        system_id: "test_system"
      }

      PubSub.broadcast(
        AppAiDrift.PubSub,
        "drift:#{tenant_id}",
        {:drift_detected, drift_event}
      )

      # Assert we receive the message
      assert_receive {:drift_detected, received_event}, 1000
      assert received_event.drift_detected == true
      assert received_event.system_id == "test_system"
    end

    test "alert broadcasts to correct channels", %{tenant_id: tenant_id} do
      # Subscribe to alert channel
      PubSub.subscribe(AppAiDrift.PubSub, "alerts:#{tenant_id}")

      # Simulate alert broadcast
      alert_data = %{
        alert_id: "test_alert",
        severity: :high,
        message: "Test alert message"
      }

      PubSub.broadcast(
        AppAiDrift.PubSub,
        "alerts:#{tenant_id}",
        {:alert_triggered, alert_data}
      )

      # Assert we receive the message
      assert_receive {:alert_triggered, received_alert}, 1000
      assert received_alert.alert_id == "test_alert"
      assert received_alert.severity == :high
    end

    test "risk updates broadcast to correct channels", %{tenant_id: tenant_id} do
      # Subscribe to risk channel
      PubSub.subscribe(AppAiDrift.PubSub, "risk:#{tenant_id}")

      # Simulate risk update broadcast
      risk_data = %{
        score: 0.75,
        severity: :high,
        system_id: "test_system"
      }

      PubSub.broadcast(
        AppAiDrift.PubSub,
        "risk:#{tenant_id}",
        {:risk_updated, risk_data}
      )

      # Assert we receive the message
      assert_receive {:risk_updated, received_risk}, 1000
      assert received_risk.score == 0.75
      assert received_risk.severity == :high
    end

    test "metrics updates broadcast to correct channels", %{tenant_id: tenant_id} do
      # Subscribe to drift metrics channel
      PubSub.subscribe(AppAiDrift.PubSub, "drift:metrics:#{tenant_id}")

      # Simulate metrics update broadcast
      metrics = %{
        kl_divergence: 0.45,
        psi: 0.32,
        wasserstein: 0.28
      }

      PubSub.broadcast(
        AppAiDrift.PubSub,
        "drift:metrics:#{tenant_id}",
        {:drift_metrics_updated, metrics}
      )

      # Assert we receive the message
      assert_receive {:drift_metrics_updated, received_metrics}, 1000
      assert received_metrics.kl_divergence == 0.45
      assert received_metrics.psi == 0.32
    end

    test "multiple subscribers receive broadcasts", %{tenant_id: tenant_id} do
      # Multiple subscribers to same channel
      PubSub.subscribe(AppAiDrift.PubSub, "drift:#{tenant_id}")

      # Start another process that also subscribes
      task =
        Task.async(fn ->
          PubSub.subscribe(AppAiDrift.PubSub, "drift:#{tenant_id}")
          assert_receive {:test_message, _}, 1000
        end)

      # Broadcast a message
      PubSub.broadcast(
        AppAiDrift.PubSub,
        "drift:#{tenant_id}",
        {:test_message, "hello"}
      )

      # Both should receive it
      assert_receive {:test_message, "hello"}, 1000
      Task.await(task)
    end

    test "cross-channel broadcasts work correctly", %{tenant_id: tenant_id} do
      # Subscribe to both drift and alert channels
      PubSub.subscribe(AppAiDrift.PubSub, "drift:#{tenant_id}")
      PubSub.subscribe(AppAiDrift.PubSub, "alerts:#{tenant_id}")

      # Simulate a critical alert that broadcasts to both
      alert_data = %{
        alert_id: "critical_alert",
        severity: :critical,
        message: "Critical drift detected"
      }

      # Broadcast to both channels (as AlertManager would do)
      PubSub.broadcast(AppAiDrift.PubSub, "alerts:#{tenant_id}", {:alert_triggered, alert_data})
      PubSub.broadcast(AppAiDrift.PubSub, "drift:#{tenant_id}", {:alert_triggered, alert_data})

      # Should receive on both channels
      assert_receive {:alert_triggered, received1}, 1000
      assert_receive {:alert_triggered, received2}, 1000
      assert received1.alert_id == "critical_alert"
      assert received2.alert_id == "critical_alert"
    end
  end

  describe "TestPubSub module" do
    test "trigger_drift_event broadcasts correctly", %{tenant_id: tenant_id} do
      PubSub.subscribe(AppAiDrift.PubSub, "drift:#{tenant_id}")

      {:ok, _event} = AppAiDrift.TestPubSub.trigger_drift_event(tenant_id)

      assert_receive {:drift_detected, event}, 1000
      assert event.drift_detected == true
      assert event.drift_type == :ensemble
    end

    test "trigger_alert broadcasts correctly", %{tenant_id: tenant_id} do
      PubSub.subscribe(AppAiDrift.PubSub, "alerts:#{tenant_id}")

      {:ok, _alert} = AppAiDrift.TestPubSub.trigger_alert(tenant_id)

      assert_receive {:alert_triggered, alert}, 1000
      assert alert.alert_type == "drift_detected"
      assert alert.severity in [:low, :medium, :high, :critical]
    end

    test "trigger_risk_update broadcasts correctly", %{tenant_id: tenant_id} do
      PubSub.subscribe(AppAiDrift.PubSub, "risk:#{tenant_id}")

      {:ok, _risk} = AppAiDrift.TestPubSub.trigger_risk_update(tenant_id)

      assert_receive {:risk_updated, risk}, 1000
      assert is_float(risk.score)
      assert risk.severity in [:negligible, :low, :medium, :high, :critical]
    end

    test "trigger_metrics_update broadcasts correctly", %{tenant_id: tenant_id} do
      PubSub.subscribe(AppAiDrift.PubSub, "drift:#{tenant_id}")

      {:ok, _metrics} = AppAiDrift.TestPubSub.trigger_metrics_update(tenant_id)

      assert_receive {:metrics_updated, metrics}, 1000
      assert is_integer(metrics.active_systems)
      assert is_integer(metrics.drift_events_24h)
    end
  end
end
