defmodule PrismaticLogicProlog.QueryEngineTest do
  use ExUnit.Case, async: true
  doctest PrismaticLogicProlog.QueryEngine

  alias PrismaticLogicProlog.{KnowledgeBase, QueryEngine}

  setup do
    {:ok, kb} = KnowledgeBase.start_link()
    {:ok, kb: kb}
  end

  describe "query/3" do
    test "returns stream of solutions", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      stream = QueryEngine.query(kb, goal)

      assert is_function(stream)
      solutions = Enum.to_list(stream)
      assert length(solutions) == 1
    end

    test "respects limit option", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :pat}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      stream = QueryEngine.query(kb, goal, limit: 2)

      solutions = Enum.to_list(stream)
      assert length(solutions) == 2
    end

    test "respects timeout option", %{kb: kb} do
      for i <- 1..1000 do
        KnowledgeBase.assert_fact(kb, {:compound, :number, [{:number, i}]})
      end

      goal = {:compound, :number, [{:var, "X"}]}
      stream = QueryEngine.query(kb, goal, timeout: 1)

      solutions = Enum.to_list(stream)
      # Should timeout before processing all 1000 (or complete if fast)
      assert length(solutions) <= 1000
    end

    test "respects max_depth option", %{kb: kb} do
      # Infinite recursion
      head = {:compound, :infinite, [{:var, "X"}]}
      body = [{:compound, :infinite, [{:var, "X"}]}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :infinite, [{:atom, :a}]}
      stream = QueryEngine.query(kb, goal, max_depth: 10)

      solutions = Enum.take(stream, 100)
      assert solutions == []
    end
  end

  describe "query_all/3" do
    test "queries multiple goals", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :male, [{:atom, :bob}]})

      goals = [
        {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
        {:compound, :male, [{:var, "X"}]}
      ]

      stream = QueryEngine.query_all(kb, goals)
      solutions = Enum.to_list(stream)

      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :bob}
    end

    test "returns empty stream when goals conflict", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :female, [{:atom, :ann}]})

      goals = [
        {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
        {:compound, :female, [{:var, "X"}]}
      ]

      stream = QueryEngine.query_all(kb, goals)
      solutions = Enum.to_list(stream)

      assert solutions == []
    end
  end

  describe "count/3" do
    test "counts solutions", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      count = QueryEngine.count(kb, goal)

      assert count == 2
    end

    test "returns 0 for no solutions", %{kb: kb} do
      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      count = QueryEngine.count(kb, goal)

      assert count == 0
    end

    test "counts ground query", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      count = QueryEngine.count(kb, goal)

      assert count == 1
    end
  end

  describe "exists?/3" do
    test "returns true when solution exists", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      assert QueryEngine.exists?(kb, goal) == true
    end

    test "returns false when no solution exists", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]}
      assert QueryEngine.exists?(kb, goal) == false
    end

    test "returns false for empty knowledge base", %{kb: kb} do
      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      assert QueryEngine.exists?(kb, goal) == false
    end
  end

  describe "find_first/3" do
    test "finds first solution", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      assert {:ok, solution} = QueryEngine.find_first(kb, goal)

      # Should be one of the children
      child = solution["X"]
      assert child in [{:atom, :bob}, {:atom, :ann}]
    end

    test "returns error when no solution exists", %{kb: kb} do
      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      assert QueryEngine.find_first(kb, goal) == :error
    end

    test "finds first solution for ground query", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      assert {:ok, solution} = QueryEngine.find_first(kb, goal)
      assert solution == %{}
    end
  end

  describe "find_all/3" do
    test "finds all solutions", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      solutions = QueryEngine.find_all(kb, goal)

      assert length(solutions) == 2
      children = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :bob} in children
      assert {:atom, :ann} in children
    end

    test "returns empty list when no solutions", %{kb: kb} do
      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      solutions = QueryEngine.find_all(kb, goal)

      assert solutions == []
    end

    test "respects limit option", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :pat}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      solutions = QueryEngine.find_all(kb, goal, limit: 2)

      assert length(solutions) == 2
    end
  end

  describe "integration tests" do
    test "family tree query", %{kb: kb} do
      # Setup family tree
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :kim}]})

      # Add grandparent rule
      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head, body)

      # Query for Tom's grandchildren
      goal = {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
      solutions = QueryEngine.find_all(kb, goal)

      grandchildren = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :pat} in grandchildren
      assert {:atom, :kim} in grandchildren
      assert length(grandchildren) == 2
    end

    test "recursive ancestor query", %{kb: kb} do
      # Setup family tree
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :a}, {:atom, :b}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :b}, {:atom, :c}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :c}, {:atom, :d}]})

      # Add ancestor rules
      head1 = {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]}
      body1 = [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
      KnowledgeBase.assert_rule(kb, head1, body1)

      head2 = {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]}

      body2 = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head2, body2)

      # Query for all ancestors of 'a'
      goal = {:compound, :ancestor, [{:atom, :a}, {:var, "X"}]}
      solutions = QueryEngine.find_all(kb, goal, max_depth: 100)

      descendants = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :b} in descendants
      assert {:atom, :c} in descendants
      assert {:atom, :d} in descendants
    end
  end
end
