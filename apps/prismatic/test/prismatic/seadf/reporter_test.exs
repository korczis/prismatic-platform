defmodule Prismatic.SEADF.ReporterTest do
  @moduledoc """
  Tests for Prismatic.SEADF.Reporter - comprehensive reporting system.

  Tests the public report generation functions with realistic data inputs.
  Reporter is a pure module (no GenServer), so functions can be tested directly.
  """

  use ExUnit.Case, async: true

  alias Prismatic.SEADF.Reporter

  describe "generate_scan_report/1" do
    test "generates report from valid scan data" do
      scan_data = %{
        credo_violations: [%{file: "lib/foo.ex", line: 10, message: "too complex"}],
        dialyzer_warnings: [],
        compilation_warnings: [%{file: "lib/bar.ex", message: "unused variable"}],
        unsafe_map_access: [],
        memory_safety: [],
        timing_patterns: [],
        guard_functions: [],
        typespec_coverage: [],
        impl_coverage: [],
        performance_issues: [%{type: :n_plus_1, location: "lib/baz.ex:45"}],
        documentation_gaps: [%{module: "Prismatic.Foo", missing: :moduledoc}],
        test_coverage: %{line: 85.2, branch: 72.1},
        timestamp: DateTime.utc_now()
      }

      assert {:ok, report} = Reporter.generate_scan_report(scan_data)

      assert is_map(report.summary)

      assert is_integer(report.summary.total_opportunities) or
               is_number(report.summary.total_opportunities)

      assert is_map(report.quality_violations)
      assert report.quality_violations.credo == scan_data.credo_violations
      assert report.quality_violations.dialyzer == []
      assert report.quality_violations.compilation == scan_data.compilation_warnings
      assert is_list(report.performance_issues)
      assert is_list(report.documentation_gaps)
      assert is_map(report.test_coverage)
      assert is_list(report.recommendations)
      assert %DateTime{} = report.generated_at
    end

    test "generates report from empty scan data" do
      assert {:ok, report} = Reporter.generate_scan_report(%{})

      assert is_map(report.summary)
      assert report.quality_violations.credo == []
      assert report.quality_violations.dialyzer == []
      assert report.performance_issues == []
      assert report.documentation_gaps == []
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_scan_data} = Reporter.generate_scan_report("not a map")
      assert {:error, :invalid_scan_data} = Reporter.generate_scan_report(nil)
      assert {:error, :invalid_scan_data} = Reporter.generate_scan_report([])
    end
  end

  describe "generate_execution_report/2" do
    test "generates report for successful execution" do
      execution_result = %{
        fixes_applied: [
          %{type: :credo, file: "lib/foo.ex", fix: "reduced complexity"},
          %{type: :compilation, file: "lib/bar.ex", fix: "removed unused var"}
        ],
        failures: [],
        duration_ms: 1500,
        credo_fixes: [%{file: "lib/foo.ex"}],
        dialyzer_fixes: [],
        compilation_fixes: [%{file: "lib/bar.ex"}],
        pattern_fixes: [],
        compilation_valid: true,
        tests_passing: true,
        quality_gates_passed: true,
        no_regressions: true,
        quality_before: 95.0,
        quality_after: 98.0
      }

      assert {:ok, report} = Reporter.generate_execution_report(execution_result, :success)

      assert report.execution_summary.status == :success
      assert is_number(report.execution_summary.success_rate)
      assert report.execution_summary.execution_time_ms == 1500
      assert is_map(report.quality_impact)
      assert is_map(report.detailed_results)
      assert report.validation_results.compilation_check == true
      assert report.validation_results.test_results == true
      assert %DateTime{} = report.generated_at
    end

    test "generates report for failed execution" do
      execution_result = %{
        fixes_applied: [],
        failures: [%{type: :compilation, error: "syntax error"}],
        duration_ms: 500,
        compilation_valid: false,
        tests_passing: false,
        quality_gates_passed: false,
        no_regressions: false
      }

      assert {:ok, report} = Reporter.generate_execution_report(execution_result, :failed)

      assert report.execution_summary.status == :failed
      assert report.validation_results.compilation_check == false
    end

    test "generates report for partial execution" do
      execution_result = %{
        fixes_applied: [%{type: :credo}],
        failures: [%{type: :dialyzer}],
        duration_ms: 2000
      }

      assert {:ok, report} = Reporter.generate_execution_report(execution_result, :partial)

      assert report.execution_summary.status == :partial
    end
  end

  describe "generate_quality_achievement_report/1" do
    test "generates report with quality improvement" do
      assessment = %{
        current_score: 98.5,
        previous_score: 92.0,
        timestamp: DateTime.utc_now(),
        domains: %{
          credo: %{violations: 2, fixed: 5},
          dialyzer: %{violations: 0, fixed: 3}
        }
      }

      assert {:ok, report} = Reporter.generate_quality_achievement_report(assessment)

      assert report.achievement_summary.current_score == 98.5
      assert report.achievement_summary.previous_score == 92.0
      assert report.achievement_summary.improvement == 6.5
      assert report.celebration_worthy == true
      assert is_map(report.domain_analysis) or is_list(report.domain_analysis)
      assert is_map(report.violations_progress)
      assert is_map(report.milestones)
      assert %DateTime{} = report.generated_at
    end

    test "generates report with no improvement" do
      assessment = %{
        current_score: 80.0,
        previous_score: 80.0
      }

      assert {:ok, report} = Reporter.generate_quality_achievement_report(assessment)

      assert report.achievement_summary.improvement == 0.0
      assert report.celebration_worthy == false
    end

    test "marks celebration for high scores" do
      assessment = %{current_score: 96.0, previous_score: 95.5}

      assert {:ok, report} = Reporter.generate_quality_achievement_report(assessment)

      assert report.celebration_worthy == true
    end
  end

  describe "generate_pattern_report/1" do
    test "generates report with discovered patterns" do
      pattern_data = %{
        patterns: [
          %{name: "retry_pattern", domain: :osint, effectiveness: 0.85},
          %{name: "cache_invalidation", domain: :storage, effectiveness: 0.92}
        ],
        innovations: [
          %{name: "cross_domain_cache", domains: [:osint, :storage], impact: :high}
        ],
        domain_connections: [
          %{from: :osint, to: :storage, strength: 0.78}
        ],
        timestamp: DateTime.utc_now()
      }

      assert {:ok, report} = Reporter.generate_pattern_report(pattern_data)

      assert report.discovery_summary.patterns_discovered == 2
      assert report.discovery_summary.innovations_applied == 1
      assert is_list(report.pattern_analysis) or is_map(report.pattern_analysis)
      assert is_list(report.innovation_impact) or is_map(report.innovation_impact)
      assert is_list(report.cross_domain_connections)
      assert %DateTime{} = report.generated_at
    end

    test "generates report with empty patterns" do
      assert {:ok, report} = Reporter.generate_pattern_report(%{})

      assert report.discovery_summary.patterns_discovered == 0
      assert report.discovery_summary.innovations_applied == 0
    end
  end

  describe "generate_sync_report/1" do
    test "generates report with sync results" do
      sync_results = %{
        documents_updated: [
          %{path: "CLAUDE.md", changes: 3},
          %{path: "AGENTS.md", changes: 1}
        ],
        sync_targets: [
          %{target: "CLAUDE.md", status: :success},
          %{target: "AGENTS.md", status: :success},
          %{target: "KNOWLEDGE_INDEX.md", status: :skipped}
        ],
        errors: [],
        timestamp: DateTime.utc_now()
      }

      assert {:ok, report} = Reporter.generate_sync_report(sync_results)

      assert report.sync_summary.documents_updated == 2
      assert report.sync_summary.targets_processed == 3
      assert report.sync_summary.errors_encountered == 0
      assert is_list(report.document_changes)
      assert is_list(report.target_status)
      assert %DateTime{} = report.generated_at
    end

    test "generates report with sync errors" do
      sync_results = %{
        documents_updated: [],
        sync_targets: [%{target: "CLAUDE.md", status: :failed}],
        errors: [%{target: "CLAUDE.md", error: "file locked"}]
      }

      assert {:ok, report} = Reporter.generate_sync_report(sync_results)

      assert report.sync_summary.errors_encountered == 1
    end
  end
end
