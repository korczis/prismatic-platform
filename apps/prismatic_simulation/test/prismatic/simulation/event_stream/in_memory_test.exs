defmodule Prismatic.Simulation.EventStream.InMemoryTest do
  use ExUnit.Case, async: true
  use Prismatic.Simulation.EventStreamContract

  alias Prismatic.Simulation.EventStream.InMemory

  defp new_store do
    {:ok, handle} = InMemory.new()
    {InMemory, handle}
  end

  # The nine tests above are injected by EventStreamContract — they are the
  # promises EVERY adapter makes, and they are what makes this file worth having.
  #
  # The ones below are the opposite: assertions that only make sense for THIS
  # adapter, which a shared contract cannot express. The contract cannot assume
  # per-store isolation, because a database-backed adapter legitimately shares
  # one connection across stores; here isolation comes from allocating a private
  # ETS table per new/0, and if that regressed to a named table every concurrent
  # test in the suite would start seeing each other's events.
  describe "new/0 isolation (adapter-specific)" do
    test "each call allocates a distinct table" do
      {:ok, a} = InMemory.new()
      {:ok, b} = InMemory.new()

      refute a.tid == b.tid
    end

    test "events appended to one store are invisible to another" do
      {mod, a} = new_store()
      {_mod, b} = new_store()

      {:ok, _} = mod.append(a, "s1", 0, [build_event("s1", 1, "c1")])

      assert {:ok, 1} = mod.latest_sequence(a, "s1")
      assert {:ok, 0} = mod.latest_sequence(b, "s1")
      assert {:ok, []} = mod.load(b, "s1", 1)
    end

    test "a command seen in one store is not seen in another" do
      {mod, a} = new_store()
      {_mod, b} = new_store()

      {:ok, _} = mod.append(a, "s1", 0, [build_event("s1", 1, "cmd-1")])

      assert mod.command_seen?(a, "s1", "cmd-1")
      refute mod.command_seen?(b, "s1", "cmd-1")
    end

    test "the store handle carries no PID, so it is not process-bound" do
      {:ok, store} = InMemory.new()

      refute is_pid(store.tid)
    end
  end
end
