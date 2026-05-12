defmodule Prismatic.MCP.DaemonTest do
  @moduledoc """
  Direct unit tests for the daemon module surface. Full start/stop and
  PID-lock behaviour is exercised by the integration suite at
  `apps/prismatic_mcp/test/integration/daemon_integration_test.exs`.
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.Daemon

  describe "module surface" do
    test "module is loadable" do
      assert Code.ensure_loaded?(Daemon)
    end

    test "exposes the canonical lifecycle and inspection API" do
      for {fun, arity} <- [
            {:start_link, 1},
            {:status, 0},
            {:health, 0},
            {:metrics, 0},
            {:shutdown, 0},
            {:running?, 0},
            {:get_pid_from_file, 0},
            {:signal, 1},
            {:check_health_now, 0}
          ] do
        assert function_exported?(Daemon, fun, arity),
               "expected Prismatic.MCP.Daemon.#{fun}/#{arity} to be exported"
      end
    end
  end

  describe "fail-safe inspection when not running" do
    test "status/0 returns a not-running envelope when daemon is absent" do
      case Process.whereis(Daemon) do
        nil ->
          result = Daemon.status()
          assert is_map(result)
          assert result[:state] == :not_running or Map.has_key?(result, :error)

        _pid ->
          # Daemon is already running in this VM (other suite started it).
          # Skip the negative-path assertion; behaviour covered by
          # daemon_integration_test.exs.
          :ok
      end
    end
  end
end
