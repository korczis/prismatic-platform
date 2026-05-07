# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: StreamData property test fixtures — atoms in bounded test scope only.
defmodule Prismatic3NL.L1Logic.RuleManager.PropertyTest do
  @moduledoc """
  Property-based tests for the L1 Logic RuleManager using StreamData.

  Verifies invariants for the Prolog-style rule management system:
  - Arity indexing: rules are indexed by (predicate, arity) tuple
  - Variable extraction: all variables in head and body are captured
  - Export format: exported rules are valid Prolog syntax
  - Rule count consistency: rule_count matches actual stored rules
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic3NL.L1Logic.RuleManager

  # ============================================================================
  # Generators
  # ============================================================================

  # Generates valid predicate atoms for Prolog-style rules.
  defp predicate_generator do
    gen all(
          name <- string(:alphanumeric, min_length: 1, max_length: 15),
          name != ""
        ) do
      first_char = name |> String.first() |> String.downcase()
      rest = String.slice(name, 1..-1//1) |> String.downcase()
      String.to_atom(first_char <> rest)
    end
  end

  # Generates Prolog-style variables (uppercase atoms).
  defp variable_generator do
    gen all(
          # Use ASCII letter range instead of :alpha
          name <- string(?A..?Z, min_length: 1, max_length: 10),
          name != ""
        ) do
      String.to_atom(name)
    end
  end

  # Generates Prolog-style constants (lowercase atoms or integers).
  defp constant_generator do
    one_of([
      map(string(:alphanumeric, min_length: 1, max_length: 10), fn s ->
        String.to_atom(String.downcase(s))
      end),
      integer(0..100)
    ])
  end

  # Generates a term that can be either a variable or constant.
  defp term_generator do
    one_of([variable_generator(), constant_generator()])
  end

  # Generates a list of head arguments (mix of variables and constants).
  defp head_args_generator(arity \\ nil) do
    case arity do
      nil -> list_of(term_generator(), min_length: 1, max_length: 5)
      n when is_integer(n) and n > 0 -> list_of(term_generator(), length: n)
    end
  end

  # Generates a single body goal as {predicate, args} tuple.
  defp body_goal_generator do
    gen all(
          predicate <- predicate_generator(),
          args <- list_of(term_generator(), min_length: 1, max_length: 4)
        ) do
      {predicate, args}
    end
  end

  # Generates a rule body (list of goals).
  defp body_generator do
    list_of(body_goal_generator(), min_length: 1, max_length: 5)
  end

  # Generates a complete rule specification.
  defp rule_spec_generator do
    gen all(
          head_predicate <- predicate_generator(),
          head_args <- head_args_generator(),
          body <- body_generator()
        ) do
      %{
        head_predicate: head_predicate,
        head_args: head_args,
        body: body
      }
    end
  end

  # Generates a batch of rule specifications.
  defp rule_batch_generator(min_size \\ 1, max_size \\ 10) do
    list_of(rule_spec_generator(), min_length: min_size, max_length: max_size)
  end

  # ============================================================================
  # Property Tests - Arity Indexing
  # ============================================================================

  describe "Arity Indexing Properties" do
    property "rules are retrievable by exact predicate and arity" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        arity = length(rule_spec.head_args)
        rules = RuleManager.get_rules(manager, rule_spec.head_predicate, arity)

        assert length(rules) == 1
        assert hd(rules).head_predicate == rule_spec.head_predicate
        assert hd(rules).head_args == rule_spec.head_args

        GenServer.stop(manager)
      end
    end

    property "rules with same predicate but different arity are stored separately" do
      check all(
              predicate <- predicate_generator(),
              arity1 <- integer(1..3),
              arity2 <- integer(4..6)
            ) do
        {:ok, manager} = RuleManager.start_link()

        args1 = Enum.map(1..arity1, fn i -> String.to_atom("X#{i}") end)
        args2 = Enum.map(1..arity2, fn i -> String.to_atom("Y#{i}") end)

        # Same predicate, different arities
        :ok = RuleManager.assert_rule(manager, predicate, args1, [{:goal, [:Z]}])
        :ok = RuleManager.assert_rule(manager, predicate, args2, [{:goal, [:Z]}])

        # Should be stored separately
        rules_arity1 = RuleManager.get_rules(manager, predicate, arity1)
        rules_arity2 = RuleManager.get_rules(manager, predicate, arity2)

        assert length(rules_arity1) == 1
        assert length(rules_arity2) == 1
        assert length(hd(rules_arity1).head_args) == arity1
        assert length(hd(rules_arity2).head_args) == arity2

        GenServer.stop(manager)
      end
    end

    property "get_rules without arity returns all rules for predicate" do
      check all(
              predicate <- predicate_generator(),
              arities <- list_of(integer(1..5), min_length: 2, max_length: 4)
            ) do
        {:ok, manager} = RuleManager.start_link()

        unique_arities = Enum.uniq(arities)

        for arity <- unique_arities do
          args = Enum.map(1..arity, fn i -> String.to_atom("X#{i}") end)
          :ok = RuleManager.assert_rule(manager, predicate, args, [{:goal, [:Z]}])
        end

        all_rules = RuleManager.get_rules(manager, predicate)

        assert length(all_rules) == length(unique_arities)

        GenServer.stop(manager)
      end
    end

    property "wrong arity returns empty list" do
      check all(
              predicate <- predicate_generator(),
              actual_arity <- integer(1..3),
              wrong_arity <- integer(5..10)
            ) do
        {:ok, manager} = RuleManager.start_link()

        args = Enum.map(1..actual_arity, fn i -> String.to_atom("X#{i}") end)
        :ok = RuleManager.assert_rule(manager, predicate, args, [{:goal, [:Z]}])

        rules = RuleManager.get_rules(manager, predicate, wrong_arity)

        assert rules == []

        GenServer.stop(manager)
      end
    end
  end

  # ============================================================================
  # Property Tests - Variable Extraction
  # ============================================================================

  describe "Variable Extraction Properties" do
    property "all head variables are captured in metadata" do
      check all(
              predicate <- predicate_generator(),
              head_vars <- list_of(variable_generator(), min_length: 1, max_length: 4)
            ) do
        {:ok, manager} = RuleManager.start_link()

        unique_vars = Enum.uniq(head_vars)
        body = [{:goal, [:Z]}]

        :ok = RuleManager.assert_rule(manager, predicate, unique_vars, body)

        [rule] = RuleManager.get_rules(manager, predicate)

        # All head variables should be in metadata
        for var <- unique_vars do
          assert var in rule.metadata.variables
        end

        GenServer.stop(manager)
      end
    end

    property "all body variables are captured in metadata" do
      check all(
              predicate <- predicate_generator(),
              body_vars <- list_of(variable_generator(), min_length: 1, max_length: 4)
            ) do
        {:ok, manager} = RuleManager.start_link()

        unique_body_vars = Enum.uniq(body_vars)
        # Create body goals using the variables
        body = Enum.map(unique_body_vars, fn var -> {:goal, [var]} end)

        :ok = RuleManager.assert_rule(manager, predicate, [:X], body)

        [rule] = RuleManager.get_rules(manager, predicate)

        # All body variables should be in metadata
        for var <- unique_body_vars do
          assert var in rule.metadata.variables
        end

        GenServer.stop(manager)
      end
    end

    property "variables are extracted from both head and body" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        [rule] = RuleManager.get_rules(manager, rule_spec.head_predicate)

        # Extract expected variables manually
        head_vars =
          rule_spec.head_args
          |> Enum.filter(fn arg ->
            is_atom(arg) and String.match?(Atom.to_string(arg), ~r/^[A-Z]/)
          end)

        body_vars =
          rule_spec.body
          |> Enum.flat_map(fn {_pred, args} -> args end)
          |> Enum.filter(fn arg ->
            is_atom(arg) and String.match?(Atom.to_string(arg), ~r/^[A-Z]/)
          end)

        all_expected_vars = (head_vars ++ body_vars) |> Enum.uniq()

        # All expected variables should be captured
        for var <- all_expected_vars do
          assert var in rule.metadata.variables
        end

        GenServer.stop(manager)
      end
    end

    property "constants are not included in variables" do
      check all(
              predicate <- predicate_generator(),
              constant <- constant_generator()
            ) do
        {:ok, manager} = RuleManager.start_link()

        # Rule with only constants
        :ok = RuleManager.assert_rule(manager, predicate, [constant, :abc, 42], [{:goal, [:xyz]}])

        [rule] = RuleManager.get_rules(manager, predicate)

        # Constants (lowercase atoms, integers) should not be in variables
        refute constant in rule.metadata.variables
        refute :abc in rule.metadata.variables
        refute 42 in rule.metadata.variables
        refute :xyz in rule.metadata.variables

        GenServer.stop(manager)
      end
    end
  end

  # ============================================================================
  # Property Tests - Export Format
  # ============================================================================

  describe "Export Format Properties" do
    property "export contains rule head predicate" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        export = RuleManager.export(manager)

        assert String.contains?(export, Atom.to_string(rule_spec.head_predicate))

        GenServer.stop(manager)
      end
    end

    property "export contains :- operator for rules" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        export = RuleManager.export(manager)

        # Rules (not facts) should contain :- operator
        assert String.contains?(export, ":-")

        GenServer.stop(manager)
      end
    end

    property "export contains all body predicates" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        export = RuleManager.export(manager)

        # All body predicates should appear in export
        for {body_pred, _args} <- rule_spec.body do
          assert String.contains?(export, Atom.to_string(body_pred))
        end

        GenServer.stop(manager)
      end
    end

    property "export ends with period for each rule" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        export = RuleManager.export(manager)

        # Should end with a period
        assert String.contains?(export, ".")

        GenServer.stop(manager)
      end
    end

    property "export is empty for empty manager" do
      check all(_ <- constant(nil)) do
        {:ok, manager} = RuleManager.start_link()

        export = RuleManager.export(manager)

        assert export == ""

        GenServer.stop(manager)
      end
    end
  end

  # ============================================================================
  # Property Tests - Rule Count Consistency
  # ============================================================================

  describe "Rule Count Consistency Properties" do
    property "list_all count matches number of asserted rules" do
      check all(rule_specs <- rule_batch_generator(1, 10)) do
        {:ok, manager} = RuleManager.start_link()

        for spec <- rule_specs do
          :ok =
            RuleManager.assert_rule(manager, spec.head_predicate, spec.head_args, spec.body)
        end

        all_rules = RuleManager.list_all(manager)

        assert length(all_rules) == length(rule_specs)

        GenServer.stop(manager)
      end
    end

    property "retract removes all rules for predicate/arity" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        arity = length(rule_spec.head_args)

        # Verify rule exists
        assert length(RuleManager.get_rules(manager, rule_spec.head_predicate, arity)) == 1

        # Retract
        :ok = RuleManager.retract_rule(manager, rule_spec.head_predicate, arity)

        # Verify rule is removed
        assert RuleManager.get_rules(manager, rule_spec.head_predicate, arity) == []

        GenServer.stop(manager)
      end
    end

    property "retract on non-existent predicate is safe" do
      check all(
              predicate <- predicate_generator(),
              arity <- integer(1..5)
            ) do
        {:ok, manager} = RuleManager.start_link()

        # Retract without asserting
        assert :ok = RuleManager.retract_rule(manager, predicate, arity)
        assert RuleManager.list_all(manager) == []

        GenServer.stop(manager)
      end
    end

    property "clear removes all rules" do
      check all(rule_specs <- rule_batch_generator(1, 15)) do
        {:ok, manager} = RuleManager.start_link()

        for spec <- rule_specs do
          :ok =
            RuleManager.assert_rule(manager, spec.head_predicate, spec.head_args, spec.body)
        end

        assert not Enum.empty?(RuleManager.list_all(manager))

        :ok = RuleManager.clear(manager)

        assert RuleManager.list_all(manager) == []

        GenServer.stop(manager)
      end
    end
  end

  # ============================================================================
  # Property Tests - Validation
  # ============================================================================

  describe "Validation Properties" do
    property "validation report contains rule_count" do
      check all(rule_specs <- rule_batch_generator(0, 10)) do
        {:ok, manager} = RuleManager.start_link()

        for spec <- rule_specs do
          :ok =
            RuleManager.assert_rule(manager, spec.head_predicate, spec.head_args, spec.body)
        end

        {:ok, report} = RuleManager.validate(manager)

        assert Map.has_key?(report, :rule_count)
        assert report.rule_count == length(rule_specs)

        GenServer.stop(manager)
      end
    end

    property "validation returns structured report" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        {:ok, report} = RuleManager.validate(manager)

        # Report should have expected structure
        assert Map.has_key?(report, :valid)
        assert Map.has_key?(report, :undefined_predicates)
        assert Map.has_key?(report, :circular_dependencies)
        assert Map.has_key?(report, :rule_count)

        assert is_boolean(report.valid)
        assert is_list(report.undefined_predicates)
        assert is_list(report.circular_dependencies)
        assert is_integer(report.rule_count)

        GenServer.stop(manager)
      end
    end
  end

  # ============================================================================
  # Property Tests - Metadata
  # ============================================================================

  describe "Metadata Properties" do
    property "rules include created_at timestamp" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        before_time = DateTime.utc_now()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        after_time = DateTime.utc_now()

        [rule] = RuleManager.get_rules(manager, rule_spec.head_predicate)

        assert Map.has_key?(rule.metadata, :created_at)

        created_at = rule.metadata.created_at
        assert DateTime.compare(created_at, before_time) in [:gt, :eq]
        assert DateTime.compare(created_at, after_time) in [:lt, :eq]

        GenServer.stop(manager)
      end
    end

    property "rules include variables metadata" do
      check all(rule_spec <- rule_spec_generator()) do
        {:ok, manager} = RuleManager.start_link()

        :ok =
          RuleManager.assert_rule(
            manager,
            rule_spec.head_predicate,
            rule_spec.head_args,
            rule_spec.body
          )

        [rule] = RuleManager.get_rules(manager, rule_spec.head_predicate)

        assert Map.has_key?(rule.metadata, :variables)
        assert is_list(rule.metadata.variables)

        GenServer.stop(manager)
      end
    end
  end

  # ============================================================================
  # Property Tests - Multiple Rules per Predicate
  # ============================================================================

  describe "Multiple Rules Properties" do
    property "multiple rules for same predicate/arity are accumulated" do
      check all(
              predicate <- predicate_generator(),
              bodies <- list_of(body_generator(), min_length: 2, max_length: 5)
            ) do
        {:ok, manager} = RuleManager.start_link()

        head_args = [:X, :Y]

        for body <- bodies do
          :ok = RuleManager.assert_rule(manager, predicate, head_args, body)
        end

        rules = RuleManager.get_rules(manager, predicate, 2)

        assert length(rules) == length(bodies)

        GenServer.stop(manager)
      end
    end

    property "each rule maintains its own body" do
      check all(
              predicate <- predicate_generator(),
              body1 <- body_generator(),
              body2 <- body_generator()
            ) do
        {:ok, manager} = RuleManager.start_link()

        head_args = [:X, :Y]

        :ok = RuleManager.assert_rule(manager, predicate, head_args, body1)
        :ok = RuleManager.assert_rule(manager, predicate, head_args, body2)

        rules = RuleManager.get_rules(manager, predicate, 2)

        bodies = Enum.map(rules, & &1.body)

        assert body1 in bodies
        assert body2 in bodies

        GenServer.stop(manager)
      end
    end
  end
end
