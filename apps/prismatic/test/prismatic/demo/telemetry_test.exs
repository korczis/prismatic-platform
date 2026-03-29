defmodule Prismatic.Demo.TelemetryTest do
  @moduledoc """
  Tests for demo telemetry tracking.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Demo.SimulationEngine
  alias Prismatic.Demo.Telemetry

  setup do
    # Ensure both GenServers are running
    case GenServer.whereis(Telemetry) do
      nil -> {:ok, _} = Telemetry.start_link([])
      _pid -> :ok
    end

    case GenServer.whereis(SimulationEngine) do
      nil -> {:ok, _} = SimulationEngine.start_link([])
      _pid -> :ok
    end

    Telemetry.reset()
    :ok
  end

  describe "metrics/0" do
    test "returns empty metrics initially" do
      metrics = Telemetry.metrics()

      assert metrics.simulations_total == 0
      assert metrics.operations_blocked == 0
      assert metrics.routes_blocked == 0
      assert metrics.guards_activated == 0
      assert metrics.by_operation == %{}
    end

    test "tracks simulation executions" do
      SimulationEngine.simulate(:osint_email, %{email: "test@example.com"})
      SimulationEngine.simulate(:dd_company, %{company: "Test Corp"})

      # Small delay for async telemetry
      Process.sleep(10)

      metrics = Telemetry.metrics()

      assert metrics.simulations_total >= 2
      assert metrics.simulations_avg_duration_us >= 0
    end

    test "tracks operation breakdown by type" do
      SimulationEngine.simulate(:osint_email, %{email: "a@test.com"})
      SimulationEngine.simulate(:osint_email, %{email: "b@test.com"})
      SimulationEngine.simulate(:dd_company, %{company: "Test"})

      Process.sleep(10)

      metrics = Telemetry.metrics()
      assert Map.get(metrics.by_operation, :osint_email, 0) >= 2
      assert Map.get(metrics.by_operation, :dd_company, 0) >= 1
    end

    test "includes uptime" do
      metrics = Telemetry.metrics()
      assert metrics.uptime_seconds >= 0
    end
  end

  describe "reset/0" do
    test "resets all counters" do
      SimulationEngine.simulate(:osint_email, %{email: "reset@test.com"})
      Process.sleep(10)

      assert Telemetry.metrics().simulations_total >= 1

      Telemetry.reset()

      assert Telemetry.metrics().simulations_total == 0
    end
  end

  describe "telemetry events" do
    test "blocked operation increments counter" do
      :telemetry.execute(
        [:prismatic, :demo, :blocked],
        %{count: 1},
        %{operation: "test_op"}
      )

      Process.sleep(10)

      assert Telemetry.metrics().operations_blocked >= 1
    end

    test "route blocked increments counter" do
      :telemetry.execute(
        [:prismatic, :demo, :route_blocked],
        %{count: 1},
        %{path: "/admin", ip: "127.0.0.1"}
      )

      Process.sleep(10)

      assert Telemetry.metrics().routes_blocked >= 1
    end
  end
end
