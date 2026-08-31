defmodule Prismatic.Milestones.RenderTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.{Marker, Render, Spec, Validator}

  @fixture Path.expand("../../fixtures/milestones/ares_rate_limiting.milestone.yaml", __DIR__)

  defp fixture_spec do
    {:ok, map} = YamlElixir.read_from_file(@fixture)
    {:ok, spec} = Spec.new(map)
    spec
  end

  defp headings(markdown, level) do
    prefix = String.duplicate("#", level) <> " "

    markdown
    |> String.split("\n")
    |> Enum.filter(&String.starts_with?(&1, prefix))
    |> Enum.map(&String.trim_leading(&1, prefix))
  end

  describe "milestone_description/2" do
    test "follows the live GitLab milestone template and carries the marker" do
      spec = fixture_spec()
      validation = Validator.validate(spec)
      opts = [validation: validation, iids: %{"adr" => 101}]

      body = Render.milestone_description(spec, opts)
      status = Render.milestone_status(spec, opts)
      full = Render.milestone_full_description(spec, opts)

      assert headings(body, 1) == [
               "Objective",
               "Scope",
               "Exit Criteria",
               "Evidence Sources",
               "Non-Goals",
               "Risks",
               "Validation",
               "Decisions",
               "Assumptions"
             ]

      assert headings(status, 1) == ["Current Status", "Issues"]
      assert headings(full, 1) == headings(body, 1) ++ headings(status, 1)

      assert Marker.decode(body) == {:ok, %{spec: "ares-rate-limiting", issue: nil, rev: 1}}
      assert {:ok, %{managed: ^status}} = Marker.split_status(full)

      assert body =~
               "- [ ] **must** A 500-entity bulk run completes with zero HTTP 429 responses — _verify_: `mix test"

      assert body =~ "| R-001 | medium |"
      assert body =~ "**D-002** (proposed)"
      assert status =~ "Autonomous execution: **BLOCKED**"

      assert status =~
               "| `adr` | #101 docs(osint): record the ARES rate-limit policy decision | — | ready |"

      assert status =~
               "| `token-bucket` | (not yet in GitLab) feat(osint): add a per-host token bucket rate limiter | #101 | blocked |"

      assert body =~ "`mix check.doctrines --pillar zero --changed`"
      assert Render.milestone_title(spec) == "ARES adapter rate limiting"
    end

    test "renders without a validation" do
      status = Render.milestone_status(fixture_spec())
      assert status =~ "Planned — 6 issue(s); not yet validated."
    end
  end

  describe "issue_description/3" do
    test "is proportional: mandatory sections always, optional ones only when present" do
      spec = fixture_spec()
      validation = Validator.validate(spec)

      rich =
        Render.issue_description(spec, Spec.issue(spec, "token-bucket"),
          validation: validation,
          iids: %{"adr" => 101}
        )

      lean = Render.issue_description(spec, Spec.issue(spec, "docs"), validation: validation)

      assert headings(rich, 2) == [
               "Summary",
               "Context",
               "Current State",
               "Desired State",
               "Scope",
               "Dependencies",
               "Acceptance Criteria",
               "Required Validation",
               "Regression Requirements",
               "Evidence Required",
               "Risks",
               "Doctrine Applicability",
               "Execution",
               "Completion Report"
             ]

      assert headings(lean, 2) == [
               "Summary",
               "Scope",
               "Dependencies",
               "Acceptance Criteria",
               "Required Validation",
               "Doctrine Applicability",
               "Execution",
               "Completion Report"
             ]

      assert rich =~
               "- requires `adr` #101 — docs(osint): record the ARES rate-limit policy decision"

      assert rich =~ "- depends on decision **D-001** (accepted)"
      assert rich =~ "- [ ] **must** Sustained throughput stays at or below 2 requests per second"
      assert rich =~ "| fllm | not applicable | No UI change |"
      assert rich =~ "- Autonomy: L1 (milestone policy L1)"
      assert rich =~ "- Estimate: 180 min"

      assert Marker.decode(rich) ==
               {:ok, %{spec: "ares-rate-limiting", issue: "token-bucket", rev: 1}}

      assert Render.issue_title(Spec.issue(spec, "docs")) ==
               "docs(osint): document ARES pacing for operators"
    end

    test "unclassified pillars and missing dependencies are stated, not hidden" do
      {:ok, spec} =
        Spec.new(%{
          key: "k",
          title: "t",
          doctrine: %{universal: []},
          issues: [%{key: "a", title: "A", kind: "implementation"}]
        })

      body = Render.issue_description(spec, Spec.issue(spec, "a"))
      assert body =~ "**Unclassified wired pillars**:"
      assert body =~ "None — this issue is a root of the milestone DAG."
      assert body =~ "_No validation declared — the validator flags this._"
    end
  end
end
