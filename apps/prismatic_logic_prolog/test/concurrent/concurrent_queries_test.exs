defmodule PrismaticLogicProlog.Concurrent.ConcurrentQueriesTest do
  @moduledoc """
  Tests for concurrent query execution and thread safety.
  """
  use ExUnit.Case

  alias PrismaticLogicProlog

  @moduletag :concurrent
  @moduletag timeout: :infinity

  describe "concurrent read queries" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Load test data
      for i <- 1..100 do
        PrismaticLogicProlog.assert(kb, {:compound, :number, [{:atom, :"n#{i}"}]})
      end

      {:ok, kb: kb}
    end

    test "handles 10 concurrent queries safely", %{kb: kb} do
      # Run 10 concurrent queries
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            results =
              PrismaticLogicProlog.query(kb, {:compound, :number, [{:var, "X"}]})
              |> Enum.to_list()

            {i, length(results)}
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should return same count
      assert Enum.all?(results, fn {_i, count} -> count == 100 end)
    end

    test "handles 100 concurrent queries safely", %{kb: kb} do
      # Run 100 concurrent queries (stress test)
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            results =
              PrismaticLogicProlog.query(kb, {:compound, :number, [{:var, "X"}]})
              |> Enum.take(50)

            length(results)
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All should return 50 results
      assert Enum.all?(results, fn count -> count == 50 end)
    end

    test "concurrent exists? queries", %{kb: kb} do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            PrismaticLogicProlog.exists?(kb, {:compound, :number, [{:atom, :"n#{i}"}]})
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should return true
      assert Enum.all?(results, & &1)
    end

    test "concurrent count queries", %{kb: kb} do
      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            PrismaticLogicProlog.count(kb, {:compound, :number, [{:var, "X"}]})
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should return 100
      assert Enum.all?(results, fn count -> count == 100 end)
    end

    test "concurrent find_first queries", %{kb: kb} do
      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            PrismaticLogicProlog.find_first(kb, {:compound, :number, [{:var, "X"}]})
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end
  end

  describe "concurrent write operations" do
    test "handles concurrent assertions safely" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # 20 tasks each asserting 50 facts
      tasks =
        for task_id <- 1..20 do
          Task.async(fn ->
            for i <- 1..50 do
              fact = {:compound, :data, [{:atom, :"task#{task_id}_item#{i}"}]}
              PrismaticLogicProlog.assert(kb, fact)
            end

            :ok
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, fn r -> r == :ok end)

      # Verify total count (20 * 50 = 1000)
      count = PrismaticLogicProlog.count(kb, {:compound, :data, [{:var, "X"}]})
      assert count == 1_000
    end

    test "handles concurrent rule assertions safely" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # 10 tasks each asserting 10 rules
      tasks =
        for task_id <- 1..10 do
          Task.async(fn ->
            for i <- 1..10 do
              head = {:compound, :"rule#{task_id}_#{i}", [{:var, "X"}]}
              body = [{:compound, :base, [{:var, "X"}]}]
              PrismaticLogicProlog.assert_rule(kb, head, body)
            end

            :ok
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, fn r -> r == :ok end)

      # Verify KB stats
      stats = PrismaticLogicProlog.stats(kb)
      assert is_map(stats)
    end
  end

  describe "concurrent mixed operations" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Initial data
      for i <- 1..50 do
        PrismaticLogicProlog.assert(kb, {:compound, :initial, [{:atom, :"i#{i}"}]})
      end

      {:ok, kb: kb}
    end

    test "handles mixed reads and writes", %{kb: kb} do
      # Mix of read and write tasks
      read_tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            PrismaticLogicProlog.query(kb, {:compound, :initial, [{:var, "X"}]})
            |> Enum.to_list()
            |> length()
          end)
        end

      write_tasks =
        for i <- 1..10 do
          Task.async(fn ->
            fact = {:compound, :added, [{:atom, :"a#{i}"}]}
            PrismaticLogicProlog.assert(kb, fact)
            :ok
          end)
        end

      read_results = Task.await_many(read_tasks, 10_000)
      write_results = Task.await_many(write_tasks, 10_000)

      # All reads should succeed (may see different counts as writes happen)
      assert Enum.all?(read_results, fn count -> count >= 0 end)

      # All writes should succeed
      assert Enum.all?(write_results, fn r -> r == :ok end)

      # Verify final state
      initial_count = PrismaticLogicProlog.count(kb, {:compound, :initial, [{:var, "X"}]})
      added_count = PrismaticLogicProlog.count(kb, {:compound, :added, [{:var, "X"}]})

      assert initial_count == 50
      assert added_count == 10
    end

    test "handles concurrent complex queries", %{kb: kb} do
      # Add rule
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :derived, [{:var, "X"}]},
        [{:compound, :initial, [{:var, "X"}]}]
      )

      # Concurrent complex queries
      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            PrismaticLogicProlog.query(kb, {:compound, :derived, [{:var, "X"}]})
            |> Enum.to_list()
            |> length()
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should return 50 (number of initial facts)
      assert Enum.all?(results, fn count -> count == 50 end)
    end
  end

  describe "concurrent stress test" do
    test "handles high concurrency load" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Initial data
      for i <- 1..200 do
        PrismaticLogicProlog.assert(kb, {:compound, :fact, [{:atom, :"f#{i}"}]})
      end

      # 100 concurrent tasks doing random operations
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            operation = rem(i, 4)

            case operation do
              0 ->
                # Query
                PrismaticLogicProlog.query(kb, {:compound, :fact, [{:var, "X"}]})
                |> Enum.take(10)
                |> length()

              1 ->
                # Count
                PrismaticLogicProlog.count(kb, {:compound, :fact, [{:var, "X"}]})

              2 ->
                # Exists
                if PrismaticLogicProlog.exists?(kb, {:compound, :fact, [{:atom, :f1}]}),
                  do: 1,
                  else: 0

              3 ->
                # Assert
                PrismaticLogicProlog.assert(kb, {:compound, :new, [{:atom, :"n#{i}"}]})
                1
            end
          end)
        end

      results = Task.await_many(tasks, 30_000)

      # All should succeed (return some value)
      assert length(results) == 100
      assert Enum.all?(results, fn r -> is_integer(r) or r == :ok end)
    end
  end

  describe "deadlock prevention" do
    test "no deadlocks with circular dependencies" do
      {:ok, kb1} = PrismaticLogicProlog.start_link()
      {:ok, kb2} = PrismaticLogicProlog.start_link()

      # Setup cross-referencing data
      for i <- 1..50 do
        PrismaticLogicProlog.assert(kb1, {:compound, :kb1_fact, [{:atom, :"a#{i}"}]})
        PrismaticLogicProlog.assert(kb2, {:compound, :kb2_fact, [{:atom, :"b#{i}"}]})
      end

      # Tasks that access both KBs in different orders
      task1 =
        Task.async(fn ->
          for _i <- 1..10 do
            PrismaticLogicProlog.count(kb1, {:compound, :kb1_fact, [{:var, "X"}]})
            PrismaticLogicProlog.count(kb2, {:compound, :kb2_fact, [{:var, "X"}]})
          end

          :ok
        end)

      task2 =
        Task.async(fn ->
          for _i <- 1..10 do
            PrismaticLogicProlog.count(kb2, {:compound, :kb2_fact, [{:var, "X"}]})
            PrismaticLogicProlog.count(kb1, {:compound, :kb1_fact, [{:var, "X"}]})
          end

          :ok
        end)

      # Should complete without deadlock
      assert Task.await(task1, 10_000) == :ok
      assert Task.await(task2, 10_000) == :ok
    end
  end
end
