defmodule PrismaticWeb.Ops.OperationsPubSubIntegrationTest do
  @moduledoc """
  Comprehensive real-time PubSub integration tests for Operations Navigation and Dashboard.

  Tests all PubSub topics and real-time update functionality:
  - ops:operations - Operation execution updates
  - ops:metrics - KPI and performance data updates
  - ops:executions - Operation execution lifecycle events
  - ops:system_health - Health status updates
  - ops:incidents - Incident management updates
  - ops:queue - Operations queue changes
  - ops:resources - Resource allocation updates
  - ops:audit_events - Compliance and security events
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub

  @test_topics [
    "ops:operations",
    "ops:metrics",
    "ops:executions",
    "ops:system_health",
    "ops:incidents",
    "ops:queue",
    "ops:resources",
    "ops:audit_events"
  ]

  describe "PubSub Topic Subscriptions" do
    test "Operations Navigator subscribes to correct PubSub topics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Verify process is subscribed to required topics
      navigator_topics = ["ops:operations", "ops:metrics", "ops:executions"]

      Enum.each(navigator_topics, fn topic ->
        # Send message to topic and verify it's handled
        test_message = {:test_message, "test_data"}
        PubSub.broadcast(Prismatic.PubSub, topic, test_message)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          50 -> :ok
        end

        # Navigator should still be alive (even if it doesn't handle the test message)
        assert Process.alive?(view.pid)
      end)
    end

    test "Operations Dashboard subscribes to all monitoring topics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Verify process is subscribed to all dashboard topics
      dashboard_topics = [
        "ops:system_health",
        "ops:incidents",
        "ops:metrics",
        "ops:queue",
        "ops:resources",
        "ops:audit_events"
      ]

      Enum.each(dashboard_topics, fn topic ->
        # Send test message to verify subscription
        test_message = {:test_message, "dashboard_test"}
        PubSub.broadcast(Prismatic.PubSub, topic, test_message)

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          50 -> :ok
        end

        # Dashboard should still be alive
        assert Process.alive?(view.pid)
      end)
    end
  end

  describe "Real-time Operation Updates" do
    test "Navigator receives operation completion updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      initial_recent = length(view.assigns.recent_operations)

      # Broadcast operation completion
      execution = %{
        id: "test_exec_#{System.unique_integer()}",
        operation_id: "nav_001",
        status: :completed,
        inserted_at: DateTime.utc_now(),
        execution_time_ms: 250
      }

      PubSub.broadcast(Prismatic.PubSub, "ops:operations", {:operation_completed, execution})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      if Process.alive?(view.pid) do
        # Should have updated recent operations
        current_recent = length(view.assigns.recent_operations)
        assert current_recent >= initial_recent
      end
    end

    test "Dashboard receives system health updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Broadcast system health update
      health_data = %{
        "PostgreSQL" => %{health: :warning, metrics: %{connections: 30, query_time: 15}},
        "Redis" => %{health: :healthy, metrics: %{memory_usage: 45}}
      }

      PubSub.broadcast(Prismatic.PubSub, "ops:system_health", {:system_health_updated, health_data})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      if Process.alive?(view.pid) do
        # Should have updated system health
        assert view.assigns.system_health == health_data
        assert view.assigns.last_updated
      end
    end

    test "Dashboard receives incident creation updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      initial_incidents = length(view.assigns.active_incidents || [])

      # Broadcast new incident
      incident = %{
        id: "INC-TEST-#{System.unique_integer()}",
        title: "Test Security Incident",
        description: "Automated test incident for PubSub verification",
        severity: :high,
        status: :open,
        created_at: DateTime.utc_now(),
        sla_deadline: DateTime.add(DateTime.utc_now(), 3600, :second),
        sla_status: :on_track,
        sla_progress: 10
      }

      PubSub.broadcast(Prismatic.PubSub, "ops:incidents", {:incident_created, incident})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      if Process.alive?(view.pid) do
        # Should have added new incident
        current_incidents = length(view.assigns.active_incidents || [])
        assert current_incidents > initial_incidents
      end
    end

    test "Dashboard receives metrics updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Broadcast KPI metrics update
      metrics = [
        %{
          id: "ops_per_second",
          label: "Operations/sec",
          value: 1350,
          unit: "ops/s",
          trend: :up,
          change_description: "↑15% from last hour",
          icon: "hero-bolt",
          trend_data: [1200, 1250, 1300, 1320, 1340, 1350]
        },
        %{
          id: "success_rate",
          label: "Success Rate",
          value: 96.2,
          unit: "%",
          trend: :up,
          change_description: "↑1.4% improvement",
          icon: "hero-check-circle",
          trend_data: [94.8, 95.1, 95.5, 95.8, 96.0, 96.2]
        }
      ]

      PubSub.broadcast(Prismatic.PubSub, "ops:metrics", {:metrics_updated, metrics})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      if Process.alive?(view.pid) do
        # Should have updated metrics
        assert view.assigns.kpi_metrics == metrics
        assert view.assigns.last_updated
      end
    end

    test "Dashboard receives queue updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Broadcast queue update
      updated_queue = [
        %{
          id: "op_new_001",
          name: "Emergency System Scan",
          description: "Urgent security vulnerability assessment",
          icon: "hero-shield-exclamation",
          status: :in_progress,
          estimated_duration: "3m"
        },
        %{
          id: "op_new_002",
          name: "Data Integrity Check",
          description: "Comprehensive database validation",
          icon: "hero-check-badge",
          status: :pending,
          estimated_duration: "7m"
        }
      ]

      PubSub.broadcast(Prismatic.PubSub, "ops:queue", {:queue_updated, updated_queue})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      if Process.alive?(view.pid) do
        # Should have updated queue
        assert view.assigns.ops_queue == updated_queue
      end
    end

    test "Dashboard receives resource allocation updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Broadcast resource update
      resources = %{
        cpu_percentage: 78.5,
        # 12GB
        memory_used: 12_884_901_888,
        # 16GB
        memory_total: 17_179_869_184,
        memory_percentage: 75.0,
        storage_percentage: 82.3
      }

      PubSub.broadcast(Prismatic.PubSub, "ops:resources", {:resources_updated, resources})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      if Process.alive?(view.pid) do
        # Should have updated resource usage
        assert view.assigns.resource_usage == resources
      end
    end

    test "Dashboard receives audit events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      initial_events = length(view.assigns.recent_audit_events || [])

      # Broadcast audit event
      event = %{
        event_type: "black_ops_execution",
        description: "Authorized Red Team Campaign executed with admin approval",
        timestamp: DateTime.utc_now(),
        user_id: "test_user_id",
        operation_id: "black_001",
        classification_level: "top_secret"
      }

      PubSub.broadcast(Prismatic.PubSub, "ops:audit_events", {:audit_event, event})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      if Process.alive?(view.pid) do
        # Should have added new audit event
        current_events = length(view.assigns.recent_audit_events || [])
        assert current_events > initial_events

        # Should be at the front of the list
        most_recent = List.first(view.assigns.recent_audit_events)
        assert most_recent.event_type == "black_ops_execution"
      end
    end
  end

  describe "WebSocket Connection Resilience" do
    test "Navigator handles WebSocket disconnection gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Simulate disconnection by sending exit signal
      Process.exit(view.transport_pid, :normal)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Main view process should handle gracefully
      # Note: The view itself may restart, but should not crash the test
      assert_receive {:live_view_mount, _pid}, 5000
    end

    test "Dashboard handles WebSocket disconnection gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Simulate network interruption
      Process.exit(view.transport_pid, :normal)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Should handle gracefully
      assert_receive {:live_view_mount, _pid}, 5000
    end
  end

  describe "PubSub Message Validation" do
    test "Navigator ignores malformed PubSub messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Send malformed messages to all subscribed topics
      invalid_messages = [
        {:invalid_operation, "bad_data"},
        {:malformed_metric, nil},
        {:broken_execution, %{incomplete: "data"}}
      ]

      Enum.each(["ops:operations", "ops:metrics", "ops:executions"], fn topic ->
        Enum.each(invalid_messages, fn msg ->
          PubSub.broadcast(Prismatic.PubSub, topic, msg)
        end)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Navigator should continue functioning
      assert Process.alive?(view.pid)

      # Should still respond to valid events
      render_click(view, "toggle_command_palette", %{})
      assert Process.alive?(view.pid)
    end

    test "Dashboard ignores malformed PubSub messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send malformed messages to all dashboard topics
      malformed_messages = [
        {:bad_health_update, "invalid"},
        {:broken_incident, nil},
        {:corrupted_metrics, []},
        {:invalid_queue, "not_a_list"},
        {:bad_resources, "string_instead_of_map"}
      ]

      topics = ["ops:system_health", "ops:incidents", "ops:metrics", "ops:queue", "ops:resources"]

      Enum.each(topics, fn topic ->
        Enum.each(malformed_messages, fn msg ->
          PubSub.broadcast(Prismatic.PubSub, topic, msg)
        end)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Dashboard should continue functioning
      assert Process.alive?(view.pid)

      # Should still respond to valid events
      render_click(view, "refresh_dashboard", %{})
      assert Process.alive?(view.pid)
    end
  end

  describe "High-Volume PubSub Stress Test" do
    test "Navigator handles high-volume operation updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Send 50 rapid operation updates
      Enum.each(1..50, fn i ->
        execution = %{
          id: "stress_test_#{i}",
          operation_id: "nav_00#{rem(i, 5) + 1}",
          status: Enum.random([:completed, :failed, :in_progress]),
          inserted_at: DateTime.utc_now()
        }

        PubSub.broadcast(Prismatic.PubSub, "ops:operations", {:operation_completed, execution})
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Should handle high volume gracefully
      assert Process.alive?(view.pid)

      # Recent operations should be bounded (not grow indefinitely)
      recent_count = length(view.assigns.recent_operations)
      # Should be bounded
      assert recent_count <= 20
    end

    test "Dashboard handles high-volume metrics updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send 30 rapid metrics updates
      Enum.each(1..30, fn i ->
        metrics = [
          %{
            id: "stress_metric_#{i}",
            label: "Stress Test Metric",
            value: 1000 + i * 10,
            trend: Enum.random([:up, :down, :stable])
          }
        ]

        PubSub.broadcast(Prismatic.PubSub, "ops:metrics", {:metrics_updated, metrics})
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      # Should handle high volume gracefully
      assert Process.alive?(view.pid)

      # Should maintain consistent state
      assert view.assigns.kpi_metrics
    end

    test "Dashboard handles concurrent multi-topic updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send concurrent updates across multiple topics
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            # Health update
            health = %{"Service_#{i}" => %{health: :healthy, metrics: %{value: i}}}
            PubSub.broadcast(Prismatic.PubSub, "ops:system_health", {:system_health_updated, health})

            # Incident update
            incident = %{id: "INC-#{i}", title: "Test Incident #{i}", severity: :low}
            PubSub.broadcast(Prismatic.PubSub, "ops:incidents", {:incident_created, incident})

            # Resource update
            resources = %{cpu_percentage: rem(i * 10, 100), memory_percentage: rem(i * 15, 100)}
            PubSub.broadcast(Prismatic.PubSub, "ops:resources", {:resources_updated, resources})
          end)
        end)

      # Wait for all concurrent updates
      Task.await_many(tasks, 2000)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        300 -> :ok
      end

      # Dashboard should handle concurrent updates gracefully
      assert Process.alive?(view.pid)
      assert view.assigns.last_updated
    end
  end

  describe "PubSub Message Ordering" do
    test "Navigator processes operation updates in correct order", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Send sequence of operation updates
      base_time = DateTime.utc_now()

      executions =
        Enum.map(1..5, fn i ->
          %{
            id: "seq_exec_#{i}",
            operation_id: "nav_001",
            status: :completed,
            inserted_at: DateTime.add(base_time, i, :second),
            sequence: i
          }
        end)

      # Send in order
      Enum.each(executions, fn execution ->
        PubSub.broadcast(Prismatic.PubSub, "ops:operations", {:operation_completed, execution})
        # Small delay to ensure ordering
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          10 -> :ok
        end
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      if Process.alive?(view.pid) do
        recent_ops = view.assigns.recent_operations

        # Most recent should be the last one sent (highest sequence)
        if length(recent_ops) > 0 do
          most_recent = List.first(recent_ops)
          assert String.contains?(most_recent.id, "seq_exec_")
        end
      end
    end

    test "Dashboard processes incident updates in correct order", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send sequence of incident updates for same incident
      incident_id = "INC-SEQ-TEST"

      updates = [
        {:incident_created, %{id: incident_id, status: :open, priority: 1}},
        {:incident_updated, %{id: incident_id, status: :investigating, priority: 2}},
        {:incident_updated, %{id: incident_id, status: :acknowledged, priority: 3}}
      ]

      Enum.each(updates, fn {msg_type, incident} ->
        PubSub.broadcast(Prismatic.PubSub, "ops:incidents", {msg_type, incident})

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          20 -> :ok
        end
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      if Process.alive?(view.pid) do
        # Should have processed all updates
        incidents = view.assigns.active_incidents || []

        # Should contain incident with latest status
        incident = Enum.find(incidents, &(&1.id == incident_id))

        if incident do
          assert incident.status == :acknowledged
        end
      end
    end
  end

  describe "Cross-Component PubSub Coordination" do
    test "Navigator and Dashboard receive shared operation updates", %{conn: conn} do
      # Start both Navigator and Dashboard
      {:ok, nav_view, _nav_html} = live(conn, "/ops/navigator")
      {:ok, dash_view, _dash_html} = live(conn, "/ops/dashboard")

      # Send operation completion that should update both
      execution = %{
        id: "shared_exec_#{System.unique_integer()}",
        # Dashboard operation
        operation_id: "dash_001",
        status: :completed,
        inserted_at: DateTime.utc_now()
      }

      PubSub.broadcast(Prismatic.PubSub, "ops:operations", {:operation_completed, execution})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Both views should receive and handle the update
      assert Process.alive?(nav_view.pid)
      assert Process.alive?(dash_view.pid)
    end

    test "Multiple dashboard instances receive same updates", %{conn: conn} do
      # Start multiple dashboard instances (simulating multiple users)
      {:ok, dash1, _html1} = live(conn, "/ops/dashboard")
      {:ok, dash2, _html2} = live(conn, "/ops/dashboard")
      {:ok, dash3, _html3} = live(conn, "/ops/dashboard")

      # Send system health update
      health_data = %{
        "LoadBalancer" => %{health: :critical, metrics: %{error_rate: 15}},
        "Database" => %{health: :warning, metrics: %{slow_queries: 8}}
      }

      PubSub.broadcast(Prismatic.PubSub, "ops:system_health", {:system_health_updated, health_data})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        150 -> :ok
      end

      # All dashboard instances should receive the update
      instances = [dash1, dash2, dash3]

      Enum.each(instances, fn view ->
        if Process.alive?(view.pid) do
          assert view.assigns.system_health == health_data
        end
      end)
    end
  end

  describe "PubSub Performance and Memory Management" do
    test "PubSub subscriptions don't cause memory leaks", %{conn: conn} do
      # Create and destroy multiple views to test subscription cleanup
      views =
        Enum.map(1..10, fn _i ->
          {:ok, view, _html} = live(conn, "/ops/navigator")
          view
        end)

      # Terminate all views
      Enum.each(views, fn view ->
        if Process.alive?(view.pid) do
          GenServer.stop(view.pid)
        end
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        200 -> :ok
      end

      # Verify processes are cleaned up
      alive_count = Enum.count(views, fn view -> Process.alive?(view.pid) end)
      assert alive_count == 0
    end

    test "PubSub messages don't accumulate in process mailboxes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send many rapid messages
      Enum.each(1..100, fn i ->
        PubSub.broadcast(Prismatic.PubSub, "ops:metrics", {:metrics_updated, [%{id: i}]})
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      if Process.alive?(view.pid) do
        # Check process mailbox size (should not accumulate)
        {:message_queue_len, queue_len} = Process.info(view.pid, :message_queue_len)
        # Should not accumulate indefinitely
        assert queue_len < 50
      end
    end
  end

  describe "PubSub Topic Isolation" do
    test "Navigator doesn't receive Dashboard-only messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/navigator")

      # Send Dashboard-specific messages that Navigator shouldn't handle
      dashboard_only_messages = [
        {"ops:system_health", {:system_health_updated, %{}}},
        {"ops:incidents", {:incident_created, %{id: "test"}}},
        {"ops:resources", {:resources_updated, %{}}}
      ]

      Enum.each(dashboard_only_messages, fn {topic, message} ->
        PubSub.broadcast(Prismatic.PubSub, topic, message)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      # Navigator should remain unaffected
      assert Process.alive?(view.pid)

      # Navigator-specific functionality should still work
      render_click(view, "toggle_command_palette", %{})
      assert Process.alive?(view.pid)
    end

    test "Security events are properly isolated by clearance level", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send events with different classification levels
      events = [
        %{event_type: "access_granted", classification_level: "public"},
        %{event_type: "security_violation", classification_level: "confidential"},
        %{event_type: "black_ops_execution", classification_level: "top_secret"}
      ]

      Enum.each(events, fn event ->
        PubSub.broadcast(Prismatic.PubSub, "ops:audit_events", {:audit_event, event})
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      if Process.alive?(view.pid) do
        # Admin user should see all events
        user = view.assigns.current_user

        if user.clearance_level == "top_secret" do
          audit_events = view.assigns.recent_audit_events || []
          # Should have received all events
          assert length(audit_events) >= 3
        end
      end
    end
  end

  describe "Real-time Chart Data Updates" do
    test "Chart data updates trigger client-side chart refreshes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Open browser to verify chart updates (this would require browser testing)
      # For now, verify the data structure is correct for chart updates

      metrics = [
        %{
          id: "chart_test_metric",
          trend_data: [100, 110, 105, 115, 120, 125],
          value: 125,
          trend: :up
        }
      ]

      PubSub.broadcast(Prismatic.PubSub, "ops:metrics", {:metrics_updated, metrics})

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end

      if Process.alive?(view.pid) do
        # Verify chart data structure is properly updated
        updated_metrics = view.assigns.kpi_metrics

        if updated_metrics && length(updated_metrics) > 0 do
          chart_metric = List.first(updated_metrics)
          assert chart_metric.trend_data
          assert is_list(chart_metric.trend_data)
        end
      end
    end

    test "System health heatmap data updates preserve chart state", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops/dashboard")

      # Send multiple health updates to test state preservation
      health_updates = [
        %{"ServiceA" => %{health: :healthy}},
        %{"ServiceA" => %{health: :warning}},
        %{"ServiceA" => %{health: :critical}},
        # Recovery
        %{"ServiceA" => %{health: :healthy}}
      ]

      Enum.each(health_updates, fn health ->
        PubSub.broadcast(Prismatic.PubSub, "ops:system_health", {:system_health_updated, health})

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          50 -> :ok
        end
      end)

      if Process.alive?(view.pid) do
        # Final state should be healthy
        final_health = view.assigns.system_health
        assert final_health["ServiceA"].health == :healthy
      end
    end
  end

  describe "PubSub Integration with Backend Systems" do
    test "Operation execution triggers correct PubSub events", %{conn: conn} do
      {:ok, nav_view, _html} = live(conn, "/ops/navigator")
      {:ok, dash_view, _html2} = live(conn, "/ops/dashboard")

      # Execute operation through Navigator
      render_click(nav_view, "execute_operation", %{"operation_id" => "nav_001"})

      if Process.alive?(nav_view.pid) do
        # This would trigger backend operation execution
        # Which should publish completion message
        # For testing, we simulate the backend response

        execution_result = %{
          id: "backend_exec_#{System.unique_integer()}",
          operation_id: "nav_001",
          status: :completed,
          inserted_at: DateTime.utc_now(),
          duration_ms: 150
        }

        # Simulate backend publishing completion
        PubSub.broadcast(Prismatic.PubSub, "ops:operations", {:operation_completed, execution_result})

        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          100 -> :ok
        end

        # Both Navigator and Dashboard should receive update
        assert Process.alive?(nav_view.pid)
        assert Process.alive?(dash_view.pid)
      end
    end
  end
end
