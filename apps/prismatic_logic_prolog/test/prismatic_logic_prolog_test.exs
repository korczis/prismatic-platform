defmodule PrismaticLogicPrologTest do
  use ExUnit.Case, async: true
  doctest PrismaticLogicProlog

  alias PrismaticLogicProlog

  setup do
    {:ok, kb} = PrismaticLogicProlog.start_link()
    {:ok, kb: kb}
  end

  describe "knowledge base management" do
    test "starts knowledge base", %{kb: kb} do
      assert is_pid(kb)
      assert Process.alive?(kb)
    end

    test "asserts facts", %{kb: kb} do
      assert PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}) ==
               :ok
    end

    test "asserts rules", %{kb: kb} do
      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      assert PrismaticLogicProlog.assert_rule(kb, head, body) == :ok
    end

    test "retracts facts", %{kb: kb} do
      fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      PrismaticLogicProlog.assert(kb, fact)
      assert PrismaticLogicProlog.retract(kb, fact) == :ok
    end

    test "clears knowledge base", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      assert PrismaticLogicProlog.clear(kb) == :ok
    end
  end

  describe "queries" do
    test "queries for solutions", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      stream = PrismaticLogicProlog.query(kb, goal)

      solutions = Enum.to_list(stream)
      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :bob}
    end

    test "queries with multiple goals", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      PrismaticLogicProlog.assert(kb, {:compound, :male, [{:atom, :bob}]})

      goals = [
        {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
        {:compound, :male, [{:var, "X"}]}
      ]

      stream = PrismaticLogicProlog.query_all(kb, goals)
      solutions = Enum.to_list(stream)

      assert length(solutions) == 1
      assert hd(solutions)["X"] == {:atom, :bob}
    end

    test "counts solutions", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      assert PrismaticLogicProlog.count(kb, goal) == 2
    end

    test "checks existence", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal_exists = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      assert PrismaticLogicProlog.exists?(kb, goal_exists) == true

      goal_not_exists = {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]}
      assert PrismaticLogicProlog.exists?(kb, goal_not_exists) == false
    end

    test "finds first solution", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      assert {:ok, solution} = PrismaticLogicProlog.find_first(kb, goal)
      assert solution["X"] in [{:atom, :bob}, {:atom, :ann}]
    end

    test "finds all solutions", %{kb: kb} do
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      assert length(solutions) == 2
      children = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :bob} in children
      assert {:atom, :ann} in children
    end
  end

  describe "integration tests" do
    test "family tree example", %{kb: kb} do
      # Assert facts
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :kim}]})

      # Assert grandparent rule
      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      PrismaticLogicProlog.assert_rule(kb, head, body)

      # Query for Tom's grandchildren
      goal = {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal)

      grandchildren = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :pat} in grandchildren
      assert {:atom, :kim} in grandchildren
      assert length(grandchildren) == 2
    end

    test "recursive ancestor example", %{kb: kb} do
      # Assert facts
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :a}, {:atom, :b}]})
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :b}, {:atom, :c}]})
      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :c}, {:atom, :d}]})

      # Assert ancestor rules
      # ancestor(X, Y) :- parent(X, Y)
      head1 = {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]}
      body1 = [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]
      PrismaticLogicProlog.assert_rule(kb, head1, body1)

      # ancestor(X, Z) :- parent(X, Y), ancestor(Y, Z)
      head2 = {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]}

      body2 = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
      ]

      PrismaticLogicProlog.assert_rule(kb, head2, body2)

      # Query for all descendants of 'a'
      goal = {:compound, :ancestor, [{:atom, :a}, {:var, "X"}]}
      solutions = PrismaticLogicProlog.find_all(kb, goal, max_depth: 100)

      descendants = Enum.map(solutions, fn sol -> sol["X"] end)
      assert {:atom, :b} in descendants
      assert {:atom, :c} in descendants
      assert {:atom, :d} in descendants
    end

    test "list append example", %{kb: kb} do
      # append([], L, L).
      PrismaticLogicProlog.assert(kb, {:compound, :append, [[], {:var, "L"}, {:var, "L"}]})

      # append([H|T], L, [H|R]) :- append(T, L, R).
      head =
        {:compound, :append,
         [[{:var, "H"} | {:var, "T"}], {:var, "L"}, [{:var, "H"} | {:var, "R"}]]}

      body = [{:compound, :append, [{:var, "T"}, {:var, "L"}, {:var, "R"}]}]
      PrismaticLogicProlog.assert_rule(kb, head, body)

      # Query: append([1, 2], [3, 4], ?X)
      goal =
        {:compound, :append,
         [[{:number, 1}, {:number, 2}], [{:number, 3}, {:number, 4}], {:var, "X"}]}

      solutions = PrismaticLogicProlog.find_all(kb, goal, max_depth: 100)

      assert length(solutions) == 1
      result = hd(solutions)["X"]
      expected = [{:number, 1}, {:number, 2}, {:number, 3}, {:number, 4}]
      assert result == expected
    end
  end

  describe "statistics" do
    test "returns statistics", %{kb: kb} do
      stats = PrismaticLogicProlog.stats(kb)
      assert is_map(stats)
      assert Map.has_key?(stats, :clause_count)
      assert Map.has_key?(stats, :table_size)
    end

    test "tracks clause count", %{kb: kb} do
      stats_before = PrismaticLogicProlog.stats(kb)
      assert stats_before.clause_count == 0

      PrismaticLogicProlog.assert(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      stats_after = PrismaticLogicProlog.stats(kb)
      assert stats_after.clause_count == 1
    end
  end
end
