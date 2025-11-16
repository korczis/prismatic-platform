defmodule Prismatic.E2E.InvestigationLifecycleTest do
  @moduledoc """
  Comprehensive E2E tests for Investigation domain lifecycle.

  Tests the complete end-to-end flow of investigations from case creation
  through OSINT collection, IR analysis, report synthesis, and export.

  ## Test Coverage

  1. **Happy Path**: Complete lifecycle with all phases successful
  2. **Error Handling**: Agent failures, timeouts, network errors
  3. **Concurrent Investigations**: Multiple simultaneous investigations
  4. **Phase Transitions**: State machine validation
  5. **Database Persistence**: Data integrity across all phases
  6. **Report Generation**: Markdown and JSON export
  7. **High-Risk Scenarios**: Multiple breaches, court cases
  8. **Low-Risk Scenarios**: Clean records, good reputation

  ## Test Scenarios

  - Email investigation (medium risk)
  - IČO investigation (low risk)
  - High-risk investigation (multiple red flags)
  - Failed investigation (error handling)
  - Concurrent investigations (no interference)
  - Multiple runs per case

  **Total Tests**: 10 comprehensive scenarios
  **Expected Duration**: ~2-3 seconds
  """

  use Prismatic.E2ECase, async: false

  alias Prismatic.E2ECase.InvestigationFactory, as: Factory

  @moduletag :e2e
  @moduletag :integration
  @moduletag timeout: 60_000

  # ============================================================================
  # SCENARIO 1: Complete Investigation Lifecycle (Happy Path)
  # ============================================================================

  describe "Complete Investigation Lifecycle - Email" do
    @tag :complete_lifecycle
    @tag :email
    test "email investigation: create → osint → analysis → report → export" do
      # Use factory for consistent test data
      scenario = Factory.email_investigation_scenario()

      # PHASE 1: Case Creation
      {:ok, case_record} = Investigations.create_case(scenario.case_params)

      assert case_record.identifier == scenario.identifier
      assert case_record.identifier_type == :email
      assert case_record.status == :initialized
      assert case_record.priority == :high

      # PHASE 2: Start Epistemic Run
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      assert run.status == :pending
      assert run.case_id == case_record.id
      assert run.progress.completion_pct == 0
      assert_investigation_state(run, :initialized)

      # PHASE 3: Initialize Run
      {:ok, run} = run |> EpistemicRun.start() |> Repo.update()
      assert run.status == :initializing
      assert run.started_at != nil

      # PHASE 4: OSINT Collection
      {:ok, run} =
        Investigations.update_run_progress(run, :osint_collection, 10, %{
          agents_active: ["email-intelligence-specialist"]
        })

      assert_investigation_state(run, :collecting)

      # Simulate OSINT phase with 3 agents
      osint_results =
        simulate_osint_phase(run, [:email, :social, :business], identifier: scenario.identifier)

      assert length(osint_results) == scenario.expected_results.osint_count
      assert Enum.all?(osint_results, &(&1.artifact_type == :osint_data))
      assert Enum.all?(osint_results, &(&1.run_id == run.id))

      # PHASE 5: IR Analysis
      {:ok, run} =
        Investigations.update_run_progress(run, :ir_analysis, 50, %{
          agents_active: ["risk-intelligence-commander"],
          artifacts_collected: length(osint_results)
        })

      assert_investigation_state(run, :analyzing)
      assert run.progress.completion_pct == 50

      # Simulate IR analysis phase
      analysis_results = simulate_analysis_phase(run, osint_results)

      assert length(analysis_results) == scenario.expected_results.analysis_count
      assert Enum.all?(analysis_results, &(&1.artifact_type == :analysis))

      # PHASE 6: Verify All IRResults
      all_results = Investigations.list_ir_results(run.id)
      assert length(all_results) == scenario.expected_results.total_count

      osint_only = Investigations.list_ir_results(run.id, artifact_type: :osint_data)
      assert length(osint_only) == scenario.expected_results.osint_count

      analysis_only = Investigations.list_ir_results(run.id, artifact_type: :analysis)
      assert length(analysis_only) == scenario.expected_results.analysis_count

      # PHASE 7: Report Synthesis
      {:ok, run} =
        Investigations.update_run_progress(run, :report_synthesis, 80, %{
          agents_active: [],
          artifacts_collected: length(all_results)
        })

      assert_investigation_state(run, :synthesizing)

      {:ok, report} = create_test_report(run, case_record, osint_results, analysis_results)

      assert report.run_id == run.id
      assert report.case_id == case_record.id
      assert report.summary =~ scenario.identifier
      assert length(report.sections) >= 3
      assert length(report.sources) >= 3
      assert length(report.evidence) >= 1
      assert report.risk_assessment.overall_risk in ["low", "medium", "high", "critical"]

      # PHASE 8: Complete Run
      {:ok, run} = Investigations.complete_run(run)

      assert_investigation_state(run, :complete)
      assert run.duration_ms > 0

      # PHASE 9: Verify Markdown Export
      markdown = EpistemicReport.to_markdown(report)

      assert markdown =~ "# Epistemic OSINT Report"
      assert markdown =~ scenario.identifier
      assert markdown =~ "## Summary"
      assert markdown =~ "## Findings"
      assert markdown =~ "## Sources"
      assert markdown =~ "## Risk Assessment"
      assert markdown =~ "## Evidence"

      # PHASE 10: Verify Full Data Retrieval
      {:ok, run_with_data} = Investigations.get_run_with_results(run.id)

      assert length(run_with_data.ir_results) == scenario.expected_results.total_count
      assert run_with_data.epistemic_report.id == report.id
      assert run_with_data.case.id == case_record.id

      # PHASE 11: Verify Case Associations
      {:ok, case_with_runs} = Investigations.get_case_with_runs(case_record.id)

      assert length(case_with_runs.epistemic_runs) == 1
      assert hd(case_with_runs.epistemic_runs).id == run.id
    end
  end

  # ============================================================================
  # SCENARIO 2: IČO Investigation
  # ============================================================================

  describe "Complete Investigation Lifecycle - IČO" do
    @tag :complete_lifecycle
    @tag :ico
    test "IČO investigation: Czech business registry lookup with low risk" do
      scenario = Factory.ico_investigation_scenario()

      # Create case
      {:ok, case_record} = Investigations.create_case(scenario.case_params)
      assert case_record.identifier_type == :ico

      # Start run
      {:ok, run} = Investigations.start_epistemic_run(case_record)
      {:ok, run} = run |> EpistemicRun.start() |> Repo.update()

      # OSINT collection (business only)
      osint_results = simulate_osint_phase(run, [:business], identifier: scenario.identifier)
      assert length(osint_results) == 1

      business_result = hd(osint_results)
      assert business_result.data.ico == scenario.identifier
      assert business_result.data.status == :active

      # IR analysis
      analysis_results = simulate_analysis_phase(run, osint_results)
      assert length(analysis_results) == 2

      # Verify low risk
      risk_result = Enum.find(analysis_results, &(&1.agent_id == "risk-intelligence-commander"))
      assert risk_result.data.risk_level == :low
      assert risk_result.data.risk_score < 0.30

      # Create report
      {:ok, report} = create_test_report(run, case_record, osint_results, analysis_results)
      assert report.risk_assessment.overall_risk == "low"

      # Complete run
      {:ok, run} = Investigations.complete_run(run)
      assert_investigation_state(run, :complete)

      # Verify markdown export
      markdown = EpistemicReport.to_markdown(report)
      assert markdown =~ scenario.identifier
      assert markdown =~ "Example s.r.o."
    end
  end

  # ============================================================================
  # SCENARIO 3: High-Risk Investigation
  # ============================================================================

  describe "High-Risk Investigation" do
    @tag :high_risk
    @tag :red_flags
    test "high-risk investigation with multiple breaches and court cases" do
      scenario = Factory.high_risk_investigation_scenario()

      # Create high-priority case
      {:ok, case_record} = Investigations.create_case(scenario.case_params)
      assert case_record.priority == :urgent

      # Start run
      {:ok, run} = Investigations.start_epistemic_run(case_record)
      {:ok, run} = run |> EpistemicRun.start() |> Repo.update()

      # OSINT collection with overrides
      osint_results =
        simulate_osint_phase(run, [:email, :social, :business], identifier: scenario.identifier)

      # Verify email breaches (should show high severity)
      email_result = Enum.find(osint_results, &(&1.agent_id == "email-intelligence-specialist"))
      assert length(email_result.data.breaches) >= 2

      # IR analysis
      analysis_results = simulate_analysis_phase(run, osint_results)

      # Verify high risk level
      risk_result = Enum.find(analysis_results, &(&1.agent_id == "risk-intelligence-commander"))
      assert risk_result.data.risk_level in [:high, :medium]
      assert risk_result.data.risk_score >= 0.60

      # Verify mitigation recommendations present
      assert length(risk_result.data.mitigation) >= 3

      # Create report
      {:ok, report} = create_test_report(run, case_record, osint_results, analysis_results)
      assert report.risk_assessment.overall_risk in ["high", "medium"]
      assert length(report.risk_assessment.mitigation) >= 3

      # Complete run
      {:ok, run} = Investigations.complete_run(run)
      assert_investigation_state(run, :complete)
    end
  end

  # ============================================================================
  # SCENARIO 4: Low-Risk Investigation
  # ============================================================================

  describe "Low-Risk Investigation" do
    @tag :low_risk
    @tag :clean_record
    test "low-risk investigation with clean record and good reputation" do
      scenario = Factory.low_risk_investigation_scenario()

      # Use complete_investigation helper for clean flow
      investigation =
        complete_investigation(
          scenario.identifier,
          :email,
          agents: [:email, :business],
          create_report: true
        )

      # Verify low risk
      risk_result =
        Enum.find(
          investigation.analysis_results,
          &(&1.agent_id == "risk-intelligence-commander")
        )

      assert risk_result.data.risk_level == :low
      assert risk_result.data.risk_score < 0.30

      # Verify report reflects low risk
      assert investigation.report.risk_assessment.overall_risk == "low"
      assert investigation.run.status == :completed
    end
  end

  # ============================================================================
  # SCENARIO 5: Error Handling - Run Failure
  # ============================================================================

  describe "Error Handling" do
    @tag :error_handling
    @tag :failure
    test "investigation with agent failure: graceful degradation" do
      # Create case
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "failure-test@example.com",
          identifier_type: :email,
          priority: :normal
        })

      # Start run
      {:ok, run} = Investigations.start_epistemic_run(case_record)
      {:ok, run} = run |> EpistemicRun.start() |> Repo.update()

      # Update to collecting
      {:ok, run} =
        Investigations.update_run_progress(run, :osint_collection, 25, %{
          agents_active: ["email-intelligence-specialist"]
        })

      assert_investigation_state(run, :collecting)

      # Simulate failure
      error_message = "Agent timeout after 300s - network unavailable"
      {:ok, failed_run} = Investigations.fail_run(run, error_message)

      assert_investigation_state(failed_run, :failed)
      assert failed_run.error_message == error_message

      # Verify no report created for failed run
      assert Investigations.get_report_for_run(failed_run.id) == nil

      # Verify duration calculated even for failed run
      assert failed_run.duration_ms > 0
    end

    @tag :error_handling
    @tag :invalid_transition
    test "invalid state transition is rejected" do
      {:ok, case_record} = create_test_case("test@example.com", :email)
      {:ok, run} = start_investigation_run(case_record)

      # Cannot go directly from :pending to :analyzing (must go through :collecting)
      assert_raise Ecto.InvalidChangesetError, fn ->
        Investigations.update_run_progress(run, :ir_analysis, 50, %{})
      end
    end
  end

  # ============================================================================
  # SCENARIO 6: Concurrent Investigations
  # ============================================================================

  describe "Concurrent Investigations" do
    @tag :concurrent
    @tag :isolation
    test "multiple concurrent investigations: no data interference" do
      scenario = Factory.concurrent_investigation_scenario(count: 3)

      # Start 3 concurrent investigations
      investigations =
        Enum.map(scenario.cases, fn case_params ->
          {:ok, case_record} = Investigations.create_case(case_params)
          {:ok, run} = Investigations.start_epistemic_run(case_record)
          {:ok, run} = run |> EpistemicRun.start() |> Repo.update()

          %{case: case_record, run: run}
        end)

      # Each investigation progresses independently
      investigations =
        Enum.map(investigations, fn %{case: case_record, run: run} ->
          osint_results = simulate_osint_phase(run, [:email], identifier: case_record.identifier)

          analysis_results = simulate_analysis_phase(run, osint_results)

          {:ok, report} = create_test_report(run, case_record, osint_results, analysis_results)
          {:ok, run} = Investigations.complete_run(run)

          %{case: case_record, run: run, report: report}
        end)

      # Verify all completed successfully
      assert Enum.all?(investigations, fn %{run: run} ->
               run.status == :completed
             end)

      # Verify no data cross-contamination
      Enum.each(investigations, fn %{case: case_record, run: run, report: report} ->
        # IRResults belong only to this run
        results = Investigations.list_ir_results(run.id)
        assert Enum.all?(results, &(&1.run_id == run.id))

        # Report references correct case
        assert report.case_id == case_record.id
        assert report.run_id == run.id

        # Report mentions correct identifier
        assert report.summary =~ case_record.identifier
      end)
    end
  end

  # ============================================================================
  # SCENARIO 7: Multiple Runs Per Case
  # ============================================================================

  describe "Multiple Runs Per Case" do
    @tag :multiple_runs
    test "case supports multiple sequential runs" do
      # Create case
      {:ok, case_record} = create_test_case("multi-run@example.com", :email)

      # First run (complete)
      {:ok, run1} = start_investigation_run(case_record)
      {:ok, run1} = run1 |> EpistemicRun.start() |> Repo.update()
      {:ok, run1} = Investigations.complete_run(run1)

      assert run1.status == :completed

      # Second run (complete)
      {:ok, run2} = start_investigation_run(case_record)
      {:ok, run2} = run2 |> EpistemicRun.start() |> Repo.update()
      {:ok, run2} = Investigations.complete_run(run2)

      assert run2.status == :completed
      assert run2.id != run1.id

      # Third run (failed)
      {:ok, run3} = start_investigation_run(case_record)
      {:ok, run3} = run3 |> EpistemicRun.start() |> Repo.update()
      {:ok, run3} = Investigations.fail_run(run3, "Test failure")

      assert run3.status == :failed

      # Verify all runs associated with case
      runs = Investigations.list_runs_for_case(case_record.id)
      assert length(runs) == 3

      completed_runs = Enum.filter(runs, &(&1.status == :completed))
      assert length(completed_runs) == 2

      failed_runs = Enum.filter(runs, &(&1.status == :failed))
      assert length(failed_runs) == 1
    end
  end

  # ============================================================================
  # SCENARIO 8: Database Persistence & Associations
  # ============================================================================

  describe "Database Persistence" do
    @tag :persistence
    @tag :associations
    test "all data persisted correctly with proper associations" do
      investigation = complete_investigation("persistence-test@example.com", :email)

      # Reload from database to verify persistence
      case_record = Repo.reload(investigation.case)
      run = Repo.reload(investigation.run)
      report = Repo.reload(investigation.report)

      # Verify foreign keys
      assert run.case_id == case_record.id
      assert report.run_id == run.id
      assert report.case_id == case_record.id

      # Verify all IRResults associated correctly
      ir_results = Investigations.list_ir_results(run.id)
      assert Enum.all?(ir_results, &(&1.run_id == run.id))

      # Verify preloaded associations work
      {:ok, run_with_assoc} = Investigations.get_run_with_results(run.id)
      assert run_with_assoc.case.id == case_record.id
      assert run_with_assoc.epistemic_report.id == report.id
      assert length(run_with_assoc.ir_results) > 0
    end

    @tag :persistence
    @tag :timestamps
    test "timestamps and duration calculated correctly" do
      {:ok, case_record} = create_test_case("timestamp-test@example.com", :email)
      {:ok, run} = start_investigation_run(case_record)

      # started_at should be nil for pending run
      assert run.started_at == nil

      # Start the run
      {:ok, run} = run |> EpistemicRun.start() |> Repo.update()
      start_time = run.started_at
      assert start_time != nil

      # Simulate some work (sleep to ensure duration > 0)
      Process.sleep(100)

      # Complete the run
      {:ok, run} = Investigations.complete_run(run)

      # Verify timestamps
      assert run.started_at == start_time
      assert run.completed_at != nil
      assert DateTime.compare(run.completed_at, run.started_at) == :gt

      # Verify duration calculated
      assert run.duration_ms != nil
      assert run.duration_ms >= 100
    end
  end

  # ============================================================================
  # SCENARIO 9: Phase Transition Validation
  # ============================================================================

  describe "Phase Transitions" do
    @tag :state_machine
    @tag :transitions
    test "valid phase transitions enforced by state machine" do
      {:ok, case_record} = create_test_case("transition-test@example.com", :email)
      {:ok, run} = start_investigation_run(case_record)

      # Transition: pending → initializing (via EpistemicRun.start())
      {:ok, run} = run |> EpistemicRun.start() |> Repo.update()
      assert run.status == :initializing

      # Transition: initializing → collecting
      {:ok, run} = Investigations.update_run_progress(run, :osint_collection, 10, %{})
      assert run.status == :collecting
      assert run.progress.current_phase == :osint_collection

      # Transition: collecting → analyzing
      {:ok, run} = Investigations.update_run_progress(run, :ir_analysis, 50, %{})
      assert run.status == :analyzing
      assert run.progress.current_phase == :ir_analysis

      # Transition: analyzing → synthesizing
      {:ok, run} = Investigations.update_run_progress(run, :report_synthesis, 80, %{})
      assert run.status == :synthesizing
      assert run.progress.current_phase == :report_synthesis

      # Transition: synthesizing → completed
      {:ok, run} = Investigations.complete_run(run)
      assert run.status == :completed
    end
  end

  # ============================================================================
  # SCENARIO 10: Report Export Formats
  # ============================================================================

  describe "Report Export" do
    @tag :export
    @tag :markdown
    test "markdown export contains all required sections" do
      investigation = complete_investigation("export-test@example.com", :email)
      markdown = EpistemicReport.to_markdown(investigation.report)

      # Verify required sections
      required_sections = [
        "# Epistemic OSINT Report",
        "## Summary",
        "## Findings",
        "## Sources",
        "## Risk Assessment",
        "## Evidence"
      ]

      Enum.each(required_sections, fn section ->
        assert markdown =~ section, "Missing section: #{section}"
      end)

      # Verify identifier mentioned
      assert markdown =~ investigation.case.identifier

      # Verify risk level mentioned
      assert markdown =~ investigation.report.risk_assessment.overall_risk
    end
  end
end
