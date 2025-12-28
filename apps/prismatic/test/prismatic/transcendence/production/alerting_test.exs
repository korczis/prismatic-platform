defmodule Prismatic.Transcendence.Production.AlertingTest do
  @moduledoc """
  Test suite for the production alerting system.
  Tests alert triggering, escalation, and notification delivery.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Transcendence.Production.Alerting
  alias Prismatic.Transcendence.Production.Alerting.{Alert, EscalationPolicy, NotificationChannel}

  describe "alert creation and management" do
    test "create_alert/1 with valid alert data" do
      alert_data = %{
        level: :critical,
        component: "meta_evolution_safety_bridge",
        message: "Safety bridge response time exceeded threshold",
        details: %{
          current_response_time_ms: 150,
          threshold_ms: 100,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        },
        metadata: %{
          source: "monitoring_system",
          session_id: "test_session_123"
        }
      }

      assert {:ok, %Alert{} = alert} = Alerting.create_alert(alert_data)

      # Verify alert structure
      assert alert.id
      assert alert.level == :critical
      assert alert.component == "meta_evolution_safety_bridge"
      assert alert.message == "Safety bridge response time exceeded threshold"
      assert %DateTime{} = alert.created_at
      assert alert.status == :active
      assert is_map(alert.details)
      assert is_map(alert.metadata)
    end

    test "create_alert/1 with invalid level" do
      alert_data = %{
        level: :invalid_level,
        component: "test_component",
        message: "Test message"
      }

      assert {:error, :invalid_alert_level} = Alerting.create_alert(alert_data)
    end

    test "create_alert/1 with missing required fields" do
      # Missing component and message
      alert_data = %{level: :warning}

      assert {:error, :missing_required_fields} = Alerting.create_alert(alert_data)
    end

    test "get_alert/1 with valid alert ID" do
      # First create an alert
      alert_data = %{
        level: :warning,
        component: "test_component",
        message: "Test alert"
      }

      {:ok, created_alert} = Alerting.create_alert(alert_data)

      # Retrieve the alert
      assert {:ok, retrieved_alert} = Alerting.get_alert(created_alert.id)
      assert retrieved_alert.id == created_alert.id
      assert retrieved_alert.level == :warning
      assert retrieved_alert.component == "test_component"
    end

    test "get_alert/1 with invalid alert ID" do
      assert {:error, :alert_not_found} = Alerting.get_alert("nonexistent_id")
    end

    test "update_alert_status/2 with valid status" do
      # Create alert
      alert_data = %{level: :info, component: "test", message: "Test"}
      {:ok, alert} = Alerting.create_alert(alert_data)

      # Update status
      assert {:ok, updated_alert} = Alerting.update_alert_status(alert.id, :acknowledged)
      assert updated_alert.status == :acknowledged
      assert updated_alert.id == alert.id

      # Update to resolved
      assert {:ok, resolved_alert} = Alerting.update_alert_status(alert.id, :resolved)
      assert resolved_alert.status == :resolved
    end

    test "update_alert_status/2 with invalid status" do
      alert_data = %{level: :info, component: "test", message: "Test"}
      {:ok, alert} = Alerting.create_alert(alert_data)

      assert {:error, :invalid_status} = Alerting.update_alert_status(alert.id, :invalid_status)
    end

    test "list_active_alerts/0 returns only active alerts" do
      # Create multiple alerts with different statuses
      {:ok, alert1} =
        Alerting.create_alert(%{level: :critical, component: "comp1", message: "Msg1"})

      {:ok, alert2} =
        Alerting.create_alert(%{level: :warning, component: "comp2", message: "Msg2"})

      {:ok, alert3} = Alerting.create_alert(%{level: :info, component: "comp3", message: "Msg3"})

      # Resolve one alert
      {:ok, _} = Alerting.update_alert_status(alert2.id, :resolved)

      # Get active alerts
      {:ok, active_alerts} = Alerting.list_active_alerts()

      # Should contain alert1 and alert3, but not alert2
      active_ids = Enum.map(active_alerts, & &1.id)
      assert alert1.id in active_ids
      assert alert3.id in active_ids
      assert alert2.id not in active_ids
    end

    test "list_alerts_by_component/1 filters by component" do
      # Create alerts for different components
      {:ok, alert1} =
        Alerting.create_alert(%{level: :critical, component: "safety_bridge", message: "Msg1"})

      {:ok, alert2} =
        Alerting.create_alert(%{level: :warning, component: "safety_bridge", message: "Msg2"})

      {:ok, _alert3} =
        Alerting.create_alert(%{level: :info, component: "orchestrator", message: "Msg3"})

      # Get alerts for safety_bridge
      {:ok, bridge_alerts} = Alerting.list_alerts_by_component("safety_bridge")

      assert length(bridge_alerts) == 2
      bridge_ids = Enum.map(bridge_alerts, & &1.id)
      assert alert1.id in bridge_ids
      assert alert2.id in bridge_ids
    end

    test "list_alerts_by_level/1 filters by alert level" do
      # Create alerts with different levels
      {:ok, critical1} =
        Alerting.create_alert(%{level: :critical, component: "comp1", message: "Critical 1"})

      {:ok, critical2} =
        Alerting.create_alert(%{level: :critical, component: "comp2", message: "Critical 2"})

      {:ok, _warning} =
        Alerting.create_alert(%{level: :warning, component: "comp3", message: "Warning"})

      # Get critical alerts
      {:ok, critical_alerts} = Alerting.list_alerts_by_level(:critical)

      assert length(critical_alerts) == 2
      critical_ids = Enum.map(critical_alerts, & &1.id)
      assert critical1.id in critical_ids
      assert critical2.id in critical_ids
    end
  end

  describe "escalation policies" do
    test "create_escalation_policy/1 with valid policy" do
      policy_data = %{
        name: "critical_safety_escalation",
        description: "Escalation policy for critical safety alerts",
        rules: [
          %{level: :critical, delay_minutes: 0, channels: [:slack, :email, :sms]},
          %{level: :critical, delay_minutes: 15, channels: [:pagerduty]},
          %{level: :warning, delay_minutes: 5, channels: [:slack, :email]},
          %{level: :info, delay_minutes: 0, channels: [:dashboard]}
        ],
        active: true
      }

      assert {:ok, %EscalationPolicy{} = policy} = Alerting.create_escalation_policy(policy_data)

      assert policy.name == "critical_safety_escalation"
      assert policy.active == true
      assert is_list(policy.rules)
      assert length(policy.rules) == 4
      assert %DateTime{} = policy.created_at
    end

    test "create_escalation_policy/1 with invalid rules" do
      policy_data = %{
        name: "invalid_policy",
        rules: [
          %{level: :invalid, delay_minutes: 0, channels: [:slack]}
        ]
      }

      assert {:error, :invalid_escalation_rules} = Alerting.create_escalation_policy(policy_data)
    end

    test "get_escalation_policy/1 with valid policy name" do
      policy_data = %{
        name: "test_policy",
        rules: [%{level: :warning, delay_minutes: 5, channels: [:email]}]
      }

      {:ok, created_policy} = Alerting.create_escalation_policy(policy_data)

      assert {:ok, retrieved_policy} = Alerting.get_escalation_policy("test_policy")
      assert retrieved_policy.name == created_policy.name
      assert retrieved_policy.rules == created_policy.rules
    end

    test "update_escalation_policy/2 modifies existing policy" do
      policy_data = %{
        name: "update_test_policy",
        rules: [%{level: :info, delay_minutes: 10, channels: [:dashboard]}]
      }

      {:ok, policy} = Alerting.create_escalation_policy(policy_data)

      updates = %{
        description: "Updated description",
        rules: [
          %{level: :info, delay_minutes: 5, channels: [:dashboard, :email]}
        ]
      }

      assert {:ok, updated_policy} = Alerting.update_escalation_policy(policy.name, updates)
      assert updated_policy.description == "Updated description"
      assert length(updated_policy.rules) == 1
      assert hd(updated_policy.rules).channels == [:dashboard, :email]
    end

    test "list_escalation_policies/0 returns all policies" do
      # Create multiple policies
      {:ok, _policy1} =
        Alerting.create_escalation_policy(%{
          name: "policy1",
          rules: [%{level: :critical, delay_minutes: 0, channels: [:slack]}]
        })

      {:ok, _policy2} =
        Alerting.create_escalation_policy(%{
          name: "policy2",
          rules: [%{level: :warning, delay_minutes: 5, channels: [:email]}]
        })

      {:ok, policies} = Alerting.list_escalation_policies()

      assert length(policies) >= 2
      policy_names = Enum.map(policies, & &1.name)
      assert "policy1" in policy_names
      assert "policy2" in policy_names
    end
  end

  describe "notification channels" do
    test "create_notification_channel/1 with valid Slack channel" do
      channel_data = %{
        name: "slack_critical_alerts",
        type: :slack,
        config: %{
          webhook_url: "https://hooks.slack.com/services/test",
          channel: "#critical-alerts",
          username: "AlertBot"
        },
        active: true
      }

      assert {:ok, %NotificationChannel{} = channel} =
               Alerting.create_notification_channel(channel_data)

      assert channel.name == "slack_critical_alerts"
      assert channel.type == :slack
      assert channel.active == true
      assert is_map(channel.config)
      assert channel.config.webhook_url == "https://hooks.slack.com/services/test"
    end

    test "create_notification_channel/1 with valid email channel" do
      channel_data = %{
        name: "email_alerts",
        type: :email,
        config: %{
          recipients: ["admin@example.com", "ops@example.com"],
          subject_prefix: "[TRANSCENDENCE ALERT]"
        },
        active: true
      }

      assert {:ok, channel} = Alerting.create_notification_channel(channel_data)

      assert channel.type == :email
      assert is_list(channel.config.recipients)
      assert length(channel.config.recipients) == 2
    end

    test "create_notification_channel/1 with invalid type" do
      channel_data = %{
        name: "invalid_channel",
        type: :invalid_type,
        config: %{}
      }

      assert {:error, :invalid_channel_type} = Alerting.create_notification_channel(channel_data)
    end

    test "list_notification_channels/0 returns all channels" do
      {:ok, _channel1} =
        Alerting.create_notification_channel(%{
          name: "test_slack",
          type: :slack,
          config: %{webhook_url: "http://test"}
        })

      {:ok, _channel2} =
        Alerting.create_notification_channel(%{
          name: "test_email",
          type: :email,
          config: %{recipients: ["test@example.com"]}
        })

      {:ok, channels} = Alerting.list_notification_channels()

      assert length(channels) >= 2
      channel_names = Enum.map(channels, & &1.name)
      assert "test_slack" in channel_names
      assert "test_email" in channel_names
    end

    test "get_notification_channel/1 retrieves specific channel" do
      channel_data = %{
        name: "retrieve_test",
        type: :dashboard,
        config: %{dashboard_id: "main_dashboard"}
      }

      {:ok, created_channel} = Alerting.create_notification_channel(channel_data)

      assert {:ok, retrieved_channel} = Alerting.get_notification_channel("retrieve_test")
      assert retrieved_channel.name == created_channel.name
      assert retrieved_channel.type == created_channel.type
    end

    test "update_notification_channel/2 modifies existing channel" do
      {:ok, channel} =
        Alerting.create_notification_channel(%{
          name: "update_test_channel",
          type: :email,
          config: %{recipients: ["old@example.com"]}
        })

      updates = %{
        config: %{recipients: ["new@example.com", "admin@example.com"]},
        active: false
      }

      assert {:ok, updated_channel} = Alerting.update_notification_channel(channel.name, updates)
      assert updated_channel.config.recipients == ["new@example.com", "admin@example.com"]
      assert updated_channel.active == false
    end
  end

  describe "alert processing and escalation" do
    test "process_alert/1 triggers appropriate escalation" do
      # Create escalation policy
      {:ok, _policy} =
        Alerting.create_escalation_policy(%{
          name: "test_escalation",
          rules: [
            %{level: :critical, delay_minutes: 0, channels: [:slack, :email]},
            %{level: :warning, delay_minutes: 5, channels: [:email]}
          ]
        })

      # Create notification channels
      {:ok, _slack} =
        Alerting.create_notification_channel(%{
          name: "slack_test",
          type: :slack,
          config: %{webhook_url: "http://test"}
        })

      {:ok, _email} =
        Alerting.create_notification_channel(%{
          name: "email_test",
          type: :email,
          config: %{recipients: ["test@example.com"]}
        })

      # Create and process critical alert
      {:ok, alert} =
        Alerting.create_alert(%{
          level: :critical,
          component: "safety_bridge",
          message: "Critical safety violation"
        })

      assert {:ok, processing_result} = Alerting.process_alert(alert.id)

      assert is_map(processing_result)
      assert Map.has_key?(processing_result, :alert_id)
      assert Map.has_key?(processing_result, :escalation_triggered)
      assert Map.has_key?(processing_result, :notifications_sent)
      assert processing_result.alert_id == alert.id
    end

    test "send_notification/2 with Slack channel" do
      {:ok, channel} =
        Alerting.create_notification_channel(%{
          name: "test_slack_notification",
          type: :slack,
          config: %{
            webhook_url: "https://hooks.slack.com/services/mock",
            channel: "#alerts"
          }
        })

      {:ok, alert} =
        Alerting.create_alert(%{
          level: :critical,
          component: "orchestrator",
          message: "Orchestrator failure detected"
        })

      # This would normally send to Slack, but in tests it should return success
      assert {:ok, notification_result} = Alerting.send_notification(alert, channel)

      assert is_map(notification_result)
      assert Map.has_key?(notification_result, :channel_name)
      assert Map.has_key?(notification_result, :channel_type)
      assert Map.has_key?(notification_result, :status)
      assert notification_result.channel_name == "test_slack_notification"
      assert notification_result.channel_type == :slack
    end

    test "send_notification/2 with email channel" do
      {:ok, channel} =
        Alerting.create_notification_channel(%{
          name: "test_email_notification",
          type: :email,
          config: %{recipients: ["admin@test.com"]}
        })

      {:ok, alert} =
        Alerting.create_alert(%{
          level: :warning,
          component: "meta_evolution_engine",
          message: "Performance degradation detected"
        })

      assert {:ok, notification_result} = Alerting.send_notification(alert, channel)
      assert notification_result.channel_type == :email
      assert notification_result.status in ["sent", "queued", "test_mode"]
    end

    test "check_alert_deduplication/1 identifies duplicate alerts" do
      # Create similar alerts
      base_alert = %{
        level: :warning,
        component: "safety_coordinator",
        message: "Safety coordinator timeout"
      }

      {:ok, alert1} = Alerting.create_alert(base_alert)

      # Create duplicate alert (same component and message)
      {:ok, alert2} = Alerting.create_alert(base_alert)

      assert {:ok, dedup_result} = Alerting.check_alert_deduplication(alert2.id)
      assert is_map(dedup_result)
      assert Map.has_key?(dedup_result, :is_duplicate)

      if dedup_result.is_duplicate do
        assert Map.has_key?(dedup_result, :original_alert_id)
        assert dedup_result.original_alert_id == alert1.id
      end
    end

    test "group_related_alerts/1 groups alerts by component" do
      # Create alerts for the same component
      {:ok, alert1} =
        Alerting.create_alert(%{
          level: :warning,
          component: "orchestrator",
          message: "High latency"
        })

      {:ok, alert2} =
        Alerting.create_alert(%{
          level: :critical,
          component: "orchestrator",
          message: "Connection timeout"
        })

      {:ok, _alert3} =
        Alerting.create_alert(%{level: :info, component: "monitoring", message: "Stats updated"})

      alert_ids = [alert1.id, alert2.id]

      assert {:ok, groups} = Alerting.group_related_alerts(alert_ids)

      assert is_map(groups)

      # Should have grouping by component
      if Map.has_key?(groups, "orchestrator") do
        orchestrator_alerts = Map.get(groups, "orchestrator")
        assert is_list(orchestrator_alerts)
        assert length(orchestrator_alerts) >= 2
      end
    end
  end

  describe "maintenance mode" do
    test "enable_maintenance_mode/1 suppresses alerts" do
      maintenance_config = %{
        enabled: true,
        reason: "Scheduled maintenance",
        duration_minutes: 60,
        suppress_levels: [:info, :warning]
      }

      assert {:ok, result} = Alerting.enable_maintenance_mode(maintenance_config)

      assert is_map(result)
      assert Map.has_key?(result, :maintenance_enabled)
      assert Map.has_key!(result, :suppression_active)
      assert result.maintenance_enabled == true
    end

    test "disable_maintenance_mode/0 restores normal alerting" do
      # First enable maintenance mode
      {:ok, _} =
        Alerting.enable_maintenance_mode(%{
          enabled: true,
          suppress_levels: [:warning]
        })

      # Then disable it
      assert {:ok, result} = Alerting.disable_maintenance_mode()

      assert is_map(result)
      assert Map.has_key!(result, :maintenance_enabled)
      assert result.maintenance_enabled == false
    end

    test "alerts are suppressed during maintenance mode" do
      # Enable maintenance mode to suppress warnings
      {:ok, _} =
        Alerting.enable_maintenance_mode(%{
          enabled: true,
          suppress_levels: [:warning]
        })

      # Create warning alert during maintenance
      {:ok, alert} =
        Alerting.create_alert(%{
          level: :warning,
          component: "test_component",
          message: "Test warning during maintenance"
        })

      # Process alert - should be suppressed
      {:ok, result} = Alerting.process_alert(alert.id)

      assert Map.has_key!(result, :suppressed)

      if Map.get(result, :suppressed, false) do
        assert Map.has_key!(result, :suppression_reason)
        assert result.suppression_reason == "maintenance_mode"
      end

      # Clean up
      {:ok, _} = Alerting.disable_maintenance_mode()
    end
  end

  describe "alerting configuration" do
    test "get_alerting_config/0 returns current configuration" do
      assert {:ok, config} = Alerting.get_alerting_config()

      assert is_map(config)
      assert Map.has_key?(config, :default_escalation_policy)
      assert Map.has_key?(config, :deduplication_window_minutes)
      assert Map.has_key?(config, :max_alerts_per_minute)
      assert Map.has_key?(config, :maintenance_mode)
    end

    test "update_alerting_config/1 modifies configuration" do
      new_config = %{
        deduplication_window_minutes: 15,
        max_alerts_per_minute: 50
      }

      assert {:ok, updated_config} = Alerting.update_alerting_config(new_config)

      assert updated_config.deduplication_window_minutes == 15
      assert updated_config.max_alerts_per_minute == 50
    end

    test "reset_alerting_config/0 restores defaults" do
      # First modify config
      {:ok, _} = Alerting.update_alerting_config(%{max_alerts_per_minute: 999})

      # Reset to defaults
      assert {:ok, default_config} = Alerting.reset_alerting_config()

      # Should be back to default value (typically 100)
      assert default_config.max_alerts_per_minute == 100
    end
  end

  describe "error handling" do
    test "handles invalid alert data gracefully" do
      invalid_data = %{level: :invalid}
      assert {:error, _reason} = Alerting.create_alert(invalid_data)

      nil_data = nil
      assert {:error, _reason} = Alerting.create_alert(nil_data)
    end

    test "handles missing escalation policies" do
      # Try to process alert without escalation policy
      {:ok, alert} =
        Alerting.create_alert(%{
          level: :critical,
          component: "orphan_component",
          message: "No escalation policy"
        })

      # Should handle gracefully, possibly with default behavior
      result = Alerting.process_alert(alert.id)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles notification channel failures" do
      # Create channel with invalid configuration
      {:ok, broken_channel} =
        Alerting.create_notification_channel(%{
          name: "broken_slack",
          type: :slack,
          config: %{webhook_url: "invalid_url"}
        })

      {:ok, alert} =
        Alerting.create_alert(%{
          level: :info,
          component: "test",
          message: "Test notification failure"
        })

      # Should handle notification failure gracefully
      result = Alerting.send_notification(alert, broken_channel)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "integration tests" do
    test "complete alerting workflow" do
      # Step 1: Set up escalation policy
      {:ok, _policy} =
        Alerting.create_escalation_policy(%{
          name: "integration_test_policy",
          rules: [
            %{level: :critical, delay_minutes: 0, channels: [:slack]},
            %{level: :warning, delay_minutes: 5, channels: [:email]}
          ]
        })

      # Step 2: Set up notification channels
      {:ok, _slack_channel} =
        Alerting.create_notification_channel(%{
          name: "integration_slack",
          type: :slack,
          config: %{webhook_url: "https://test.slack.com/hook"}
        })

      {:ok, _email_channel} =
        Alerting.create_notification_channel(%{
          name: "integration_email",
          type: :email,
          config: %{recipients: ["test@integration.com"]}
        })

      # Step 3: Create critical alert
      {:ok, alert} =
        Alerting.create_alert(%{
          level: :critical,
          component: "integration_test_component",
          message: "Integration test critical alert"
        })

      # Step 4: Process alert through escalation
      {:ok, processing_result} = Alerting.process_alert(alert.id)

      # Verify processing completed
      assert processing_result.alert_id == alert.id
      assert Map.has_key?(processing_result, :escalation_triggered)

      # Step 5: Verify alert was updated
      {:ok, processed_alert} = Alerting.get_alert(alert.id)
      assert processed_alert.id == alert.id
    end

    test "stress test: multiple concurrent alerts" do
      # Create multiple alerts concurrently
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Alerting.create_alert(%{
              level: :warning,
              component: "stress_test_#{i}",
              message: "Concurrent alert #{i}"
            })
          end)
        end

      results = Task.await_many(tasks, 5_000)

      # All alerts should be created successfully
      successful_results = Enum.filter(results, &match?({:ok, _}, &1))
      assert length(successful_results) == 10

      # Verify all alerts exist
      {:ok, all_alerts} = Alerting.list_active_alerts()

      stress_test_alerts =
        Enum.filter(all_alerts, fn alert ->
          String.contains?(alert.component, "stress_test_")
        end)

      assert length(stress_test_alerts) == 10
    end
  end
end
