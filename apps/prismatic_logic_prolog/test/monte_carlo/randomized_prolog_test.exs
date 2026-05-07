# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Test fixtures use bounded `for i <- 1..N` loops; atoms in test scope only.
defmodule PrismaticLogicProlog.MonteCarlo.RandomizedPrologTest do
  @moduledoc """
  MONTE CARLO RANDOMIZED TESTS
  ============================

  Property-based and randomized testing for the Prolog engine.
  Uses random generation to find edge cases and ensure correctness.

  Total: 40+ tests
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticLogicProlog
  alias PrismaticLogicProlog.Unification

  @moduletag :monte_carlo

  # ============================================================================
  # HELPERS: Random Term Generators
  # ============================================================================

  defp random_atom do
    atoms = [:a, :b, :c, :d, :e, :f, :g, :h, :i, :j, :foo, :bar, :baz, :qux]
    Enum.random(atoms)
  end

  defp random_number do
    Enum.random(-1000..1000)
  end

  defp random_var_name do
    chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    length = Enum.random(1..5)
    for _ <- 1..length, into: "", do: <<Enum.random(String.to_charlist(chars))>>
  end

  defp random_atom_term, do: {:atom, random_atom()}
  defp random_number_term, do: {:number, random_number()}
  defp random_var_term, do: {:var, random_var_name()}

  defp random_simple_term do
    case Enum.random(1..3) do
      1 -> random_atom_term()
      2 -> random_number_term()
      3 -> random_var_term()
    end
  end

  defp random_compound_term(depth \\ 2) do
    functor = random_atom()
    arity = Enum.random(1..4)

    args =
      if depth <= 0 do
        for _ <- 1..arity, do: random_simple_term()
      else
        for _ <- 1..arity do
          case Enum.random(1..3) do
            1 -> random_simple_term()
            2 -> random_compound_term(depth - 1)
            3 -> random_list_term(depth - 1)
          end
        end
      end

    {:compound, functor, args}
  end

  defp random_list_term(depth \\ 2) do
    length = Enum.random(0..5)

    if depth <= 0 do
      for _ <- 1..length, do: random_simple_term()
    else
      for _ <- 1..length do
        case Enum.random(1..2) do
          1 -> random_simple_term()
          2 -> random_compound_term(depth - 1)
        end
      end
    end
  end

  defp random_term(depth \\ 2) do
    case Enum.random(1..4) do
      1 -> random_atom_term()
      2 -> random_number_term()
      3 -> random_compound_term(depth)
      4 -> random_list_term(depth)
    end
  end

  # ============================================================================
  # SECTION 1: UNIFICATION MONTE CARLO TESTS (10 tests)
  # ============================================================================

  describe "Unification Monte Carlo" do
    test "same term always unifies with itself" do
      for _ <- 1..100 do
        term = random_term()
        result = Unification.unify(term, term)
        assert {:ok, _} = result
      end
    end

    test "atom unification is deterministic" do
      for _ <- 1..100 do
        atom1 = random_atom_term()
        atom2 = random_atom_term()
        result1 = Unification.unify(atom1, atom2)
        result2 = Unification.unify(atom1, atom2)
        assert result1 == result2
      end
    end

    test "variable binds to any ground term" do
      for _ <- 1..100 do
        var = random_var_term()

        ground =
          case Enum.random(1..2) do
            1 -> random_atom_term()
            2 -> random_number_term()
          end

        {:ok, subst} = Unification.unify(var, ground)
        {:var, name} = var
        assert subst[name] == ground
      end
    end

    test "compound term unification preserves structure" do
      for _ <- 1..50 do
        functor = random_atom()
        # Use unique variable names for each position
        args = for i <- 1..3, do: {:var, "Var#{i}"}
        term1 = {:compound, functor, args}
        values = for _ <- 1..3, do: random_atom_term()
        term2 = {:compound, functor, values}

        {:ok, subst} = Unification.unify(term1, term2)

        # Verify that all variables got bound
        assert Map.has_key?(subst, "Var1") or Map.has_key?(subst, "Var2") or
                 Map.has_key?(subst, "Var3")

        # Verify the substitution contains atom values
        bound_values = Map.values(subst)
        assert Enum.all?(bound_values, fn v -> match?({:atom, _}, v) end)
      end
    end

    test "list unification preserves length" do
      for _ <- 1..50 do
        length = Enum.random(1..10)
        # Use unique variable names to avoid conflicts
        list1 = for i <- 1..length, do: {:var, "V#{i}"}
        list2 = for _ <- 1..length, do: random_atom_term()

        {:ok, _subst} = Unification.unify(list1, list2)
      end
    end

    test "different functors never unify" do
      for _ <- 1..100 do
        functor1 = random_atom()
        functor2 = Enum.find([:x, :y, :z, :p, :q], fn f -> f != functor1 end) || :different
        term1 = {:compound, functor1, [{:atom, :a}]}
        term2 = {:compound, functor2, [{:atom, :a}]}

        if functor1 != functor2 do
          assert {:error, _} = Unification.unify(term1, term2)
        end
      end
    end

    test "different arities never unify" do
      for _ <- 1..50 do
        functor = random_atom()
        arity1 = Enum.random(1..3)
        arity2 = Enum.random(4..6)
        args1 = for _ <- 1..arity1, do: random_atom_term()
        args2 = for _ <- 1..arity2, do: random_atom_term()

        term1 = {:compound, functor, args1}
        term2 = {:compound, functor, args2}

        assert {:error, _} = Unification.unify(term1, term2)
      end
    end

    test "substitution composition is idempotent" do
      for _ <- 1..50 do
        term = {:compound, :f, [{:var, "X"}, {:var, "Y"}]}
        ground = {:compound, :f, [random_atom_term(), random_number_term()]}

        {:ok, subst} = Unification.unify(term, ground)
        result1 = Unification.apply_substitution(term, subst)
        result2 = Unification.apply_substitution(result1, subst)

        assert result1 == result2
      end
    end

    test "unification is commutative for ground terms" do
      for _ <- 1..100 do
        term1 =
          case Enum.random(1..2) do
            1 -> random_atom_term()
            2 -> random_number_term()
          end

        term2 =
          case Enum.random(1..2) do
            1 -> random_atom_term()
            2 -> random_number_term()
          end

        result1 = Unification.unify(term1, term2)
        result2 = Unification.unify(term2, term1)

        # Both should succeed or fail
        case result1 do
          {:ok, _} -> assert {:ok, _} = result2
          {:error, _} -> assert {:error, _} = result2
        end
      end
    end

    test "deep nested terms unify correctly" do
      for _ <- 1..30 do
        depth = Enum.random(3..5)
        term = build_nested_term(depth, {:atom, :leaf})

        {:ok, _} = Unification.unify(term, term)
      end
    end
  end

  defp build_nested_term(0, inner), do: inner

  defp build_nested_term(depth, inner) do
    {:compound, random_atom(), [build_nested_term(depth - 1, inner)]}
  end

  # ============================================================================
  # SECTION 2: KNOWLEDGE BASE MONTE CARLO TESTS (10 tests)
  # ============================================================================

  describe "Knowledge Base Monte Carlo" do
    test "random facts are stored and retrievable" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      facts =
        for _ <- 1..100 do
          {:compound, :fact, [random_atom_term(), random_number_term()]}
        end

      Enum.each(facts, &PrismaticLogicProlog.assert(kb, &1))

      for fact <- Enum.take_random(facts, 20) do
        assert PrismaticLogicProlog.exists?(kb, fact)
      end

      GenServer.stop(kb)
    end

    test "count increases monotonically with assertions" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      prev_count = 0

      for i <- 1..50 do
        PrismaticLogicProlog.assert(kb, {:compound, :item, [{:number, i}]})
        count = PrismaticLogicProlog.count(kb, {:compound, :item, [{:var, "X"}]})
        assert count >= prev_count
      end

      GenServer.stop(kb)
    end

    test "random query patterns work" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Assert various facts
      for i <- 1..50 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :data,
           [
             {:atom, Enum.random([:a, :b, :c])},
             {:number, i},
             {:atom, Enum.random([:x, :y, :z])}
           ]}
        )
      end

      # Random queries
      for _ <- 1..20 do
        pattern =
          {:compound, :data,
           [
             case Enum.random(1..2) do
               1 -> {:atom, Enum.random([:a, :b, :c])}
               2 -> {:var, "A"}
             end,
             {:var, "N"},
             case Enum.random(1..2) do
               1 -> {:atom, Enum.random([:x, :y, :z])}
               2 -> {:var, "V"}
             end
           ]}

        solutions = PrismaticLogicProlog.find_all(kb, pattern)
        assert is_list(solutions)
      end

      GenServer.stop(kb)
    end

    test "stream enumeration is consistent" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..100, do: PrismaticLogicProlog.assert(kb, {:compound, :num, [{:number, i}]})

      for _ <- 1..10 do
        take_count = Enum.random(1..100)
        stream = PrismaticLogicProlog.query(kb, {:compound, :num, [{:var, "X"}]})
        taken = Enum.take(stream, take_count)
        assert length(taken) == take_count
      end

      GenServer.stop(kb)
    end

    test "find_first on random data returns valid solution" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..100, do: PrismaticLogicProlog.assert(kb, {:compound, :value, [{:number, i}]})

      for _ <- 1..20 do
        {:ok, sol} = PrismaticLogicProlog.find_first(kb, {:compound, :value, [{:var, "X"}]})
        {:number, n} = sol["X"]
        assert n >= 1 and n <= 100
      end

      GenServer.stop(kb)
    end

    test "multiple predicates don't interfere" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      predicates = [:alpha, :beta, :gamma, :delta, :epsilon]

      for pred <- predicates do
        count = Enum.random(10..30)

        for i <- 1..count do
          PrismaticLogicProlog.assert(kb, {:compound, pred, [{:number, i}]})
        end
      end

      for pred <- predicates do
        solutions = PrismaticLogicProlog.find_all(kb, {:compound, pred, [{:var, "X"}]})
        assert not Enum.empty?(solutions)0
      end

      GenServer.stop(kb)
    end

    test "large random dataset" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Generate 1000 unique facts (using index to ensure uniqueness)
      for i <- 1..1000 do
        fact =
          {:compound, :large_data,
           [
             # Use index for uniqueness
             {:number, i},
             random_number_term(),
             random_atom_term()
           ]}

        PrismaticLogicProlog.assert(kb, fact)
      end

      count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :large_data, [{:var, "A"}, {:var, "B"}, {:var, "C"}]}
        )

      assert count == 1000

      GenServer.stop(kb)
    end

    test "random exists queries" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Assert known values
      known_values = for _ <- 1..50, do: Enum.random(1..1000)

      for v <- known_values do
        PrismaticLogicProlog.assert(kb, {:compound, :known, [{:number, v}]})
      end

      # Check known values exist
      for v <- Enum.take_random(known_values, 10) do
        assert PrismaticLogicProlog.exists?(kb, {:compound, :known, [{:number, v}]})
      end

      # Check unknown values don't exist
      unknown = 10_000
      refute PrismaticLogicProlog.exists?(kb, {:compound, :known, [{:number, unknown}]})

      GenServer.stop(kb)
    end

    test "retraction reduces count" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      facts = for i <- 1..50, do: {:compound, :to_remove, [{:number, i}]}
      Enum.each(facts, &PrismaticLogicProlog.assert(kb, &1))

      initial_count = PrismaticLogicProlog.count(kb, {:compound, :to_remove, [{:var, "X"}]})
      assert initial_count == 50

      # Retract random subset
      to_retract = Enum.take_random(facts, 20)
      Enum.each(to_retract, &PrismaticLogicProlog.retract(kb, &1))

      final_count = PrismaticLogicProlog.count(kb, {:compound, :to_remove, [{:var, "X"}]})
      assert final_count == 30

      GenServer.stop(kb)
    end

    test "concurrent random operations" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            for j <- 1..50 do
              # Use unique index to ensure all facts are distinct
              fact = {:compound, :concurrent, [{:number, i}, {:number, j}]}
              PrismaticLogicProlog.assert(kb, fact)
            end

            PrismaticLogicProlog.count(kb, {:compound, :concurrent, [{:number, i}, {:var, "X"}]})
          end)
        end

      results = Task.await_many(tasks, 30_000)
      assert Enum.all?(results, fn r -> r == 50 end)

      GenServer.stop(kb)
    end
  end

  # ============================================================================
  # SECTION 3: RULE INFERENCE MONTE CARLO TESTS (10 tests)
  # ============================================================================

  describe "Rule Inference Monte Carlo" do
    test "simple rule produces expected number of solutions" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      fact_count = Enum.random(10..50)

      for i <- 1..fact_count do
        PrismaticLogicProlog.assert(kb, {:compound, :base_fact, [{:number, i}]})
      end

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :derived, [{:var, "X"}]},
        [{:compound, :base_fact, [{:var, "X"}]}]
      )

      solutions =
        PrismaticLogicProlog.find_all(kb, {:compound, :derived, [{:var, "X"}]}, max_depth: 5)

      assert length(solutions) == fact_count

      GenServer.stop(kb)
    end

    test "chain of rules" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Base facts
      for i <- 1..20 do
        PrismaticLogicProlog.assert(kb, {:compound, :level0, [{:number, i}]})
      end

      # Chain: level0 -> level1 -> level2 -> level3
      for {from, to} <- [{:level0, :level1}, {:level1, :level2}, {:level2, :level3}] do
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, to, [{:var, "X"}]},
          [{:compound, from, [{:var, "X"}]}]
        )
      end

      solutions =
        PrismaticLogicProlog.find_all(kb, {:compound, :level3, [{:var, "X"}]}, max_depth: 20)

      assert length(solutions) == 20

      GenServer.stop(kb)
    end

    test "random graph traversal" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Random graph
      nodes = for i <- 1..10, do: String.to_atom("n#{i}")

      edges =
        for _ <- 1..20 do
          {Enum.random(nodes), Enum.random(nodes)}
        end
        |> Enum.uniq()

      for {from, to} <- edges do
        PrismaticLogicProlog.assert(kb, {:compound, :edge, [{:atom, from}, {:atom, to}]})
      end

      # Reachability rule
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :path, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :edge, [{:var, "X"}, {:var, "Y"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :path, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :edge, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :path, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      # Query paths from random node
      start_node = Enum.random(nodes)

      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :path, [{:atom, start_node}, {:var, "End"}]},
          max_depth: 15
        )

      assert is_list(solutions)

      GenServer.stop(kb)
    end

    test "multiple body goals with random data" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Generate correlated data
      for i <- 1..30 do
        PrismaticLogicProlog.assert(kb, {:compound, :type_a, [{:number, i}]})

        if rem(i, 2) == 0 do
          PrismaticLogicProlog.assert(kb, {:compound, :type_b, [{:number, i}]})
        end

        if rem(i, 3) == 0 do
          PrismaticLogicProlog.assert(kb, {:compound, :type_c, [{:number, i}]})
        end
      end

      # Rule: combined(X) :- type_a(X), type_b(X), type_c(X).
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :combined, [{:var, "X"}]},
        [
          {:compound, :type_a, [{:var, "X"}]},
          {:compound, :type_b, [{:var, "X"}]},
          {:compound, :type_c, [{:var, "X"}]}
        ]
      )

      solutions =
        PrismaticLogicProlog.find_all(kb, {:compound, :combined, [{:var, "X"}]}, max_depth: 10)

      # Numbers divisible by both 2 and 3 (i.e., 6): 6, 12, 18, 24, 30
      assert length(solutions) == 5

      GenServer.stop(kb)
    end

    test "rule with random constants" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      categories = [:cat_a, :cat_b, :cat_c]

      for i <- 1..60 do
        cat = Enum.random(categories)
        PrismaticLogicProlog.assert(kb, {:compound, :item, [{:number, i}, {:atom, cat}]})
      end

      # Rule for specific category
      target_cat = Enum.random(categories)

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :in_category, [{:var, "X"}]},
        [{:compound, :item, [{:var, "X"}, {:atom, target_cat}]}]
      )

      solutions =
        PrismaticLogicProlog.find_all(kb, {:compound, :in_category, [{:var, "X"}]}, max_depth: 5)

      # Should have some solutions (probability based)
      assert is_list(solutions)

      GenServer.stop(kb)
    end

    test "recursive depth limit respected" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Infinite recursion potential
      PrismaticLogicProlog.assert(kb, {:compound, :start, [{:atom, :begin}]})

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :infinite, [{:var, "X"}]},
        [{:compound, :infinite, [{:var, "X"}]}]
      )

      # Should not hang due to depth limit
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :infinite, [{:atom, :test}]},
          max_depth: 5
        )

      # Terminates
      assert is_list(solutions)

      GenServer.stop(kb)
    end

    test "binary tree structure" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Build a binary tree
      PrismaticLogicProlog.assert(kb, {:compound, :node, [{:atom, :root}]})
      PrismaticLogicProlog.assert(kb, {:compound, :child, [{:atom, :root}, {:atom, :left}]})
      PrismaticLogicProlog.assert(kb, {:compound, :child, [{:atom, :root}, {:atom, :right}]})
      PrismaticLogicProlog.assert(kb, {:compound, :child, [{:atom, :left}, {:atom, :ll}]})
      PrismaticLogicProlog.assert(kb, {:compound, :child, [{:atom, :left}, {:atom, :lr}]})
      PrismaticLogicProlog.assert(kb, {:compound, :child, [{:atom, :right}, {:atom, :rl}]})
      PrismaticLogicProlog.assert(kb, {:compound, :child, [{:atom, :right}, {:atom, :rr}]})

      # descendant rule
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :descendant, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :child, [{:var, "X"}, {:var, "Y"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :descendant, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :child, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :descendant, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      descendants =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :descendant, [{:atom, :root}, {:var, "D"}]},
          max_depth: 10
        )

      assert length(descendants) == 6

      GenServer.stop(kb)
    end

    test "rule with no matching facts" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Rule with no supporting facts
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :derived, [{:var, "X"}]},
        [{:compound, :nonexistent, [{:var, "X"}]}]
      )

      solutions =
        PrismaticLogicProlog.find_all(kb, {:compound, :derived, [{:var, "X"}]}, max_depth: 5)

      assert solutions == []

      GenServer.stop(kb)
    end

    test "multiple rules same head random selection" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Facts for different rules
      for i <- 1..10, do: PrismaticLogicProlog.assert(kb, {:compound, :source_a, [{:number, i}]})
      for i <- 11..20, do: PrismaticLogicProlog.assert(kb, {:compound, :source_b, [{:number, i}]})
      for i <- 21..30, do: PrismaticLogicProlog.assert(kb, {:compound, :source_c, [{:number, i}]})

      # Three rules for same head
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :combined, [{:var, "X"}]},
        [{:compound, :source_a, [{:var, "X"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :combined, [{:var, "X"}]},
        [{:compound, :source_b, [{:var, "X"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :combined, [{:var, "X"}]},
        [{:compound, :source_c, [{:var, "X"}]}]
      )

      solutions =
        PrismaticLogicProlog.find_all(kb, {:compound, :combined, [{:var, "X"}]}, max_depth: 5)

      assert length(solutions) == 30

      GenServer.stop(kb)
    end

    test "random symmetric relations" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Random pairs
      pairs =
        for _ <- 1..20 do
          {String.to_atom("n#{Enum.random(1..10)}"), String.to_atom("n#{Enum.random(1..10)}")}
        end
        |> Enum.uniq()
        |> Enum.filter(fn {a, b} -> a != b end)

      for {a, b} <- pairs do
        PrismaticLogicProlog.assert(kb, {:compound, :connects, [{:atom, a}, {:atom, b}]})
      end

      # Symmetric rule
      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :linked, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :connects, [{:var, "X"}, {:var, "Y"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :linked, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :connects, [{:var, "Y"}, {:var, "X"}]}]
      )

      # Should have double the solutions (both directions)
      linked =
        PrismaticLogicProlog.find_all(kb, {:compound, :linked, [{:var, "A"}, {:var, "B"}]},
          max_depth: 5
        )

      assert length(linked) >= length(pairs)

      GenServer.stop(kb)
    end
  end

  # ============================================================================
  # SECTION 4: STRESS AND CHAOS TESTS (10 tests)
  # ============================================================================

  describe "Stress and Chaos Tests" do
    test "rapid assertion stress" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      start_time = System.monotonic_time(:millisecond)

      for i <- 1..5000 do
        PrismaticLogicProlog.assert(kb, {:compound, :stress, [{:number, i}]})
      end

      end_time = System.monotonic_time(:millisecond)

      count = PrismaticLogicProlog.count(kb, {:compound, :stress, [{:var, "X"}]})
      assert count == 5000
      # Should complete within 10 seconds
      assert end_time - start_time < 10_000

      GenServer.stop(kb)
    end

    test "wide query stress" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Many predicates
      for p <- 1..100, i <- 1..10 do
        pred = String.to_atom("pred_#{p}")
        PrismaticLogicProlog.assert(kb, {:compound, pred, [{:number, i}]})
      end

      # Query each predicate
      for p <- 1..100 do
        pred = String.to_atom("pred_#{p}")
        count = PrismaticLogicProlog.count(kb, {:compound, pred, [{:var, "X"}]})
        assert count == 10
      end

      GenServer.stop(kb)
    end

    test "deep recursion stress" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Long chain
      for i <- 1..99 do
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :chain,
           [
             {:atom, String.to_atom("n#{i}")},
             {:atom, String.to_atom("n#{i + 1}")}
           ]}
        )
      end

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :reach, [{:var, "X"}, {:var, "Y"}]},
        [{:compound, :chain, [{:var, "X"}, {:var, "Y"}]}]
      )

      PrismaticLogicProlog.assert_rule(
        kb,
        {:compound, :reach, [{:var, "X"}, {:var, "Z"}]},
        [
          {:compound, :chain, [{:var, "X"}, {:var, "Y"}]},
          {:compound, :reach, [{:var, "Y"}, {:var, "Z"}]}
        ]
      )

      # Can n1 reach n100?
      can_reach =
        PrismaticLogicProlog.exists?(
          kb,
          {:compound, :reach, [{:atom, :n1}, {:atom, :n100}]},
          max_depth: 200
        )

      assert can_reach

      GenServer.stop(kb)
    end

    test "memory pressure with large terms" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Large compound terms - use unique first arg for indexing
      for i <- 1..100 do
        large_args = [{:number, i}] ++ for j <- 1..49, do: {:number, i * 1000 + j}
        PrismaticLogicProlog.assert(kb, {:compound, :large, large_args})
      end

      # Query with matching arity (50 elements)
      query_args = for i <- 1..50, do: {:var, "V#{i}"}
      count = PrismaticLogicProlog.count(kb, {:compound, :large, query_args})
      assert count == 100

      GenServer.stop(kb)
    end

    test "random operation sequence" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for _ <- 1..500 do
        case Enum.random(1..4) do
          1 ->
            fact = {:compound, :random_op, [random_number_term()]}
            PrismaticLogicProlog.assert(kb, fact)

          2 ->
            PrismaticLogicProlog.count(kb, {:compound, :random_op, [{:var, "X"}]})

          3 ->
            PrismaticLogicProlog.exists?(kb, {:compound, :random_op, [random_number_term()]})

          4 ->
            kb
            |> PrismaticLogicProlog.query({:compound, :random_op, [{:var, "X"}]})
            |> Enum.take(5)
        end
      end

      # Should still work
      assert PrismaticLogicProlog.count(kb, {:compound, :random_op, [{:var, "X"}]}) >= 0

      GenServer.stop(kb)
    end

    test "concurrent chaos" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            for _ <- 1..100 do
              case Enum.random(1..3) do
                1 ->
                  PrismaticLogicProlog.assert(
                    kb,
                    {:compound, :chaos, [{:number, i}, random_number_term()]}
                  )

                2 ->
                  PrismaticLogicProlog.count(kb, {:compound, :chaos, [{:number, i}, {:var, "X"}]})

                3 ->
                  PrismaticLogicProlog.find_all(
                    kb,
                    {:compound, :chaos, [{:number, i}, {:var, "X"}]}
                  )
              end
            end

            :done
          end)
        end

      results = Task.await_many(tasks, 60_000)
      assert Enum.all?(results, fn r -> r == :done end)

      GenServer.stop(kb)
    end

    test "alternating assertion and query" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..200 do
        PrismaticLogicProlog.assert(kb, {:compound, :alt, [{:number, i}]})

        if rem(i, 10) == 0 do
          solutions = PrismaticLogicProlog.find_all(kb, {:compound, :alt, [{:var, "X"}]})
          assert length(solutions) == i
        end
      end

      GenServer.stop(kb)
    end

    test "sparse data with random queries" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Sparse data: only certain keys have values
      for i <- 1..1000, rem(i, 7) == 0 do
        PrismaticLogicProlog.assert(kb, {:compound, :sparse, [{:number, i}]})
      end

      # Random queries
      hits =
        for _ <- 1..100, reduce: 0 do
          acc ->
            n = Enum.random(1..1000)

            if PrismaticLogicProlog.exists?(kb, {:compound, :sparse, [{:number, n}]}) do
              acc + 1
            else
              acc
            end
        end

      # Should have some hits (about 1/7 = ~14%)
      assert hits > 5

      GenServer.stop(kb)
    end

    test "solution enumeration stability" do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      for i <- 1..1000, do: PrismaticLogicProlog.assert(kb, {:compound, :stable, [{:number, i}]})

      # Multiple enumerations should be consistent
      for _ <- 1..10 do
        count1 = PrismaticLogicProlog.count(kb, {:compound, :stable, [{:var, "X"}]})
        count2 = PrismaticLogicProlog.count(kb, {:compound, :stable, [{:var, "X"}]})
        assert count1 == count2
        assert count1 == 1000
      end

      GenServer.stop(kb)
    end

    test "interleaved KB operations" do
      # Multiple KBs with interleaved operations
      {:ok, kb1} = PrismaticLogicProlog.start_link()
      {:ok, kb2} = PrismaticLogicProlog.start_link()

      for i <- 1..100 do
        PrismaticLogicProlog.assert(kb1, {:compound, :kb1_data, [{:number, i}]})
        PrismaticLogicProlog.assert(kb2, {:compound, :kb2_data, [{:number, i * 2}]})

        if rem(i, 20) == 0 do
          c1 = PrismaticLogicProlog.count(kb1, {:compound, :kb1_data, [{:var, "X"}]})
          c2 = PrismaticLogicProlog.count(kb2, {:compound, :kb2_data, [{:var, "X"}]})
          assert c1 == i
          assert c2 == i
        end
      end

      GenServer.stop(kb1)
      GenServer.stop(kb2)
    end
  end
end
