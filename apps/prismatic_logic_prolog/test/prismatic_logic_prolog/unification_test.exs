defmodule PrismaticLogicProlog.UnificationTest do
  use ExUnit.Case, async: true
  doctest PrismaticLogicProlog.Unification

  alias PrismaticLogicProlog.Term
  alias PrismaticLogicProlog.Unification

  describe "unify/2 - atoms" do
    test "unifies identical atoms" do
      assert Unification.unify({:atom, :tom}, {:atom, :tom}) == {:ok, %{}}
    end

    test "fails to unify different atoms" do
      assert Unification.unify({:atom, :tom}, {:atom, :bob}) == {:error, :no_unification}
    end
  end

  describe "unify/2 - numbers" do
    test "unifies identical numbers" do
      assert Unification.unify({:number, 42}, {:number, 42}) == {:ok, %{}}
    end

    test "fails to unify different numbers" do
      assert Unification.unify({:number, 42}, {:number, 43}) == {:error, :no_unification}
    end
  end

  describe "unify/2 - variables" do
    test "unifies variable with atom" do
      assert Unification.unify({:var, "X"}, {:atom, :tom}) == {:ok, %{"X" => {:atom, :tom}}}
    end

    test "unifies variable with number" do
      assert Unification.unify({:var, "X"}, {:number, 42}) == {:ok, %{"X" => {:number, 42}}}
    end

    test "unifies two variables" do
      result = Unification.unify({:var, "X"}, {:var, "Y"})
      # Either X->Y or Y->X is valid
      assert match?({:ok, %{"X" => {:var, "Y"}}}, result) or
               match?({:ok, %{"Y" => {:var, "X"}}}, result)
    end

    test "unifies atom with variable (commutative)" do
      assert Unification.unify({:atom, :tom}, {:var, "X"}) == {:ok, %{"X" => {:atom, :tom}}}
    end
  end

  describe "unify/2 - compound terms" do
    test "unifies identical compound terms" do
      term = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      assert Unification.unify(term, term) == {:ok, %{}}
    end

    test "unifies compound with variables" do
      term1 = {:compound, :parent, [{:var, "X"}, {:var, "Y"}]}
      term2 = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}

      assert Unification.unify(term1, term2) ==
               {:ok, %{"X" => {:atom, :tom}, "Y" => {:atom, :bob}}}
    end

    test "fails to unify compounds with different functors" do
      term1 = {:compound, :parent, [{:atom, :tom}]}
      term2 = {:compound, :child, [{:atom, :tom}]}
      assert Unification.unify(term1, term2) == {:error, :no_unification}
    end

    test "fails to unify compounds with different arity" do
      term1 = {:compound, :parent, [{:atom, :tom}]}
      term2 = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      assert Unification.unify(term1, term2) == {:error, :no_unification}
    end
  end

  describe "unify/2 - lists" do
    test "unifies empty lists" do
      assert Unification.unify([], []) == {:ok, %{}}
    end

    test "unifies identical lists" do
      list = [{:atom, :a}, {:atom, :b}, {:atom, :c}]
      assert Unification.unify(list, list) == {:ok, %{}}
    end

    test "unifies list with variables" do
      list1 = [{:var, "H"}, {:var, "T"}]
      list2 = [{:atom, :a}, {:atom, :b}]

      assert Unification.unify(list1, list2) ==
               {:ok, %{"H" => {:atom, :a}, "T" => {:atom, :b}}}
    end

    test "fails to unify lists of different lengths" do
      list1 = [{:atom, :a}]
      list2 = [{:atom, :a}, {:atom, :b}]
      assert Unification.unify(list1, list2) == {:error, :no_unification}
    end
  end

  describe "unify/2 - occurs check" do
    test "detects occurs check in simple case" do
      assert Unification.unify({:var, "X"}, {:compound, :f, [{:var, "X"}]}) ==
               {:error, :occurs_check}
    end

    test "detects occurs check in nested case" do
      term = {:compound, :f, [{:compound, :g, [{:var, "X"}]}]}
      assert Unification.unify({:var, "X"}, term) == {:error, :occurs_check}
    end

    test "allows variable in different position" do
      term = {:compound, :f, [{:var, "Y"}]}
      assert Unification.unify({:var, "X"}, term) == {:ok, %{"X" => term}}
    end
  end

  describe "unify/2 - normalization" do
    test "normalizes bare atoms" do
      assert Unification.unify(:tom, :tom) == {:ok, %{}}
    end

    test "normalizes bare numbers" do
      assert Unification.unify(42, 42) == {:ok, %{}}
    end

    test "normalizes mixed bare and tagged terms" do
      assert Unification.unify(:tom, {:atom, :tom}) == {:ok, %{}}
      assert Unification.unify(42, {:number, 42}) == {:ok, %{}}
    end
  end

  describe "apply_substitution/2" do
    test "applies substitution to variable" do
      sub = %{"X" => {:atom, :tom}}
      assert Unification.apply_substitution(sub, {:var, "X"}) == {:atom, :tom}
    end

    test "leaves unbound variable unchanged" do
      sub = %{"X" => {:atom, :tom}}
      assert Unification.apply_substitution(sub, {:var, "Y"}) == {:var, "Y"}
    end

    test "applies substitution to compound" do
      sub = %{"X" => {:atom, :tom}, "Y" => {:atom, :bob}}
      term = {:compound, :parent, [{:var, "X"}, {:var, "Y"}]}

      assert Unification.apply_substitution(sub, term) ==
               {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
    end

    test "applies substitution to list" do
      sub = %{"X" => {:atom, :tom}}
      list = [{:var, "X"}, {:atom, :bob}]

      assert Unification.apply_substitution(sub, list) == [{:atom, :tom}, {:atom, :bob}]
    end

    test "applies transitive substitution" do
      sub = %{"X" => {:var, "Y"}, "Y" => {:atom, :tom}}
      assert Unification.apply_substitution(sub, {:var, "X"}) == {:atom, :tom}
    end

    test "leaves atoms unchanged" do
      sub = %{"X" => {:atom, :tom}}
      assert Unification.apply_substitution(sub, {:atom, :bob}) == {:atom, :bob}
    end

    test "leaves numbers unchanged" do
      sub = %{"X" => {:atom, :tom}}
      assert Unification.apply_substitution(sub, {:number, 42}) == {:number, 42}
    end
  end

  describe "compose_substitutions/2" do
    test "composes simple substitutions" do
      sub1 = %{"X" => {:atom, :tom}}
      sub2 = %{"Y" => {:atom, :bob}}
      result = Unification.compose_substitutions(sub1, sub2)

      assert result == %{"X" => {:atom, :tom}, "Y" => {:atom, :bob}}
    end

    test "applies second substitution to first" do
      sub1 = %{"X" => {:var, "Y"}}
      sub2 = %{"Y" => {:atom, :tom}}
      result = Unification.compose_substitutions(sub1, sub2)

      assert result == %{"X" => {:atom, :tom}, "Y" => {:atom, :tom}}
    end

    test "handles overlapping variables" do
      sub1 = %{"X" => {:atom, :tom}}
      sub2 = %{"X" => {:atom, :bob}}
      result = Unification.compose_substitutions(sub1, sub2)

      # sub1 takes precedence after application
      assert result["X"] == {:atom, :tom}
    end
  end

  describe "occurs?/2" do
    test "detects variable occurrence in variable" do
      assert Unification.occurs?("X", {:var, "X"}) == true
    end

    test "detects no occurrence in different variable" do
      assert Unification.occurs?("X", {:var, "Y"}) == false
    end

    test "detects no occurrence in atom" do
      assert Unification.occurs?("X", {:atom, :tom}) == false
    end

    test "detects no occurrence in number" do
      assert Unification.occurs?("X", {:number, 42}) == false
    end

    test "detects occurrence in compound" do
      term = {:compound, :f, [{:var, "X"}]}
      assert Unification.occurs?("X", term) == true
    end

    test "detects no occurrence in compound" do
      term = {:compound, :f, [{:var, "Y"}]}
      assert Unification.occurs?("X", term) == false
    end

    test "detects occurrence in nested compound" do
      term = {:compound, :f, [{:compound, :g, [{:var, "X"}]}]}
      assert Unification.occurs?("X", term) == true
    end

    test "detects occurrence in list" do
      list = [{:var, "X"}, {:atom, :a}]
      assert Unification.occurs?("X", list) == true
    end

    test "detects no occurrence in list" do
      list = [{:var, "Y"}, {:atom, :a}]
      assert Unification.occurs?("X", list) == false
    end
  end
end
