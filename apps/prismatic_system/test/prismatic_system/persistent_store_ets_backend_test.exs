defmodule PrismaticSystem.PersistentStoreEtsBackendTest do
  @moduledoc """
  REGRESSION: the default :ets backend never stored an event.

  `initialize_backend(:ets)` creates a `:named_table`, and `:ets.new/2` returns the
  table name for a named table, so `state.ets_table` is the atom
  `:prismatic_system_events`. The ETS clause of `store_in_backend/3` was guarded by
  `is_reference/1`, so every persisted event fell through to
  `{:error, :unsupported_backend}`: `storage_errors` went up, `events_stored` did
  not, and `query/1` answered `[]` as if nothing had ever been recorded.

  The store is a registered singleton, so this module is synchronous.
  """

  use ExUnit.Case, async: false

  alias PrismaticSystem.Events.SystemEvent
  alias PrismaticSystem.PersistentStore

  setup do
    pid =
      case Process.whereis(PersistentStore) do
        nil -> start_supervised!({PersistentStore, max_events: 100, cleanup_interval: 60_000})
        running -> running
      end

    {:ok, pid: pid}
  end

  test "a persisted event lands in the default ETS backend and can be queried back",
       %{pid: pid} do
    assert :sys.get_state(pid).backend == :ets

    id = "persistent-store-ets-#{System.unique_integer([:positive])}"
    ts = System.system_time(:millisecond)

    event = %SystemEvent{
      id: id,
      ts: ts,
      node: node(),
      level: :error,
      kind: :log,
      source: __MODULE__,
      message: "regression event",
      should_persist: true
    }

    before = PersistentStore.get_stats()
    :ok = PersistentStore.store(event)
    # store/1 is a cast; the synchronous call afterwards is handled after it.
    after_store = PersistentStore.get_stats()

    # >= rather than ==: the EventRouter may persist other events meanwhile. Before
    # the fix events_stored could not move at all.
    assert after_store.events_stored >= before.events_stored + 1
    assert Enum.any?(PersistentStore.query(since: ts, limit: 1_000), &(&1.id == id))
  end
end
