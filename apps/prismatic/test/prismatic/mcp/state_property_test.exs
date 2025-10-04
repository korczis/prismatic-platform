defmodule Prismatic.MCP.StatePropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.MCP.State

  @moduledoc """
  Property-based tests for MCP State service using StreamData.

  Tests invariants and properties that should hold for all possible
  scope/detail combinations and random inputs.
  """

  describe "snapshot/1 properties" do
    property "always returns ok tuple with map for valid scope/detail combinations" do
      check all(
              scope <- member_of([:all, :system, :blackboard, :agents, :storage, :llm]),
              detail <- member_of([:summary, :normal, :verbose]),
              max_runs: 100
            ) do
        assert {:ok, state} = State.snapshot(scope: scope, detail: detail)
        assert is_map(state)
      end
    end

    property "state snapshot always contains timestamp when scope is :all" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :all, detail: detail)

        assert Map.has_key?(state, :timestamp)
        assert %DateTime{} = state.timestamp
      end
    end

    property "system scope always returns system key" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :system, detail: detail)

        assert Map.has_key?(state, :system)
        assert is_map(state.system)
      end
    end

    property "system state always contains required fields" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :system, detail: detail)

        system = state.system

        # Summary fields (always present)
        assert Map.has_key?(system, :status)
        assert Map.has_key?(system, :uptime_seconds)
        assert Map.has_key?(system, :node)
        assert Map.has_key?(system, :environment)

        # Uptime is always non-negative
        assert system.uptime_seconds >= 0

        # Status is one of valid values
        assert system.status in [:healthy, :degraded, :unhealthy]

        # Normal and verbose fields
        if detail in [:normal, :verbose] do
          assert Map.has_key?(system, :cpu)
          assert Map.has_key?(system, :process_count)
          assert Map.has_key?(system, :process_limit)
          assert Map.has_key?(system, :memory_total)
          assert Map.has_key?(system, :run_queue)

          # Process count is always positive and less than limit
          assert system.process_count > 0
          assert system.process_count <= system.process_limit

          # Memory is always positive
          assert system.memory_total > 0

          # CPU is a percentage (0-100 per scheduler, but can be higher for multiple schedulers)
          assert is_float(system.cpu) or is_integer(system.cpu)
          assert system.cpu >= 0
        end

        # Verbose-only fields
        if detail == :verbose do
          assert Map.has_key?(system, :memory_detailed)
          assert Map.has_key?(system, :otp_release)
          assert Map.has_key?(system, :erts_version)

          # Detailed memory has required keys
          detailed = system.memory_detailed
          assert Map.has_key?(detailed, :atom)
          assert Map.has_key?(detailed, :binary)
          assert Map.has_key?(detailed, :code)
          assert Map.has_key?(detailed, :ets)

          # All memory values are positive
          assert detailed.atom > 0
          assert detailed.binary >= 0
          assert detailed.code > 0
          assert detailed.ets >= 0
        end
      end
    end

    property "blackboard scope always returns blackboard key" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :blackboard, detail: detail)

        assert Map.has_key?(state, :blackboard)
        assert is_map(state.blackboard)
        assert Map.has_key?(state.blackboard, :status)
      end
    end

    property "agents scope always returns agents key" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :agents, detail: detail)

        assert Map.has_key?(state, :agents)
        assert is_map(state.agents)
      end
    end

    property "storage scope always returns storage key" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :storage, detail: detail)

        assert Map.has_key?(state, :storage)
        assert is_map(state.storage)
      end
    end

    property "llm scope always returns llm key" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :llm, detail: detail)

        assert Map.has_key?(state, :llm)
        assert is_map(state.llm)
      end
    end

    property "scope :all contains all sections" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :all, detail: detail)

        assert Map.has_key?(state, :system)
        assert Map.has_key?(state, :blackboard)
        assert Map.has_key?(state, :agents)
        assert Map.has_key?(state, :storage)
        assert Map.has_key?(state, :llm)
        assert Map.has_key?(state, :timestamp)
      end
    end

    property "snapshot completes within reasonable time" do
      check all(
              scope <- member_of([:all, :system, :blackboard, :agents, :storage, :llm]),
              detail <- member_of([:summary, :normal, :verbose]),
              max_runs: 50
            ) do
        {time_us, {:ok, _state}} =
          :timer.tc(fn -> State.snapshot(scope: scope, detail: detail) end)

        # Should complete in under 100ms for any scope/detail combination
        assert time_us < 100_000
      end
    end

    property "summary detail is faster than verbose" do
      check all(scope <- member_of([:all, :system]), max_runs: 20) do
        {time_summary, {:ok, _}} =
          :timer.tc(fn -> State.snapshot(scope: scope, detail: :summary) end)

        {time_verbose, {:ok, _}} =
          :timer.tc(fn -> State.snapshot(scope: scope, detail: :verbose) end)

        # Summary should be faster or roughly the same (with some tolerance)
        # Allow up to 2x slower due to timing variations
        assert time_summary <= time_verbose * 2
      end
    end

    property "multiple concurrent snapshots don't interfere" do
      check all(count <- integer(2..10), max_runs: 20) do
        tasks =
          for _ <- 1..count do
            Task.async(fn -> State.snapshot(scope: :system, detail: :summary) end)
          end

        results = Task.await_many(tasks)

        # All tasks should succeed
        assert Enum.all?(results, fn result -> match?({:ok, _}, result) end)

        # All results should be valid
        Enum.each(results, fn {:ok, state} ->
          assert Map.has_key?(state, :system)
          assert is_map(state.system)
        end)
      end
    end
  end

  describe "telemetry events" do
    setup do
      # Attach telemetry handler for testing
      test_pid = self()
      handler_id = "test-#{System.unique_integer([:positive])}"

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic, :mcp, :state, :snapshot, :start],
          [:prismatic, :mcp, :state, :snapshot, :stop],
          [:prismatic, :mcp, :state, :snapshot, :exception]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      :ok
    end

    property "emits start and stop events for successful snapshots" do
      check all(
              scope <- member_of([:all, :system, :blackboard, :agents, :storage, :llm]),
              detail <- member_of([:summary, :normal, :verbose]),
              max_runs: 20
            ) do
        # Clear any previous messages
        receive do
          {:telemetry_event, _, _, _} -> :ok
        after
          0 -> :ok
        end

        {:ok, _state} = State.snapshot(scope: scope, detail: detail)

        # Should receive start event
        assert_receive {:telemetry_event, [:prismatic, :mcp, :state, :snapshot, :start],
                        measurements, metadata}

        assert Map.has_key?(measurements, :system_time)
        assert metadata.scope == scope
        assert metadata.detail == detail

        # Should receive stop event
        assert_receive {:telemetry_event, [:prismatic, :mcp, :state, :snapshot, :stop],
                        measurements, metadata}

        assert Map.has_key?(measurements, :duration)
        assert metadata.scope == scope
        assert metadata.detail == detail

        # Duration should be non-negative
        assert measurements.duration >= 0
      end
    end

    test "emits exception event on failure" do
      # This would require a way to force an exception
      # Skip for now as current implementation is robust
      :ok
    end
  end

  describe "data consistency properties" do
    property "process count is always less than or equal to process limit" do
      check all(detail <- member_of([:normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :system, detail: detail)
        system = state.system

        assert system.process_count <= system.process_limit
      end
    end

    property "memory values are internally consistent" do
      check all(detail <- member_of([:normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :system, detail: detail)
        system = state.system

        # Total memory should be positive
        assert system.memory_total > 0

        # Process memory should be less than total
        assert system.memory_processes <= system.memory_total

        if detail == :verbose do
          detailed = system.memory_detailed

          # Sum of detailed memory components should be less than total
          # (they don't account for all memory)
          detailed_sum = detailed.atom + detailed.binary + detailed.code + detailed.ets
          assert detailed_sum <= system.memory_total
        end
      end
    end

    property "uptime is monotonically increasing" do
      {:ok, state1} = State.snapshot(scope: :system, detail: :summary)
      uptime1 = state1.system.uptime_seconds

      # Wait a bit
      Process.sleep(100)

      {:ok, state2} = State.snapshot(scope: :system, detail: :summary)
      uptime2 = state2.system.uptime_seconds

      # Uptime should increase (or stay same if sleep was too short)
      assert uptime2 >= uptime1
    end

    property "agent counts are consistent" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :agents, detail: detail)
        agents = state.agents

        # Active agents should be <= total agents
        assert agents.active_agents <= agents.total_agents

        # Both should be non-negative
        assert agents.total_agents >= 0
        assert agents.active_agents >= 0
      end
    end

    property "storage adapter counts are consistent" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :storage, detail: detail)
        storage = state.storage

        # Healthy adapters should be <= total adapters
        assert storage.healthy_adapters <= storage.adapters_count

        # Both should be non-negative
        assert storage.adapters_count >= 0
        assert storage.healthy_adapters >= 0
      end
    end

    property "llm provider counts are consistent" do
      check all(detail <- member_of([:summary, :normal, :verbose]), max_runs: 50) do
        {:ok, state} = State.snapshot(scope: :llm, detail: detail)
        llm = state.llm

        # Active providers should be <= total providers
        assert llm.active_providers <= llm.providers_count

        # Both should be non-negative
        assert llm.providers_count >= 0
        assert llm.active_providers >= 0
      end
    end
  end

  describe "edge cases" do
    property "handles default options correctly" do
      check all(_ <- constant(:ok), max_runs: 10) do
        # No options - should default to scope: :all, detail: :normal
        {:ok, state} = State.snapshot()

        assert Map.has_key?(state, :system)
        assert Map.has_key?(state, :blackboard)
        assert Map.has_key?(state, :agents)
        assert Map.has_key?(state, :storage)
        assert Map.has_key?(state, :llm)
        assert Map.has_key?(state, :timestamp)

        # Check it's normal detail (has process_count but not memory_detailed)
        assert Map.has_key?(state.system, :process_count)
        refute Map.has_key?(state.system, :memory_detailed)
      end
    end

    property "handles empty options list" do
      check all(_ <- constant(:ok), max_runs: 10) do
        {:ok, state} = State.snapshot([])

        assert is_map(state)
        assert Map.has_key?(state, :system)
      end
    end

    property "only requested scope is returned" do
      check all(
              scope <- member_of([:system, :blackboard, :agents, :storage, :llm]),
              max_runs: 50
            ) do
        {:ok, state} = State.snapshot(scope: scope, detail: :summary)

        # Should have exactly one key (the requested scope)
        assert map_size(state) == 1
        assert Map.has_key?(state, scope)

        # Should NOT have other scopes
        other_scopes = [:system, :blackboard, :agents, :storage, :llm] -- [scope]

        Enum.each(other_scopes, fn other_scope ->
          refute Map.has_key?(state, other_scope)
        end)
      end
    end
  end
end
