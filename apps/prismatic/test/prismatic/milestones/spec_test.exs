defmodule Prismatic.Milestones.SpecTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Decision
  alias Prismatic.Milestones.{IssueSpec, Spec}

  doctest Spec

  @fixture Path.expand("../../fixtures/milestones/ares_rate_limiting.milestone.yaml", __DIR__)

  defp fixture_map do
    {:ok, map} = YamlElixir.read_from_file(@fixture)
    map
  end

  describe "new/1 with the fixture" do
    test "builds every section with no structural problems" do
      {:ok, spec} = Spec.new(fixture_map())

      assert spec.key == "ares-rate-limiting"
      assert spec.due_date == ~D[2026-10-15]
      assert spec.intent.problem =~ "ARES registry adapter"
      assert length(spec.scope.included) == 3

      assert [
               %Decision{id: "D-001", status: :accepted},
               %Decision{id: "D-002", status: :proposed}
             ] = spec.decisions

      assert [%{id: "R-001", severity: :medium}] = spec.risks
      assert length(spec.acceptance) == 2
      assert [%{kind: :test_run}, %{kind: :benchmark}] = spec.evidence

      assert spec.doctrine.universal == [
               :zero,
               :seal,
               :perf,
               :hygiene,
               :nmnd,
               :tach,
               :deps,
               :rdme
             ]

      assert spec.doctrine.not_applicable[:fllm] == "No UI change"

      assert spec.execution == %{
               autonomy: 1,
               max_parallelism: 2,
               escalate_on: ["new production dependency", "cross-node state"]
             }

      assert Enum.map(spec.issues, & &1.key) == [
               "adr",
               "token-bucket",
               "adapter-integration",
               "telemetry",
               "docs",
               "e2e"
             ]

      assert spec.metadata.revision == 1
      assert spec.problems == []
      assert spec.unknown_pillars == []
    end

    test "issue/2, decision/2 and unresolved_decisions/1 look things up by id" do
      {:ok, spec} = Spec.new(fixture_map())
      assert %IssueSpec{kind: :validation} = Spec.issue(spec, "e2e")

      assert %Decision{question: "Where does the limiter state live?"} =
               Spec.decision(spec, "D-001")

      assert [%Decision{id: "D-002"}] = Spec.unresolved_decisions(spec)
      assert Spec.revision(spec) == 1
    end
  end

  describe "new/1 shape handling" do
    test "records problems for bad enums, dates, versions and bounds" do
      {:ok, spec} =
        Spec.new(%{
          "schema_version" => 9,
          "due_date" => "someday",
          "decisions" => [
            %{"question" => "q"},
            %{"question" => "q", "decision" => "d", "status" => "vague"}
          ],
          "risks" => [%{"description" => "r", "severity" => "cosmic"}],
          "evidence" => [%{"kind" => "vibes"}],
          "execution" => %{"autonomy" => 5, "max_parallelism" => "lots"},
          "issues" => "not-a-list"
        })

      assert spec.schema_version == 9
      assert spec.due_date == nil
      assert spec.decisions == []
      assert spec.risks == []
      assert spec.evidence == []
      assert spec.execution.autonomy == 1
      assert spec.issues == []

      assert Enum.sort(spec.problems) ==
               Enum.sort([
                 "schema_version: unsupported version 9 (supported: 1)",
                 "due_date: not an ISO-8601 date \"someday\"",
                 "decisions[0]: question and decision are required",
                 "decisions[1].status: unknown value \"vague\"",
                 "risks[0].severity: unknown value \"cosmic\"",
                 "evidence[0].kind: unknown value \"vibes\"",
                 "execution.autonomy: must be within 0..3, got 5",
                 "execution.max_parallelism: not an integer \"lots\"",
                 "issues: expected a list, got \"not-a-list\""
               ])
    end

    test "string risks and evidence become structured entries with generated ids" do
      {:ok, spec} =
        Spec.new(%{
          risks: ["flaky clock"],
          evidence: ["bench output"],
          decisions: [%{question: "q", decision: "d"}]
        })

      assert [%{id: "R-1", description: "flaky clock", severity: :medium}] = spec.risks
      assert [%{kind: :document, description: "bench output"}] = spec.evidence
      # no status stated -> still proposed (fails closed, blocks autonomy)
      assert [%Decision{id: "D-1", status: :proposed}] = spec.decisions
    end

    test "unknown pillar names are kept separately" do
      {:ok, spec} = Spec.new(%{doctrine: %{applicable: ["zero", "fable"]}})
      assert spec.doctrine.applicable == [:zero]
      assert spec.unknown_pillars == ["fable"]
    end
  end

  describe "to_map/1" do
    test "produces a JSON-encodable map" do
      {:ok, spec} = Spec.new(fixture_map())
      map = Spec.to_map(spec)
      assert map.due_date == "2026-10-15"
      assert {:ok, _json} = Jason.encode(map)
      assert length(map.issues) == 6
      assert hd(map.decisions).id == "D-001"
    end
  end
end
