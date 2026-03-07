defmodule PrismaticCrisisIntelligence.CrisisSystemBridgeTest do
  use ExUnit.Case, async: true

  alias PrismaticCrisisIntelligence.CrisisSystemBridge

  defp unique_name do
    :"test_bridge_#{System.unique_integer([:positive])}"
  end

  defp start_bridge(_context) do
    name = unique_name()
    {:ok, pid} = CrisisSystemBridge.start_link(name: name)
    %{bridge: name, pid: pid}
  end

  describe "start_link/1" do
    test "starts with default options" do
      name = unique_name()
      assert {:ok, pid} = CrisisSystemBridge.start_link(name: name)
      assert Process.alive?(pid)
    end

    test "starts with custom name" do
      name = unique_name()
      assert {:ok, pid} = CrisisSystemBridge.start_link(name: name)
      assert Process.whereis(name) == pid
    end

    test "returns error when already started with same name" do
      name = unique_name()
      {:ok, pid} = CrisisSystemBridge.start_link(name: name)
      assert {:error, {:already_started, ^pid}} = CrisisSystemBridge.start_link(name: name)
    end
  end

  describe "forward_to_crisis/3" do
    setup :start_bridge

    test "returns ok tuple with event id", %{bridge: bridge} do
      assert {:ok, event_id} =
               CrisisSystemBridge.forward_to_crisis(bridge, :threat_detected, %{level: :high})

      assert is_binary(event_id)
      assert String.starts_with?(event_id, "evt-")
    end

    test "returns monotonically incrementing event ids", %{bridge: bridge} do
      {:ok, "evt-1"} = CrisisSystemBridge.forward_to_crisis(bridge, :alert, %{})
      {:ok, "evt-2"} = CrisisSystemBridge.forward_to_crisis(bridge, :alert, %{})
      {:ok, "evt-3"} = CrisisSystemBridge.forward_to_crisis(bridge, :alert, %{})
    end

    test "records event with intelligence_to_crisis direction", %{bridge: bridge} do
      CrisisSystemBridge.forward_to_crisis(bridge, :threat_detected, %{source: "osint"})
      {:ok, status} = CrisisSystemBridge.get_status(bridge)

      assert status.to_crisis == 1
      assert status.from_crisis == 0
    end

    test "accepts different event types", %{bridge: bridge} do
      {:ok, _} = CrisisSystemBridge.forward_to_crisis(bridge, :threat_detected, %{})
      {:ok, _} = CrisisSystemBridge.forward_to_crisis(bridge, :anomaly_flagged, %{})
      {:ok, _} = CrisisSystemBridge.forward_to_crisis(bridge, :intel_update, %{})

      {:ok, status} = CrisisSystemBridge.get_status(bridge)
      assert status.total_events == 3
      assert status.to_crisis == 3
    end

    test "handles empty payload", %{bridge: bridge} do
      assert {:ok, "evt-1"} = CrisisSystemBridge.forward_to_crisis(bridge, :test, %{})
    end
  end

  describe "receive_from_crisis/3" do
    setup :start_bridge

    test "returns ok tuple with event id", %{bridge: bridge} do
      assert {:ok, event_id} =
               CrisisSystemBridge.receive_from_crisis(bridge, :escalation, %{crisis_id: "c-1"})

      assert is_binary(event_id)
      assert String.starts_with?(event_id, "evt-")
    end

    test "records event with crisis_to_intelligence direction", %{bridge: bridge} do
      CrisisSystemBridge.receive_from_crisis(bridge, :escalation, %{severity: :critical})
      {:ok, status} = CrisisSystemBridge.get_status(bridge)

      assert status.from_crisis == 1
      assert status.to_crisis == 0
    end

    test "returns monotonically incrementing event ids", %{bridge: bridge} do
      {:ok, "evt-1"} = CrisisSystemBridge.receive_from_crisis(bridge, :escalation, %{})
      {:ok, "evt-2"} = CrisisSystemBridge.receive_from_crisis(bridge, :resolution, %{})
      {:ok, "evt-3"} = CrisisSystemBridge.receive_from_crisis(bridge, :status_change, %{})
    end

    test "handles empty payload", %{bridge: bridge} do
      assert {:ok, "evt-1"} = CrisisSystemBridge.receive_from_crisis(bridge, :test, %{})
    end
  end

  describe "get_status/1" do
    setup :start_bridge

    test "returns correct status map structure on fresh bridge", %{bridge: bridge} do
      {:ok, status} = CrisisSystemBridge.get_status(bridge)

      assert is_map(status)
      assert Map.has_key?(status, :total_events)
      assert Map.has_key?(status, :to_crisis)
      assert Map.has_key?(status, :from_crisis)
      assert Map.has_key?(status, :recent_events)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "fresh bridge has zero counts", %{bridge: bridge} do
      {:ok, status} = CrisisSystemBridge.get_status(bridge)

      assert status.total_events == 0
      assert status.to_crisis == 0
      assert status.from_crisis == 0
      assert status.recent_events == []
    end

    test "uptime_seconds is a non-negative integer", %{bridge: bridge} do
      {:ok, status} = CrisisSystemBridge.get_status(bridge)
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end
  end

  describe "bidirectional event tracking" do
    setup :start_bridge

    test "correctly counts events in both directions", %{bridge: bridge} do
      CrisisSystemBridge.forward_to_crisis(bridge, :alert_1, %{})
      CrisisSystemBridge.forward_to_crisis(bridge, :alert_2, %{})
      CrisisSystemBridge.receive_from_crisis(bridge, :escalation, %{})
      CrisisSystemBridge.forward_to_crisis(bridge, :alert_3, %{})
      CrisisSystemBridge.receive_from_crisis(bridge, :resolution, %{})

      {:ok, status} = CrisisSystemBridge.get_status(bridge)

      assert status.total_events == 5
      assert status.to_crisis == 3
      assert status.from_crisis == 2
    end

    test "event ids continue incrementing across directions", %{bridge: bridge} do
      {:ok, "evt-1"} = CrisisSystemBridge.forward_to_crisis(bridge, :a, %{})
      {:ok, "evt-2"} = CrisisSystemBridge.receive_from_crisis(bridge, :b, %{})
      {:ok, "evt-3"} = CrisisSystemBridge.forward_to_crisis(bridge, :c, %{})
      {:ok, "evt-4"} = CrisisSystemBridge.receive_from_crisis(bridge, :d, %{})
    end
  end

  describe "recent events ordering" do
    setup :start_bridge

    test "returns at most 5 recent events", %{bridge: bridge} do
      for i <- 1..10 do
        CrisisSystemBridge.forward_to_crisis(bridge, :"event_#{i}", %{index: i})
      end

      {:ok, status} = CrisisSystemBridge.get_status(bridge)
      assert length(status.recent_events) == 5
    end

    test "most recent events come first (newest first)", %{bridge: bridge} do
      CrisisSystemBridge.forward_to_crisis(bridge, :first, %{order: 1})
      CrisisSystemBridge.forward_to_crisis(bridge, :second, %{order: 2})
      CrisisSystemBridge.forward_to_crisis(bridge, :third, %{order: 3})

      {:ok, status} = CrisisSystemBridge.get_status(bridge)

      [newest | _] = status.recent_events
      assert newest.event_type == :third
    end

    test "recent events have correct structure", %{bridge: bridge} do
      CrisisSystemBridge.forward_to_crisis(bridge, :test_event, %{data: "value"})

      {:ok, status} = CrisisSystemBridge.get_status(bridge)
      [event | _] = status.recent_events

      assert event.direction == :intelligence_to_crisis
      assert event.event_type == :test_event
      assert event.payload == %{data: "value"}
      assert %DateTime{} = event.timestamp
    end
  end

  describe "event log bounding at max events (500)" do
    setup :start_bridge

    test "event log does not exceed 500 entries", %{bridge: bridge} do
      for i <- 1..550 do
        CrisisSystemBridge.forward_to_crisis(bridge, :"evt_#{i}", %{i: i})
      end

      {:ok, status} = CrisisSystemBridge.get_status(bridge)

      # total_events counts all events ever processed
      assert status.total_events == 550

      # to_crisis counts events in the bounded buffer only
      assert status.to_crisis == 500
    end

    test "oldest events are evicted when buffer is full", %{bridge: bridge} do
      for i <- 1..510 do
        CrisisSystemBridge.forward_to_crisis(bridge, :"evt_#{i}", %{i: i})
      end

      {:ok, status} = CrisisSystemBridge.get_status(bridge)

      # The most recent event should be the last one submitted
      [newest | _] = status.recent_events
      assert newest.event_type == :evt_510
    end
  end

  describe "rapid sequential events" do
    setup :start_bridge

    test "handles rapid sequential forward events without errors", %{bridge: bridge} do
      results =
        for i <- 1..100 do
          CrisisSystemBridge.forward_to_crisis(bridge, :rapid, %{seq: i})
        end

      assert Enum.all?(results, fn {:ok, id} -> String.starts_with?(id, "evt-") end)

      {:ok, status} = CrisisSystemBridge.get_status(bridge)
      assert status.total_events == 100
    end

    test "handles rapid sequential receive events without errors", %{bridge: bridge} do
      results =
        for i <- 1..100 do
          CrisisSystemBridge.receive_from_crisis(bridge, :rapid, %{seq: i})
        end

      assert Enum.all?(results, fn {:ok, id} -> String.starts_with?(id, "evt-") end)

      {:ok, status} = CrisisSystemBridge.get_status(bridge)
      assert status.total_events == 100
      assert status.from_crisis == 100
    end

    test "handles rapid mixed direction events", %{bridge: bridge} do
      for i <- 1..50 do
        CrisisSystemBridge.forward_to_crisis(bridge, :fwd, %{i: i})
        CrisisSystemBridge.receive_from_crisis(bridge, :rcv, %{i: i})
      end

      {:ok, status} = CrisisSystemBridge.get_status(bridge)
      assert status.total_events == 100
      assert status.to_crisis == 50
      assert status.from_crisis == 50
    end
  end

  describe "handle_info/2" do
    setup :start_bridge

    test "unexpected messages do not crash the process", %{bridge: bridge, pid: pid} do
      send(pid, :unexpected_message)
      send(pid, {:random, "data"})

      # Process should still be alive and functional
      assert Process.alive?(pid)
      assert {:ok, _status} = CrisisSystemBridge.get_status(bridge)
    end
  end
end
