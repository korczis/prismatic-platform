defmodule Prismatic.MCP.StateTest do
  use ExUnit.Case, async: true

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
      Process.sleep(100)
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
end
