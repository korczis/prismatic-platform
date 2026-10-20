defmodule Prismatic.NanoPubSubQueueDepthsTest do
  @moduledoc """
  REGRESSION (#2110): `queue_depths/0` was `:ets.info(t, :size) || 0` per queue.
  That never falls back: a missing table answers `:undefined`, which is truthy,
  so with the bus down every depth came back as the atom `:undefined`.

  `queue_depths/0` is public and reads the named queue tables directly, so it is
  callable while the bus is not running. The bus is supervised by the
  application's InfrastructureSupervisor; this module takes it down with
  `Supervisor.terminate_child/2` (no automatic restart) and brings it back with
  `Supervisor.restart_child/2`, so it is synchronous.
  """

  use ExUnit.Case, async: false

  alias Prismatic.NanoPubSub
  alias Prismatic.Supervisors.InfrastructureSupervisor

  @queues [:nano_pubsub_critical, :nano_pubsub_high, :nano_pubsub_normal, :nano_pubsub_low]

  setup do
    if supervised_bus_running?() do
      :ok = Supervisor.terminate_child(InfrastructureSupervisor, NanoPubSub)

      # Bring the bus back for the synchronous tests that follow. restart_child/2
      # answers {:ok, pid} or {:ok, pid, info}; anything else fails loudly here.
      on_exit(fn ->
        case Supervisor.restart_child(InfrastructureSupervisor, NanoPubSub) do
          {:ok, _pid} -> :ok
          {:ok, _pid, _info} -> :ok
          {:error, :running} -> :ok
          other -> flunk("could not restart NanoPubSub: #{inspect(other)}")
        end
      end)
    end

    assert Process.whereis(NanoPubSub) == nil
    assert Enum.all?(@queues, &(:ets.whereis(&1) == :undefined))
    :ok
  end

  test "a stopped bus reports every queue depth as unmeasured (nil), never :undefined" do
    assert NanoPubSub.queue_depths() == %{critical: nil, high: nil, normal: nil, low: nil}
  end

  test "a running bus reports integer depths" do
    start_supervised!(NanoPubSub)

    depths = NanoPubSub.queue_depths()

    assert Map.keys(depths) |> Enum.sort() == [:critical, :high, :low, :normal]
    assert Enum.all?(Map.values(depths), &(is_integer(&1) and &1 >= 0))
  end

  defp supervised_bus_running? do
    case Process.whereis(InfrastructureSupervisor) do
      nil ->
        false

      sup ->
        Enum.any?(Supervisor.which_children(sup), fn {id, pid, _type, _modules} ->
          id == NanoPubSub and is_pid(pid)
        end)
    end
  end
end
