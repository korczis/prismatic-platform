defmodule Prismatic.Milestones.IssueSpecTest do
  use ExUnit.Case, async: true

  alias AIAD.ExecutionPlan.AcceptanceCriteria
  alias Prismatic.Milestones.IssueSpec

  doctest IssueSpec

  describe "new/2" do
    test "normalises labels, kind, priority and lists from string keys" do
      issue =
        IssueSpec.new(
          %{
            "key" => "tb",
            "title" => "feat(osint): token bucket",
            "kind" => "implementation",
            "type" => "feat",
            "scope_label" => "osint",
            "priority" => "p1",
            "requires" => ["adr"],
            "acceptance" => [
              %{"priority" => "should", "description" => "d", "verification" => "mix test"}
            ],
            "execution" => %{"capabilities" => ["implement"], "autonomy" => 2},
            "estimate_minutes" => "90"
          },
          "issues[0]"
        )

      assert issue.priority == "P1"
      assert issue.requires == ["adr"]
      assert issue.estimate_minutes == 90
      assert issue.execution == %{capabilities: ["implement"], autonomy: 2}

      assert [%AcceptanceCriteria{priority: :should, verification_method: "mix test"}] =
               issue.acceptance

      assert issue.problems == []
      assert IssueSpec.gitlab_labels(issue) == ["type/feat", "scope/osint", "priority/P1"]
    end

    test "records every structural problem with its path instead of failing" do
      issue =
        IssueSpec.new(
          %{
            key: "bad",
            kind: "party",
            type: "wish",
            priority: "P9",
            estimate_minutes: -3,
            execution: %{autonomy: 7},
            acceptance: [%{priority: "maybe", description: "x"}, 42]
          },
          "issues[3]"
        )

      assert issue.kind == :implementation
      assert issue.type == "feat"
      assert issue.priority == "P2"
      assert issue.estimate_minutes == nil
      assert issue.execution.autonomy == nil
      assert issue.acceptance == []

      assert Enum.sort(issue.problems) ==
               Enum.sort([
                 "issues[3].kind: unknown value \"party\"",
                 "issues[3].type: unknown value \"wish\"",
                 "issues[3].priority: unknown value \"P9\"",
                 "issues[3].estimate_minutes: must be positive, got -3",
                 "issues[3].execution.autonomy: must be 0..3, got 7",
                 "issues[3].acceptance[0].priority: unknown value \"maybe\"",
                 "issues[3].acceptance[1]: expected a string or a map, got 42"
               ])
    end

    test "a bare-string acceptance criterion has no verification method" do
      issue = IssueSpec.new(%{key: "s", acceptance: ["it works"]}, "i")

      assert [
               %AcceptanceCriteria{
                 priority: :must,
                 description: "it works",
                 verification_method: nil
               }
             ] = issue.acceptance
    end

    test "doctrine overrides keep unknown pillar names as strings" do
      issue = IssueSpec.new(%{key: "d", doctrine: %{applicable: ["zero", "nonsense"]}}, "i")
      assert issue.doctrine.applicable == [:zero]
      assert issue.unknown_pillars == ["nonsense"]
    end
  end

  describe "to_map/1" do
    test "round-trips the fields a renderer needs" do
      issue = IssueSpec.new(%{key: "k", title: "t", scope_label: "core", labels: ["extra"]}, "i")
      map = IssueSpec.to_map(issue)
      assert map.key == "k"
      assert map.labels == ["type/feat", "scope/core", "priority/P2", "extra"]
      assert map.acceptance == []
    end
  end

  test "kinds/0, types/0 and priorities/0 expose the bounded vocabularies" do
    assert :validation in IssueSpec.kinds()
    assert "security" in IssueSpec.types()
    assert IssueSpec.priorities() == ["P0", "P1", "P2", "P3"]
  end
end
