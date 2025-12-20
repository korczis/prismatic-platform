defmodule Prismatic3NL.L1Logic.RuleManagerTest do
  @moduledoc """
  Tests for the rule manager.
  """

  use ExUnit.Case, async: true

  alias Prismatic3NL.L1Logic.RuleManager

  setup do
    {:ok, manager} = RuleManager.start_link()
    %{manager: manager}
  end

  describe "assert_rule/4" do
    test "asserts simple rules", %{manager: manager} do
      assert :ok =
               RuleManager.assert_rule(manager, :grandparent, [:X, :Z], [
                 {:parent, [:X, :Y]},
                 {:parent, [:Y, :Z]}
               ])
    end

    test "asserts multiple rules for same predicate", %{manager: manager} do
      # ancestor(X, Y) :- parent(X, Y)
      assert :ok =
               RuleManager.assert_rule(manager, :ancestor, [:X, :Y], [
                 {:parent, [:X, :Y]}
               ])

      # ancestor(X, Y) :- parent(X, Z), ancestor(Z, Y)
      assert :ok =
               RuleManager.assert_rule(manager, :ancestor, [:X, :Y], [
                 {:parent, [:X, :Z]},
                 {:ancestor, [:Z, :Y]}
               ])

      rules = RuleManager.get_rules(manager, :ancestor)
      assert length(rules) == 2
    end
  end

  describe "retract_rule/3" do
    test "retracts all rules for predicate/arity", %{manager: manager} do
      :ok =
        RuleManager.assert_rule(manager, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      rules_before = RuleManager.get_rules(manager, :grandparent)
      assert length(rules_before) == 1

      :ok = RuleManager.retract_rule(manager, :grandparent, 2)

      rules_after = RuleManager.get_rules(manager, :grandparent)
      assert rules_after == []
    end

    test "handles non-existent rules gracefully", %{manager: manager} do
      assert :ok = RuleManager.retract_rule(manager, :nonexistent, 2)
    end
  end

  describe "get_rules/2 and get_rules/3" do
    setup %{manager: manager} do
      # Add various rules
      :ok =
        RuleManager.assert_rule(manager, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      :ok =
        RuleManager.assert_rule(manager, :sibling, [:X, :Y], [
          {:parent, [:Z, :X]},
          {:parent, [:Z, :Y]}
        ])

      :ok
    end

    test "gets all rules for a predicate", %{manager: manager} do
      rules = RuleManager.get_rules(manager, :grandparent)
      assert length(rules) == 1
      assert hd(rules).head_predicate == :grandparent
    end

    test "gets rules by predicate and arity", %{manager: manager} do
      rules = RuleManager.get_rules(manager, :grandparent, 2)
      assert length(rules) == 1

      # Non-matching arity
      rules_empty = RuleManager.get_rules(manager, :grandparent, 3)
      assert rules_empty == []
    end
  end

  describe "list_all/1" do
    test "lists all rules in the knowledge base", %{manager: manager} do
      :ok =
        RuleManager.assert_rule(manager, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      :ok =
        RuleManager.assert_rule(manager, :sibling, [:X, :Y], [
          {:parent, [:Z, :X]},
          {:parent, [:Z, :Y]}
        ])

      rules = RuleManager.list_all(manager)
      assert length(rules) == 2

      predicates = Enum.map(rules, & &1.head_predicate)
      assert :grandparent in predicates
      assert :sibling in predicates
    end

    test "returns empty list when no rules exist", %{manager: manager} do
      rules = RuleManager.list_all(manager)
      assert rules == []
    end
  end

  describe "export/1" do
    test "exports rules to Prolog format", %{manager: manager} do
      :ok =
        RuleManager.assert_rule(manager, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      prolog = RuleManager.export(manager)

      assert String.contains?(prolog, "grandparent(X, Z)")
      assert String.contains?(prolog, ":-")
      assert String.contains?(prolog, "parent(X, Y)")
      assert String.contains?(prolog, "parent(Y, Z)")
    end
  end

  describe "validate/1" do
    test "validates consistent rules", %{manager: manager} do
      :ok =
        RuleManager.assert_rule(manager, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      {:ok, report} = RuleManager.validate(manager)

      assert report.rule_count == 1
    end
  end

  describe "clear/1" do
    test "clears all rules", %{manager: manager} do
      :ok =
        RuleManager.assert_rule(manager, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      assert length(RuleManager.list_all(manager)) == 1

      :ok = RuleManager.clear(manager)

      assert RuleManager.list_all(manager) == []
    end
  end

  describe "rule metadata" do
    test "rules include metadata", %{manager: manager} do
      :ok =
        RuleManager.assert_rule(manager, :grandparent, [:X, :Z], [
          {:parent, [:X, :Y]},
          {:parent, [:Y, :Z]}
        ])

      [rule] = RuleManager.get_rules(manager, :grandparent)

      assert Map.has_key?(rule, :metadata)
      assert Map.has_key?(rule.metadata, :created_at)
      assert Map.has_key?(rule.metadata, :variables)
      assert :X in rule.metadata.variables
      assert :Y in rule.metadata.variables
      assert :Z in rule.metadata.variables
    end
  end
end
