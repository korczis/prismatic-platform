defmodule PrismaticSystem.PersistentStoreStorageSizeTest do
  @moduledoc """
  REGRESSION (#2110): the storage size was `:ets.info(state.ets_table, :size) || 0`.
  With the :mnesia backend `state.ets_table` is `:mnesia_events`, which is not an
  ETS table: `:ets.info/2` answers `:undefined` and `||` keeps it, so `get_stats/0`
  reported `storage_size: :undefined` and `cleanup/0` crashed the store on
  `:undefined - max_events`. Retention cannot be measured there, so cleanup must
  not stamp `last_cleanup` either: a skipped cleanup is not a cleanup that ran.

  The store is a registered singleton, so this module is synchronous and puts the
  original table reference back after each test.
  """

  use ExUnit.Case, async: false

  alias PrismaticSystem.PersistentStore

  setup do
    pid =
      case Process.whereis(PersistentStore) do
        nil -> start_supervised!({PersistentStore, max_events: 100, cleanup_interval: 60_000})
        running -> running
      end

    original = :sys.get_state(pid).ets_table

    on_exit(fn ->
      if Process.alive?(pid), do: :sys.replace_state(pid, &%{&1 | ets_table: original})
    end)

    {:ok, pid: pid}
  end

  test "a backend without an ETS table reports storage_size as nil and survives cleanup",
       %{pid: pid} do
    # last_cleanup is a millisecond stamp; pin it to 0 so a same-millisecond
    # re-stamp cannot make the assertion below pass by accident.
    :sys.replace_state(pid, fn state ->
      %{state | ets_table: :mnesia_events, stats: %{state.stats | last_cleanup: 0}}
    end)

    before = PersistentStore.get_stats()
    assert before.last_cleanup == 0
    assert before.storage_size == nil

    :ok = PersistentStore.cleanup()
    # cleanup/0 is a cast; a synchronous call afterwards proves it was handled.
    after_cleanup = PersistentStore.get_stats()
    assert Process.whereis(PersistentStore) == pid
    assert Process.alive?(pid)
    assert after_cleanup.last_cleanup == before.last_cleanup
    assert after_cleanup.events_cleaned == before.events_cleaned
  end
end
