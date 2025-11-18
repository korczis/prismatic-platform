defmodule PrismaticLogicProlog.KnowledgeBaseTest do
  use ExUnit.Case, async: true
  doctest PrismaticLogicProlog.KnowledgeBase

  alias PrismaticLogicProlog.KnowledgeBase
  alias PrismaticLogicProlog.Term

  setup do
    {:ok, kb} = KnowledgeBase.start_link()
    {:ok, kb: kb}
  end

  describe "start_link/1" do
    test "starts knowledge base successfully" do
      {:ok, kb} = KnowledgeBase.start_link()
      assert is_pid(kb)
      assert Process.alive?(kb)
    end

    test "starts with empty knowledge base" do
      {:ok, kb} = KnowledgeBase.start_link()
      stats = KnowledgeBase.stats(kb)
      assert stats.clause_count == 0
    end
  end

  describe "assert_fact/2" do
    test "asserts simple fact", %{kb: kb} do
      fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      assert KnowledgeBase.assert_fact(kb, fact) == :ok
    end

    test "retrieves asserted fact", %{kb: kb} do
      fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      KnowledgeBase.assert_fact(kb, fact)

      clauses = KnowledgeBase.get_clauses(kb, :parent, 2)
      assert length(clauses) == 1
      assert {:fact, ^fact} = hd(clauses)
    end

    test "asserts multiple facts", %{kb: kb} do
      fact1 = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      fact2 = {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]}

      KnowledgeBase.assert_fact(kb, fact1)
      KnowledgeBase.assert_fact(kb, fact2)

      clauses = KnowledgeBase.get_clauses(kb, :parent, 2)
      assert length(clauses) == 2
    end

    test "normalizes bare atoms in facts", %{kb: kb} do
      fact = {:compound, :parent, [:tom, :bob]}
      KnowledgeBase.assert_fact(kb, fact)

      clauses = KnowledgeBase.get_clauses(kb, :parent, 2)
      assert [{:fact, normalized}] = clauses
      assert normalized == {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
    end
  end

  describe "assert_rule/3" do
    test "asserts simple rule", %{kb: kb} do
      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      assert KnowledgeBase.assert_rule(kb, head, body) == :ok
    end

    test "retrieves asserted rule", %{kb: kb} do
      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head, body)

      clauses = KnowledgeBase.get_clauses(kb, :grandparent, 2)
      assert length(clauses) == 1
      assert {:rule, ^head, ^body} = hd(clauses)
    end

    test "asserts multiple rules for same functor", %{kb: kb} do
      head1 = {:compound, :ancestor, [{:var, "X"}, {:var, "Y"}]}
      body1 = [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]

      head2 = {:compound, :ancestor, [{:var, "X"}, {:var, "Z"}]}

      body2 = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :ancestor, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head1, body1)
      KnowledgeBase.assert_rule(kb, head2, body2)

      clauses = KnowledgeBase.get_clauses(kb, :ancestor, 2)
      assert length(clauses) == 2
    end
  end

  describe "get_clauses/3" do
    test "returns empty list for non-existent functor", %{kb: kb} do
      assert KnowledgeBase.get_clauses(kb, :nonexistent, 0) == []
    end

    test "returns only clauses matching functor and arity", %{kb: kb} do
      fact1 = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      fact2 = {:compound, :child, [{:atom, :bob}, {:atom, :tom}]}

      KnowledgeBase.assert_fact(kb, fact1)
      KnowledgeBase.assert_fact(kb, fact2)

      parent_clauses = KnowledgeBase.get_clauses(kb, :parent, 2)
      assert length(parent_clauses) == 1

      child_clauses = KnowledgeBase.get_clauses(kb, :child, 2)
      assert length(child_clauses) == 1
    end

    test "distinguishes arity", %{kb: kb} do
      fact1 = {:compound, :foo, [{:atom, :a}]}
      fact2 = {:compound, :foo, [{:atom, :a}, {:atom, :b}]}

      KnowledgeBase.assert_fact(kb, fact1)
      KnowledgeBase.assert_fact(kb, fact2)

      clauses_1 = KnowledgeBase.get_clauses(kb, :foo, 1)
      assert length(clauses_1) == 1

      clauses_2 = KnowledgeBase.get_clauses(kb, :foo, 2)
      assert length(clauses_2) == 1
    end
  end

  describe "retract/2" do
    test "retracts existing fact", %{kb: kb} do
      fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      KnowledgeBase.assert_fact(kb, fact)

      assert KnowledgeBase.retract(kb, fact) == :ok

      clauses = KnowledgeBase.get_clauses(kb, :parent, 2)
      assert clauses == []
    end

    test "retracts one of multiple facts", %{kb: kb} do
      fact1 = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      fact2 = {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]}

      KnowledgeBase.assert_fact(kb, fact1)
      KnowledgeBase.assert_fact(kb, fact2)

      KnowledgeBase.retract(kb, fact1)

      clauses = KnowledgeBase.get_clauses(kb, :parent, 2)
      assert length(clauses) == 1
      assert {:fact, ^fact2} = hd(clauses)
    end

    test "no error when retracting non-existent fact", %{kb: kb} do
      fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      assert KnowledgeBase.retract(kb, fact) == :ok
    end
  end

  describe "clear/1" do
    test "clears all facts and rules", %{kb: kb} do
      fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}
      body = [{:compound, :parent, [{:var, "X"}, {:var, "Y"}]}]

      KnowledgeBase.assert_fact(kb, fact)
      KnowledgeBase.assert_rule(kb, head, body)

      assert KnowledgeBase.clear(kb) == :ok

      assert KnowledgeBase.get_clauses(kb, :parent, 2) == []
      assert KnowledgeBase.get_clauses(kb, :grandparent, 2) == []
    end

    test "resets clause count", %{kb: kb} do
      fact = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      KnowledgeBase.assert_fact(kb, fact)

      KnowledgeBase.clear(kb)

      stats = KnowledgeBase.stats(kb)
      assert stats.clause_count == 0
    end
  end

  describe "stats/1" do
    test "returns accurate clause count", %{kb: kb} do
      fact1 = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      fact2 = {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]}

      KnowledgeBase.assert_fact(kb, fact1)
      stats1 = KnowledgeBase.stats(kb)
      assert stats1.clause_count == 1

      KnowledgeBase.assert_fact(kb, fact2)
      stats2 = KnowledgeBase.stats(kb)
      assert stats2.clause_count == 2
    end

    test "includes table size", %{kb: kb} do
      stats = KnowledgeBase.stats(kb)
      assert is_integer(stats.table_size)
      assert stats.table_size >= 0
    end
  end

  describe "integration tests" do
    test "family tree example", %{kb: kb} do
      # Assert facts
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :ann}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

      # Assert rule
      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head, body)

      # Verify facts
      parent_clauses = KnowledgeBase.get_clauses(kb, :parent, 2)
      assert length(parent_clauses) == 3

      # Verify rule
      grandparent_clauses = KnowledgeBase.get_clauses(kb, :grandparent, 2)
      assert length(grandparent_clauses) == 1
    end
  end
end
