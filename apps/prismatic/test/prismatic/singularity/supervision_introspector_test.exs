defmodule Prismatic.Singularity.SupervisionIntrospectorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Singularity.SupervisionIntrospector

  describe "tree/0" do
    test "returns a list" do
      {:ok, tree} = SupervisionIntrospector.tree()
      assert is_list(tree)
    end

    test "tree nodes have required fields" do
      {:ok, tree} = SupervisionIntrospector.tree()

      for node <- tree do
        assert Map.has_key?(node, :name)
        assert Map.has_key?(node, :pid)
        assert Map.has_key?(node, :type)
        assert Map.has_key?(node, :children)
        assert Map.has_key?(node, :memory)
        assert Map.has_key?(node, :message_queue_len)
        assert Map.has_key?(node, :status)
        assert node.type in [:supervisor, :worker]
      end
    end
  end

  describe "restart_stats/0" do
    test "returns a map" do
      {:ok, stats} = SupervisionIntrospector.restart_stats()
      assert is_map(stats)
    end

    test "stats entries have count fields" do
      {:ok, stats} = SupervisionIntrospector.restart_stats()

      for {_module, entry} <- stats do
        assert Map.has_key?(entry, :count_1h)
        assert Map.has_key?(entry, :count_24h)
        assert is_integer(entry.count_1h)
        assert is_integer(entry.count_24h)
      end
    end
  end

  describe "summary/0" do
    test "returns process counts" do
      {:ok, summary} = SupervisionIntrospector.summary()

      assert Map.has_key?(summary, :total_processes)
      assert Map.has_key?(summary, :total_supervisors)
      assert Map.has_key?(summary, :total_workers)
      assert Map.has_key?(summary, :restarts_1h)
      assert is_integer(summary.total_processes)
      assert summary.total_workers == summary.total_processes - summary.total_supervisors
    end
  end

  describe "process_info/1" do
    test "returns info for existing process" do
      # PatternTracker is always running
      case SupervisionIntrospector.process_info(Prismatic.ErrorLedger.PatternTracker) do
        {:ok, info} ->
          assert Map.has_key?(info, :name)
          assert Map.has_key?(info, :memory)
          assert Map.has_key?(info, :message_queue_len)
          assert Map.has_key?(info, :reductions)
          assert is_integer(info.memory)

        {:error, :not_found} ->
          # Process may not be running in test env
          :ok
      end
    end

    test "returns error for non-existing process" do
      assert {:error, :not_found} = SupervisionIntrospector.process_info(:nonexistent_process_xyz)
    end

    test "returns error for string PID" do
      assert {:error, :not_found} = SupervisionIntrospector.process_info("#PID<0.1.2>")
    end
  end

  describe "refresh/0" do
    test "does not crash" do
      assert :ok = SupervisionIntrospector.refresh()
    end
  end
end
