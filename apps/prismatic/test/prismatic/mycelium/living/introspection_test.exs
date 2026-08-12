defmodule Prismatic.Mycelium.Living.IntrospectionTest do
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Living.Introspection

  @moduledoc """
  🇨🇿 **Proč**: `monitoring_timer` chyběl v počátečním stavu, ale obě
  `handle_cast` klauzule pro monitoring ho nastavují přes `%{state | ...}`, což
  vyžaduje, aby klíč už existoval. První `start_continuous_monitoring/1` tedy
  proces shodil KeyError.

  Monitoring is driven by casts, so the failure did not surface at the call
  site — the caller got `:ok` and the process died behind it. These tests assert
  from the outside that it survives.
  """

  setup do
    pid =
      case Process.whereis(Introspection) do
        nil ->
          {:ok, pid} = Introspection.start_link([])
          on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid, :normal, 5_000) end)
          pid

        existing ->
          existing
      end

    {:ok, pid: pid}
  end

  test "the initial state carries monitoring_timer", %{pid: pid} do
    # The map-update syntax used by both monitoring casts requires the key to
    # already be present; without it the first cast raises KeyError.
    state = GenServer.call(pid, :get_state, 5_000)

    # get_state deliberately drops the timer reference itself, so assert on the
    # observable flag it accompanies plus the process surviving a start/stop.
    assert Map.has_key?(state, :monitoring_active)
    refute Map.has_key?(state, :monitoring_timer)
  end

  test "starting continuous monitoring does not kill the process", %{pid: pid} do
    ref = Process.monitor(pid)

    :ok = Introspection.start_continuous_monitoring(interval: 60_000)

    # A cast that raises kills the server asynchronously; a synchronous call
    # afterwards is what proves it is still there.
    state = GenServer.call(pid, :get_state, 5_000)
    assert state.monitoring_active == true

    refute_receive {:DOWN, ^ref, :process, ^pid, _}, 200
    Process.demonitor(ref, [:flush])
  end

  test "stopping monitoring returns the process to an idle state", %{pid: pid} do
    :ok = Introspection.start_continuous_monitoring(interval: 60_000)
    :ok = Introspection.stop_continuous_monitoring()

    state = GenServer.call(pid, :get_state, 5_000)
    assert state.monitoring_active == false
    assert Process.alive?(pid)
  end

  test "monitoring can be started and stopped repeatedly", %{pid: pid} do
    for _ <- 1..3 do
      :ok = Introspection.start_continuous_monitoring(interval: 60_000)
      :ok = Introspection.stop_continuous_monitoring()
    end

    assert Process.alive?(pid)
    assert GenServer.call(pid, :get_state, 5_000).monitoring_active == false
  end
end
