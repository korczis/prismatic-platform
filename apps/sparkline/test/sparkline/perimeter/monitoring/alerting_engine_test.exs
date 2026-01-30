defmodule Sparkline.Perimeter.Monitoring.AlertingEngineTest do
  use ExUnit.Case, async: true

  alias Sparkline.Perimeter.Monitoring.AlertingEngine

  describe "analyze_changes/2" do
    test "generates alerts for critical vulnerabilities" do
      changes = %{
        vulnerabilities: %{
          new: [
            %{severity: :critical, identifier: "CVE-2024-001", affected_asset: "api.example.com"},
            %{severity: :high, identifier: "CVE-2024-002", affected_asset: "web.example.com"}
          ],
          stats: %{net_change: 2}
        }
      }

      monitor_config = %{
        id: "test-perimeter",
        alert_thresholds: %{}
      }

      alerts = AlertingEngine.analyze_changes(changes, monitor_config)

      assert length(alerts) > 0
      assert Enum.any?(alerts, &(&1.severity == :critical))
      assert Enum.any?(alerts, &(&1.type == :vulnerability))
    end

    test "generates alerts for significant exposure increase" do
      changes = %{
        exposure: %{
          delta: 35,
          severity: :critical,
          previous_score: 40,
          current_score: 75
        }
      }

      monitor_config = %{id: "test-perimeter"}

      alerts = AlertingEngine.analyze_changes(changes, monitor_config)

      assert length(alerts) > 0
      assert Enum.any?(alerts, &(&1.type == :exposure_change))
      assert Enum.any?(alerts, &(&1.severity == :critical))
    end

    test "generates alerts for high-risk ports" do
      changes = %{
        network: %{
          high_risk_ports: [3306, 5432],
          new_ports: [3306, 5432, 8080]
        }
      }

      monitor_config = %{id: "test-perimeter"}

      alerts = AlertingEngine.analyze_changes(changes, monitor_config)

      assert length(alerts) > 0
      assert Enum.any?(alerts, &(&1.type == :network_change))
      assert Enum.any?(alerts, &(&1.severity == :critical))
    end

    test "deduplicates similar alerts" do
      # Create changes that would generate duplicate alerts
      changes = %{
        vulnerabilities: %{
          new: [
            %{severity: :critical, identifier: "CVE-2024-001"},
            %{severity: :critical, identifier: "CVE-2024-002"}
          ],
          stats: %{net_change: 2}
        }
      }

      monitor_config = %{id: "test-perimeter"}

      alerts = AlertingEngine.analyze_changes(changes, monitor_config)

      # Should deduplicate to single critical vulnerability alert
      critical_alerts = Enum.filter(alerts, &(&1.severity == :critical))
      assert length(critical_alerts) == 1
    end

    test "prioritizes alerts correctly" do
      changes = %{
        vulnerabilities: %{
          new: [
            %{severity: :low, identifier: "CVE-2024-001"},
            %{severity: :critical, identifier: "CVE-2024-002"},
            %{severity: :medium, identifier: "CVE-2024-003"},
            %{severity: :high, identifier: "CVE-2024-004"}
          ],
          stats: %{net_change: 4}
        }
      }

      monitor_config = %{id: "test-perimeter"}

      alerts = AlertingEngine.analyze_changes(changes, monitor_config)

      # First alert should be critical
      first_alert = List.first(alerts)
      assert first_alert.severity == :critical
      assert first_alert.priority == 1
    end
  end

  describe "process_alert/2" do
    test "processes alert successfully" do
      alert = %{
        id: "alert-123",
        type: :vulnerability,
        severity: :high,
        message: "Test alert",
        details: %{},
        timestamp: DateTime.utc_now(),
        context: %{}
      }

      monitor_config = %{
        id: "test-perimeter",
        notification_channels: []
      }

      assert {:ok, result} = AlertingEngine.process_alert(alert, monitor_config)
      assert result.alert.id == "alert-123"
    end

    test "suppresses alert when matching suppression rules" do
      alert = %{
        id: "alert-123",
        type: :vulnerability,
        severity: :low,
        message: "Low severity alert",
        details: %{},
        timestamp: DateTime.utc_now(),
        context: %{}
      }

      monitor_config = %{
        id: "test-perimeter",
        suppression_rules: [
          %{type: :vulnerability, severity: :low}
        ]
      }

      assert {:ok, result} = AlertingEngine.process_alert(alert, monitor_config)
      assert result.status == :suppressed
    end
  end

  describe "process_critical_alert/2" do
    test "processes critical alert with immediate escalation" do
      alert = %{
        id: "critical-123",
        type: :vulnerability,
        # Will be overridden to critical
        severity: :high,
        message: "Critical issue detected",
        details: %{},
        timestamp: DateTime.utc_now()
      }

      monitor_config = %{
        id: "test-perimeter",
        incident_response: false
      }

      assert {:ok, result} = AlertingEngine.process_critical_alert(alert, monitor_config)
      assert result.alert.severity == :critical
      assert result.alert.escalated == true
      assert result.alert.priority == 1
    end

    test "triggers incident response when configured" do
      alert = %{
        id: "incident-123",
        type: :monitoring_failure,
        message: "System failure",
        details: %{},
        timestamp: DateTime.utc_now()
      }

      monitor_config = %{
        id: "test-perimeter",
        incident_response: true,
        incident_response_config: %{
          auto_remediate: true
        }
      }

      assert {:ok, result} = AlertingEngine.process_critical_alert(alert, monitor_config)
      assert result.alert.severity == :critical
    end
  end

  describe "send_webhook_with_retry/3" do
    @tag :integration
    test "retries failed webhook requests" do
      # This would require a mock HTTP server in production tests
      # For now, we test that the function exists and handles invalid URLs

      url = "http://invalid.local/webhook"
      payload = %{test: "data"}

      # Should fail but not crash
      assert {:error, _} = AlertingEngine.send_webhook_with_retry(url, payload, 1)
    end
  end

  describe "alert generation helpers" do
    test "generates proper alert structure for vulnerabilities" do
      changes = %{
        vulnerabilities: %{
          new: [%{severity: :critical, identifier: "CVE-2024-001"}],
          stats: %{net_change: 1}
        }
      }

      alerts = AlertingEngine.analyze_changes(changes, %{})

      assert [alert | _] = alerts
      assert alert.type == :vulnerability
      assert alert.severity == :critical
      assert alert.id =~ "alert_"
      assert %DateTime{} = alert.timestamp
      assert is_map(alert.details)
    end

    test "generates proper alert structure for exposure changes" do
      changes = %{
        exposure: %{
          delta: 25,
          severity: :high,
          previous_score: 50,
          current_score: 75
        }
      }

      alerts = AlertingEngine.analyze_changes(changes, %{})

      assert [alert | _] = alerts
      assert alert.type == :exposure_change
      assert alert.details.delta == 25
      assert alert.details.percent_change != nil
    end

    test "enriches alerts with monitor context" do
      changes = %{
        vulnerabilities: %{
          new: [%{severity: :high}],
          stats: %{net_change: 1}
        }
      }

      monitor_config = %{
        id: "prod-perimeter",
        name: "Production",
        environment: "production",
        organization: "ACME Corp",
        tags: ["critical", "monitored"]
      }

      alerts = AlertingEngine.analyze_changes(changes, monitor_config)

      assert [alert | _] = alerts
      assert alert.perimeter_id == "prod-perimeter"
      assert alert.monitor_name == "Production"
      assert alert.environment == "production"
      assert alert.context.organization == "ACME Corp"
      assert "critical" in alert.context.tags
    end
  end
end
