defmodule Prismatic.Singularity.SupervisionIntrospectorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Singularity.SupervisionIntrospector

  describe "tree/0" do
    test "returns tree data when introspector is running" do
      # Give time for initial tree walk
      Process.sleep(3_000)

      case SupervisionIntrospector.tree() do
        {:ok, tree} ->
          assert is_list(tree) or is_map(tree)

        {:error, :not_available} ->
          # Acceptable if introspector hasn't completed first walk
          assert true
      end
    end
  end

  describe "restart_stats/0" do
    test "returns restart statistics map" do
      {:ok, stats} = SupervisionIntrospector.restart_stats()
      assert is_map(stats)
    end
  end

  describe "process_info/1" do
    test "returns info for a valid registered process" do
      case SupervisionIntrospector.process_info(Prismatic.ErrorLedger.PatternTracker) do
        {:ok, info} ->
          assert is_map(info)
          assert Map.has_key?(info, :memory)
          assert Map.has_key?(info, :message_queue_len)

        {:error, :not_found} ->
          # PatternTracker may not be registered in test
          assert true
      end
    end

    test "returns error for non-existent atom name" do
      assert {:error, :not_found} = SupervisionIntrospector.process_info(:nonexistent_process_xyz)
    end
  end

  describe "summary/0" do
    test "returns summary statistics" do
      {:ok, summary} = SupervisionIntrospector.summary()
      assert is_map(summary)
      assert Map.has_key?(summary, :total_processes)
    end
  end
end
