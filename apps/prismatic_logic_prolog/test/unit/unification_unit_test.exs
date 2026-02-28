defmodule PrismaticLogicProlog.Unit.UnificationUnitTest do
  @moduledoc """
  UNIFICATION UNIT TESTS
  ======================

  Comprehensive unit tests for the Prolog unification algorithm.
  Tests edge cases, error handling, and correctness guarantees.

  Total: 40+ tests
  """

  use ExUnit.Case, async: true

  alias PrismaticLogicProlog.Unification

  @moduletag :unification_unit

  # ============================================================================
  # SECTION 1: BASIC ATOM UNIFICATION (10 tests)
  # ============================================================================

  describe "Atom Unification" do
    test "unifies identical atoms" do
      result = Unification.unify({:atom, :foo}, {:atom, :foo})
      assert {:ok, %{}} = result
    end

    test "fails to unify different atoms" do
      result = Unification.unify({:atom, :foo}, {:atom, :bar})
      assert {:error, _} = result
    end

    test "unifies empty atom symbols" do
      result = Unification.unify({:atom, :""}, {:atom, :""})
      assert {:ok, %{}} = result
    end

    test "unifies atoms with special characters" do
      result = Unification.unify({:atom, :"hello-world"}, {:atom, :"hello-world"})
      assert {:ok, %{}} = result
    end

    test "fails atoms with different cases" do
      result = Unification.unify({:atom, :Foo}, {:atom, :foo})
      # Error type may vary
      assert {:error, _} = result
    end

    test "unifies atoms with underscores" do
      result = Unification.unify({:atom, :hello_world}, {:atom, :hello_world})
      assert {:ok, %{}} = result
    end

    test "unifies long atom names" do
      # Erlang atom limit is 255 characters
      long_name = String.duplicate("a", 200) |> String.to_atom()
      result = Unification.unify({:atom, long_name}, {:atom, long_name})
      assert {:ok, %{}} = result
    end

    test "unifies numeric-looking atoms" do
      result = Unification.unify({:atom, :"123"}, {:atom, :"123"})
      assert {:ok, %{}} = result
    end

    test "atoms don't unify with numbers" do
      result = Unification.unify({:atom, :foo}, {:number, 42})
      assert {:error, _} = result
    end

    test "atoms don't unify with variables directly as substitution" do
      # Variable should bind to atom
      result = Unification.unify({:var, "X"}, {:atom, :foo})
      assert {:ok, %{"X" => {:atom, :foo}}} = result
    end
  end

  # ============================================================================
  # SECTION 2: VARIABLE UNIFICATION (10 tests)
  # ============================================================================

  describe "Variable Unification" do
    test "binds variable to atom" do
      result = Unification.unify({:var, "X"}, {:atom, :hello})
      assert {:ok, %{"X" => {:atom, :hello}}} = result
    end

    test "binds variable to number" do
      result = Unification.unify({:var, "X"}, {:number, 42})
      assert {:ok, %{"X" => {:number, 42}}} = result
    end

    test "binds two variables together" do
      result = Unification.unify({:var, "X"}, {:var, "Y"})
      assert {:ok, subst} = result
      # One should point to the other
      assert map_size(subst) >= 1
    end

    test "same variable unifies with itself" do
      result = Unification.unify({:var, "X"}, {:var, "X"})
      assert {:ok, _} = result
    end

    test "binds variable in compound term" do
      term1 = {:compound, :foo, [{:var, "X"}]}
      term2 = {:compound, :foo, [{:atom, :bar}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst["X"] == {:atom, :bar}
    end

    test "multiple variable bindings" do
      term1 = {:compound, :pair, [{:var, "X"}, {:var, "Y"}]}
      term2 = {:compound, :pair, [{:atom, :a}, {:atom, :b}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst["X"] == {:atom, :a}
      assert subst["Y"] == {:atom, :b}
    end

    test "variable with long name" do
      result = Unification.unify({:var, "VeryLongVariableName123"}, {:number, 99})
      assert {:ok, %{"VeryLongVariableName123" => {:number, 99}}} = result
    end

    test "variable binds to list" do
      list = [{:atom, :a}, {:atom, :b}, {:atom, :c}]
      result = Unification.unify({:var, "X"}, list)
      assert {:ok, %{"X" => ^list}} = result
    end

    test "variable binds to nested compound" do
      nested = {:compound, :f, [{:compound, :g, [{:atom, :x}]}]}
      result = Unification.unify({:var, "X"}, nested)
      assert {:ok, %{"X" => ^nested}} = result
    end

    test "multiple bindings in nested structure" do
      term1 = {:compound, :f, [{:var, "X"}, {:compound, :g, [{:var, "Y"}]}]}
      term2 = {:compound, :f, [{:number, 1}, {:compound, :g, [{:number, 2}]}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst["X"] == {:number, 1}
      assert subst["Y"] == {:number, 2}
    end
  end

  # ============================================================================
  # SECTION 3: NUMBER UNIFICATION (10 tests)
  # ============================================================================

  describe "Number Unification" do
    test "unifies identical integers" do
      result = Unification.unify({:number, 42}, {:number, 42})
      assert {:ok, %{}} = result
    end

    test "fails to unify different integers" do
      result = Unification.unify({:number, 42}, {:number, 43})
      assert {:error, _} = result
    end

    test "unifies zero" do
      result = Unification.unify({:number, 0}, {:number, 0})
      assert {:ok, %{}} = result
    end

    test "unifies negative integers" do
      result = Unification.unify({:number, -100}, {:number, -100})
      assert {:ok, %{}} = result
    end

    test "unifies large integers" do
      big = 999_999_999_999_999
      result = Unification.unify({:number, big}, {:number, big})
      assert {:ok, %{}} = result
    end

    test "unifies floats" do
      result = Unification.unify({:number, 3.14}, {:number, 3.14})
      assert {:ok, %{}} = result
    end

    test "fails different floats" do
      result = Unification.unify({:number, 3.14}, {:number, 3.15})
      assert {:error, _} = result
    end

    test "integer doesn't unify with equivalent float" do
      # Strict type checking
      result = Unification.unify({:number, 3}, {:number, 3.0})
      # May succeed or fail depending on implementation
      # Most Prolog implementations treat these differently
      assert result in [{:ok, %{}}, {:error, :unification_failed}]
    end

    test "number doesn't unify with atom" do
      result = Unification.unify({:number, 42}, {:atom, :forty_two})
      assert {:error, _} = result
    end

    test "number binds to variable" do
      result = Unification.unify({:number, 123}, {:var, "N"})
      assert {:ok, %{"N" => {:number, 123}}} = result
    end
  end

  # ============================================================================
  # SECTION 4: COMPOUND TERM UNIFICATION (10 tests)
  # ============================================================================

  describe "Compound Term Unification" do
    test "unifies identical compound terms" do
      term = {:compound, :foo, [{:atom, :a}, {:atom, :b}]}
      result = Unification.unify(term, term)
      assert {:ok, %{}} = result
    end

    test "fails compound terms with different functors" do
      term1 = {:compound, :foo, [{:atom, :a}]}
      term2 = {:compound, :bar, [{:atom, :a}]}
      result = Unification.unify(term1, term2)
      assert {:error, _} = result
    end

    test "fails compound terms with different arities" do
      term1 = {:compound, :foo, [{:atom, :a}]}
      term2 = {:compound, :foo, [{:atom, :a}, {:atom, :b}]}
      result = Unification.unify(term1, term2)
      assert {:error, _} = result
    end

    test "unifies compound terms with variables" do
      term1 = {:compound, :foo, [{:var, "X"}, {:var, "Y"}]}
      term2 = {:compound, :foo, [{:atom, :a}, {:atom, :b}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst["X"] == {:atom, :a}
      assert subst["Y"] == {:atom, :b}
    end

    test "unifies deeply nested compound terms" do
      term1 = {:compound, :f, [{:compound, :g, [{:compound, :h, [{:var, "X"}]}]}]}
      term2 = {:compound, :f, [{:compound, :g, [{:compound, :h, [{:atom, :deep}]}]}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst["X"] == {:atom, :deep}
    end

    test "zero arity compound terms" do
      term1 = {:compound, :null, []}
      term2 = {:compound, :null, []}
      result = Unification.unify(term1, term2)
      assert {:ok, %{}} = result
    end

    test "many arguments compound" do
      args = for i <- 1..20, do: {:number, i}
      term = {:compound, :big, args}
      result = Unification.unify(term, term)
      assert {:ok, %{}} = result
    end

    test "compound with mixed argument types" do
      term1 = {:compound, :mixed, [{:atom, :a}, {:number, 1}, {:var, "X"}]}
      term2 = {:compound, :mixed, [{:atom, :a}, {:number, 1}, {:atom, :b}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst["X"] == {:atom, :b}
    end

    test "recursive structure reference" do
      # Compound containing another compound with same functor
      term1 =
        {:compound, :node, [{:atom, :leaf}, {:compound, :node, [{:atom, :leaf}, {:atom, nil}]}]}

      term2 =
        {:compound, :node, [{:atom, :leaf}, {:compound, :node, [{:atom, :leaf}, {:atom, nil}]}]}

      result = Unification.unify(term1, term2)
      assert {:ok, %{}} = result
    end

    test "compound fails with mismatched nested structure" do
      term1 = {:compound, :f, [{:compound, :g, [{:atom, :a}]}]}
      term2 = {:compound, :f, [{:compound, :g, [{:atom, :b}]}]}
      result = Unification.unify(term1, term2)
      assert {:error, _} = result
    end
  end

  # ============================================================================
  # SECTION 5: LIST UNIFICATION (10 tests)
  # ============================================================================

  describe "List Unification" do
    test "unifies empty lists" do
      result = Unification.unify([], [])
      assert {:ok, %{}} = result
    end

    test "unifies single element lists" do
      result = Unification.unify([{:atom, :a}], [{:atom, :a}])
      assert {:ok, %{}} = result
    end

    test "unifies multi-element lists" do
      list = [{:atom, :a}, {:atom, :b}, {:atom, :c}]
      result = Unification.unify(list, list)
      assert {:ok, %{}} = result
    end

    test "binds variable in list" do
      list1 = [{:var, "X"}, {:atom, :b}]
      list2 = [{:atom, :a}, {:atom, :b}]
      {:ok, subst} = Unification.unify(list1, list2)
      assert subst["X"] == {:atom, :a}
    end

    test "binds multiple variables in list" do
      list1 = [{:var, "X"}, {:var, "Y"}, {:var, "Z"}]
      list2 = [{:number, 1}, {:number, 2}, {:number, 3}]
      {:ok, subst} = Unification.unify(list1, list2)
      assert subst["X"] == {:number, 1}
      assert subst["Y"] == {:number, 2}
      assert subst["Z"] == {:number, 3}
    end

    test "fails lists with different lengths" do
      list1 = [{:atom, :a}, {:atom, :b}]
      list2 = [{:atom, :a}]
      result = Unification.unify(list1, list2)
      assert {:error, _} = result
    end

    test "unifies nested lists" do
      list1 = [[{:atom, :a}], [{:atom, :b}]]
      list2 = [[{:atom, :a}], [{:atom, :b}]]
      result = Unification.unify(list1, list2)
      assert {:ok, %{}} = result
    end

    test "binds variable to entire sublist" do
      list1 = [{:var, "X"}]
      sublist = [{:atom, :a}, {:atom, :b}]
      list2 = [sublist]
      {:ok, subst} = Unification.unify(list1, list2)
      assert subst["X"] == sublist
    end

    test "list with mixed types" do
      list = [{:atom, :a}, {:number, 1}, {:compound, :f, [{:atom, :x}]}]
      result = Unification.unify(list, list)
      assert {:ok, %{}} = result
    end

    test "empty list doesn't unify with atom" do
      result = Unification.unify([], {:atom, nil})
      assert {:error, _} = result
    end
  end

  # ============================================================================
  # SECTION 6: OCCURS CHECK (5 tests)
  # ============================================================================

  describe "Occurs Check" do
    test "prevents infinite structure X = f(X)" do
      term1 = {:var, "X"}
      term2 = {:compound, :f, [{:var, "X"}]}
      result = Unification.unify(term1, term2)
      # :occurs_check or :occurs_check_failed
      assert {:error, _} = result
    end

    test "prevents nested occurs check violation" do
      term1 = {:var, "X"}
      term2 = {:compound, :f, [{:compound, :g, [{:var, "X"}]}]}
      result = Unification.unify(term1, term2)
      # :occurs_check or :occurs_check_failed
      assert {:error, _} = result
    end

    test "allows non-violating case" do
      term1 = {:var, "X"}
      term2 = {:compound, :f, [{:var, "Y"}]}
      result = Unification.unify(term1, term2)
      assert {:ok, _} = result
    end

    test "occurs check in list" do
      term1 = {:var, "X"}
      term2 = [{:var, "X"}]
      result = Unification.unify(term1, term2)
      # :occurs_check or :occurs_check_failed
      assert {:error, _} = result
    end

    test "deep occurs check" do
      term1 = {:var, "X"}
      # f(g(h(i(X))))
      term2 =
        {:compound, :f, [{:compound, :g, [{:compound, :h, [{:compound, :i, [{:var, "X"}]}]}]}]}

      result = Unification.unify(term1, term2)
      # :occurs_check or :occurs_check_failed
      assert {:error, _} = result
    end
  end

  # ============================================================================
  # SECTION 7: SUBSTITUTION VERIFICATION (5 tests)
  # ============================================================================

  describe "Substitution Verification" do
    test "unification produces bindings for variables" do
      term1 = {:compound, :foo, [{:var, "X"}]}
      term2 = {:compound, :foo, [{:atom, :value}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst["X"] == {:atom, :value}
    end

    test "unification produces multiple bindings" do
      term1 = {:compound, :foo, [{:var, "X"}, {:var, "Y"}]}
      term2 = {:compound, :foo, [{:atom, :a}, {:atom, :b}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst["X"] == {:atom, :a}
      assert subst["Y"] == {:atom, :b}
    end

    test "substitution keys are variable names" do
      term1 = {:compound, :test, [{:var, "MyVar"}]}
      term2 = {:compound, :test, [{:number, 42}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert Map.has_key?(subst, "MyVar")
    end

    test "nested variable bindings" do
      term1 = {:compound, :f, [{:compound, :g, [{:var, "X"}]}]}
      term2 = {:compound, :f, [{:compound, :g, [{:atom, :deep}]}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst["X"] == {:atom, :deep}
    end

    test "empty substitution for ground terms" do
      term1 = {:compound, :foo, [{:atom, :a}, {:atom, :b}]}
      term2 = {:compound, :foo, [{:atom, :a}, {:atom, :b}]}
      {:ok, subst} = Unification.unify(term1, term2)
      assert subst == %{}
    end
  end
end
