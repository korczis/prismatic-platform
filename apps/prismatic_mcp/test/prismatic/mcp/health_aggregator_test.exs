defmodule Prismatic.MCP.HealthAggregatorTest do
  @moduledoc """
  Singleton and message-handling contract of `Prismatic.MCP.HealthAggregator`.

  The `:prismatic_mcp` application already runs the named aggregator in the test env,
  so these tests never start or stop one: they observe the running singleton read-only
  and drive callbacks directly on a state value.
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.HealthAggregator

  describe "singleton" do
    test "is started by the application and registered" do
      pid = Process.whereis(HealthAggregator)

      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "start_link/1 refuses a second instance" do
      pid = Process.whereis(HealthAggregator)

      assert is_pid(pid)
      assert {:error, {:already_started, ^pid}} = HealthAggregator.start_link([])
    end
  end

  describe "handle_info/2" do
    test "ignores unknown messages" do
      state = %HealthAggregator{
        overall_health: %{level: :unknown, score: 0},
        recommendations: []
      }

      assert {:noreply, ^state} = HealthAggregator.handle_info(:unknown_message, state)
    end
  end
end
