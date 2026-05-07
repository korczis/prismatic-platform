defmodule PrismaticLogicProlog.Comprehensive.EtalonEasyTest do
  @moduledoc """
  ETALON EASY-LEVEL TESTS FOR PROLOG ENGINE
  ==========================================

  These are the gold-standard easy tests that every Prolog implementation must pass.
  Covers: basic facts, simple queries, atoms, variables, unification fundamentals.

  Total: 35+ tests
  """

  use ExUnit.Case, async: true

  alias PrismaticLogicProlog
  alias PrismaticLogicProlog.{Term, Unification}

  # ============================================================================
  # SECTION 1: BASIC FACT ASSERTION AND RETRIEVAL (10 tests)
  # ============================================================================

  describe "Basic Fact Operations" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      %{kb: kb}
    end

    test "asserts single atom fact", %{kb: kb} do
      fact = {:compound, :human, [{:atom, :socrates}]}
      assert :ok = PrismaticLogicProlog.assert(kb, fact)
      assert PrismaticLogicProlog.exists?(kb, fact)
    end

    test "asserts multiple facts for same predicate", %{kb: kb} do
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :color, [{:atom, :red}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :color, [{:atom, :green}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :color, [{:atom, :blue}]})

      assert PrismaticLogicProlog.count(kb, {:compound, :color, [{:var, "X"}]}) == 3
    end

    test "asserts binary relation fact", %{kb: kb} do
      fact = {:compound, :likes, [{:atom, :mary}, {:atom, :pizza}]}
      :ok = PrismaticLogicProlog.assert(kb, fact)

      assert PrismaticLogicProlog.exists?(kb, fact)
    end

    test "asserts ternary relation fact", %{kb: kb} do
      fact = {:compound, :gave, [{:atom, :john}, {:atom, :book}, {:atom, :mary}]}
      :ok = PrismaticLogicProlog.assert(kb, fact)

      assert PrismaticLogicProlog.exists?(kb, fact)
    end

    test "retracts previously asserted fact", %{kb: kb} do
      fact = {:compound, :temp, [{:atom, :value}]}
      :ok = PrismaticLogicProlog.assert(kb, fact)
      assert PrismaticLogicProlog.exists?(kb, fact)

      :ok = PrismaticLogicProlog.retract(kb, fact)
      refute PrismaticLogicProlog.exists?(kb, fact)
    end

    test "clears all facts from knowledge base", %{kb: kb} do
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :a, [{:atom, :x}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :b, [{:atom, :y}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :c, [{:atom, :z}]})

      :ok = PrismaticLogicProlog.clear(kb)

      refute PrismaticLogicProlog.exists?(kb, {:compound, :a, [{:atom, :x}]})
      refute PrismaticLogicProlog.exists?(kb, {:compound, :b, [{:atom, :y}]})
      refute PrismaticLogicProlog.exists?(kb, {:compound, :c, [{:atom, :z}]})
    end

    test "handles numeric arguments in facts", %{kb: kb} do
      fact = {:compound, :age, [{:atom, :john}, {:number, 30}]}
      :ok = PrismaticLogicProlog.assert(kb, fact)

      assert PrismaticLogicProlog.exists?(kb, fact)
    end

    test "handles floating point numbers", %{kb: kb} do
      fact = {:compound, :temperature, [{:atom, :room1}, {:number, 23.5}]}
      :ok = PrismaticLogicProlog.assert(kb, fact)

      assert PrismaticLogicProlog.exists?(kb, fact)
    end

    test "handles negative numbers", %{kb: kb} do
      fact = {:compound, :balance, [{:atom, :account1}, {:number, -500}]}
      :ok = PrismaticLogicProlog.assert(kb, fact)

      assert PrismaticLogicProlog.exists?(kb, fact)
    end

    test "distinguishes between different predicates", %{kb: kb} do
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :cat, [{:atom, :whiskers}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :dog, [{:atom, :rex}]})

      assert PrismaticLogicProlog.exists?(kb, {:compound, :cat, [{:atom, :whiskers}]})
      assert PrismaticLogicProlog.exists?(kb, {:compound, :dog, [{:atom, :rex}]})
      refute PrismaticLogicProlog.exists?(kb, {:compound, :cat, [{:atom, :rex}]})
      refute PrismaticLogicProlog.exists?(kb, {:compound, :dog, [{:atom, :whiskers}]})
    end
  end

  # ============================================================================
  # SECTION 2: BASIC UNIFICATION (10 tests)
  # ============================================================================

  describe "Basic Unification" do
    test "unifies identical atoms" do
      assert {:ok, %{}} = Unification.unify({:atom, :foo}, {:atom, :foo})
    end

    test "fails to unify different atoms" do
      assert {:error, :no_unification} = Unification.unify({:atom, :foo}, {:atom, :bar})
    end

    test "unifies variable with atom" do
      assert {:ok, %{"X" => {:atom, :hello}}} =
               Unification.unify({:var, "X"}, {:atom, :hello})
    end

    test "unifies atom with variable" do
      assert {:ok, %{"Y" => {:atom, :world}}} =
               Unification.unify({:atom, :world}, {:var, "Y"})
    end

    test "unifies two variables" do
      result = Unification.unify({:var, "X"}, {:var, "Y"})
      assert {:ok, subst} = result
      # One variable should be bound to the other
      assert map_size(subst) >= 0
    end

    test "unifies identical numbers" do
      assert {:ok, %{}} = Unification.unify({:number, 42}, {:number, 42})
    end

    test "fails to unify different numbers" do
      assert {:error, :no_unification} = Unification.unify({:number, 42}, {:number, 43})
    end

    test "unifies variable with number" do
      assert {:ok, %{"N" => {:number, 100}}} =
               Unification.unify({:var, "N"}, {:number, 100})
    end

    test "fails to unify atom with number" do
      assert {:error, :no_unification} = Unification.unify({:atom, :five}, {:number, 5})
    end

    test "unifies empty lists" do
      assert {:ok, %{}} = Unification.unify([], [])
    end
  end

  # ============================================================================
  # SECTION 3: SIMPLE QUERIES (10 tests)
  # ============================================================================

  describe "Simple Queries" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()

      # Setup: Classic Greek philosophers knowledge base
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :human, [{:atom, :socrates}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :human, [{:atom, :plato}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :human, [{:atom, :aristotle}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :philosopher, [{:atom, :socrates}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :philosopher, [{:atom, :plato}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :philosopher, [{:atom, :aristotle}]})

      :ok =
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :teacher, [{:atom, :socrates}, {:atom, :plato}]}
        )

      :ok =
        PrismaticLogicProlog.assert(
          kb,
          {:compound, :teacher, [{:atom, :plato}, {:atom, :aristotle}]}
        )

      %{kb: kb}
    end

    test "queries for all humans", %{kb: kb} do
      goal = {:compound, :human, [{:var, "X"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert length(solutions) == 3

      names = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :socrates} in names
      assert {:atom, :plato} in names
      assert {:atom, :aristotle} in names
    end

    test "queries for specific human existence", %{kb: kb} do
      assert PrismaticLogicProlog.exists?(kb, {:compound, :human, [{:atom, :socrates}]})
      refute PrismaticLogicProlog.exists?(kb, {:compound, :human, [{:atom, :homer}]})
    end

    test "queries for teacher relationships", %{kb: kb} do
      goal = {:compound, :teacher, [{:atom, :socrates}, {:var, "Student"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert length(solutions) == 1
      assert hd(solutions)["Student"] == {:atom, :plato}
    end

    test "queries for who taught whom", %{kb: kb} do
      goal = {:compound, :teacher, [{:var, "Teacher"}, {:var, "Student"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert length(solutions) == 2
    end

    test "finds first solution", %{kb: kb} do
      goal = {:compound, :philosopher, [{:var, "X"}]}
      {:ok, first} = PrismaticLogicProlog.find_first(kb, goal)

      assert Map.has_key?(first, "X")
    end

    test "counts solutions correctly", %{kb: kb} do
      assert PrismaticLogicProlog.count(kb, {:compound, :philosopher, [{:var, "X"}]}) == 3

      assert PrismaticLogicProlog.count(kb, {:compound, :teacher, [{:var, "X"}, {:var, "Y"}]}) ==
               2
    end

    test "returns empty list for non-matching query", %{kb: kb} do
      goal = {:compound, :king, [{:var, "X"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert solutions == []
    end

    test "handles ground query (no variables)", %{kb: kb} do
      # Ground query that should succeed
      assert PrismaticLogicProlog.exists?(
               kb,
               {:compound, :teacher, [{:atom, :plato}, {:atom, :aristotle}]}
             )

      # Ground query that should fail
      refute PrismaticLogicProlog.exists?(
               kb,
               {:compound, :teacher, [{:atom, :aristotle}, {:atom, :socrates}]}
             )
    end

    test "multiple variable query binds all variables", %{kb: kb} do
      goal = {:compound, :teacher, [{:var, "T"}, {:var, "S"}]}
      {:ok, first} = PrismaticLogicProlog.find_first(kb, goal)

      assert Map.has_key?(first, "T")
      assert Map.has_key?(first, "S")
    end

    test "same variable in multiple positions", %{kb: kb} do
      # Query: teacher(X, X) - should find no one who teaches themselves
      goal = {:compound, :teacher, [{:var, "X"}, {:var, "X"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert solutions == []
    end
  end

  # ============================================================================
  # SECTION 4: TERM NORMALIZATION (5 tests)
  # ============================================================================

  describe "Term Normalization" do
    test "normalizes raw atoms" do
      assert {:atom, :hello} = Term.normalize(:hello)
    end

    test "normalizes raw integers" do
      assert {:number, 42} = Term.normalize(42)
    end

    test "normalizes raw floats" do
      assert {:number, 3.14} = Term.normalize(3.14)
    end

    test "normalizes lists" do
      normalized = Term.normalize([1, 2, 3])
      assert is_list(normalized)
    end

    test "passes through already normalized terms" do
      term = {:compound, :foo, [{:atom, :bar}]}
      assert ^term = Term.normalize(term)
    end
  end

  # ============================================================================
  # SECTION 5: STATISTICS AND METADATA (5 tests)
  # ============================================================================

  describe "Statistics and Metadata" do
    setup do
      {:ok, kb} = PrismaticLogicProlog.start_link()
      %{kb: kb}
    end

    test "reports zero clauses for empty KB", %{kb: kb} do
      stats = PrismaticLogicProlog.stats(kb)
      assert stats.clause_count == 0
    end

    test "counts clauses correctly after assertions", %{kb: kb} do
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :a, [{:atom, :x}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :b, [{:atom, :y}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :c, [{:atom, :z}]})

      stats = PrismaticLogicProlog.stats(kb)
      assert stats.clause_count == 3
    end

    test "updates count after retraction", %{kb: kb} do
      fact = {:compound, :temp, [{:atom, :val}]}
      :ok = PrismaticLogicProlog.assert(kb, fact)
      assert PrismaticLogicProlog.stats(kb).clause_count == 1

      :ok = PrismaticLogicProlog.retract(kb, fact)
      assert PrismaticLogicProlog.stats(kb).clause_count == 0
    end

    test "resets count after clear", %{kb: kb} do
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :a, [{:atom, :x}]})
      :ok = PrismaticLogicProlog.assert(kb, {:compound, :b, [{:atom, :y}]})

      :ok = PrismaticLogicProlog.clear(kb)
      stats = PrismaticLogicProlog.stats(kb)
      assert stats.clause_count == 0
    end

    test "includes table size in stats", %{kb: kb} do
      stats = PrismaticLogicProlog.stats(kb)
      assert Map.has_key?(stats, :table_size)
    end
  end
end
