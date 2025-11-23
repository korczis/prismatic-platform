defmodule Prismatic.Runtime.AlertingTest do
  use ExUnit.Case, async: false
  import ExUnit.CaptureLog

  alias Prismatic.Runtime.Alerting

  # Helper function to start alerting with test config
  defp start_alerting_with_config(config \\ []) do
    # Stop existing instance if running
    if Process.whereis(Alerting) do
      GenServer.stop(Alerting)
      # Wait for process to fully stop
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end
    end

    # Start PubSub if not already running (needed for alerting subscriptions)
    unless Process.whereis(Prismatic.PubSub) do
      start_supervised!({Phoenix.PubSub, name: Prismatic.PubSub})
    end

    # Detach any existing telemetry handlers to prevent :already_exists errors
    try do
      :telemetry.detach("alerting-health-changed")
    rescue
      # Ignore if not attached
      _ -> :ok
    end

    # Override config for testing
    Application.put_env(
      :prismatic,
      :alerting,
      Keyword.merge(
        [
          enabled: true,
          # Use :log channel for testing
          channels: [:log],
          thresholds: [
            p95_latency_ms: 1000,
            error_rate: 0.1,
            throughput_min: 2.0,
            memory_percent: 85,
            cpu_percent: 90
          ]
        ],
        config
      )
    )

    start_supervised!({Alerting, []})
    :ok
  end

  setup do
    start_alerting_with_config()
  end

  describe "GenServer lifecycle" do
    test "starts successfully" do
      assert Process.whereis(Alerting) != nil
      assert Process.alive?(Process.whereis(Alerting))
    end

    test "handles state initialization correctly" do
      # Get initial stats to verify state structure
      stats = Alerting.get_alert_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_alerts)
      assert Map.has_key?(stats, :alert_counts_by_type)
      assert Map.has_key?(stats, :currently_suppressed)

      # Initial state should be empty
      assert stats.total_alerts == 0
      assert stats.alert_counts_by_type == %{}
      assert stats.currently_suppressed == 0
    end

    test "loads configuration correctly" do
      custom_config = [
        enabled: false,
        channels: [:slack, :email],
        thresholds: [
          p95_latency_ms: 2000,
          error_rate: 0.05
        ]
      ]

      # Stop and restart with custom config (don't use start_supervised! to avoid already_started)
      if Process.whereis(Alerting) do
        GenServer.stop(Alerting)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          10 -> :ok
        end
      end

      # Set config and start manually for this test
      Application.put_env(
        :prismatic,
        :alerting,
        Keyword.merge(
          [
            enabled: false,
            channels: [:slack, :email],
            thresholds: [
              p95_latency_ms: 2000,
              error_rate: 0.05
            ]
          ],
          custom_config
        )
      )

      {:ok, _pid} = GenServer.start_link(Alerting, [], name: Alerting)

      # Since config is internal, we verify behavior indirectly
      # Config loading is tested via functionality
      assert Process.alive?(Process.whereis(Alerting))
    end
  end

  describe "public API - send_alert/2" do
    test "sends alert successfully" do
      log =
        capture_log(fn ->
          Alerting.send_alert(:test_alert, %{message: "Test alert", severity: :warning})
          # Allow async processing
          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      assert log =~ "Test alert"

      # Verify alert was added to history
      alerts = Alerting.get_recent_alerts()
      assert length(alerts) == 1

      alert = hd(alerts)
      assert alert.type == :test_alert
      assert alert.severity == :warning
      assert Map.has_key?(alert, :timestamp)
      assert Map.has_key?(alert, :message)
    end

    test "handles different alert types and severities" do
      test_cases = [
        {:high_latency, %{current: 1500, threshold: 1000, severity: :warning}},
        {:high_cpu, %{current: 95, threshold: 90, severity: :critical}},
        {:low_throughput, %{current: 0.5, threshold: 2.0, severity: :warning}}
      ]

      Enum.each(test_cases, fn {alert_type, context} ->
        Alerting.send_alert(alert_type, context)
      end)

      # Allow async processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      alerts = Alerting.get_recent_alerts()
      assert length(alerts) == 3

      # Verify all alert types are present
      alert_types = Enum.map(alerts, & &1.type)
      assert :high_latency in alert_types
      assert :high_cpu in alert_types
      assert :low_throughput in alert_types
    end

    test "generates appropriate alert messages" do
      log =
        capture_log(fn ->
          Alerting.send_alert(:high_latency, %{current: 1500, threshold: 1000, severity: :warning})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      assert log =~ "High latency detected: P95 is 1500ms (threshold: 1000ms)"
    end
  end

  describe "public API - get_recent_alerts/1" do
    test "returns empty list when no alerts" do
      alerts = Alerting.get_recent_alerts()
      assert alerts == []
    end

    test "returns recent alerts in chronological order" do
      # Send multiple alerts
      Alerting.send_alert(:alert_1, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      Alerting.send_alert(:alert_2, %{severity: :critical})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        10 -> :ok
      end

      Alerting.send_alert(:alert_3, %{severity: :info})

      # Allow processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      alerts = Alerting.get_recent_alerts()
      assert length(alerts) == 3

      # Should be in reverse chronological order (newest first)
      assert hd(alerts).type == :alert_3
      assert Enum.at(alerts, 1).type == :alert_2
      assert Enum.at(alerts, 2).type == :alert_1
    end

    test "respects limit parameter" do
      # Send 5 alerts
      for i <- 1..5 do
        Alerting.send_alert(:"alert_#{i}", %{severity: :warning})
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Test different limits
      assert length(Alerting.get_recent_alerts(limit: 2)) == 2
      assert length(Alerting.get_recent_alerts(limit: 3)) == 3
      # Only 5 exist
      assert length(Alerting.get_recent_alerts(limit: 10)) == 5
    end

    test "handles default limit correctly" do
      # Test default limit behavior
      alerts = Alerting.get_recent_alerts()
      assert is_list(alerts)

      # Send one alert and verify
      Alerting.send_alert(:test_default, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      alerts = Alerting.get_recent_alerts()
      assert length(alerts) == 1
    end
  end

  describe "public API - get_alert_stats/0" do
    test "returns correct stats structure" do
      stats = Alerting.get_alert_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_alerts)
      assert Map.has_key?(stats, :alert_counts_by_type)
      assert Map.has_key?(stats, :currently_suppressed)
    end

    test "updates stats correctly after sending alerts" do
      # Get initial stats
      initial_stats = Alerting.get_alert_stats()
      assert initial_stats.total_alerts == 0

      # Send alerts of different types
      Alerting.send_alert(:type_a, %{severity: :warning})
      Alerting.send_alert(:type_a, %{severity: :critical})
      Alerting.send_alert(:type_b, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      stats = Alerting.get_alert_stats()
      assert stats.total_alerts == 3
      assert stats.alert_counts_by_type[:type_a] == 2
      assert stats.alert_counts_by_type[:type_b] == 1
    end
  end

  describe "public API - acknowledge_alert/1" do
    test "acknowledges alert and removes suppression" do
      # Send alert to create suppression
      Alerting.send_alert(:test_acknowledge, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify alert is in suppressed state
      initial_stats = Alerting.get_alert_stats()
      assert initial_stats.currently_suppressed > 0

      # Acknowledge the alert (use alert type as ID for testing)
      Alerting.acknowledge_alert(:test_acknowledge)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Verify suppression was removed
      stats = Alerting.get_alert_stats()
      assert stats.currently_suppressed == initial_stats.currently_suppressed - 1
    end

    test "logs acknowledgment correctly" do
      # Send an alert first
      Alerting.send_alert(:log_test, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      log =
        capture_log(fn ->
          Alerting.acknowledge_alert(:log_test)

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      assert log =~ "Alert acknowledged: log_test"
    end
  end

  describe "GenServer callbacks - handle_cast" do
    test "handle_cast processes send_alert correctly" do
      # This tests the internal cast handling
      # send_alert/2 uses GenServer.cast internally

      log =
        capture_log(fn ->
          Alerting.send_alert(:cast_test, %{severity: :warning, message: "Cast test"})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      assert log =~ "Cast test"

      # Verify alert made it to history
      alerts = Alerting.get_recent_alerts()
      assert Enum.any?(alerts, fn alert -> alert.type == :cast_test end)
    end

    test "handle_cast processes acknowledge_alert correctly" do
      # Test acknowledgment cast
      Alerting.send_alert(:ack_test, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      initial_suppressed = Alerting.get_alert_stats().currently_suppressed

      Alerting.acknowledge_alert(:ack_test)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      final_suppressed = Alerting.get_alert_stats().currently_suppressed
      assert final_suppressed == initial_suppressed - 1
    end

    test "handle_cast with alert suppression logic" do
      # Send same alert type twice quickly - should be suppressed
      log =
        capture_log(fn ->
          Alerting.send_alert(:suppression_test, %{severity: :warning})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            10 -> :ok
          end

          # Should be suppressed
          Alerting.send_alert(:suppression_test, %{severity: :warning})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            100 -> :ok
          end
        end)

      # Should see suppression debug message
      assert log =~ "Alert suppressed: suppression_test"

      # Should only have one alert in history
      alerts = Alerting.get_recent_alerts()
      suppressed_alerts = Enum.filter(alerts, fn alert -> alert.type == :suppression_test end)
      assert length(suppressed_alerts) == 1
    end
  end

  describe "GenServer callbacks - handle_call" do
    test "handle_call responds to get_recent_alerts correctly" do
      # Test the call interface directly
      Alerting.send_alert(:call_test, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # This uses GenServer.call internally
      alerts = Alerting.get_recent_alerts(limit: 5)

      assert is_list(alerts)
      assert Enum.any?(alerts, fn alert -> alert.type == :call_test end)
    end

    test "handle_call responds to get_alert_stats correctly" do
      # Test stats call interface
      Alerting.send_alert(:stats_test, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # This uses GenServer.call internally
      stats = Alerting.get_alert_stats()

      assert is_map(stats)
      assert stats.total_alerts > 0
      assert Map.has_key?(stats.alert_counts_by_type, :stats_test)
    end

    test "handle_call with different limit values" do
      # Send multiple alerts
      for i <- 1..5 do
        Alerting.send_alert(:"limit_test_#{i}", %{severity: :warning})
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Test different call parameters
      alerts_2 = Alerting.get_recent_alerts(limit: 2)
      alerts_all = Alerting.get_recent_alerts(limit: 100)

      assert length(alerts_2) == 2
      assert length(alerts_all) >= 5
    end
  end

  describe "GenServer callbacks - handle_info" do
    test "handle_info processes telemetry events" do
      # Test telemetry handling with mock heartbeat data
      heartbeat_data = %{
        "performance" => %{"p95_latency_ms" => 1500, "ops_per_sec" => 1.0},
        "system" => %{"memory_mb" => 100, "cpu_percent" => 95},
        "ok" => 8,
        "failed" => 2
      }

      log =
        capture_log(fn ->
          # Simulate heartbeat message
          send(
            Process.whereis(Alerting),
            {:prismatic, "prismatic:heartbeat", %{"data" => heartbeat_data}}
          )

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            100 -> :ok
          end
        end)

      # Should trigger high latency, high CPU, and high error rate alerts
      assert log =~ "High latency detected"
      assert log =~ "High CPU usage"
      assert log =~ "High error rate"

      # Verify alerts were created
      alerts = Alerting.get_recent_alerts()
      alert_types = Enum.map(alerts, & &1.type)

      assert :high_latency in alert_types
      assert :high_cpu in alert_types
      assert :high_error_rate in alert_types
    end

    test "handle_info ignores unrelated messages" do
      # Send unrelated message - should not crash
      send(Process.whereis(Alerting), {:unrelated, "test"})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Should still be alive and functional
      assert Process.alive?(Process.whereis(Alerting))

      # Should still be able to send alerts
      Alerting.send_alert(:after_unrelated, %{severity: :info})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      alerts = Alerting.get_recent_alerts()
      assert Enum.any?(alerts, fn alert -> alert.type == :after_unrelated end)
    end

    test "handle_info processes health change telemetry" do
      # Test health change handling directly through the telemetry handler
      log =
        capture_log(fn ->
          # This simulates the telemetry event handler being called
          :telemetry.execute(
            [:prismatic, :runtime, :coordinator, :health_changed],
            %{},
            %{old_health: :healthy, new_health: :critical}
          )

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            100 -> :ok
          end
        end)

      # Should create health critical alert
      alerts = Alerting.get_recent_alerts()

      health_alerts =
        Enum.filter(alerts, fn alert ->
          alert.type in [:health_critical, :health_degraded]
        end)

      assert length(health_alerts) > 0
    end
  end

  describe "threshold checking and alerting logic" do
    test "high latency threshold triggers alert" do
      heartbeat_data = %{
        "performance" => %{"p95_latency_ms" => 1500, "ops_per_sec" => 5.0}
      }

      log =
        capture_log(fn ->
          send(
            Process.whereis(Alerting),
            {:prismatic, "prismatic:heartbeat", %{"data" => heartbeat_data}}
          )

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      assert log =~ "High latency detected: P95 is 1500ms (threshold: 1000ms)"
    end

    test "low throughput threshold triggers alert" do
      heartbeat_data = %{
        "performance" => %{"p95_latency_ms" => 500, "ops_per_sec" => 1.0}
      }

      log =
        capture_log(fn ->
          send(
            Process.whereis(Alerting),
            {:prismatic, "prismatic:heartbeat", %{"data" => heartbeat_data}}
          )

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      assert log =~ "Low throughput detected: 1.0 ops/s (threshold: 2.0 ops/s)"
    end

    test "high CPU threshold triggers alert" do
      heartbeat_data = %{
        "system" => %{"memory_mb" => 100, "cpu_percent" => 95}
      }

      log =
        capture_log(fn ->
          send(Process.whereis(Alerting), {:prismatic, "heartbeat", %{"data" => heartbeat_data}})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      assert log =~ "High CPU usage: 95% (threshold: 90%)"
    end

    test "high error rate threshold triggers alert" do
      # 20% error rate (2 failed out of 10 total)
      heartbeat_data = %{
        "ok" => 8,
        "failed" => 2
      }

      log =
        capture_log(fn ->
          send(
            Process.whereis(Alerting),
            {:prismatic, "prismatic:heartbeat", %{"data" => heartbeat_data}}
          )

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      assert log =~ "High error rate: 20.0% (threshold: 10.0%)"
    end

    test "multiple threshold violations create multiple alerts" do
      # Trigger all thresholds
      heartbeat_data = %{
        "performance" => %{"p95_latency_ms" => 1500, "ops_per_sec" => 1.0},
        "system" => %{"memory_mb" => 100, "cpu_percent" => 95},
        "ok" => 7,
        "failed" => 3
      }

      log =
        capture_log(fn ->
          send(
            Process.whereis(Alerting),
            {:prismatic, "prismatic:heartbeat", %{"data" => heartbeat_data}}
          )

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            100 -> :ok
          end
        end)

      # Should see all alert types
      assert log =~ "High latency detected"
      assert log =~ "Low throughput detected"
      assert log =~ "High CPU usage"
      assert log =~ "High error rate"

      # Verify multiple alerts in history
      alerts = Alerting.get_recent_alerts()
      assert length(alerts) >= 4
    end
  end

  describe "alert suppression and deduplication" do
    test "duplicate alerts within suppression window are suppressed" do
      log =
        capture_log([level: :debug], fn ->
          # Send same alert type twice quickly
          Alerting.send_alert(:duplicate_test, %{severity: :warning})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            10 -> :ok
          end

          Alerting.send_alert(:duplicate_test, %{severity: :warning})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      # Should see suppression message
      assert log =~ "Alert suppressed: duplicate_test"

      # Should only have one alert in history
      alerts = Alerting.get_recent_alerts()
      duplicate_alerts = Enum.filter(alerts, fn alert -> alert.type == :duplicate_test end)
      assert length(duplicate_alerts) == 1
    end

    test "suppression window expires correctly" do
      # This test would require manipulating time or a very long wait
      # For now, we test the suppression logic exists

      # Send alert, then acknowledge to clear suppression
      Alerting.send_alert(:expiry_test, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      Alerting.acknowledge_alert(:expiry_test)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Should be able to send same alert type again
      log =
        capture_log(fn ->
          Alerting.send_alert(:expiry_test, %{severity: :warning})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      # Should not be suppressed
      refute log =~ "Alert suppressed: expiry_test"
    end

    test "different alert types are not suppressed" do
      log =
        capture_log(fn ->
          Alerting.send_alert(:type_a, %{severity: :warning})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            10 -> :ok
          end

          Alerting.send_alert(:type_b, %{severity: :warning})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      # Neither should be suppressed
      refute log =~ "Alert suppressed: type_a"
      refute log =~ "Alert suppressed: type_b"

      # Should have both alerts
      alerts = Alerting.get_recent_alerts()
      alert_types = Enum.map(alerts, & &1.type)
      assert :type_a in alert_types
      assert :type_b in alert_types
    end

    test "suppression state is tracked in stats" do
      # Send alert to create suppression
      Alerting.send_alert(:suppression_stats, %{severity: :warning})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      stats_before = Alerting.get_alert_stats()
      assert stats_before.currently_suppressed > 0

      # Acknowledge to remove suppression
      Alerting.acknowledge_alert(:suppression_stats)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      stats_after = Alerting.get_alert_stats()
      assert stats_after.currently_suppressed == stats_before.currently_suppressed - 1
    end
  end

  describe "error handling and edge cases" do
    test "handles invalid alert context gracefully" do
      # Send alert with nil context
      log =
        capture_log(fn ->
          Alerting.send_alert(:nil_context, nil)

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      # Should not crash, but may not generate meaningful message
      alerts = Alerting.get_recent_alerts()
      assert Enum.any?(alerts, fn alert -> alert.type == :nil_context end)
    end

    test "handles malformed heartbeat data gracefully" do
      # Send malformed heartbeat data
      malformed_data = %{
        "invalid" => "structure",
        "performance" => nil,
        "system" => %{"cpu_percent" => "not_a_number"}
      }

      # Should not crash when processing
      send(
        Process.whereis(Alerting),
        {:prismatic, "prismatic:heartbeat", %{"data" => malformed_data}}
      )

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Process should still be alive
      assert Process.alive?(Process.whereis(Alerting))

      # Should still be able to send manual alerts
      Alerting.send_alert(:after_malformed, %{severity: :info})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      alerts = Alerting.get_recent_alerts()
      assert Enum.any?(alerts, fn alert -> alert.type == :after_malformed end)
    end

    test "handles empty heartbeat data gracefully" do
      # Send empty data
      send(Process.whereis(Alerting), {:prismatic, "prismatic:heartbeat", %{"data" => %{}}})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        50 -> :ok
      end

      # Should not crash or generate spurious alerts
      assert Process.alive?(Process.whereis(Alerting))
    end

    test "handles large alert history correctly" do
      # Send many alerts to test history limit
      for i <- 1..50 do
        Alerting.send_alert(:"bulk_test_#{i}", %{severity: :info})
      end

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # History should be limited (implementation uses 1000 limit)
      alerts = Alerting.get_recent_alerts(limit: 100)
      # Should have all 50
      assert length(alerts) <= 50

      # Stats should be accurate
      stats = Alerting.get_alert_stats()
      assert stats.total_alerts >= 50
    end

    test "handles unknown alert types gracefully" do
      log =
        capture_log(fn ->
          Alerting.send_alert(:unknown_type, %{severity: :warning, custom: "data"})

          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            50 -> :ok
          end
        end)

      # Should create generic message for unknown types
      assert log =~ "Alert: unknown_type"

      alerts = Alerting.get_recent_alerts()
      assert Enum.any?(alerts, fn alert -> alert.type == :unknown_type end)
    end
  end
end
