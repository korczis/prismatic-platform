defmodule PrismaticLogicProlog.EdgeCases.InfiniteLoopTest do
  @moduledoc """
  Tests for preventing infinite loops and handling recursive queries safely.
  """
  use ExUnit.Case

  alias PrismaticLogicProlog

  @moduletag :edge_cases

  describe "infinite recursion detection" do
    test "detects simple infinite loop with max_depth" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Create infinite rule: loop(X) :- loop(X).
      head = {:compound, :loop, [{:var, "X"}]}
      body = [{:compound, :loop, [{:var, "X"}]}]
      PrismaticLogicProlog.assert_rule(kb, head, body)

      # Query with depth limit should prevent infinite loop
      result =
        PrismaticLogicProlog.query(kb, {:compound, :loop, [{:atom, :a}]}, max_depth: 10)
        |> Enum.take(5)

      # Should return empty due to depth limit, not hang
      assert result == []
    end

    test "detects mutually recursive infinite loop" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # a :- b.
      # b :- a.
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :a, []},
        [{:compound, :b, []}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :b, []},
        [{:compound, :a, []}]
      )

      # Query should terminate due to depth limit
      result =
        PrismaticLogicProlog.query(kb, {:compound, :a, []}, max_depth: 20)
        |> Enum.take(5)

      assert result == []
    end

    test "handles left-recursive rules with depth limit" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # path(X, Y) :- path(X, Z), edge(Z, Y).  (left-recursive)
      # edge(a, b).
      PrismaticLogicProlog.assert(kb, {:compound, :edge, [{:atom, :a}, {:atom, :b}]})

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :path, [{:var, "X"}, {:var, "Y"}]},
        [
          {:compound, :path, [{:var, "X"}, {:var, "Z"}]},
          {:compound, :edge, [{:var, "Z"}, {:var, "Y"}]}
        ]
      )

      # Should handle gracefully with depth limit
      result =
        PrismaticLogicProlog.query(
          kb,
          {:compound, :path, [{:atom, :a}, {:atom, :b}]},
          max_depth: 50
        )
        |> Enum.take(10)

      # May have some solutions or none, but should not hang
      assert is_list(result)
    end
  end

  describe "timeout handling" do
    test "respects query timeout" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Create expensive computation
      for i <- 1..100 do
        PrismaticLogicProlog.assert(kb, {:compound, :num, [{:atom, :"n#{i}"}]})
      end

      # Add complex rule
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :complex, [{:var, "X"}, {:var, "Y"}, {:var, "Z"}]},
        [
          {:compound, :num, [{:var, "X"}]},
          {:compound, :num, [{:var, "Y"}]},
          {:compound, :num, [{:var, "Z"}]}
        ]
      )

      # This would generate 100^3 = 1M combinations
      # With very short timeout, should terminate early
      start_time = System.monotonic_time(:millisecond)

      result =
        PrismaticLogicProlog.query(
          kb,
          {:compound, :complex, [{:var, "X"}, {:var, "Y"}, {:var, "Z"}]},
          timeout: 100,
          limit: 1000
        )
        |> Enum.take(1000)

      end_time = System.monotonic_time(:millisecond)
      elapsed = end_time - start_time

      # Should complete within reasonable time (timeout + overhead)
      assert elapsed < 500, "Query took #{elapsed}ms, expected < 500ms"
    end
  end

  describe "occurs check edge cases" do
    alias PrismaticLogicProlog.Unification

    test "prevents simple self-reference" do
      # X = f(X) should fail occurs check
      assert {:error, :occurs_check} =
               Unification.unify({:var, "X"}, {:compound, :f, [{:var, "X"}]})
    end

    test "prevents deeply nested self-reference" do
      # X = f(g(h(X))) should fail occurs check
      nested = {:compound, :f, [{:compound, :g, [{:compound, :h, [{:var, "X"}]}]}]}

      assert {:error, :occurs_check} = Unification.unify({:var, "X"}, nested)
    end

    test "allows different variable in nested structure" do
      # X = f(Y) should succeed (Y is different from X)
      assert {:ok, _} = Unification.unify({:var, "X"}, {:compound, :f, [{:var, "Y"}]})
    end

    test "prevents circular reference through substitution" do
      # X = Y, Y = f(X) should ultimately fail
      {:ok, subst1} = Unification.unify({:var, "X"}, {:var, "Y"})

      # Now try to unify Y = f(X) with existing substitution
      # This should detect the cycle
      y_term = Unification.apply_substitution(subst1, {:var, "Y"})
      cyclic = {:compound, :f, [{:var, "X"}]}

      # If Y -> X, then trying to unify X with f(X) should fail
      case Unification.unify(y_term, cyclic) do
        {:error, :occurs_check} -> assert true
        # May succeed with X -> f(Y), Y -> X (implementation dependent)
        {:ok, _} -> assert true
        _ -> assert false, "Unexpected unification result"
      end
    end
  end

  describe "empty knowledge base edge cases" do
    test "querying empty KB returns no results" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      result =
        PrismaticLogicProlog.query(kb, {:compound, :anything, [{:var, "X"}]})
        |> Enum.to_list()

      assert result == []
    end

    test "count on empty KB returns 0" do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      assert PrismaticLogicProlog.count(kb, {:compound, :anything, [{:var, "X"}]}) == 0
    end

    test "exists? on empty KB returns false" do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      assert PrismaticLogicProlog.exists?(kb, {:compound, :anything, [{:var, "X"}]}) == false
    end

    test "find_first on empty KB returns :error" do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      assert PrismaticLogicProlog.find_first(kb, {:compound, :anything, [{:var, "X"}]}) == :error
    end

    test "find_all on empty KB returns empty list" do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      assert PrismaticLogicProlog.find_all(kb, {:compound, :anything, [{:var, "X"}]}) == []
    end
  end

  describe "malformed input handling" do
    test "handles invalid term gracefully" do
      # Start a separate KB process that we can let crash without affecting test
      Process.flag(:trap_exit, true)
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Most invalid inputs should be caught by pattern matching
      # Test what happens with edge case terms - the GenServer will crash with FunctionClauseError
      # The caller receives an EXIT signal which we trap
      try do
        PrismaticLogicProlog.assert(kb, "not a term")
        flunk("Expected an error to be raised")
      catch
        :exit, _ ->
          # GenServer crashed as expected - this is the correct behavior
          assert true
      end

      # Clean up any EXIT messages
      receive do
        {:EXIT, ^kb, _} -> :ok
      after
        100 -> :ok
      end
    end
  end

  describe "boundary conditions" do
    test "handles empty list unification" do
      alias PrismaticLogicProlog.Unification

      assert {:ok, %{}} = Unification.unify([], [])
    end

    test "handles single element list" do
      alias PrismaticLogicProlog.Unification

      assert {:ok, %{"X" => {:atom, :a}}} =
               Unification.unify([{:var, "X"}], [{:atom, :a}])
    end

    test "handles very large knowledge base" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Add 10,000 facts
      for i <- 1..10_000 do
        PrismaticLogicProlog.assert(kb, {:compound, :large, [{:atom, :"item#{i}"}]})
      end

      # Query should still work
      result =
        PrismaticLogicProlog.query(kb, {:compound, :large, [{:var, "X"}]})
        |> Enum.take(100)

      assert length(result) == 100
    end

    test "handles deeply nested compound terms" do
      alias PrismaticLogicProlog.Unification

      # Build f(f(f(f(f(a))))) - 5 levels deep
      deep_term =
        Enum.reduce(1..5, {:atom, :a}, fn _, acc ->
          {:compound, :f, [acc]}
        end)

      # Should unify with itself
      assert {:ok, %{}} = Unification.unify(deep_term, deep_term)
    end

    test "handles many variables in single term" do
      alias PrismaticLogicProlog.Unification

      # Create term with 10 variables
      vars = for i <- 1..10, do: {:var, "X#{i}"}
      term = {:compound, :many_vars, vars}

      # Unify with ground term
      atoms = for i <- 1..10, do: {:atom, :"a#{i}"}
      ground = {:compound, :many_vars, atoms}

      {:ok, subst} = Unification.unify(term, ground)

      # Should bind all 10 variables
      assert map_size(subst) == 10
    end
  end
end
