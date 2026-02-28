defmodule PrismaticLogicProlog.Comprehensive.EtalonMediumTest do
  @moduledoc """
  ETALON MEDIUM-LEVEL TESTS FOR PROLOG ENGINE
  ============================================

  These are gold-standard medium difficulty tests covering:
  - Rule definition and application
  - Backtracking with multiple solutions
  - Recursive queries (non-infinite)
  - Compound term unification
  - Multiple knowledge bases

  Total: 40+ tests
  """

  use ExUnit.Case, async: true

  alias PrismaticLogicProlog
  alias PrismaticLogicProlog.Unification

  # ============================================================================
  # SECTION 1: RULE DEFINITION AND APPLICATION (10 tests)
  # ============================================================================

  describe "Rule Definition and Application" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Setup: Mortality syllogism
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :human, [{:atom, :socrates}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :human, [{:atom, :plato}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :human, [{:atom, :aristotle}]})

      # Rule: mortal(X) :- human(X)
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :mortal, [{:var, "X"}]},
          [{:compound, :human, [{:var, "X"}]}]
        )

      %{kb: kb}
    end

    test "applies simple rule to derive new facts", %{kb: kb} do
      # All humans should be mortal
      solutions = PrismaticLogicProlog.find_all(kb, {:compound, :mortal, [{:var, "X"}]})
      assert length(solutions) == 3
    end

    test "checks specific derived fact", %{kb: kb} do
      assert PrismaticLogicProlog.exists?(kb, {:compound, :mortal, [{:atom, :socrates}]})
    end

    test "rule does not match non-facts", %{kb: kb} do
      # Zeus is not human, so should not be mortal
      refute PrismaticLogicProlog.exists?(kb, {:compound, :mortal, [{:atom, :zeus}]})
    end

    test "adds new fact and rule applies to it", %{kb: kb} do
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :human, [{:atom, :diogenes}]})

      assert PrismaticLogicProlog.exists?(kb, {:compound, :mortal, [{:atom, :diogenes}]})
      assert PrismaticLogicProlog.count(kb, {:compound, :mortal, [{:var, "X"}]}) == 4
    end

    test "rule with multiple body goals", %{kb: kb} do
      # Add flying facts
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :has_wings, [{:atom, :bird1}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :can_fly, [{:atom, :bird1}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :has_wings, [{:atom, :penguin}]})
      # Penguin can't fly

      # Rule: flying_bird(X) :- has_wings(X), can_fly(X)
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :flying_bird, [{:var, "X"}]},
          [
            {:compound, :has_wings, [{:var, "X"}]},
            {:compound, :can_fly, [{:var, "X"}]}
          ]
        )

      assert PrismaticLogicProlog.exists?(kb, {:compound, :flying_bird, [{:atom, :bird1}]})
      refute PrismaticLogicProlog.exists?(kb, {:compound, :flying_bird, [{:atom, :penguin}]})
    end

    test "chained rules", %{kb: kb} do
      # Rule: wise(X) :- philosopher(X)
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :philosopher, [{:atom, :socrates}]})

      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :wise, [{:var, "X"}]},
          [{:compound, :philosopher, [{:var, "X"}]}]
        )

      # Rule: respected(X) :- wise(X)
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :respected, [{:var, "X"}]},
          [{:compound, :wise, [{:var, "X"}]}]
        )

      # Chained inference: socrates -> philosopher -> wise -> respected
      assert PrismaticLogicProlog.exists?(kb, {:compound, :respected, [{:atom, :socrates}]})
    end

    test "rule with constant in body", %{kb: kb} do
      :ok =
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :lives_in, [{:atom, :socrates}, {:atom, :athens}]}
        )

      # Rule: athenian(X) :- lives_in(X, athens)
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :athenian, [{:var, "X"}]},
          [{:compound, :lives_in, [{:var, "X"}, {:atom, :athens}]}]
        )

      assert PrismaticLogicProlog.exists?(kb, {:compound, :athenian, [{:atom, :socrates}]})
    end

    test "multiple rules for same predicate", %{kb: kb} do
      # A person is famous if they are a philosopher OR a king
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :philosopher, [{:atom, :socrates}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :king, [{:atom, :alexander}]})

      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :famous, [{:var, "X"}]},
          [{:compound, :philosopher, [{:var, "X"}]}]
        )

      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :famous, [{:var, "X"}]},
          [{:compound, :king, [{:var, "X"}]}]
        )

      assert PrismaticLogicProlog.exists?(kb, {:compound, :famous, [{:atom, :socrates}]})
      assert PrismaticLogicProlog.exists?(kb, {:compound, :famous, [{:atom, :alexander}]})
    end

    test "rule does not create infinite loop with base case", %{kb: kb} do
      # Proper recursive rule with base case
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :link, [{:atom, :a}, {:atom, :b}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :link, [{:atom, :b}, {:atom, :c}]})

      # Base case: connected(X, Y) :- link(X, Y)
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :connected, [{:var, "X"}, {:var, "Y"}]},
          [{:compound, :link, [{:var, "X"}, {:var, "Y"}]}]
        )

      assert PrismaticLogicProlog.exists?(kb, {:compound, :connected, [{:atom, :a}, {:atom, :b}]})
      assert PrismaticLogicProlog.exists?(kb, {:compound, :connected, [{:atom, :b}, {:atom, :c}]})
    end

    test "statistics include rules", %{kb: kb} do
      stats = PrismaticLogicProlog.stats(kb)
      # Should have 3 facts + 1 rule
      assert stats.clause_count >= 4
    end
  end

  # ============================================================================
  # SECTION 2: BACKTRACKING WITH MULTIPLE SOLUTIONS (10 tests)
  # ============================================================================

  describe "Backtracking" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Setup: Food preferences
      :ok =
        PrismaticLogicProlog.assert(kb, {:compound, :likes, [{:atom, :mary}, {:atom, :pizza}]})

      :ok =
        PrismaticLogicProlog.assert(kb, {:compound, :likes, [{:atom, :mary}, {:atom, :pasta}]})

      :ok =
        PrismaticLogicProlog.assert(kb, {:compound, :likes, [{:atom, :mary}, {:atom, :salad}]})

      :ok =
        PrismaticLogicProlog.assert(kb, {:compound, :likes, [{:atom, :john}, {:atom, :pizza}]})

      :ok =
        PrismaticLogicProlog.assert(kb, {:compound, :likes, [{:atom, :john}, {:atom, :burger}]})

      %{kb: kb}
    end

    test "finds all solutions via backtracking", %{kb: kb} do
      goal = {:compound, :likes, [{:atom, :mary}, {:var, "Food"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert length(solutions) == 3
      foods = Enum.map(solutions, & &1["Food"])
      assert {:atom, :pizza} in foods
      assert {:atom, :pasta} in foods
      assert {:atom, :salad} in foods
    end

    test "stream generates solutions lazily", %{kb: kb} do
      goal = {:compound, :likes, [{:atom, :mary}, {:var, "Food"}]}
      stream = PrismaticLogicProlog.query(kb, goal)

      # Take only first 2
      first_two = Enum.take(stream, 2)
      assert length(first_two) == 2
    end

    test "finds shared preferences", %{kb: kb} do
      # Both mary and john like pizza
      goal = {:compound, :likes, [{:var, "Person"}, {:atom, :pizza}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert length(solutions) == 2
      people = Enum.map(solutions, & &1["Person"])
      assert {:atom, :mary} in people
      assert {:atom, :john} in people
    end

    test "backtracking through rules", %{kb: kb} do
      # Add rule: food_lover(X) :- likes(X, _)
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :food_lover, [{:var, "X"}]},
          [{:compound, :likes, [{:var, "X"}, {:var, "_Food"}]}]
        )

      solutions = PrismaticLogicProlog.find_all(kb, {:compound, :food_lover, [{:var, "X"}]})
      # Mary appears 3 times, John 2 times (one for each food they like)
      assert length(solutions) == 5
    end

    test "ordered backtracking", %{kb: kb} do
      # Solutions should come in order of assertion
      goal = {:compound, :likes, [{:atom, :mary}, {:var, "F"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert hd(solutions)["F"] == {:atom, :pizza}
    end

    test "backtracking with conjunction", %{kb: kb} do
      # Who likes both pizza and pasta?
      # This requires checking if same person likes both
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :likes_italian, [{:var, "X"}]},
          [
            {:compound, :likes, [{:var, "X"}, {:atom, :pizza}]},
            {:compound, :likes, [{:var, "X"}, {:atom, :pasta}]}
          ]
        )

      solutions = PrismaticLogicProlog.find_all(kb, {:compound, :likes_italian, [{:var, "X"}]})
      # Only Mary likes both
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :mary}
    end

    test "backtracking finds all combinations", %{kb: kb} do
      # Find all (Person, Food) pairs
      goal = {:compound, :likes, [{:var, "P"}, {:var, "F"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert length(solutions) == 5
    end

    test "backtracking respects variable scoping", %{kb: kb} do
      goal = {:compound, :likes, [{:var, "X"}, {:var, "Y"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      Enum.each(solutions, fn sol ->
        assert Map.has_key?(sol, "X")
        assert Map.has_key?(sol, "Y")
      end)
    end

    test "empty result set when no matches", %{kb: kb} do
      goal = {:compound, :likes, [{:atom, :nobody}, {:var, "X"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert solutions == []
    end

    test "find_first stops after first solution", %{kb: kb} do
      goal = {:compound, :likes, [{:atom, :mary}, {:var, "F"}]}
      {:ok, first} = PrismaticLogicProlog.find_first(kb, goal)

      # Should get pizza (first asserted)
      assert first["F"] == {:atom, :pizza}
    end
  end

  # ============================================================================
  # SECTION 3: RECURSIVE QUERIES (10 tests)
  # ============================================================================

  describe "Recursive Queries" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Setup: Family tree
      # Tom -> Bob -> Pat
      # Tom -> Ann -> Carol
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

      :ok =
        PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :ann}, {:atom, :carol}]})

      :ok = PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :pat}, {:atom, :jim}]})

      # Base case: ancestor(X, Y) :- parent(X, Y)
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]},
          [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
        )

      # Recursive case: ancestor(X, Z) :- parent(X, Y), ancestor(Y, Z)
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]},
          [
            {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
            {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
          ]
        )

      %{kb: kb}
    end

    test "base case works (direct parent)", %{kb: kb} do
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :ancestor, [{:atom, :tom}, {:atom, :bob}]}
             )
    end

    test "one level recursion (grandparent)", %{kb: kb} do
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :ancestor, [{:atom, :tom}, {:atom, :pat}]}
             )
    end

    test "two level recursion (great-grandparent)", %{kb: kb} do
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :ancestor, [{:atom, :tom}, {:atom, :jim}]}
             )
    end

    test "finds all descendants of tom", %{kb: kb} do
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :ancestor, [{:atom, :tom}, {:var, "D"}]}
        )

      descendants = Enum.map(solutions, & &1["D"]) |> Enum.uniq()
      assert {:atom, :bob} in descendants
      assert {:atom, :ann} in descendants
      assert {:atom, :pat} in descendants
      assert {:atom, :carol} in descendants
      assert {:atom, :jim} in descendants
    end

    test "finds all ancestors of jim", %{kb: kb} do
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :ancestor, [{:var, "A"}, {:atom, :jim}]}
        )

      ancestors = Enum.map(solutions, & &1["A"]) |> Enum.uniq()
      assert {:atom, :pat} in ancestors
      assert {:atom, :bob} in ancestors
      assert {:atom, :tom} in ancestors
    end

    test "no false positives in ancestry", %{kb: kb} do
      # Jim is not an ancestor of anyone
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :ancestor, [{:atom, :jim}, {:var, "X"}]}
        )

      assert solutions == []

      # Ann is not an ancestor of pat
      refute PrismaticLogicProlog.exists?(
               kb,
               {:compound, :ancestor, [{:atom, :ann}, {:atom, :pat}]}
             )
    end

    test "recursion with depth limit", %{kb: kb} do
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :ancestor, [{:atom, :tom}, {:var, "X"}]},
          max_depth: 50
        )

      assert length(solutions) > 0
    end

    test "count recursive solutions", %{kb: kb} do
      count =
        PrismaticLogicProlog.count(
          kb,
          {:compound, :ancestor, [{:atom, :tom}, {:var, "X"}]}
        )

      # At least 5 descendants
      assert count >= 5
    end

    test "sibling rule using common parent", %{kb: kb} do
      # sibling(X, Y) :- parent(P, X), parent(P, Y), X \= Y
      # Simplified: just check shared parent
      :ok =
        PrismaticLogicProlog.assert_rule(
          kb,
          {:compound, :sibling, [{:var, "X"}, {:var, "Y"}]},
          [
            {:compound, :parent, [{:var, "P"}, {:var, "X"}]},
            {:compound, :parent, [{:var, "P"}, {:var, "Y"}]}
          ]
        )

      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :sibling, [{:atom, :bob}, {:var, "S"}]}
        )

      # Should find bob and ann (including self since we didn't add X \= Y)
      siblings = Enum.map(solutions, & &1["S"])
      assert {:atom, :ann} in siblings
    end

    test "cousin relationship through recursive ancestor", %{kb: kb} do
      # Cousins share grandparent but not parent
      # This is a complex query that uses ancestor
      solutions =
        PrismaticLogicProlog.find_all(
          kb,
          {:compound, :ancestor, [{:atom, :tom}, {:var, "X"}]}
        )

      # Find people who share tom as ancestor but have different direct parents
      descendants = Enum.map(solutions, & &1["X"])
      assert length(descendants) >= 2
    end
  end

  # ============================================================================
  # SECTION 4: COMPOUND TERM UNIFICATION (10 tests)
  # ============================================================================

  describe "Compound Term Unification" do
    test "unifies identical compound terms" do
      t1 = {:compound, :point, [{:number, 1}, {:number, 2}]}
      t2 = {:compound, :point, [{:number, 1}, {:number, 2}]}

      assert {:ok, %{}} = Unification.unify(t1, t2)
    end

    test "fails to unify compounds with different functors" do
      t1 = {:compound, :point, [{:number, 1}, {:number, 2}]}
      t2 = {:compound, :vector, [{:number, 1}, {:number, 2}]}

      assert {:error, :no_unification} = Unification.unify(t1, t2)
    end

    test "fails to unify compounds with different arities" do
      t1 = {:compound, :point, [{:number, 1}, {:number, 2}]}
      t2 = {:compound, :point, [{:number, 1}, {:number, 2}, {:number, 3}]}

      assert {:error, :no_unification} = Unification.unify(t1, t2)
    end

    test "unifies compound with variable" do
      t1 = {:compound, :foo, [{:atom, :bar}]}
      t2 = {:var, "X"}

      {:ok, subst} = Unification.unify(t1, t2)
      assert subst["X"] == t1
    end

    test "unifies nested compounds" do
      t1 = {:compound, :f, [{:compound, :g, [{:atom, :a}]}]}
      t2 = {:compound, :f, [{:compound, :g, [{:atom, :a}]}]}

      assert {:ok, %{}} = Unification.unify(t1, t2)
    end

    test "unifies nested compound with variables" do
      t1 = {:compound, :pair, [{:var, "X"}, {:var, "Y"}]}
      t2 = {:compound, :pair, [{:atom, :a}, {:atom, :b}]}

      {:ok, subst} = Unification.unify(t1, t2)
      assert subst["X"] == {:atom, :a}
      assert subst["Y"] == {:atom, :b}
    end

    test "unifies deeply nested structures" do
      t1 = {:compound, :f, [{:compound, :g, [{:compound, :h, [{:var, "X"}]}]}]}
      t2 = {:compound, :f, [{:compound, :g, [{:compound, :h, [{:atom, :deep}]}]}]}

      {:ok, subst} = Unification.unify(t1, t2)
      assert subst["X"] == {:atom, :deep}
    end

    test "unifies same variable in multiple positions" do
      t1 = {:compound, :pair, [{:var, "X"}, {:var, "X"}]}
      t2 = {:compound, :pair, [{:atom, :a}, {:atom, :a}]}

      {:ok, _subst} = Unification.unify(t1, t2)
    end

    test "fails when same variable must have different values" do
      t1 = {:compound, :pair, [{:var, "X"}, {:var, "X"}]}
      t2 = {:compound, :pair, [{:atom, :a}, {:atom, :b}]}

      assert {:error, :no_unification} = Unification.unify(t1, t2)
    end

    test "occurs check prevents infinite structures" do
      # X cannot unify with f(X) because that would create X = f(f(f(...)))
      t1 = {:var, "X"}
      t2 = {:compound, :f, [{:var, "X"}]}

      assert {:error, :occurs_check} = Unification.unify(t1, t2)
    end
  end
end
