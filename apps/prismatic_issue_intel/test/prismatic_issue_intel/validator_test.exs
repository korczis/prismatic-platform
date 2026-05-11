defmodule PrismaticIssueIntel.ValidatorTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Fixtures.GoldIssue
  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Issue.Confidence
  alias PrismaticIssueIntel.Validator

  describe "validate/2" do
    test "gold-standard issue passes validation" do
      issue = GoldIssue.build()
      assert {:ok, %Issue{}} = Validator.validate(issue)
    end

    test "rejects issue with title under 10 chars" do
      issue = %{GoldIssue.build() | title: "short"}
      assert {:error, violations} = Validator.validate(issue)
      assert Enum.any?(violations, fn v -> v.path == :title and v.severity == :error end)
    end

    test "rejects bug issue without regression_guarantee (TACH NON-BYPASSABLE)" do
      issue = %{GoldIssue.build() | test_plan: nil}
      assert {:error, violations} = Validator.validate(issue)

      tach_violations =
        Enum.filter(violations, fn v ->
          v.path == :test_plan and v.pillar == :tach
        end)

      assert tach_violations != []
    end

    test "rejects vague Confidence.unknowns (NMND)" do
      bad_confidence = %Confidence{
        root_cause: :high,
        architectural_understanding: :high,
        runtime_behavior: :medium,
        regression_risk: :medium,
        unknowns: ["TBD"]
      }

      issue = %{GoldIssue.build() | confidence: bad_confidence}

      assert {:error, violations} = Validator.validate(issue)

      assert Enum.any?(violations, fn v ->
               v.path == :confidence and v.pillar == :nmnd
             end)
    end

    test "P0 issue without linked_artifacts is rejected" do
      issue = %{GoldIssue.build() | severity: :p0, linked_artifacts: []}
      assert {:error, violations} = Validator.validate(issue)
      assert Enum.any?(violations, fn v -> v.path == :linked_artifacts end)
    end

    test "P3 issue without linked_artifacts is allowed" do
      issue = %{
        GoldIssue.build()
        | severity: :p3,
          linked_artifacts: [],
          recovery_playbook: nil,
          test_plan: nil,
          issue_type: :feature
      }

      assert {:ok, _} = Validator.validate(issue)
    end

    test "strict mode promotes warnings to errors" do
      issue = %{GoldIssue.build() | autonomous_execution: nil}

      assert {:ok, _} = Validator.validate(issue, strict?: false)
      assert {:error, violations} = Validator.validate(issue, strict?: true)
      assert Enum.any?(violations, fn v -> v.path == :autonomous_execution end)
    end
  end

  describe "violations/2" do
    test "returns violation list directly (incl. empty)" do
      issue = GoldIssue.build()
      assert [] = Validator.violations(issue)
    end

    test "returns violations even when caller wants the report" do
      issue = %{GoldIssue.build() | title: "x"}
      violations = Validator.violations(issue)
      assert violations != []
    end
  end
end
