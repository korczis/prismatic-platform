defmodule Prismatic.Societies.RepairQueueTest do
  @moduledoc """
  Unit tests for the RepairQueue GenServer.

  Each test starts its own *unnamed* GenServer instance (rather than reusing
  the application-wide singleton registered under the module name), so state
  never leaks between tests and the assertions on an empty queue are genuine
  rather than vacuous. We exercise the non-broadcasting read/update paths
  directly through the instance pid, keeping the suite hermetic — no PubSub or
  full supervision tree required.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Societies.RepairQueue

  @moduletag :unit

  setup do
    # Unnamed instance → isolated per-test state, independent of any singleton
    # the application supervisor may have started.
    {:ok, pid} = GenServer.start_link(RepairQueue, [])
    on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
    {:ok, queue: pid}
  end

  describe "stats" do
    test "a fresh queue reports an ok-tuple wrapping a stats map", %{queue: pid} do
      assert {:ok, stats} = GenServer.call(pid, :get_stats)
      assert is_map(stats)
    end
  end

  describe "list_tickets" do
    test "a fresh queue lists no tickets", %{queue: pid} do
      assert {:ok, []} = GenServer.call(pid, {:list_tickets, []})
    end

    test "a status filter on a fresh queue lists no tickets", %{queue: pid} do
      assert {:ok, []} = GenServer.call(pid, {:list_tickets, status: :pending})
    end
  end

  describe "get_status" do
    test "returns {:error, :not_found} for an unknown ticket id", %{queue: pid} do
      assert {:error, :not_found} = GenServer.call(pid, {:get_status, "does-not-exist"})
    end
  end

  describe "update_status" do
    test "updating an unknown ticket is a no-op that keeps the server alive", %{queue: pid} do
      GenServer.cast(pid, {:update_status, "missing-id", :completed, "n/a"})
      # Server remains responsive and the queue is still empty.
      assert {:ok, []} = GenServer.call(pid, {:list_tickets, []})
    end
  end
end
