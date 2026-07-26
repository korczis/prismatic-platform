defmodule PrismaticBlackboard.DistributedTest do
  use ExUnit.Case, async: true

  alias PrismaticBlackboard.{Distributed, Memory}

  @moduletag :distributed

  setup do
    # Start a local memory instance for testing
    {:ok, memory_pid} =
      Memory.start_link(name: :"test_memory_dist_#{System.unique_integer([:positive])}")

    on_exit(fn ->
      if Process.alive?(memory_pid), do: GenServer.stop(memory_pid)
    end)

    %{memory: memory_pid}
  end

  describe "start_link/1" do
    test "starts distributed coordinator", %{memory: memory} do
      name = :"dist_test_#{System.unique_integer([:positive])}"

      {:ok, pid} =
        Distributed.start_link(
          blackboard: memory,
          name: name,
          sync_interval_ms: 600_000,
          partition_detection_ms: 600_000
        )

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "requires blackboard option" do
      # GenServer.start_link/2-3 only converts an init/1 crash into a clean
      # {:error, reason} return when the caller traps exits; otherwise the
      # crash kills the caller via the link (ExUnit test processes don't
      # trap exits by default), so assert_raise can't observe it here.
      Process.flag(:trap_exit, true)

      assert {:error, {%KeyError{key: :blackboard}, _stacktrace}} =
               Distributed.start_link(name: :dist_no_bb)
    end
  end

  describe "merge_states/2" do
    test "merges non-overlapping frames" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      local = [
        %{id: "a", type: :task, data: %{}, created_at: now}
      ]

      remote = [
        %{id: "b", type: :event, data: %{}, created_at: now}
      ]

      merged = Distributed.merge_states(local, remote)

      ids = Enum.map(merged, & &1.id) |> Enum.sort()
      assert ids == ["a", "b"]
    end

    test "resolves conflicts with last-writer-wins" do
      old = DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.truncate(:second)
      new = DateTime.utc_now() |> DateTime.truncate(:second)

      local = [
        %{id: "conflict", type: :task, data: %{value: "local"}, created_at: old}
      ]

      remote = [
        %{id: "conflict", type: :task, data: %{value: "remote"}, created_at: new}
      ]

      merged = Distributed.merge_states(local, remote)

      assert length(merged) == 1
      [frame] = merged
      assert frame.id == "conflict"
      assert frame.data.value == "remote"
    end

    test "keeps local frame when it is newer" do
      old = DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.truncate(:second)
      new = DateTime.utc_now() |> DateTime.truncate(:second)

      local = [
        %{id: "conflict", type: :task, data: %{value: "local"}, created_at: new}
      ]

      remote = [
        %{id: "conflict", type: :task, data: %{value: "remote"}, created_at: old}
      ]

      merged = Distributed.merge_states(local, remote)

      assert length(merged) == 1
      [frame] = merged
      assert frame.data.value == "local"
    end

    test "handles empty local frames" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      remote = [%{id: "a", type: :task, data: %{}, created_at: now}]

      merged = Distributed.merge_states([], remote)
      assert length(merged) == 1
      assert hd(merged).id == "a"
    end

    test "handles empty remote frames" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      local = [%{id: "a", type: :task, data: %{}, created_at: now}]

      merged = Distributed.merge_states(local, [])
      assert length(merged) == 1
      assert hd(merged).id == "a"
    end

    test "handles both empty" do
      assert Distributed.merge_states([], []) == []
    end

    test "merges multiple overlapping and non-overlapping frames" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      old = DateTime.add(now, -3600, :second)

      local = [
        %{id: "a", type: :task, data: %{v: "la"}, created_at: now},
        %{id: "b", type: :task, data: %{v: "lb"}, created_at: old},
        %{id: "c", type: :task, data: %{v: "lc"}, created_at: now}
      ]

      remote = [
        %{id: "a", type: :task, data: %{v: "ra"}, created_at: old},
        %{id: "b", type: :task, data: %{v: "rb"}, created_at: now},
        %{id: "d", type: :task, data: %{v: "rd"}, created_at: now}
      ]

      merged = Distributed.merge_states(local, remote)
      merged_map = Map.new(merged, fn f -> {f.id, f} end)

      assert map_size(merged_map) == 4
      # "a" - local is newer
      assert merged_map["a"].data.v == "la"
      # "b" - remote is newer
      assert merged_map["b"].data.v == "rb"
      # "c" - only in local
      assert merged_map["c"].data.v == "lc"
      # "d" - only in remote
      assert merged_map["d"].data.v == "rd"
    end
  end

  describe "cluster_health/0" do
    test "returns health for single node" do
      health = Distributed.cluster_health()

      assert is_map(health)
      assert is_list(health.nodes)
      assert health.status in [:healthy, :degraded, :partitioned]
      assert is_map(health.node_statuses)
      assert health.sync_lag_ms == 0
    end
  end

  describe "broadcast/2" do
    test "broadcasts update (no-op on single node)", %{memory: memory} do
      name = :"dist_broadcast_#{System.unique_integer([:positive])}"

      {:ok, pid} =
        Distributed.start_link(
          blackboard: memory,
          name: name,
          sync_interval_ms: 600_000,
          partition_detection_ms: 600_000
        )

      now = DateTime.utc_now() |> DateTime.truncate(:second)
      frame = %{id: "bcast-1", type: :task, data: %{v: 1}, created_at: now}

      assert :ok = Distributed.broadcast(pid, {:put, frame})

      GenServer.stop(pid)
    end
  end

  describe "sync/2" do
    test "returns error for unreachable node", %{memory: memory} do
      name = :"dist_sync_#{System.unique_integer([:positive])}"

      {:ok, pid} =
        Distributed.start_link(
          blackboard: memory,
          name: name,
          sync_interval_ms: 600_000,
          partition_detection_ms: 600_000
        )

      assert {:error, :node_unreachable} = Distributed.sync(pid, :nonexistent_node@nowhere)

      GenServer.stop(pid)
    end
  end

  describe "partition_recovery/1" do
    test "handles recovery with no partitioned nodes", %{memory: memory} do
      name = :"dist_recovery_#{System.unique_integer([:positive])}"

      {:ok, pid} =
        Distributed.start_link(
          blackboard: memory,
          name: name,
          sync_interval_ms: 600_000,
          partition_detection_ms: 600_000
        )

      assert :ok = Distributed.partition_recovery(pid)

      GenServer.stop(pid)
    end
  end

  describe "get_sync_summary/1" do
    test "returns summary of blackboard state", %{memory: memory} do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      frame = %{id: "summary-1", type: :task, data: %{v: 1}, created_at: now}
      :ok = Memory.put(memory, frame)

      {:ok, summary} = Distributed.get_sync_summary(memory)

      assert is_map(summary)
      assert Map.has_key?(summary, "summary-1")
    end

    test "returns empty summary for empty blackboard", %{memory: memory} do
      {:ok, summary} = Distributed.get_sync_summary(memory)
      assert summary == %{}
    end
  end
end
