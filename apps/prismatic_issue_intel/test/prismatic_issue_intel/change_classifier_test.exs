defmodule PrismaticIssueIntel.ChangeClassifierTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.ChangeClassifier
  alias PrismaticIssueIntel.Issue

  defp issue(attrs) do
    base = %Issue{
      title: "Default title",
      severity: :p2,
      issue_type: :bug,
      description: %{what: "a", why: "b", current_behavior: "c"}
    }

    Map.merge(base, Map.new(attrs))
  end

  describe "classify/1" do
    test "issue_type :feature → :feat" do
      result = ChangeClassifier.classify(issue(issue_type: :feature))
      assert result.class == :feat
    end

    test "issue_type :bug → :fix (default)" do
      result = ChangeClassifier.classify(issue(issue_type: :bug, title: "Random bug"))
      assert result.class == :fix
    end

    test "issue_type :bug + security keyword → :security" do
      result =
        ChangeClassifier.classify(issue(issue_type: :bug, title: "OWASP CSRF in auth middleware"))

      assert result.class == :security
    end

    test "issue_type :bug + perf keyword → :perf" do
      result =
        ChangeClassifier.classify(issue(issue_type: :bug, title: "API latency regression"))

      assert result.class == :perf
    end

    test "issue_type :doctrine_drift → :refactor" do
      result = ChangeClassifier.classify(issue(issue_type: :doctrine_drift))
      assert result.class == :refactor
    end

    test "issue_type :infrastructure → :build" do
      result = ChangeClassifier.classify(issue(issue_type: :infrastructure))
      assert result.class == :build
    end
  end

  describe "autonomous_execution defaults" do
    test "security class forbids autonomous implementation" do
      result =
        ChangeClassifier.classify(issue(issue_type: :bug, title: "OWASP injection vulnerability"))

      refute result.autonomous_execution.safe_for_autonomous_implementation
      assert result.autonomous_execution.requires_human_review
      assert result.autonomous_execution.requires_production_validation
    end

    test "fix class on P3 with small diff is autonomy-safe" do
      result = ChangeClassifier.classify(issue(issue_type: :bug, severity: :p3))
      assert result.autonomous_execution.safe_for_autonomous_implementation
    end

    test "P0 fix is NOT autonomy-safe" do
      result = ChangeClassifier.classify(issue(issue_type: :bug, severity: :p0))
      refute result.autonomous_execution.safe_for_autonomous_implementation
    end

    test "migration keyword in title triggers migration_supervision" do
      result =
        ChangeClassifier.classify(
          issue(issue_type: :bug, title: "Ecto schema migration breaks user_accounts table")
        )

      assert result.autonomous_execution.requires_migration_supervision
    end
  end

  describe "validation_commands defaults" do
    test "fix class includes regression test command" do
      result = ChangeClassifier.classify(issue(issue_type: :bug))
      assert Enum.any?(result.validation_commands, &String.contains?(&1, "regression"))
    end

    test "security class includes sobelow" do
      result =
        ChangeClassifier.classify(issue(issue_type: :bug, title: "OWASP-style injection bug"))

      assert Enum.any?(result.validation_commands, &String.contains?(&1, "sobelow"))
    end

    test "perf class includes profile command" do
      result =
        ChangeClassifier.classify(issue(issue_type: :bug, title: "throughput regression"))

      assert Enum.any?(result.validation_commands, &String.contains?(&1, "profile"))
    end

    test "validation_commands include targeted app test when affected_modules present" do
      modules = [
        %{module: "PrismaticApi.X", file: "apps/prismatic_api/lib/x.ex", confidence: :high}
      ]

      result =
        ChangeClassifier.classify(issue(issue_type: :bug, affected_modules: modules))

      assert Enum.any?(
               result.validation_commands,
               &String.contains?(&1, "apps/prismatic_api/test")
             )
    end
  end

  describe "classes/0" do
    test "returns 12 supported classes" do
      assert length(ChangeClassifier.classes()) == 12
    end
  end
end
