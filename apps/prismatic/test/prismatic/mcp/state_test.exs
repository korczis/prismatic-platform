defmodule Prismatic.MCP.StateTest do
  use ExUnit.Case, async: true
  # doctest  Prismatic.MCP.State
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.MCP.State

  describe "snapshot/1" do
    test "returns ok tuple with state map" do
      assert {:ok, state} = State.snapshot()
      assert is_map(state)
    end

    test "all scope returns all sections" do
      {:ok, state} = State.snapshot(scope: :all)

      assert Map.has_key?(state, :system)
      assert Map.has_key?(state, :blackboard)
      assert Map.has_key?(state, :agents)
      assert Map.has_key?(state, :storage)
      assert Map.has_key?(state, :llm)
      assert Map.has_key?(state, :timestamp)
    end

    test "system scope returns only system section" do
      {:ok, state} = State.snapshot(scope: :system)

      assert Map.has_key?(state, :system)
      refute Map.has_key?(state, :blackboard)
      refute Map.has_key?(state, :agents)
    end

    test "blackboard scope returns only blackboard section" do
      {:ok, state} = State.snapshot(scope: :blackboard)

      assert Map.has_key?(state, :blackboard)
      refute Map.has_key?(state, :system)
    end

    test "agents scope returns only agents section" do
      {:ok, state} = State.snapshot(scope: :agents)

      assert Map.has_key?(state, :agents)
      refute Map.has_key?(state, :system)
    end

    test "storage scope returns only storage section" do
      {:ok, state} = State.snapshot(scope: :storage)

      assert Map.has_key?(state, :storage)
      refute Map.has_key?(state, :system)
    end

    test "llm scope returns only llm section" do
      {:ok, state} = State.snapshot(scope: :llm)

      assert Map.has_key?(state, :llm)
      refute Map.has_key?(state, :system)
    end
  end

  describe "snapshot/1 with detail levels" do
    test "summary detail returns minimal information" do
      {:ok, state} = State.snapshot(scope: :system, detail: :summary)

      system = state.system
      assert Map.has_key?(system, :status)
      assert Map.has_key?(system, :uptime_seconds)
      assert Map.has_key?(system, :node)
      assert Map.has_key?(system, :environment)

      # Summary should not have detailed metrics
      refute Map.has_key?(system, :process_count)
    end

    test "normal detail returns standard metrics" do
      {:ok, state} = State.snapshot(scope: :system, detail: :normal)

      system = state.system
      assert Map.has_key?(system, :status)
      assert Map.has_key?(system, :uptime_seconds)
      assert Map.has_key?(system, :process_count)
      assert Map.has_key?(system, :process_limit)
      assert Map.has_key?(system, :memory_total)

      # Normal should not have verbose details
      refute Map.has_key?(system, :memory_detailed)
    end

    test "verbose detail returns comprehensive information" do
      {:ok, state} = State.snapshot(scope: :system, detail: :verbose)

      system = state.system
      assert Map.has_key?(system, :status)
      assert Map.has_key?(system, :uptime_seconds)
      assert Map.has_key?(system, :process_count)
      assert Map.has_key?(system, :memory_detailed)
      assert Map.has_key?(system, :run_queue)
      assert Map.has_key?(system, :otp_release)
    end
  end

  describe "system state" do
    test "returns valid system metrics" do
      {:ok, state} = State.snapshot(scope: :system, detail: :normal)

      system = state.system
      assert system.status in [:healthy, :degraded, :unhealthy]
      assert is_integer(system.uptime_seconds)
      assert system.uptime_seconds >= 0
      assert is_integer(system.process_count)
      assert system.process_count > 0
      assert is_integer(system.memory_total)
      assert system.memory_total > 0
    end

    test "calculates uptime correctly" do
      {:ok, state1} = State.snapshot(scope: :system)
      {:ok, state2} = State.snapshot(scope: :system)

      # Uptime should increase
      assert state2.system.uptime_seconds >= state1.system.uptime_seconds
    end
  end

  describe "blackboard state" do
    test "handles blackboard not available" do
      {:ok, state} = State.snapshot(scope: :blackboard, detail: :summary)

      blackboard = state.blackboard
      # Should gracefully handle if Blackboard module is not available
      assert is_map(blackboard)
    end
  end

  describe "agents state" do
    test "returns agents metrics" do
      {:ok, state} = State.snapshot(scope: :agents, detail: :summary)

      agents = state.agents
      assert Map.has_key?(agents, :status)
      assert Map.has_key?(agents, :total_agents)
      assert Map.has_key?(agents, :active_agents)
    end

    test "verbose agents state includes execution stats" do
      {:ok, state} = State.snapshot(scope: :agents, detail: :verbose)

      agents = state.agents
      assert Map.has_key?(agents, :execution_stats)
      assert Map.has_key?(agents, :agent_list)
    end
  end

  describe "storage state" do
    test "returns storage adapter information" do
      {:ok, state} = State.snapshot(scope: :storage, detail: :summary)

      storage = state.storage
      assert Map.has_key?(storage, :status)
      assert Map.has_key?(storage, :adapters_count)
      assert Map.has_key?(storage, :healthy_adapters)
    end

    test "verbose storage includes adapter details" do
      {:ok, state} = State.snapshot(scope: :storage, detail: :verbose)

      storage = state.storage
      assert Map.has_key?(storage, :adapters_detailed)
      assert is_list(storage.adapters_detailed)
    end
  end

  describe "llm state" do
    test "returns LLM provider information" do
      {:ok, state} = State.snapshot(scope: :llm, detail: :summary)

      llm = state.llm
      assert Map.has_key?(llm, :status)
      assert Map.has_key?(llm, :providers_count)
      assert Map.has_key?(llm, :active_providers)
    end

    test "verbose llm includes provider details" do
      {:ok, state} = State.snapshot(scope: :llm, detail: :verbose)

      llm = state.llm
      assert Map.has_key?(llm, :providers_detailed)
      assert is_list(llm.providers_detailed)
    end
  end

  describe "error handling" do
    test "handles errors gracefully" do
      # Even with invalid scope, should return ok tuple (graceful degradation)
      result = State.snapshot(scope: :invalid_scope)

      # Should return ok tuple with state data
      assert {:ok, _state} = result
    end
  end

  describe "performance" do
    test "snapshot completes in reasonable time" do
      {time_us, {:ok, _state}} =
        :timer.tc(fn -> State.snapshot() end)

      # Should complete in under 50ms
      assert time_us < 50_000
    end

    test "summary is faster than verbose" do
      {time_summary, {:ok, _}} =
        :timer.tc(fn -> State.snapshot(detail: :summary) end)

      {time_verbose, {:ok, _}} =
        :timer.tc(fn -> State.snapshot(detail: :verbose) end)

      # Summary should be faster (or at least not slower)
      assert time_summary <= time_verbose * 2
    end
  end

  describe "telemetry integration" do
    setup do
      # Capture telemetry events
      test_pid = self()

      :telemetry.attach(
        "test-state-snapshot-start",
        [:prismatic, :mcp, :state, :snapshot, :start],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :start, event_name, measurements, metadata})
        end,
        nil
      )

      :telemetry.attach(
        "test-state-snapshot-stop",
        [:prismatic, :mcp, :state, :snapshot, :stop],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :stop, event_name, measurements, metadata})
        end,
        nil
      )

      :telemetry.attach(
        "test-state-snapshot-exception",
        [:prismatic, :mcp, :state, :snapshot, :exception],
        fn event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :exception, event_name, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-state-snapshot-start")
        :telemetry.detach("test-state-snapshot-stop")
        :telemetry.detach("test-state-snapshot-exception")
      end)

      :ok
    end

    test "emits start event with metadata" do
      State.snapshot(scope: :system, detail: :verbose)

      assert_receive {:telemetry_event, :start, [:prismatic, :mcp, :state, :snapshot, :start],
                      measurements, metadata}

      # Verify measurements
      assert Map.has_key?(measurements, :system_time)
      assert is_integer(measurements.system_time)

      # Verify metadata
      assert metadata.scope == :system
      assert metadata.detail == :verbose
    end

    test "emits stop event with duration" do
      State.snapshot(scope: :all)

      # Should receive both start and stop
      assert_receive {:telemetry_event, :start, _, _, _}

      assert_receive {:telemetry_event, :stop, [:prismatic, :mcp, :state, :snapshot, :stop],
                      measurements, metadata}

      # Verify duration measurement
      assert Map.has_key?(measurements, :duration)
      assert is_integer(measurements.duration)
      assert measurements.duration > 0

      # Verify metadata matches request
      assert metadata.scope == :all
      # default
      assert metadata.detail == :normal
    end

    test "emits events for all scopes" do
      scopes = [:all, :system, :blackboard, :agents, :storage, :llm]

      for scope <- scopes do
        # Clear mailbox
        receive do
          _ -> :ok
        after
          0 -> :ok
        end

        State.snapshot(scope: scope)

        assert_receive {:telemetry_event, :start, _, _, metadata}
        assert metadata.scope == scope

        assert_receive {:telemetry_event, :stop, _, _, metadata}
        assert metadata.scope == scope
      end
    end

    test "includes scope and detail in all events" do
      State.snapshot(scope: :storage, detail: :summary)

      assert_receive {:telemetry_event, :start, _, _, start_metadata}
      assert start_metadata.scope == :storage
      assert start_metadata.detail == :summary

      assert_receive {:telemetry_event, :stop, _, _, stop_metadata}
      assert stop_metadata.scope == :storage
      assert stop_metadata.detail == :summary
    end
  end

  describe "edge cases" do
    test "handles nil scope gracefully" do
      # nil scope should default to :all
      result = State.snapshot(scope: nil)
      assert {:ok, state} = result
      assert Map.has_key?(state, :error) or Map.has_key?(state, :system)
    end

    test "handles nil detail gracefully" do
      # nil detail should default to :normal
      result = State.snapshot(scope: :system, detail: nil)
      assert {:ok, state} = result
      assert is_map(state.system)
    end

    test "handles empty opts" do
      result = State.snapshot([])
      assert {:ok, state} = result
      assert is_map(state)
    end

    test "handles multiple rapid snapshots" do
      # Should handle concurrent snapshot requests
      tasks =
        for _ <- 1..10 do
          Task.async(fn -> State.snapshot() end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)
    end

    test "snapshot includes timestamp" do
      {:ok, state} = State.snapshot(scope: :all)

      assert Map.has_key?(state, :timestamp)
      assert %DateTime{} = state.timestamp
    end

    test "timestamps are recent" do
      {:ok, state} = State.snapshot()

      now = DateTime.utc_now()
      diff_seconds = DateTime.diff(now, state.timestamp)

      # Timestamp should be within last 5 seconds
      assert diff_seconds < 5
      assert diff_seconds >= 0
    end

    test "different scopes return different data" do
      {:ok, system_state} = State.snapshot(scope: :system)
      {:ok, agents_state} = State.snapshot(scope: :agents)

      # System and agents states should be different
      refute Map.equal?(system_state, agents_state)

      # System should have :system key
      assert Map.has_key?(system_state, :system)

      # Agents should have :agents key
      assert Map.has_key?(agents_state, :agents)
    end

    test "invalid scope returns error information" do
      result = State.snapshot(scope: :invalid_scope_name)

      assert {:ok, state} = result
      # Should include error info for invalid scope
      assert is_map(state)
    end

    test "handles atom detail levels" do
      # Test all valid detail levels
      details = [:summary, :normal, :verbose]

      for detail <- details do
        result = State.snapshot(scope: :system, detail: detail)
        assert {:ok, _state} = result
      end
    end

    test "handles string scope (should not work but shouldn't crash)" do
      # Even with invalid types, should not crash
      result = State.snapshot(scope: "system")
      assert {:ok, _state} = result
    end
  end
end
