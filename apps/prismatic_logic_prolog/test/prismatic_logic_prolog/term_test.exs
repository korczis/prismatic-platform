defmodule PrismaticLogicProlog.TermTest do
  use ExUnit.Case, async: true
  doctest PrismaticLogicProlog.Term

  alias PrismaticLogicProlog.Term

  describe "atom/1" do
    test "creates atom term" do
      assert Term.atom(:tom) == {:atom, :tom}
      assert Term.atom(:parent) == {:atom, :parent}
    end
  end

  describe "variable/1" do
    test "creates variable term" do
      assert Term.variable("X") == {:var, "X"}
      assert Term.variable("Person") == {:var, "Person"}
    end
  end

  describe "number/1" do
    test "creates number term with integer" do
      assert Term.number(42) == {:number, 42}
    end

    test "creates number term with float" do
      assert Term.number(3.14) == {:number, 3.14}
    end
  end

  describe "compound/2" do
    test "creates simple compound term" do
      assert Term.compound(:parent, [:tom, :bob]) == {:compound, :parent, [:tom, :bob]}
    end

    test "creates compound term with variables" do
      assert Term.compound(:parent, [{:var, "X"}, :bob]) ==
               {:compound, :parent, [{:var, "X"}, :bob]}
    end

    test "creates nested compound terms" do
      inner = Term.compound(:parent, [:tom, :bob])
      outer = Term.compound(:fact, [inner])
      assert outer == {:compound, :fact, [{:compound, :parent, [:tom, :bob]}]}
    end
  end

  describe "list/1" do
    test "creates empty list" do
      assert Term.list([]) == []
    end

    test "creates list with atoms" do
      assert Term.list([1, 2, 3]) == [1, 2, 3]
    end

    test "creates list with variables" do
      assert Term.list([{:var, "H"}, {:var, "T"}]) == [{:var, "H"}, {:var, "T"}]
    end
  end

  describe "is_variable?/1" do
    test "returns true for variable" do
      assert Term.is_variable?({:var, "X"}) == true
    end

    test "returns false for atom" do
      assert Term.is_variable?({:atom, :tom}) == false
    end

    test "returns false for number" do
      assert Term.is_variable?({:number, 42}) == false
    end

    test "returns false for compound" do
      assert Term.is_variable?({:compound, :parent, [:tom, :bob]}) == false
    end

    test "returns false for list" do
      assert Term.is_variable?([1, 2, 3]) == false
    end
  end

  describe "is_ground?/1" do
    test "returns true for atom" do
      assert Term.is_ground?({:atom, :tom}) == true
    end

    test "returns true for number" do
      assert Term.is_ground?({:number, 42}) == true
    end

    test "returns false for variable" do
      assert Term.is_ground?({:var, "X"}) == false
    end

    test "returns true for ground compound" do
      assert Term.is_ground?({:compound, :parent, [:tom, :bob]}) == true
    end

    test "returns false for compound with variable" do
      assert Term.is_ground?({:compound, :parent, [{:var, "X"}, :bob]}) == false
    end

    test "returns true for ground list" do
      assert Term.is_ground?([1, 2, 3]) == true
    end

    test "returns false for list with variable" do
      assert Term.is_ground?([{:var, "X"}, 2, 3]) == false
    end

    test "returns true for bare atom" do
      assert Term.is_ground?(:tom) == true
    end

    test "returns true for bare number" do
      assert Term.is_ground?(42) == true
    end
  end

  describe "variables/1" do
    test "returns empty list for atom" do
      assert Term.variables({:atom, :tom}) == []
    end

    test "returns empty list for number" do
      assert Term.variables({:number, 42}) == []
    end

    test "returns variable name for variable" do
      assert Term.variables({:var, "X"}) == ["X"]
    end

    test "returns variables from compound" do
      term = {:compound, :parent, [{:var, "X"}, {:atom, :bob}]}
      assert Term.variables(term) == ["X"]
    end

    test "returns multiple variables from compound" do
      term = {:compound, :grandparent, [{:var, "X"}, {:var, "Y"}]}
      assert Term.variables(term) == ["X", "Y"]
    end

    test "returns unique variables" do
      term = {:compound, :same, [{:var, "X"}, {:var, "X"}]}
      assert Term.variables(term) == ["X"]
    end

    test "returns variables from list" do
      list = [{:var, "H"}, {:atom, :a}, {:var, "T"}]
      assert Term.variables(list) == ["H", "T"]
    end

    test "returns variables from nested compound" do
      term =
        {:compound, :outer,
         [{:compound, :inner, [{:var, "X"}, {:var, "Y"}]}, {:var, "Z"}]}

      assert Term.variables(term) == ["X", "Y", "Z"]
    end
  end

  describe "normalize/1" do
    test "normalizes bare atom" do
      assert Term.normalize(:tom) == {:atom, :tom}
    end

    test "normalizes bare number" do
      assert Term.normalize(42) == {:number, 42}
    end

    test "preserves tagged atom" do
      assert Term.normalize({:atom, :tom}) == {:atom, :tom}
    end

    test "preserves variable" do
      assert Term.normalize({:var, "X"}) == {:var, "X"}
    end

    test "normalizes compound with bare atoms" do
      assert Term.normalize({:compound, :parent, [:tom, :bob]}) ==
               {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
    end

    test "normalizes list" do
      assert Term.normalize([1, :tom, {:var, "X"}]) ==
               [{:number, 1}, {:atom, :tom}, {:var, "X"}]
    end
  end

  describe "equal?/1" do
    test "returns true for equal atoms" do
      assert Term.equal?({:atom, :tom}, {:atom, :tom}) == true
    end

    test "returns false for different atoms" do
      assert Term.equal?({:atom, :tom}, {:atom, :bob}) == false
    end

    test "returns true for equal variables" do
      assert Term.equal?({:var, "X"}, {:var, "X"}) == true
    end

    test "returns false for different variables" do
      assert Term.equal?({:var, "X"}, {:var, "Y"}) == false
    end

    test "returns true for equal compounds" do
      term1 = {:compound, :parent, [:tom, :bob]}
      term2 = {:compound, :parent, [:tom, :bob]}
      assert Term.equal?(term1, term2) == true
    end

    test "returns true for normalized equal terms" do
      assert Term.equal?(:tom, {:atom, :tom}) == true
      assert Term.equal?(42, {:number, 42}) == true
    end
  end
end
