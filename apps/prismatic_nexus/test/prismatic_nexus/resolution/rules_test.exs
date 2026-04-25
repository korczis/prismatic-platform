defmodule PrismaticNexus.Resolution.RulesTest do
  use ExUnit.Case, async: true

  alias PrismaticNexus.Resolution.Rules

  describe "all_rules/0" do
    test "returns non-empty list of enabled rules" do
      rules = Rules.all_rules()
      assert rules != []
      assert Enum.all?(rules, & &1.enabled)
    end

    test "rules are sorted by priority" do
      rules = Rules.all_rules()
      priorities = Enum.map(rules, & &1.priority)
      assert priorities == Enum.sort(priorities)
    end

    test "all rules have required fields" do
      for rule <- Rules.all_rules() do
        assert is_binary(rule.id)
        assert is_binary(rule.name)
        assert is_atom(rule.entity_type)
        assert rule.match_strategy in [:exact, :fuzzy, :composite, :cross_reference]
        assert rule.merge_strategy in [:prefer_higher_confidence, :prefer_newer, :merge_all, :manual_review]
        assert is_integer(rule.priority)
        assert is_float(rule.threshold)
        assert is_list(rule.fields)
        assert is_boolean(rule.enabled)
      end
    end
  end

  describe "for_entity_type/1" do
    test "returns rules for :company type" do
      rules = Rules.for_entity_type(:company)
      assert rules != []
      assert Enum.all?(rules, fn r -> r.entity_type == :company or r.entity_type == :any end)
    end

    test "returns rules for :person type" do
      rules = Rules.for_entity_type(:person)
      assert rules != []
      assert Enum.all?(rules, fn r -> r.entity_type == :person or r.entity_type == :any end)
    end

    test "returns rules for :domain type" do
      rules = Rules.for_entity_type(:domain)
      assert rules != []
    end

    test "returns only :any rules for unknown type" do
      rules = Rules.for_entity_type(:unknown_type)
      assert Enum.all?(rules, fn r -> r.entity_type == :any end)
    end
  end

  describe "evaluate_match/3 - exact matching" do
    test "matches entities with same ICO identifier" do
      entity_a = %{identifiers: %{ico: "21893641"}, attributes: %{}, type: :company}
      entity_b = %{identifiers: %{ico: "21893641"}, attributes: %{}, type: :company}
      rules = Rules.for_entity_type(:company)

      assert {:ok, result} = Rules.evaluate_match(entity_a, entity_b, rules)
      assert result.matched
      assert result.score == 1.0
      assert :ico in result.matched_fields
    end

    test "does not match entities with different ICO" do
      entity_a = %{identifiers: %{ico: "11111111"}, attributes: %{}, type: :company}
      entity_b = %{identifiers: %{ico: "22222222"}, attributes: %{}, type: :company}

      # Use only exact ICO rule
      rules = [
        %{
          id: "test_ico",
          name: "Test",
          entity_type: :company,
          match_strategy: :exact,
          merge_strategy: :prefer_higher_confidence,
          priority: 1,
          threshold: 1.0,
          fields: [:ico],
          enabled: true,
          metadata: %{}
        }
      ]

      assert {:error, :no_match} = Rules.evaluate_match(entity_a, entity_b, rules)
    end

    test "matches domains exactly" do
      entity_a = %{identifiers: %{domain: "example.com"}, type: :domain}
      entity_b = %{identifiers: %{domain: "example.com"}, type: :domain}
      rules = Rules.for_entity_type(:domain)

      assert {:ok, result} = Rules.evaluate_match(entity_a, entity_b, rules)
      assert result.matched
      assert result.score == 1.0
    end

    test "exact match is case-insensitive" do
      entity_a = %{identifiers: %{domain: "Example.COM"}, type: :domain}
      entity_b = %{identifiers: %{domain: "example.com"}, type: :domain}
      rules = Rules.for_entity_type(:domain)

      assert {:ok, result} = Rules.evaluate_match(entity_a, entity_b, rules)
      assert result.matched
    end
  end

  describe "evaluate_match/3 - fuzzy matching" do
    test "matches similar company names" do
      entity_a = %{normalized_name: "navigara ai sro", identifiers: %{}, type: :company}
      entity_b = %{normalized_name: "navigara ai sro", identifiers: %{}, type: :company}

      rules = [
        %{
          id: "test_fuzzy",
          name: "Test Fuzzy",
          entity_type: :company,
          match_strategy: :fuzzy,
          merge_strategy: :prefer_higher_confidence,
          priority: 10,
          threshold: 0.85,
          fields: [:normalized_name],
          enabled: true,
          metadata: %{}
        }
      ]

      assert {:ok, result} = Rules.evaluate_match(entity_a, entity_b, rules)
      assert result.matched
      assert result.score >= 0.85
    end

    test "rejects dissimilar company names" do
      entity_a = %{normalized_name: "navigara ai", identifiers: %{}, type: :company}
      entity_b = %{normalized_name: "completely different company", identifiers: %{}, type: :company}

      rules = [
        %{
          id: "test_fuzzy",
          name: "Test Fuzzy",
          entity_type: :company,
          match_strategy: :fuzzy,
          merge_strategy: :prefer_higher_confidence,
          priority: 10,
          threshold: 0.85,
          fields: [:normalized_name],
          enabled: true,
          metadata: %{}
        }
      ]

      assert {:error, :no_match} = Rules.evaluate_match(entity_a, entity_b, rules)
    end
  end

  describe "evaluate_match/3 - composite matching" do
    test "matches on name + country composite" do
      entity_a = %{normalized_name: "test company", identifiers: %{}, attributes: %{country: "CZ"}, type: :company}
      entity_b = %{normalized_name: "test company", identifiers: %{}, attributes: %{country: "CZ"}, type: :company}

      rules = [
        %{
          id: "test_composite",
          name: "Test Composite",
          entity_type: :company,
          match_strategy: :composite,
          merge_strategy: :prefer_higher_confidence,
          priority: 20,
          threshold: 0.80,
          fields: [:normalized_name, :country],
          enabled: true,
          metadata: %{}
        }
      ]

      assert {:ok, result} = Rules.evaluate_match(entity_a, entity_b, rules)
      assert result.matched
    end
  end

  describe "evaluate_match/3 - cross-reference matching" do
    test "matches entities with shared references" do
      entity_a = %{references: ["ref1", "ref2", "ref3"], metadata: %{}}
      entity_b = %{references: ["ref2", "ref3", "ref4"], metadata: %{}}

      rules = [
        %{
          id: "test_xref",
          name: "Test XRef",
          entity_type: :any,
          match_strategy: :cross_reference,
          merge_strategy: :manual_review,
          priority: 30,
          threshold: 0.40,
          fields: [:references],
          enabled: true,
          metadata: %{}
        }
      ]

      assert {:ok, result} = Rules.evaluate_match(entity_a, entity_b, rules)
      assert result.matched
      assert result.score > 0.0
    end

    test "no match when no shared references" do
      entity_a = %{references: ["ref1"], metadata: %{}}
      entity_b = %{references: ["ref2"], metadata: %{}}

      rules = [
        %{
          id: "test_xref",
          name: "Test XRef",
          entity_type: :any,
          match_strategy: :cross_reference,
          merge_strategy: :manual_review,
          priority: 30,
          threshold: 0.75,
          fields: [:references],
          enabled: true,
          metadata: %{}
        }
      ]

      assert {:error, :no_match} = Rules.evaluate_match(entity_a, entity_b, rules)
    end
  end

  describe "evaluate_single_rule/3" do
    test "returns match result with all required fields" do
      entity_a = %{identifiers: %{ico: "12345"}}
      entity_b = %{identifiers: %{ico: "12345"}}

      rule = %{
        id: "test",
        name: "Test",
        entity_type: :company,
        match_strategy: :exact,
        merge_strategy: :prefer_higher_confidence,
        priority: 1,
        threshold: 1.0,
        fields: [:ico],
        enabled: true,
        metadata: %{}
      }

      result = Rules.evaluate_single_rule(entity_a, entity_b, rule)
      assert Map.has_key?(result, :matched)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :rule_id)
      assert Map.has_key?(result, :matched_fields)
      assert Map.has_key?(result, :confidence)
    end
  end

  describe "merge_strategy_for/1" do
    test "returns strategy for valid rule ID" do
      assert {:ok, :prefer_higher_confidence} = Rules.merge_strategy_for("rule_ico_exact")
    end

    test "returns error for unknown rule ID" do
      assert {:error, :rule_not_found} = Rules.merge_strategy_for("nonexistent_rule")
    end
  end

  describe "rule_count/0" do
    test "returns positive integer" do
      count = Rules.rule_count()
      assert is_integer(count)
      assert count > 0
    end
  end

  describe "string_similarity/2" do
    test "identical strings return 1.0" do
      assert Rules.string_similarity("hello", "hello") == 1.0
    end

    test "completely different strings return low score" do
      score = Rules.string_similarity("abc", "xyz")
      assert score < 0.5
    end

    test "similar strings return high score" do
      score = Rules.string_similarity("navigara", "navigara ai")
      assert score > 0.7
    end
  end
end
