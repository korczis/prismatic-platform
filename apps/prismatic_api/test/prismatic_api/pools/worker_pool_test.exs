defmodule PrismaticApi.Pools.WorkerPoolTest do
  use ExUnit.Case, async: false

  alias PrismaticApi.Pools.WorkerPool

  describe "async/2" do
    test "executes function and returns result" do
      result = WorkerPool.async(fn -> 42 end)
      assert {:ok, 42} = result
    end

    test "handles successful computation" do
      compute = fn ->
        :timer.sleep(10)
        "computed"
      end

      result = WorkerPool.async(compute)
      assert {:ok, "computed"} = result
    end

    test "handles function that returns error tuple" do
      error_fn = fn -> {:error, "test error"} end
      result = WorkerPool.async(error_fn)

      # The function's return value is wrapped in {:ok, _}
      assert {:ok, {:error, "test error"}} = result
    end

    @tag timeout: 10_000
    test "returns timeout error for slow functions" do
      slow_fn = fn ->
        :timer.sleep(10_000)
        "never returns"
      end

      # With a 500ms timeout and a 10s sleep, this should timeout
      result = WorkerPool.async(slow_fn, timeout: 500)
      assert {:error, :timeout} = result
    end
  end

  describe "cast/2" do
    test "executes function in background" do
      parent = self()
      ref = make_ref()

      fun = fn ->
        send(parent, {:done, ref})
      end

      assert :ok = WorkerPool.cast(fun)

      assert_receive {:done, ^ref}, 1_000
    end
  end

  describe "stats/0" do
    test "returns pool statistics" do
      stats = WorkerPool.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_executed)
      assert Map.has_key?(stats, :total_succeeded)
      assert Map.has_key?(stats, :current_active)
      assert Map.has_key?(stats, :available)
      assert Map.has_key?(stats, :pool_size)
    end
  end

  describe "available?/0" do
    test "returns true when workers are available" do
      assert WorkerPool.available?()
    end
  end
end
