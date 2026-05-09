defmodule PrismaticTelemetry.EtsSizePollerTest do
  @moduledoc """
  Verifies the periodic ETS-size telemetry emitter walks every live
  table and produces `[:prismatic, :cache, :size]` events with the
  documented measurements/metadata shape.
  """
  use ExUnit.Case, async: false

  alias PrismaticTelemetry.EtsSizePoller

  setup do
    test_table = :"prismatic_test_ets_#{:erlang.unique_integer([:positive])}"
    :ets.new(test_table, [:set, :public, :named_table])
    :ets.insert(test_table, {:k, :v})

    on_exit(fn ->
      if :ets.info(test_table) != :undefined, do: :ets.delete(test_table)
    end)

    {:ok, table: test_table}
  end

  test "poll_now emits :size events for every live ETS table", %{table: t} do
    test_pid = self()
    handler_id = {:test, make_ref()}

    :telemetry.attach(
      handler_id,
      [:prismatic, :cache, :size],
      fn _event, measurements, metadata, _ ->
        send(test_pid, {:cache_size, measurements, metadata})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)

    case Process.whereis(EtsSizePoller) do
      nil ->
        {:ok, _pid} = EtsSizePoller.start_link(enabled: false, interval_ms: 60_000)

      _pid ->
        :ok
    end

    count = EtsSizePoller.poll_now()
    assert count > 0

    assert_receive {:cache_size, measurements, metadata}, 1_000
    assert is_integer(measurements.entries)
    assert is_integer(measurements.memory_bytes)
    assert measurements.memory_bytes >= 0
    assert Map.has_key?(metadata, :name)

    saw_test_table =
      Enum.reduce_while(1..100, false, fn _i, _acc ->
        receive do
          {:cache_size, _m, %{name: ^t}} -> {:halt, true}
          {:cache_size, _m, _meta} -> {:cont, false}
        after
          50 -> {:halt, false}
        end
      end)

    assert saw_test_table or :ets.info(t) == :undefined
  end

  test "EtsSizePoller is alive (started either by application or test)" do
    pid =
      case Process.whereis(EtsSizePoller) do
        nil ->
          {:ok, pid} = EtsSizePoller.start_link(enabled: false, interval_ms: 60_000)
          pid

        running_pid ->
          running_pid
      end

    assert Process.alive?(pid)
  end
end
