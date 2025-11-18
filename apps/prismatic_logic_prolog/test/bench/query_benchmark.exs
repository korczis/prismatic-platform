defmodule PrismaticLogicProlog.Bench.QueryBenchmark do
  @moduledoc """
  Performance benchmarks for query engine.

  Targets (from TESTING-STRATEGY.md):
  - Simple queries: <50ms p95
  - Complex queries: <200ms p95
  - Fact assertions: <20ms p95
  """
  use ExUnit.Case

  alias PrismaticLogicProlog

  @moduletag :benchmark
  @moduletag timeout: :infinity

  describe "simple query benchmarks" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Load 1000 facts
      for i <- 1..1_000 do
        PrismaticLogicProlog.assert(kb, {:compound, :number, [{:atom, :"n#{i}"}]})
      end

      {:ok, kb: kb}
    end

    test "simple query performance (1000 facts)", %{kb: kb} do
      {time_us, results} =
        :timer.tc(fn ->
          PrismaticLogicProlog.query(kb, {:compound, :number, [{:var, "X"}]})
          |> Enum.to_list()
        end)

      # Verify correctness
      assert length(results) == 1_000

      # Performance target: <50ms (50,000 microseconds) for p95
      time_ms = time_us / 1_000
      IO.puts("\n  Simple query (1000 facts): #{Float.round(time_ms, 2)}ms")

      assert time_us < 50_000,
             "Simple query took #{time_us}μs (#{Float.round(time_ms, 2)}ms), expected < 50ms"
    end

    test "simple query with filter performance", %{kb: kb} do
      {time_us, results} =
        :timer.tc(fn ->
          PrismaticLogicProlog.query(kb, {:compound, :number, [{:atom, :n500}]})
          |> Enum.to_list()
        end)

      # Verify correctness
      assert length(results) == 1

      # Should be very fast for single result
      time_ms = time_us / 1_000
      IO.puts("  Simple filtered query (1 result): #{Float.round(time_ms, 2)}ms")

      assert time_us < 10_000,
             "Filtered query took #{time_us}μs (#{Float.round(time_ms, 2)}ms), expected < 10ms"
    end

    test "count query performance", %{kb: kb} do
      {time_us, count} =
        :timer.tc(fn ->
          PrismaticLogicProlog.count(kb, {:compound, :number, [{:var, "X"}]})
        end)

      # Verify correctness
      assert count == 1_000

      # Should be fast
      time_ms = time_us / 1_000
      IO.puts("  Count query (1000 facts): #{Float.round(time_ms, 2)}ms")

      assert time_us < 50_000,
             "Count query took #{time_us}μs (#{Float.round(time_ms, 2)}ms), expected < 50ms"
    end

    test "exists? query performance", %{kb: kb} do
      {time_us, exists} =
        :timer.tc(fn ->
          PrismaticLogicProlog.exists?(kb, {:compound, :number, [{:atom, :n500}]})
        end)

      # Verify correctness
      assert exists == true

      # Should be very fast (early termination)
      time_ms = time_us / 1_000
      IO.puts("  Exists query (early termination): #{Float.round(time_ms, 2)}ms")

      assert time_us < 5_000,
             "Exists query took #{time_us}μs (#{Float.round(time_ms, 2)}ms), expected < 5ms"
    end
  end

  describe "complex query benchmarks" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Build parent chain: parent(1,2), parent(2,3), ..., parent(99,100)
      for i <- 1..99 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :parent, [{:atom, :"p#{i}"}, {:atom, :"p#{i + 1}"}]}
        )
      end

      # Add grandparent rule
      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      PrismaticLogicProlog.assert_rule(kb, head, body)

      # Add ancestor rule (recursive)
      # ancestor(X, Y) :- parent(X, Y).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
      )

      # ancestor(X, Z) :- parent(X, Y), ancestor(Y, Z).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      {:ok, kb: kb}
    end

    test "grandparent query performance", %{kb: kb} do
      {time_us, results} =
        :timer.tc(fn ->
          PrismaticLogicProlog.query(kb, {:compound, :grandparent, [{:var, "X"}, {:var, "Y"}]})
          |> Enum.to_list()
        end)

      # Verify correctness (should find 98 grandparent relationships)
      assert length(results) == 98

      # Performance target: <200ms (200,000 microseconds) for p95
      time_ms = time_us / 1_000
      IO.puts("\n  Grandparent query (98 results): #{Float.round(time_ms, 2)}ms")

      assert time_us < 200_000,
             "Grandparent query took #{time_us}μs (#{Float.round(time_ms, 2)}ms), expected < 200ms"
    end

    test "ancestor query performance (recursive)", %{kb: kb} do
      {time_us, results} =
        :timer.tc(fn ->
          # Find all ancestors of p50 (should be 1..49)
          PrismaticLogicProlog.query(
            kb,
            {:compound, :ancestor, [{:var, "X"}, {:atom, :p50}]},
            max_depth: 100
          )
          |> Enum.to_list()
        end)

      # Verify correctness
      assert length(results) == 49

      # Performance target: <200ms (200,000 microseconds) for p95
      time_ms = time_us / 1_000
      IO.puts("  Recursive ancestor query (49 results): #{Float.round(time_ms, 2)}ms")

      assert time_us < 200_000,
             "Ancestor query took #{time_us}μs (#{Float.round(time_ms, 2)}ms), expected < 200ms"
    end

    test "deep recursion query performance", %{kb: kb} do
      {time_us, results} =
        :timer.tc(fn ->
          # Find if p1 is ancestor of p100 (requires 99-deep recursion)
          PrismaticLogicProlog.query(
            kb,
            {:compound, :ancestor, [{:atom, :p1}, {:atom, :p100}]},
            max_depth: 150
          )
          |> Enum.to_list()
        end)

      # Verify correctness
      assert length(results) >= 1

      # Performance target: <200ms (200,000 microseconds) for p95
      time_ms = time_us / 1_000
      IO.puts("  Deep recursion query (depth 99): #{Float.round(time_ms, 2)}ms")

      assert time_us < 200_000,
             "Deep recursion query took #{time_us}μs (#{Float.round(time_ms, 2)}ms), expected < 200ms"
    end
  end

  describe "assertion benchmarks" do
    test "fact assertion performance" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      times =
        for i <- 1..100 do
          fact = {:compound, :test, [{:atom, :"fact#{i}"}]}

          {time_us, :ok} =
            :timer.tc(fn ->
              PrismaticLogicProlog.assert(kb, fact)
            end)

          time_us
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)
      p95_time = Enum.at(Enum.sort(times), 94)

      avg_ms = avg_time / 1_000
      max_ms = max_time / 1_000
      p95_ms = p95_time / 1_000

      IO.puts("\n  Fact assertion (100 iterations):")
      IO.puts("    Average: #{Float.round(avg_ms, 2)}ms")
      IO.puts("    Max: #{Float.round(max_ms, 2)}ms")
      IO.puts("    P95: #{Float.round(p95_ms, 2)}ms")

      # Performance target: <20ms p95
      assert p95_time < 20_000,
             "Fact assertion p95 was #{p95_time}μs (#{Float.round(p95_ms, 2)}ms), expected < 20ms"
    end

    test "rule assertion performance" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      times =
        for i <- 1..100 do
          head = {:compound, :test, [{:var, "X"}]}
          body = [{:compound, :fact, [{:var, "X"}]}]

          {time_us, :ok} =
            :timer.tc(fn ->
              PrismaticLogicProlog.assert_rule(kb, head, body)
            end)

          time_us
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)
      p95_time = Enum.at(Enum.sort(times), 94)

      avg_ms = avg_time / 1_000
      max_ms = max_time / 1_000
      p95_ms = p95_time / 1_000

      IO.puts("\n  Rule assertion (100 iterations):")
      IO.puts("    Average: #{Float.round(avg_ms, 2)}ms")
      IO.puts("    Max: #{Float.round(max_ms, 2)}ms")
      IO.puts("    P95: #{Float.round(p95_ms, 2)}ms")

      # Performance target: <20ms p95
      assert p95_time < 20_000,
             "Rule assertion p95 was #{p95_time}μs (#{Float.round(p95_ms, 2)}ms), expected < 20ms"
    end
  end

  describe "unification benchmarks" do
    alias PrismaticLogicProlog.Unification

    test "simple unification performance" do
      times =
        for _i <- 1..1_000 do
          t1 = {:compound, :parent, [{:var, "X"}, {:var, "Y"}]}
          t2 = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}

          {time_us, {:ok, _}} =
            :timer.tc(fn ->
              Unification.unify(t1, t2)
            end)

          time_us
        end

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)
      p95_time = Enum.at(Enum.sort(times), 949)

      avg_ms = avg_time / 1_000
      max_ms = max_time / 1_000
      p95_ms = p95_time / 1_000

      IO.puts("\n  Simple unification (1000 iterations):")
      IO.puts("    Average: #{Float.round(avg_ms, 3)}ms")
      IO.puts("    Max: #{Float.round(max_ms, 3)}ms")
      IO.puts("    P95: #{Float.round(p95_ms, 3)}ms")

      # Should be very fast - target <1ms p95
      assert p95_time < 1_000,
             "Unification p95 was #{p95_time}μs (#{Float.round(p95_ms, 3)}ms), expected < 1ms"
    end
  end
end
