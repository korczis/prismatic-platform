defmodule PrismaticIssueIntel.Issue.PatternTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue.Pattern

  describe "canonical_primary_patterns/0" do
    test "returns 16 canonical primary patterns" do
      assert length(Pattern.canonical_primary_patterns()) == 16
    end

    test "includes :unsafe_fallback" do
      assert :unsafe_fallback in Pattern.canonical_primary_patterns()
    end
  end

  describe "forbidden_patterns/0" do
    test "returns 8 forbidden patterns (NMND-violating)" do
      assert length(Pattern.forbidden_patterns()) == 8
    end

    test "includes :general_bug as forbidden" do
      assert :general_bug in Pattern.forbidden_patterns()
    end
  end

  describe "canonical_categories/0" do
    test "returns 8 canonical categories" do
      assert length(Pattern.canonical_categories()) == 8
    end

    test "includes :determinism_violation" do
      assert :determinism_violation in Pattern.canonical_categories()
    end
  end

  describe "validate/1" do
    test "accepts valid pattern with primary in canonical taxonomy" do
      p = %Pattern{
        primary: :unsafe_fallback,
        secondary: [:silent_failure, :doctrine_drift],
        category: :determinism_violation,
        similarity_to_prior: []
      }

      assert :ok = Pattern.validate(p)
    end

    test "rejects forbidden primary pattern (:general_bug)" do
      p = %Pattern{
        primary: :general_bug,
        secondary: [],
        category: :determinism_violation,
        similarity_to_prior: []
      }

      assert {:error, reasons} = Pattern.validate(p)
      assert Enum.any?(reasons, &(&1 =~ "forbidden"))
    end

    test "rejects forbidden secondary pattern (:tech_debt)" do
      p = %Pattern{
        primary: :unsafe_fallback,
        secondary: [:tech_debt],
        category: :determinism_violation,
        similarity_to_prior: []
      }

      assert {:error, reasons} = Pattern.validate(p)
      assert Enum.any?(reasons, &(&1 =~ "forbidden secondary"))
    end

    test "rejects unknown category" do
      p = %Pattern{
        primary: :unsafe_fallback,
        secondary: [],
        category: :random_made_up_category,
        similarity_to_prior: []
      }

      assert {:error, reasons} = Pattern.validate(p)
      assert Enum.any?(reasons, &(&1 =~ "category"))
    end
  end
end
