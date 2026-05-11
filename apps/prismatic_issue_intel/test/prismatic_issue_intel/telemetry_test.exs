defmodule PrismaticIssueIntel.TelemetryTest do
  use ExUnit.Case, async: false

  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Issue.{BlastRadius, Pattern}
  alias PrismaticIssueIntel.Telemetry

  setup do
    handler_id = "test-handler-#{System.unique_integer([:positive])}"
    test_pid = self()

    :telemetry.attach_many(
      handler_id,
      Telemetry.all_events(),
      fn event, measurements, metadata, _config ->
        send(test_pid, {:telemetry, event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)
    :ok
  end

  describe "event_* canonical names" do
    test "all_events/0 returns the four canonical event names" do
      events = Telemetry.all_events()
      assert length(events) == 4

      assert Telemetry.event_created() == [:prismatic_issue_intel, :issue, :created]
      assert Telemetry.event_scored() == [:prismatic_issue_intel, :issue, :scored]
      assert Telemetry.event_validated() == [:prismatic_issue_intel, :issue, :validated]
      assert Telemetry.event_rendered() == [:prismatic_issue_intel, :issue, :rendered]
    end
  end

  describe "emit_created/2" do
    test "emits :created with count + quality_score measurements" do
      issue = build_basic_issue(quality_score: %{total: 82, dimensions: %{specificity: 8}})

      Telemetry.emit_created(issue)

      assert_receive {:telemetry, [:prismatic_issue_intel, :issue, :created], measurements,
                      metadata}

      assert measurements == %{count: 1, quality_score: 82}
      assert metadata.severity == :p1
      assert metadata.issue_type == :bug
    end

    test "emits :created with nil quality_score when not yet scored" do
      issue = build_basic_issue(quality_score: nil)

      Telemetry.emit_created(issue)

      assert_receive {:telemetry, [:prismatic_issue_intel, :issue, :created],
                      %{quality_score: nil}, _metadata}
    end

    test "metadata captures pattern primary atom" do
      pattern = %Pattern{
        primary: :unsafe_fallback,
        secondary: [],
        category: :determinism_violation
      }

      issue = build_basic_issue(patterns: [pattern])

      Telemetry.emit_created(issue)

      assert_receive {:telemetry, _event, _meas, metadata}
      assert metadata.pattern == :unsafe_fallback
    end

    test "metadata captures blast_radius severity" do
      br = %BlastRadius{
        potentially_affected_systems: ["x"],
        worst_case_scenario: String.duplicate("a", 50),
        transitive_module_count: 3,
        external_consumer_impact: :high,
        data_at_risk: ["pii"]
      }

      issue = build_basic_issue(blast_radius: br)

      Telemetry.emit_created(issue)

      assert_receive {:telemetry, _event, _meas, %{blast_radius_severity: :high}}
    end

    test "merges :extra_metadata option" do
      issue = build_basic_issue()

      Telemetry.emit_created(issue, extra_metadata: %{trace_id: "abc-123"})

      assert_receive {:telemetry, _event, _meas, metadata}
      assert metadata.trace_id == "abc-123"
    end
  end

  describe "emit_scored/2" do
    test "emits :scored with score + dim_scores + verdict tier" do
      issue = build_basic_issue()
      score_result = %{total: 92, dimensions: %{specificity: 9}, verdict: :gold}

      Telemetry.emit_scored(issue, score_result)

      assert_receive {:telemetry, [:prismatic_issue_intel, :issue, :scored], measurements,
                      metadata}

      assert measurements.score == 92
      assert measurements.dim_scores == %{specificity: 9}
      assert metadata.score_tier == :gold
    end
  end

  describe "emit_validated/3" do
    test "emits :validated with passed=true when no error violations" do
      issue = build_basic_issue()
      violations = [%{path: :patterns, severity: :warning, reason: "x", pillar: nil}]

      Telemetry.emit_validated(issue, violations)

      assert_receive {:telemetry, [:prismatic_issue_intel, :issue, :validated], %{passed: true},
                      metadata}

      assert metadata.violations == violations
      assert metadata.strict? == false
    end

    test "emits :validated with passed=false when error violations exist" do
      issue = build_basic_issue()
      violations = [%{path: :title, severity: :error, reason: "x", pillar: nil}]

      Telemetry.emit_validated(issue, violations, strict?: true)

      assert_receive {:telemetry, _event, %{passed: false}, %{strict?: true}}
    end
  end

  describe "emit_rendered/4" do
    test "emits :rendered with duration_us + output_size" do
      issue = build_basic_issue()

      Telemetry.emit_rendered(issue, 1500, "# Hello world\n")

      assert_receive {:telemetry, [:prismatic_issue_intel, :issue, :rendered], measurements,
                      metadata}

      assert measurements.render_duration_us == 1500
      assert measurements.output_size == byte_size("# Hello world\n")
      assert metadata.renderer == :default
    end

    test "accepts :renderer option override" do
      issue = build_basic_issue()
      Telemetry.emit_rendered(issue, 100, "x", renderer: :gitlab_v2)

      assert_receive {:telemetry, _event, _meas, %{renderer: :gitlab_v2}}
    end
  end

  # ── Helpers ──────────────────────────────────────────────────────

  defp build_basic_issue(overrides \\ []) do
    base = %Issue{
      schema_version: "1.0.0",
      id: "test-#{System.unique_integer([:positive])}",
      title: "Test issue with sufficient length",
      severity: :p1,
      issue_type: :bug,
      status: :draft,
      description: %{
        what: "what description",
        why: "why description",
        current_behavior: "current behavior"
      },
      affected_modules: [],
      patterns: [],
      linked_artifacts: []
    }

    Enum.reduce(overrides, base, fn {k, v}, acc -> Map.put(acc, k, v) end)
  end
end
