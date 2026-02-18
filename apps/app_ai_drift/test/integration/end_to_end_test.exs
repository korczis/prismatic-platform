defmodule AppAiDrift.Integration.EndToEndTest do
  use AppAiDrift.DataCase, async: false

  import Plug.Conn
  import Plug.Test
  import ExUnit.CaptureLog
  import Mox

  alias AppAiDrift.{
    Core.EventIngestion,
    Detection.DriftDetector,
    Alerting.AlertManager,
    Storage.EventStore,
    Storage.DriftDetectionStore,
    Integrations.WebhookNotifier,
    Dashboard.DashboardState,
    Monitoring.AuditLogger
  }

  setup :verify_on_exit!

  describe "End-to-End Integration" do
    setup do
      # Start all required processes
      start_supervised!(EventStore)
      start_supervised!(DriftDetectionStore)
      start_supervised!(DashboardState)
      start_supervised!(AuditLogger)
      start_supervised!(AlertManager)

      # Mock webhook for testing
      AppAiDrift.MockWebhookClient
      |> stub(:post, fn _url, _body, _headers ->
        {:ok, %{status_code: 200, body: ~s({"success": true})}}
      end)

      :ok
    end

    test "complete event flow from ingestion to alert" do
      # Step 1: Prepare baseline data
      baseline_events = generate_baseline_events(100)

      Enum.each(baseline_events, fn event ->
        assert {:ok, _} = EventIngestion.ingest(event)
      end)

      # Let system process baseline
      Process.sleep(100)

      # Step 2: Ingest drifted event
      drifted_event = %{
        "id" => "drift-#{System.unique_integer()}",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
        "model_name" => "test_model",
        "features" => %{
          # Extreme value
          "temperature" => 999.0,
          # Negative outlier
          "pressure" => -50.0,
          # Above normal range
          "humidity" => 200.0
        },
        "prediction" => 1.0,
        "confidence" => 0.1,
        "metadata" => %{
          "source" => "integration_test",
          "environment" => "test"
        }
      }

      # Capture logs to verify audit trail
      logs =
        capture_log(fn ->
          # Step 3: Ingest the drifted event
          assert {:ok, event} = EventIngestion.ingest(drifted_event)

          # Step 4: Verify event was stored
          assert {:ok, stored_event} = EventStore.get_event(event.id)
          assert stored_event.model_name == "test_model"

          # Step 5: Trigger drift detection
          assert {:ok, detection_result} = DriftDetector.detect(event)
          assert detection_result.drift_detected == true
          assert detection_result.severity in [:high, :critical]

          # Step 6: Verify drift detection was stored
          detections = DriftDetectionStore.get_recent_detections(event.model_name, 1)
          assert length(detections) > 0
          [latest_detection | _] = detections
          assert latest_detection.drift_detected == true

          # Step 7: Verify alert was triggered
          # Give alert manager time to process
          Process.sleep(50)

          alerts = AlertManager.get_active_alerts(event.model_name)
          assert length(alerts) > 0
          [latest_alert | _] = alerts
          assert latest_alert.severity in [:high, :critical]
          assert latest_alert.model_name == "test_model"

          # Step 8: Verify dashboard was updated
          state = DashboardState.get_state()
          assert state.total_events > 100
          assert state.models_monitored > 0
          assert state.active_alerts > 0

          # Step 9: Verify webhook was called (through mock)
          expect(AppAiDrift.MockWebhookClient, :post, fn url, body, _headers ->
            assert url =~ "webhook"
            assert body["event_type"] == "drift_detected"
            assert body["model_name"] == "test_model"
            {:ok, %{status_code: 200}}
          end)

          # Trigger webhook notification
          WebhookNotifier.notify_drift(detection_result)
        end)

      # Step 10: Verify audit logs were created
      assert logs =~ "Event ingested"
      assert logs =~ "Drift detected"
      assert logs =~ "Alert created"

      # Verify audit entries in database
      audit_entries = AuditLogger.get_recent_entries(10)
      assert length(audit_entries) > 0

      assert Enum.any?(audit_entries, fn entry ->
               entry.action == "event_ingestion" and entry.entity_id == drifted_event["id"]
             end)

      assert Enum.any?(audit_entries, fn entry ->
               entry.action == "drift_detection" and entry.details["drift_detected"] == true
             end)
    end

    test "data persistence across restarts" do
      # Create test data
      events = generate_baseline_events(50)

      event_ids =
        Enum.map(events, fn e ->
          {:ok, event} = EventIngestion.ingest(e)
          event.id
        end)

      # Store current state
      initial_state = %{
        event_count: EventStore.count_events("test_model"),
        detection_count: length(DriftDetectionStore.get_recent_detections("test_model", 100)),
        dashboard_state: DashboardState.get_state()
      }

      # Simulate application restart
      stop_supervised!(EventStore)
      stop_supervised!(DriftDetectionStore)
      stop_supervised!(DashboardState)

      Process.sleep(100)

      # Restart services
      start_supervised!(EventStore)
      start_supervised!(DriftDetectionStore)
      start_supervised!(DashboardState)

      Process.sleep(100)

      # Verify data persisted
      assert EventStore.count_events("test_model") == initial_state.event_count

      # Verify individual events
      Enum.each(event_ids, fn id ->
        assert {:ok, _event} = EventStore.get_event(id)
      end)

      # Verify detection history persisted
      detections = DriftDetectionStore.get_recent_detections("test_model", 100)
      assert length(detections) == initial_state.detection_count

      # Dashboard state should rebuild from persisted data
      rebuilt_state = DashboardState.get_state()
      assert rebuilt_state.total_events >= initial_state.dashboard_state.total_events
    end

    test "real-time dashboard updates" do
      # Monitor dashboard state changes
      DashboardState.subscribe()

      # Ingest events and verify real-time updates
      events = generate_baseline_events(10)

      Enum.each(events, fn event ->
        {:ok, _} = EventIngestion.ingest(event)

        # Should receive dashboard update
        assert_receive {:dashboard_update, state}, 1000
        assert state.total_events > 0
        assert state.events_per_minute >= 0
      end)
    end

    test "multi-model monitoring" do
      models = ["model_a", "model_b", "model_c"]

      # Ingest events for multiple models
      Enum.each(models, fn model_name ->
        events = generate_baseline_events(20, model_name)

        Enum.each(events, fn event ->
          {:ok, _} = EventIngestion.ingest(event)
        end)
      end)

      # Verify each model is tracked independently
      Enum.each(models, fn model_name ->
        assert EventStore.count_events(model_name) == 20

        # Each model should have its own drift detection
        {:ok, drift_event} =
          EventIngestion.ingest(%{
            "id" => "drift-#{model_name}-#{System.unique_integer()}",
            "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601(),
            "model_name" => model_name,
            "features" => %{"anomaly" => 999.999},
            "prediction" => 0.0,
            "confidence" => 0.01
          })

        {:ok, detection} = AppAiDrift.Detection.DriftDetector.detect(drift_event)
        assert detection.model_name == model_name
        assert detection.drift_detected == true
      end)

      # Verify dashboard shows all models
      state = DashboardState.get_state()
      assert state.models_monitored == 3
      assert state.total_events >= 60
    end
  end

  # Helper functions
  defp generate_baseline_events(count, model_name \\ "test_model") do
    Enum.map(1..count, fn i ->
      %{
        "id" => "baseline-#{model_name}-#{i}",
        "timestamp" => DateTime.utc_now() |> DateTime.add(-i, :second) |> DateTime.to_iso8601(),
        "model_name" => model_name,
        "features" => %{
          "temperature" => 20.0 + :rand.normal() * 2,
          "pressure" => 1013.0 + :rand.normal() * 10,
          "humidity" => 50.0 + :rand.normal() * 5
        },
        "prediction" => :rand.uniform(),
        "confidence" => 0.8 + :rand.uniform() * 0.2,
        "metadata" => %{
          "source" => "baseline_generator",
          "batch" => "integration_test"
        }
      }
    end)
  end
end
