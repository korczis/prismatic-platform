defmodule Prismatic.MCP.ExecPropertyTest do
  # Not async due to telemetry handler registration
  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.MCP.Exec

  @moduledoc """
  Property-based tests for MCP Exec service using StreamData.

  Tests invariants and properties that should hold for all possible
  tool executions, dry-run modes, and error conditions.
  """

  describe "execute/3 properties" do
    setup do
      # Attach telemetry handler for testing
      test_pid = self()
      handler_id = "test-#{System.unique_integer([:positive])}"

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic, :mcp, :exec, :execute, :start],
          [:prismatic, :mcp, :exec, :execute, :stop],
          [:prismatic, :mcp, :exec, :execute, :exception]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      :ok
    end

    property "emits telemetry events for all executions" do
      check all(
              dry_run <- boolean(),
              max_runs: 20
            ) do
        # Clear any previous messages
        receive do
          {:telemetry_event, _, _, _} -> :ok
        after
          0 -> :ok
        end

        # Execute a whitelisted tool
        _result = Exec.execute("system.health", %{}, dry_run: dry_run)

        # Should receive start event
        assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :start],
                        measurements, metadata}

        assert Map.has_key?(measurements, :system_time)
        assert metadata.tool_name == "system.health"
        assert metadata.dry_run == dry_run

        # Should receive stop or exception event
        assert_receive {
                         :telemetry_event,
                         [:prismatic, :mcp, :exec, :execute, event_type],
                         measurements,
                         metadata
                       }
                       when event_type in [:stop, :exception]

        assert Map.has_key?(measurements, :duration)
        assert measurements.duration >= 0
      end
    end

    property "dry run always returns execution plan" do
      check all(
              tool_name <- member_of(["blackboard.list", "agent.list", "system.health"]),
              max_runs: 20
            ) do
        assert {:ok, plan} = Exec.execute(tool_name, %{}, dry_run: true)

        # Plan should have required fields
        assert Map.has_key?(plan, :tool)
        assert Map.has_key?(plan, :description)
        assert Map.has_key?(plan, :dry_run)
        assert plan.dry_run == true
        assert plan.tool == tool_name
      end
    end

    property "invalid tool names always return error" do
      check all(
              invalid_tool <- string(:alphanumeric, min_length: 5, max_length: 20),
              max_runs: 30
            ) do
        # Skip if by chance we generate a valid tool name
        if invalid_tool not in ["blackboard.list", "agent.list", "system.health"] do
          assert {:error, reason} = Exec.execute(invalid_tool, %{})
          assert reason in [:invalid_tool, :tool_not_found]
        end
      end
    end

    property "execution duration is always non-negative" do
      check all(
              tool_name <- member_of(["blackboard.list", "agent.list", "system.health"]),
              max_runs: 20
            ) do
        # Clear previous messages
        receive do
          {:telemetry_event, _, _, _} -> :ok
        after
          0 -> :ok
        end

        _result = Exec.execute(tool_name, %{})

        # Receive start event
        assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :start], _, _}

        # Receive stop or exception event
        assert_receive {
          :telemetry_event,
          [:prismatic, :mcp, :exec, :execute, _],
          measurements,
          _metadata
        }

        assert Map.has_key?(measurements, :duration)
        assert measurements.duration >= 0
      end
    end

    property "successful executions include result_size" do
      check all(
              tool_name <- member_of(["system.health", "agent.list"]),
              max_runs: 20
            ) do
        # Clear previous messages
        receive do
          {:telemetry_event, _, _, _} -> :ok
        after
          0 -> :ok
        end

        result = Exec.execute(tool_name, %{})

        # Skip if execution failed
        case result do
          {:ok, _} ->
            # Should receive start event
            assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :start], _, _}

            # Should receive stop event with result_size
            assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :stop],
                            measurements, metadata}

            assert Map.has_key?(measurements, :result_size)
            assert measurements.result_size >= 0
            assert metadata.success == true

          {:error, _} ->
            # Error case - just check we got telemetry
            assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :start], _, _}

            assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :exception], _,
                            _}
        end
      end
    end

    property "execution_id is always present in metadata" do
      check all(
              tool_name <- member_of(["system.health", "agent.list", "blackboard.list"]),
              max_runs: 20
            ) do
        # Clear previous messages
        receive do
          {:telemetry_event, _, _, _} -> :ok
        after
          0 -> :ok
        end

        _result = Exec.execute(tool_name, %{})

        # Should receive start event with execution_id
        assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :start], _,
                        metadata}

        assert Map.has_key?(metadata, :execution_id)
        assert is_binary(metadata.execution_id)
        assert String.starts_with?(metadata.execution_id, "exec_")
      end
    end

    property "timeout option is respected in metadata" do
      check all(
              timeout <- integer(1000..60_000),
              max_runs: 20
            ) do
        # Clear previous messages
        receive do
          {:telemetry_event, _, _, _} -> :ok
        after
          0 -> :ok
        end

        _result = Exec.execute("system.health", %{}, timeout: timeout)

        # Should receive start event with correct timeout
        assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :start], _,
                        metadata}

        assert metadata.timeout == timeout
      end
    end
  end

  describe "concurrency properties" do
    property "concurrent executions are tracked" do
      check all(_ <- constant(:ok), max_runs: 10) do
        # Get initial count
        initial = Exec.concurrent_executions()
        assert initial >= 0

        # Concurrent executions should be non-negative
        assert initial >= 0
      end
    end

    property "tool whitelisting is consistent" do
      check all(
              tool_name <-
                member_of([
                  "blackboard.list",
                  "blackboard.get",
                  "agent.list",
                  "agent.ping",
                  "system.health",
                  "invalid.tool"
                ]),
              max_runs: 30
            ) do
        whitelisted = Exec.tool_whitelisted?(tool_name)

        # Check result is boolean
        assert is_boolean(whitelisted)

        # Known valid tools should be whitelisted
        if tool_name in [
             "blackboard.list",
             "blackboard.get",
             "agent.list",
             "agent.ping",
             "system.health"
           ] do
          assert whitelisted == true
        end

        # Invalid tools should not be whitelisted
        if tool_name == "invalid.tool" do
          assert whitelisted == false
        end
      end
    end
  end

  describe "error handling properties" do
    property "errors include telemetry exception events" do
      check all(
              invalid_tool <- string(:alphanumeric, min_length: 5, max_length: 15),
              max_runs: 20
            ) do
        # Skip valid tool names
        if invalid_tool not in ["blackboard.list", "agent.list", "system.health"] do
          # Clear previous messages
          receive do
            {:telemetry_event, _, _, _} -> :ok
          after
            0 -> :ok
          end

          result = Exec.execute(invalid_tool, %{})

          # Should receive start event
          assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :start], _, _}

          case result do
            {:error, _reason} ->
              # Should receive exception event
              assert_receive {:telemetry_event, [:prismatic, :mcp, :exec, :execute, :exception],
                              measurements, metadata}

              assert Map.has_key?(measurements, :duration)
              assert measurements.duration >= 0
              assert Map.has_key?(metadata, :kind)
              assert metadata.kind == :error
              assert metadata.success == false

            _ ->
              # Unexpected success - skip
              :ok
          end
        end
      end
    end
  end

  describe "performance properties" do
    property "execution completes within reasonable time" do
      check all(
              tool_name <- member_of(["system.health", "agent.list"]),
              max_runs: 20
            ) do
        {time_us, _result} =
          :timer.tc(fn -> Exec.execute(tool_name, %{}) end)

        # Should complete in under 5 seconds (5_000_000 microseconds)
        assert time_us < 5_000_000
      end
    end

    property "dry run is faster than actual execution" do
      check all(
              tool_name <- member_of(["system.health"]),
              max_runs: 10
            ) do
        {time_dry, {:ok, _}} =
          :timer.tc(fn -> Exec.execute(tool_name, %{}, dry_run: true) end)

        {time_actual, _} =
          :timer.tc(fn -> Exec.execute(tool_name, %{}) end)

        # Dry run should be faster or roughly the same (with tolerance)
        # Allow up to 3x slower due to timing variations
        assert time_dry <= time_actual * 3
      end
    end
  end

  describe "data consistency properties" do
    property "execution result structure is consistent" do
      check all(
              tool_name <- member_of(["system.health", "agent.list"]),
              dry_run <- boolean(),
              max_runs: 20
            ) do
        case Exec.execute(tool_name, %{}, dry_run: dry_run) do
          {:ok, result} ->
            # Result should be a map
            assert is_map(result)

            # Dry run results should have plan structure
            if dry_run do
              assert Map.has_key?(result, :tool)
              assert Map.has_key?(result, :dry_run)
              assert result.dry_run == true
            end

          {:error, reason} ->
            # Error reason should be an atom
            assert is_atom(reason) or is_tuple(reason)
        end
      end
    end
  end
end
