defmodule PrismaticEmbodiment.TelemetryTest do
  use ExUnit.Case, async: false

  alias PrismaticEmbodiment.Telemetry

  describe "start_link/1" do
    test "starts the telemetry GenServer" do
      # Stop if already running from application supervisor
      if pid = Process.whereis(Telemetry) do
        GenServer.stop(pid)
        Process.sleep(50)
      end

      {:ok, pid} = Telemetry.start_link([])
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "handle_event/4" do
    test "processes telemetry event and returns :ok" do
      event = [:prismatic_embodiment, :enter_community]
      measurements = %{timestamp: System.system_time(:millisecond)}
      metadata = %{community_id: "test"}

      assert :ok = Telemetry.handle_event(event, measurements, metadata, nil)
    end

    test "handles all supported event types" do
      events = [
        [:prismatic_embodiment, :enter_community],
        [:prismatic_embodiment, :build_presence],
        [:prismatic_embodiment, :accumulate_reputation],
        [:prismatic_embodiment, :adapt_language],
        [:prismatic_embodiment, :analyze_trust],
        [:prismatic_embodiment, :extract_ontology]
      ]

      for event <- events do
        assert :ok = Telemetry.handle_event(event, %{}, %{}, nil)
      end
    end

    test "handles empty measurements and metadata" do
      assert :ok =
               Telemetry.handle_event(
                 [:prismatic_embodiment, :enter_community],
                 %{},
                 %{},
                 nil
               )
    end

    test "handles complex metadata" do
      metadata = %{
        community_id: "test_forum",
        user_id: "user_42",
        nested: %{key: "value"}
      }

      assert :ok =
               Telemetry.handle_event(
                 [:prismatic_embodiment, :build_presence],
                 %{timestamp: 1_000_000},
                 metadata,
                 nil
               )
    end
  end

  describe "init/1" do
    test "initializes with event count 0" do
      # Stop if already running
      if pid = Process.whereis(Telemetry) do
        GenServer.stop(pid)
        Process.sleep(50)
      end

      {:ok, pid} = Telemetry.start_link([])
      state = :sys.get_state(pid)
      assert state.event_count == 0
      GenServer.stop(pid)
    end
  end
end
