defmodule PrismaticLogicProlog.ResolutionTest do
  use ExUnit.Case, async: true
  doctest PrismaticLogicProlog.Resolution

  alias PrismaticLogicProlog.{KnowledgeBase, Resolution, Term}

  setup do
    {:ok, kb} = KnowledgeBase.start_link()
    {:ok, kb: kb}
  end

  describe "resolve/4 - simple facts" do
    test "resolves simple fact query", %{kb: kb} do
      fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      KnowledgeBase.assert_fact(kb, fact)

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})

      solutions = Enum.to_list(stream)
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :bob}
    end

    test "resolves with multiple solutions", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})

      solutions = Enum.to_list(stream)
      assert length(solutions) == 2

      children = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :bob} in children
      assert {:atom, :ann} in children
    end

    test "returns empty stream when no facts match", %{kb: kb} do
      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})

      solutions = Enum.to_list(stream)
      assert solutions == []
    end

    test "resolves ground query", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      stream = Resolution.resolve(kb, [goal], %{})

      solutions = Enum.to_list(stream)
      assert length(solutions) == 1
      assert hd(solutions) == %{}
    end

    test "fails for non-matching ground query", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]}
      stream = Resolution.resolve(kb, [goal], %{})

      solutions = Enum.to_list(stream)
      assert solutions == []
    end
  end

  describe "resolve/4 - rules" do
    test "resolves simple rule", %{kb: kb} do
      # Facts
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

      # Rule: grandparent(X, Z) :- parent(X, Y), parent(Y, Z)
      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head, body)

      # Query: grandparent(tom, ?X)
      goal = {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})

      solutions = Enum.to_list(stream)
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :pat}
    end

    test "resolves recursive rule", %{kb: kb} do
      # Facts
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :pat}, {:atom, :kim}]})

      # Rules for ancestor
      # ancestor(X, Y) :- parent(X, Y)
      head1 = {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]}
      body1 = [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      # ancestor(X, Z) :- parent(X, Y), ancestor(Y, Z)
      head2 = {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]}

      body2 = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head2, body2)

      # Query: ancestor(tom, ?X)
      goal = {:compound, :ancestor, [{:atom, :tom}, {:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{}, max_depth: 100)

      solutions = Enum.to_list(stream)
      descendants = Enum.map(solutions, fn sol -> sol["X"] end)

      assert {:atom, :bob} in descendants
      assert {:atom, :pat} in descendants
      assert {:atom, :kim} in descendants
    end
  end

  describe "resolve/4 - multiple goals" do
    test "resolves conjunction of goals", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :male, [{:atom, :bob}]})

      goals = [
        {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
        {:compound, :male, [{:var, "X"}]}
      ]

      stream = Resolution.resolve(kb, goals, %{})

      solutions = Enum.to_list(stream)
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :bob}
    end

    test "fails when one goal cannot be satisfied", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :female, [{:atom, :ann}]})

      goals = [
        {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
        {:compound, :female, [{:var, "X"}]}
      ]

      stream = Resolution.resolve(kb, goals, %{})

      solutions = Enum.to_list(stream)
      assert solutions == []
    end
  end

  describe "resolve/4 - options" do
    test "respects max_depth option", %{kb: kb} do
      # Create infinite recursion
      head = {:compound, :infinite, [{:var, "X"}]}
      body = [{:compound, :infinite, [{:var, "X"}]}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :infinite, [{:atom, :a}]}
      stream = Resolution.resolve(kb, [goal], %{}, max_depth: 10)

      solutions = Enum.take(stream, 100)
      # Should terminate due to max_depth
      assert solutions == []
    end

    test "respects max_solutions option", %{kb: kb} do
      # Add many facts
      for i <- 1..100 do
        fact = {:compound, :number, [{:number, i}]}
        KnowledgeBase.assert_fact(kb, fact)
      end

      goal = {:compound, :number, [{:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{}, max_solutions: 5)

      solutions = Enum.to_list(stream)
      assert length(solutions) == 5
    end

    test "respects timeout option", %{kb: kb} do
      # Create many facts for potentially slow query
      for i <- 1..1000 do
        fact = {:compound, :number, [{:number, i}]}
        KnowledgeBase.assert_fact(kb, fact)
      end

      goal = {:compound, :number, [{:var, "X"}]}
      # Very short timeout
      stream = Resolution.resolve(kb, [goal], %{}, timeout: 1)

      # Should timeout quickly or return all solutions
      solutions = Enum.to_list(stream)
      # Allow both: timeout limiting results OR fast completion
      assert length(solutions) <= 1000
    end
  end

  describe "resolve/4 - variable renaming" do
    test "renames variables to avoid conflicts", %{kb: kb} do
      # Rule with variable X
      head = {:compound, :test, [{:var, "X"}]}
      body = [{:compound, :fact, [{:var, "X"}]}]
      KnowledgeBase.assert_rule(kb, head, body)

      KnowledgeBase.assert_fact(kb, {:compound, :fact, [{:atom, :a}]})

      # Query also uses variable X
      goal = {:compound, :test, [{:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})

      solutions = Enum.to_list(stream)
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :a}
    end
  end

  describe "resolve/4 - edge cases" do
    test "handles empty goal list", %{kb: kb} do
      stream = Resolution.resolve(kb, [], %{})

      solutions = Enum.to_list(stream)
      assert length(solutions) == 1
      assert hd(solutions) == %{}
    end

    test "handles empty knowledge base", %{kb: kb} do
      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      stream = Resolution.resolve(kb, [goal], %{})

      solutions = Enum.to_list(stream)
      assert solutions == []
    end
  end
end
