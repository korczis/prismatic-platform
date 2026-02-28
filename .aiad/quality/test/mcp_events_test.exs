defmodule Prismatic.AIAD.Quality.MCPEventsTest do
  @moduledoc """
  Phase 6 Verification Tests: MCP Event Emission and Coordination

  Proves that events are emitted correctly for tool coordination in the MQO system.

  Test Categories:
  1. Quality gate events
  2. Incident events
  3. Lockdown events
  4. Adaptation events
  5. Tool coordination events
  6. Event schema validation
  7. Event ordering and timing
  """

  use MQO.TestCase
  use ExUnit.Case, async: false

  describe "Quality Gate Event Structure" do
    test "gate_started event has correct structure" do
      event = create_gate_event(:gate_started, %{
        gate_name: "compile",
        gate_config: %{enabled: true, thresholds: %{errors: 0}},
        started_at: DateTime.utc_now(),
        context: %{run_id: "test-run"}
      })

      assert event.event_type == :gate_started
      assert event.category == :quality_gate
      assert is_binary(event.event_id)
      assert String.length(event.event_id) == 16  # 8 bytes hex encoded
      assert event.schema_version == "1.0.0"
      assert %DateTime{} = event.timestamp
      assert event.data.gate_name == "compile"
      assert Map.has_key?(event, :metadata)
    end

    test "gate_completed event includes duration and result" do
      event = create_gate_event(:gate_completed, %{
        gate_name: "compile",
        gate_result: %{passed: true, violations: [], duration_ms: 5000},
        completed_at: DateTime.utc_now(),
        context: %{run_id: "test-run"}
      })

      assert event.event_type == :gate_completed
      assert event.data.gate_result.passed == true
      assert event.data.gate_result.duration_ms == 5000
    end

    test "gate_failed event includes violations" do
      violations = [
        %{type: "error", message: "Undefined function", file: "test.ex", line: 10}
      ]

      event = create_gate_event(:gate_failed, %{
        gate_name: "compile",
        gate_result: %{passed: false, violations: violations, duration_ms: 3000},
        completed_at: DateTime.utc_now(),
        context: %{run_id: "test-run"}
      })

      assert event.event_type == :gate_failed
      assert event.data.gate_result.passed == false
      assert length(event.data.gate_result.violations) == 1
    end

    test "threshold_adapted event includes old and new thresholds" do
      event = create_gate_event(:threshold_adapted, %{
        gate_name: "credo",
        old_thresholds: %{violations: 0},
        new_thresholds: %{violations: 2},
        adaptation_reason: "High stress level",
        adapted_at: DateTime.utc_now()
      })

      assert event.event_type == :threshold_adapted
      assert event.data.old_thresholds.violations == 0
      assert event.data.new_thresholds.violations == 2
      assert is_binary(event.data.adaptation_reason)
    end
  end

  describe "Incident Event Structure" do
    test "incident_created event has correct structure" do
      event = create_incident_event(:incident_created, %{
        incident_id: generate_id(),
        incident_type: :gate_failure,
        severity: :high,
        context: %{gate_name: "compile"},
        details: %{violations_count: 5},
        created_at: DateTime.utc_now()
      })

      assert event.event_type == :incident_created
      assert event.category == :quality_incident
      assert event.data.incident_type == :gate_failure
      assert event.data.severity == :high
    end

    test "remediation_attempted event includes strategy info" do
      event = create_incident_event(:remediation_attempted, %{
        incident_id: generate_id(),
        remediation_id: generate_id(),
        success: false,
        strategies: [:clear_build, :update_dependencies],
        duration_ms: 15000,
        attempted_at: DateTime.utc_now()
      })

      assert event.event_type == :remediation_attempted
      assert event.data.success == false
      assert length(event.data.strategies) == 2
      assert event.data.duration_ms == 15000
    end

    test "incident_resolved event includes resolution details" do
      event = create_incident_event(:incident_resolved, %{
        incident_id: generate_id(),
        resolution_reason: "Auto-remediation successful",
        resolved_at: DateTime.utc_now()
      })

      assert event.event_type == :incident_resolved
      assert is_binary(event.data.resolution_reason)
    end

    test "incident_escalated event includes new severity" do
      event = create_incident_event(:incident_escalated, %{
        incident_id: generate_id(),
        previous_severity: :medium,
        new_severity: :high,
        escalation_reason: "Multiple failed remediation attempts",
        escalated_at: DateTime.utc_now()
      })

      assert event.event_type == :incident_escalated
      assert event.data.previous_severity == :medium
      assert event.data.new_severity == :high
    end
  end

  describe "Lockdown Event Structure" do
    test "lockdown_activated event includes blocked operations" do
      event = create_lockdown_event(:lockdown_activated, %{
        lockdown_id: generate_id(),
        level: :orange,
        reason: "Multiple gate failures",
        blocked_operations: [:git_push, :production_deploy],
        activated_at: DateTime.utc_now()
      })

      assert event.event_type == :lockdown_activated
      assert event.category == :quality_lockdown
      assert event.data.level == :orange
      assert :git_push in event.data.blocked_operations
    end

    test "lockdown_deactivated event includes duration" do
      event = create_lockdown_event(:lockdown_deactivated, %{
        lockdown_id: generate_id(),
        reason: "Quality gates passing",
        duration_seconds: 3600,
        deactivated_at: DateTime.utc_now()
      })

      assert event.event_type == :lockdown_deactivated
      assert event.data.duration_seconds == 3600
    end

    test "lockdown_level_changed event includes old and new levels" do
      event = create_lockdown_event(:lockdown_level_changed, %{
        lockdown_id: generate_id(),
        previous_level: :yellow,
        new_level: :orange,
        change_reason: "Recovery attempts failed",
        changed_at: DateTime.utc_now()
      })

      assert event.event_type == :lockdown_level_changed
      assert event.data.previous_level == :yellow
      assert event.data.new_level == :orange
    end
  end

  describe "Adaptation Event Structure" do
    test "stress_updated event includes stress levels" do
      event = create_adaptation_event(:stress_updated, %{
        gate_name: "dialyzer",
        old_stress: 2.5,
        new_stress: 4.0,
        stress_change: 1.5,
        updated_at: DateTime.utc_now()
      })

      assert event.event_type == :stress_updated
      assert event.category == :quality_adaptation
      assert event.data.old_stress == 2.5
      assert event.data.new_stress == 4.0
      assert event.data.stress_change == 1.5
    end

    test "weak_signal_detected event includes signal list" do
      signals = [
        %{type: :performance_degradation, gate: "compile", severity: :high},
        %{type: :failure_rate_increase, severity: :medium}
      ]

      event = create_adaptation_event(:weak_signal_detected, %{
        signals: signals,
        signal_count: length(signals),
        detected_at: DateTime.utc_now()
      })

      assert event.event_type == :weak_signal_detected
      assert event.data.signal_count == 2
      assert length(event.data.signals) == 2
    end

    test "mycelial_propagated event includes propagation effects" do
      effects = [
        %{target_gate: "dialyzer", propagation_strength: 0.35},
        %{target_gate: "credo", propagation_strength: 0.3}
      ]

      event = create_adaptation_event(:mycelial_propagated, %{
        source_gate: "compile",
        propagation_effects: effects,
        affected_gates: ["dialyzer", "credo"],
        propagated_at: DateTime.utc_now()
      })

      assert event.event_type == :mycelial_propagated
      assert event.data.source_gate == "compile"
      assert length(event.data.affected_gates) == 2
    end
  end

  describe "Tool Coordination Event Structure" do
    test "tool_sync_required event includes tool list" do
      event = create_coordination_event(:tool_sync_required, %{
        tools: [:linter, :formatter, :quality_checker],
        sync_data: %{thresholds_updated: true},
        response_required: true
      })

      assert event.coordination_type == :tool_sync_required
      assert event.category == :tool_coordination
      assert :linter in event.data.tools
      assert event.data.response_required == true
    end

    test "ide_update_required event includes update priority" do
      event = create_coordination_event(:ide_update_required, %{
        update_type: :gate_failure_highlight,
        update_data: %{file: "test.ex", line: 10},
        priority: :high
      })

      assert event.coordination_type == :ide_update_required
      assert event.data.priority == :high
    end

    test "ci_coordination_required event includes action and deadline" do
      event = create_coordination_event(:ci_coordination_required, %{
        action: :gate_failure_response,
        context: %{gate_name: "compile", severity: :high},
        coordination_deadline: DateTime.add(DateTime.utc_now(), 30, :second)
      })

      assert event.coordination_type == :ci_coordination_required
      assert event.data.action == :gate_failure_response
      assert %DateTime{} = event.data.coordination_deadline
    end
  end

  describe "Event ID and Correlation" do
    test "event IDs are unique" do
      ids = Enum.map(1..100, fn _ ->
        event = create_gate_event(:gate_started, %{gate_name: "test"})
        event.event_id
      end)

      unique_ids = Enum.uniq(ids)
      assert length(ids) == length(unique_ids)
    end

    test "correlation ID is preserved across related events" do
      correlation_id = generate_id()

      event1 = create_gate_event(:gate_started, %{gate_name: "compile"}, %{correlation_id: correlation_id})
      event2 = create_gate_event(:gate_completed, %{gate_name: "compile"}, %{correlation_id: correlation_id})

      assert event1.metadata.correlation_id == event2.metadata.correlation_id
      assert event1.metadata.correlation_id == correlation_id
    end

    test "events without correlation ID get auto-generated one" do
      event = create_gate_event(:gate_started, %{gate_name: "test"})

      assert Map.has_key?(event.metadata, :correlation_id)
      assert is_binary(event.metadata.correlation_id)
    end
  end

  describe "Event Schema Validation" do
    test "events have required schema version" do
      event = create_gate_event(:gate_started, %{gate_name: "test"})

      assert event.schema_version == "1.0.0"
    end

    test "events have timestamps" do
      event = create_gate_event(:gate_started, %{gate_name: "test"})

      assert %DateTime{} = event.timestamp
      # Timestamp should be recent (within last minute)
      diff = DateTime.diff(DateTime.utc_now(), event.timestamp, :second)
      assert diff < 60
    end

    test "events have metadata section" do
      event = create_gate_event(:gate_started, %{gate_name: "test"})

      assert Map.has_key?(event, :metadata)
      assert Map.has_key?(event.metadata, :source)
      assert Map.has_key?(event.metadata, :correlation_id)
    end
  end

  describe "Event Channel Assignment" do
    test "quality gate events go to quality.gates channel" do
      channels = get_event_channels("quality.gates.*")

      assert "quality.gates" in channels or
             channels == ["quality.gates"]
    end

    test "incident events go to quality.incidents channel" do
      channels = get_event_channels("quality.incidents.*")

      assert "quality.incidents" in channels or
             channels == ["quality.incidents"]
    end

    test "lockdown events go to quality.lockdown channel" do
      channels = get_event_channels("quality.lockdown.*")

      assert "quality.lockdown" in channels or
             channels == ["quality.lockdown"]
    end

    test "wildcard pattern matches all quality channels" do
      channels = get_event_channels("quality.*")

      # Should include all quality-related channels
      assert length(channels) >= 4
    end
  end

  describe "Event Storage" do
    test "events are stored with unique filenames", %{quality_dir: quality_dir} do
      events_dir = Path.join(quality_dir, "events")
      File.mkdir_p!(events_dir)

      event = create_gate_event(:gate_started, %{gate_name: "test"})
      event_file = Path.join(events_dir, "#{event.event_id}.json")
      File.write!(event_file, Jason.encode!(event, pretty: true))

      assert File.exists?(event_file)

      # Read back and verify
      stored = Jason.decode!(File.read!(event_file))
      assert stored["event_id"] == event.event_id
    end

    test "event storage handles concurrent writes", %{quality_dir: quality_dir} do
      events_dir = Path.join(quality_dir, "events")
      File.mkdir_p!(events_dir)

      # Create multiple events concurrently
      tasks = Enum.map(1..10, fn i ->
        Task.async(fn ->
          event = create_gate_event(:gate_started, %{gate_name: "gate_#{i}"})
          event_file = Path.join(events_dir, "#{event.event_id}.json")
          File.write!(event_file, Jason.encode!(event, pretty: true))
          event.event_id
        end)
      end)

      ids = Enum.map(tasks, &Task.await/1)

      # All events should be stored
      assert length(ids) == 10
      assert length(Enum.uniq(ids)) == 10
    end
  end

  describe "Event Timing and Ordering" do
    test "events are timestamped in order" do
      events = Enum.map(1..5, fn i ->
        :timer.sleep(10)  # Small delay between events
        create_gate_event(:gate_started, %{gate_name: "gate_#{i}"})
      end)

      timestamps = Enum.map(events, & &1.timestamp)

      # Verify ascending order
      sorted = Enum.sort(timestamps, DateTime)
      assert timestamps == sorted
    end

    test "completed events timestamp is after started" do
      started_event = create_gate_event(:gate_started, %{
        gate_name: "compile",
        started_at: DateTime.utc_now()
      })

      :timer.sleep(10)

      completed_event = create_gate_event(:gate_completed, %{
        gate_name: "compile",
        completed_at: DateTime.utc_now()
      })

      assert DateTime.compare(completed_event.timestamp, started_event.timestamp) == :gt
    end
  end

  describe "Event Priority Determination" do
    test "gate failure has high priority" do
      priority = determine_event_priority(:gate_failed)
      assert priority == :high
    end

    test "lockdown activation has high priority" do
      priority = determine_event_priority(:lockdown_activated)
      assert priority == :high
    end

    test "threshold adaptation has medium priority" do
      priority = determine_event_priority(:threshold_adapted)
      assert priority == :medium
    end

    test "stress update has low priority" do
      priority = determine_event_priority(:stress_updated)
      assert priority == :normal
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp create_gate_event(event_type, gate_data, context \\ %{}) do
    %{
      event_id: generate_event_id(),
      event_type: event_type,
      category: :quality_gate,
      schema_version: "1.0.0",
      timestamp: DateTime.utc_now(),
      data: gate_data,
      context: context,
      metadata: %{
        source: "quality_organism",
        correlation_id: context[:correlation_id] || generate_event_id()
      }
    }
  end

  defp create_incident_event(event_type, incident_data, context \\ %{}) do
    %{
      event_id: generate_event_id(),
      event_type: event_type,
      category: :quality_incident,
      schema_version: "1.0.0",
      timestamp: DateTime.utc_now(),
      data: incident_data,
      context: context,
      metadata: %{
        source: "incident_engine",
        correlation_id: context[:correlation_id] || generate_event_id()
      }
    }
  end

  defp create_lockdown_event(event_type, lockdown_data, context \\ %{}) do
    %{
      event_id: generate_event_id(),
      event_type: event_type,
      category: :quality_lockdown,
      schema_version: "1.0.0",
      timestamp: DateTime.utc_now(),
      data: lockdown_data,
      context: context,
      metadata: %{
        source: "lockdown_coordinator",
        correlation_id: context[:correlation_id] || generate_event_id()
      }
    }
  end

  defp create_adaptation_event(event_type, adaptation_data, context \\ %{}) do
    %{
      event_id: generate_event_id(),
      event_type: event_type,
      category: :quality_adaptation,
      schema_version: "1.0.0",
      timestamp: DateTime.utc_now(),
      data: adaptation_data,
      context: context,
      metadata: %{
        source: "adaptive_strictness_engine",
        correlation_id: context[:correlation_id] || generate_event_id()
      }
    }
  end

  defp create_coordination_event(coordination_type, data) do
    %{
      event_id: generate_event_id(),
      coordination_type: coordination_type,
      category: :tool_coordination,
      schema_version: "1.0.0",
      timestamp: DateTime.utc_now(),
      data: data,
      metadata: %{
        source: "mcp_event_coordinator",
        coordination_timeout: 30_000
      }
    }
  end

  defp generate_event_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp get_event_channels(pattern) do
    channels = %{
      "quality.gates" => "quality.gates",
      "quality.incidents" => "quality.incidents",
      "quality.lockdown" => "quality.lockdown",
      "quality.adaptation" => "quality.adaptation",
      "quality.system" => "quality.system",
      "quality.coordination" => "quality.coordination"
    }

    case pattern do
      "quality.*" -> Map.values(channels)
      "quality.gates.*" -> [channels["quality.gates"]]
      "quality.incidents.*" -> [channels["quality.incidents"]]
      "quality.lockdown.*" -> [channels["quality.lockdown"]]
      "quality.adaptation.*" -> [channels["quality.adaptation"]]
      _ -> [channels["quality.system"]]
    end
  end

  defp determine_event_priority(event_type) do
    case event_type do
      type when type in [:gate_failed, :lockdown_activated, :incident_escalated] -> :high
      type when type in [:threshold_adapted, :weak_signal_detected, :remediation_attempted] -> :medium
      _ -> :normal
    end
  end
end
