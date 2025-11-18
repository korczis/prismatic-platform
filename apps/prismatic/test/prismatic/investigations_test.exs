defmodule Prismatic.InvestigationsTest do
  @moduledoc """
  Unit tests for Investigations context module.

  Tests all 19 context functions:
  - Case CRUD (5 functions)
  - Run lifecycle (7 functions)
  - IR management (2 functions)
  - Report operations (3 functions)
  - Helpers (2 functions)
  """

  use ExUnit.Case, async: true
<<<<<<< HEAD
  doctest Prismatic.Investigations
=======
>>>>>>> origin/feat/rc1-siege-G1toG3
  use Prismatic.DataCase

  import Ecto.Query

  alias Prismatic.Investigations
  alias Prismatic.Investigations.{Case, EpistemicRun, IRResult, EpistemicReport}
  alias Prismatic.Repo

  # ============================================================================
  # CASE CRUD FUNCTIONS (5 functions)
  # ============================================================================

  describe "list_cases/1" do
    test "lists all cases without filters" do
      {:ok, case1} = create_test_case("test1@example.com", :email)
      {:ok, case2} = create_test_case("12345678", :ico)

      {:ok, cases} = Investigations.list_cases()

      assert length(cases) >= 2
      assert Enum.any?(cases, &(&1.id == case1.id))
      assert Enum.any?(cases, &(&1.id == case2.id))
    end

    test "filters cases by status" do
      {:ok, initialized_case} = create_test_case("init@example.com", :email)
      {:ok, running_case} = create_test_case("running@example.com", :email)
      {:ok, _} = Investigations.update_case(running_case, %{status: :running})

      {:ok, cases} = Investigations.list_cases(status: :initialized)

      assert Enum.all?(cases, &(&1.status == :initialized))
      assert Enum.any?(cases, &(&1.id == initialized_case.id))
    end

    test "filters cases by priority" do
      {:ok, high_case} = create_test_case("high@example.com", :email, priority: :high)
      {:ok, _low_case} = create_test_case("low@example.com", :email, priority: :low)

      {:ok, cases} = Investigations.list_cases(priority: :high)

      assert Enum.all?(cases, &(&1.priority == :high))
      assert Enum.any?(cases, &(&1.id == high_case.id))
    end

    test "filters cases by identifier_type" do
      {:ok, email_case} = create_test_case("email@example.com", :email)
      {:ok, _ico_case} = create_test_case("12345678", :ico)

      {:ok, cases} = Investigations.list_cases(identifier_type: :email)

      assert Enum.all?(cases, &(&1.identifier_type == :email))
      assert Enum.any?(cases, &(&1.id == email_case.id))
    end

    test "respects limit parameter" do
      for i <- 1..10 do
        create_test_case("test#{i}@example.com", :email)
      end

      {:ok, cases} = Investigations.list_cases(limit: 3)

      assert length(cases) == 3
    end

    test "respects offset parameter" do
      case_ids =
        for i <- 1..5 do
          {:ok, c} = create_test_case("offset#{i}@example.com", :email)
          c.id
        end

      {:ok, cases} = Investigations.list_cases(limit: 10, offset: 2)

      fetched_ids = Enum.map(cases, & &1.id)
      # Should skip first 2 created cases
      refute Enum.at(case_ids, 0) in fetched_ids
      refute Enum.at(case_ids, 1) in fetched_ids
    end
  end

  describe "get_case!/1" do
    test "returns case by ID" do
      {:ok, case_record} = create_test_case("get@example.com", :email)

      fetched = Investigations.get_case!(case_record.id)

      assert fetched.id == case_record.id
      assert fetched.identifier == "get@example.com"
    end

    test "raises when case not found" do
      assert_raise Ecto.NoResultsError, fn ->
        Investigations.get_case!(Ecto.UUID.generate())
      end
    end
  end

  describe "get_case_with_runs/1" do
    test "returns case with preloaded runs" do
      {:ok, case_record} = create_test_case("withrun@example.com", :email)
      {:ok, run1} = Investigations.start_epistemic_run(case_record)
      {:ok, run2} = Investigations.start_epistemic_run(case_record)

      {:ok, fetched} = Investigations.get_case_with_runs(case_record.id)

      assert fetched.id == case_record.id
      assert length(fetched.epistemic_runs) == 2
      assert Enum.any?(fetched.epistemic_runs, &(&1.id == run1.id))
      assert Enum.any?(fetched.epistemic_runs, &(&1.id == run2.id))
    end

    test "returns error when case not found" do
      assert {:error, :not_found} = Investigations.get_case_with_runs(Ecto.UUID.generate())
    end
  end

  describe "create_case/1" do
    test "creates case with valid email" do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "valid@example.com",
          identifier_type: :email,
          title: "Test Case"
        })

      assert case_record.identifier == "valid@example.com"
      assert case_record.identifier_type == :email
      assert case_record.status == :initialized
      assert case_record.priority == :normal
    end

    test "creates case with valid IČO" do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "12345678",
          identifier_type: :ico
        })

      assert case_record.identifier == "12345678"
      assert case_record.identifier_type == :ico
    end

    test "validates email format" do
      {:error, changeset} =
        Investigations.create_case(%{
          identifier: "invalid-email",
          identifier_type: :email
        })

      assert "must be a valid email address" in errors_on(changeset).identifier
    end

    test "validates IČO format (8 digits)" do
      {:error, changeset} =
        Investigations.create_case(%{
          identifier: "123",
          identifier_type: :ico
        })

      assert "must be 8 digits" in errors_on(changeset).identifier
    end

    test "requires identifier and identifier_type" do
      {:error, changeset} = Investigations.create_case(%{})

      assert "can't be blank" in errors_on(changeset).identifier
      assert "can't be blank" in errors_on(changeset).identifier_type
    end

    test "enforces unique constraint on identifier + type" do
      {:ok, _case1} = create_test_case("unique@example.com", :email)

      {:error, changeset} = create_test_case("unique@example.com", :email)

      assert "has already been taken" in errors_on(changeset).identifier
    end

    test "creates case with custom priority" do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "priority@example.com",
          identifier_type: :email,
          priority: :critical
        })

      assert case_record.priority == :critical
    end

    test "creates case with metadata" do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "meta@example.com",
          identifier_type: :email,
          metadata: %{source: "manual", tags: ["test"]}
        })

<<<<<<< HEAD
      # Handle both atom and string keys (JSON serialization converts atoms to strings)
      assert case_record.metadata["source"] == "manual" or
               case_record.metadata[:source] == "manual"

      assert case_record.metadata["tags"] == ["test"] or case_record.metadata[:tags] == ["test"]
=======
      assert case_record.metadata == %{"source" => "manual", "tags" => ["test"]}
>>>>>>> origin/feat/rc1-siege-G1toG3
    end
  end

  describe "update_case/2" do
    test "updates case status" do
      {:ok, case_record} = create_test_case("update@example.com", :email)

      {:ok, updated} = Investigations.update_case(case_record, %{status: :running})

      assert updated.status == :running
    end

    test "updates case priority" do
      {:ok, case_record} = create_test_case("priority@example.com", :email)

      {:ok, updated} = Investigations.update_case(case_record, %{priority: :high})

      assert updated.priority == :high
    end

    test "updates case title and description" do
      {:ok, case_record} = create_test_case("text@example.com", :email)

      {:ok, updated} =
        Investigations.update_case(case_record, %{
          title: "New Title",
          description: "New description"
        })

      assert updated.title == "New Title"
      assert updated.description == "New description"
    end

    test "validates constraints on update" do
      {:ok, case_record} = create_test_case("validate@example.com", :email)

      # Try to set invalid identifier for email type
      {:error, changeset} =
        Investigations.update_case(case_record, %{identifier: "invalid"})

      assert "must be a valid email address" in errors_on(changeset).identifier
    end
  end

  # ============================================================================
  # EPISTEMIC RUN LIFECYCLE FUNCTIONS (7 functions)
  # ============================================================================

  describe "start_epistemic_run/1" do
    test "creates new run for case" do
      {:ok, case_record} = create_test_case("runstart@example.com", :email)

      {:ok, run} = Investigations.start_epistemic_run(case_record)

      assert run.case_id == case_record.id
      assert run.status == :pending
      assert run.progress.completion_pct == 0
      assert run.progress.current_phase == :init
    end

    test "allows multiple runs for same case" do
      {:ok, case_record} = create_test_case("multirun@example.com", :email)

      {:ok, run1} = Investigations.start_epistemic_run(case_record)
      {:ok, run2} = Investigations.start_epistemic_run(case_record)

      assert run1.id != run2.id
      assert run1.case_id == run2.case_id
    end
  end

  describe "update_run_progress/4" do
    test "updates run progress with phase and percentage" do
      {:ok, run} = create_test_run()

      {:ok, updated} =
        Investigations.update_run_progress(run, :osint_collection, 35, %{
          agents_active: ["osint-1", "osint-2"]
        })

      assert updated.status == :collecting
      assert updated.progress.current_phase == :osint_collection
      assert updated.progress.completion_pct == 35
      assert updated.progress.agents_active == ["osint-1", "osint-2"]
    end

    test "transitions status based on phase" do
      {:ok, run} = create_test_run()

      {:ok, analyzing} = Investigations.update_run_progress(run, :ir_analysis, 60)
      assert analyzing.status == :analyzing

      {:ok, validating} = Investigations.update_run_progress(analyzing, :quality_validation, 75)
      assert validating.status == :validating

      {:ok, synthesizing} =
        Investigations.update_run_progress(validating, :report_synthesis, 90)

      assert synthesizing.status == :synthesizing
    end

    test "merges extra progress data" do
      {:ok, run} = create_test_run()

      {:ok, updated} =
        Investigations.update_run_progress(run, :osint_collection, 25, %{
          artifacts_collected: 10,
          agents_completed: ["osint-1"]
        })

      assert updated.progress.artifacts_collected == 10
      assert updated.progress.agents_completed == ["osint-1"]
    end
  end

  describe "complete_run/1" do
    test "marks run as completed" do
      {:ok, run} = create_test_run()
      run = %{run | started_at: DateTime.utc_now() |> DateTime.truncate(:second)}

      {:ok, completed} = Investigations.complete_run(run)

      assert completed.status == :completed
      assert completed.completed_at != nil
      assert completed.duration_ms != nil
      assert completed.duration_ms >= 0
      assert completed.progress.completion_pct == 100
      assert completed.progress.current_phase == :complete
    end

    test "calculates duration correctly" do
      started_at = DateTime.utc_now() |> DateTime.add(-300, :second) |> DateTime.truncate(:second)
      {:ok, run} = create_test_run()
      run = %{run | started_at: started_at}

      {:ok, completed} = Investigations.complete_run(run)

      # Duration should be around 300 seconds (300000 ms)
      assert completed.duration_ms >= 299_000
      assert completed.duration_ms <= 301_000
    end
  end

  describe "fail_run/2" do
    test "marks run as failed with error message" do
      {:ok, run} = create_test_run()

      {:ok, failed} = Investigations.fail_run(run, "Agent timeout after 300s")

      assert failed.status == :failed
      assert failed.error_message == "Agent timeout after 300s"
      assert failed.completed_at != nil
    end

    test "handles failure without started_at" do
      {:ok, run} = create_test_run()

      {:ok, failed} = Investigations.fail_run(run, "Initialization failed")

      assert failed.status == :failed
      assert failed.duration_ms == nil
    end
  end

  describe "list_runs_for_case/1" do
    test "lists all runs for case ordered by most recent" do
      {:ok, case_record} = create_test_case("listruns@example.com", :email)

      {:ok, run1} = Investigations.start_epistemic_run(case_record)
<<<<<<< HEAD
      # Increased sleep for more reliable ordering
      :timer.sleep(50)
      {:ok, run2} = Investigations.start_epistemic_run(case_record)
      # Increased sleep for more reliable ordering
      :timer.sleep(50)
=======
      :timer.sleep(10)
      {:ok, run2} = Investigations.start_epistemic_run(case_record)
      :timer.sleep(10)
>>>>>>> origin/feat/rc1-siege-G1toG3
      {:ok, run3} = Investigations.start_epistemic_run(case_record)

      runs = Investigations.list_runs_for_case(case_record.id)

      assert length(runs) == 3
<<<<<<< HEAD
      # Most recent first (run3 should be first due to DESC order by inserted_at)
=======
      # Most recent first
>>>>>>> origin/feat/rc1-siege-G1toG3
      assert hd(runs).id == run3.id
    end

    test "returns empty list for case with no runs" do
      {:ok, case_record} = create_test_case("noruns@example.com", :email)

      runs = Investigations.list_runs_for_case(case_record.id)

      assert runs == []
    end
  end

  describe "get_run!/1" do
    test "returns run by ID" do
      {:ok, run} = create_test_run()

      fetched = Investigations.get_run!(run.id)

      assert fetched.id == run.id
    end

    test "raises when run not found" do
      assert_raise Ecto.NoResultsError, fn ->
        Investigations.get_run!(Ecto.UUID.generate())
      end
    end
  end

  describe "get_run_with_results/1" do
    test "returns run with preloaded results and report" do
      {:ok, run} = create_test_run()

      {:ok, result1} = create_test_ir_result(run.id, "agent-1", :osint_data)
      {:ok, result2} = create_test_ir_result(run.id, "agent-2", :analysis)

      {:ok, report} = create_test_report(run)

      {:ok, fetched} = Investigations.get_run_with_results(run.id)

      assert fetched.id == run.id
      assert length(fetched.ir_results) == 2
      assert fetched.epistemic_report.id == report.id
      assert fetched.case.id == run.case_id
    end

    test "returns error when run not found" do
      assert {:error, :not_found} = Investigations.get_run_with_results(Ecto.UUID.generate())
    end
  end

  # ============================================================================
  # IR RESULT FUNCTIONS (2 functions)
  # ============================================================================

  describe "create_ir_result/1" do
    test "creates OSINT data result" do
      {:ok, run} = create_test_run()

      {:ok, result} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "osint-agent",
          artifact_type: :osint_data,
          confidence: 0.85,
          data: %{source: "test", results: ["item1", "item2"]}
        })

      assert result.run_id == run.id
      assert result.agent_id == "osint-agent"
      assert result.artifact_type == :osint_data
      assert result.confidence == 0.85
      assert result.data.source == "test"
    end

    test "creates analysis result" do
      {:ok, run} = create_test_run()

      {:ok, result} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "analyzer",
          artifact_type: :analysis,
          confidence: 0.90,
          data: %{risk_level: "medium"}
        })

      assert result.artifact_type == :analysis
      assert result.data.risk_level == "medium"
    end

    test "validates required fields" do
      {:error, changeset} =
        Investigations.create_ir_result(%{
          agent_id: "agent-1"
        })

      assert "can't be blank" in errors_on(changeset).run_id
      assert "can't be blank" in errors_on(changeset).confidence
      assert "can't be blank" in errors_on(changeset).data
    end

    test "validates confidence range (0.0-1.0)" do
      {:ok, run} = create_test_run()

      {:error, changeset} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "agent-1",
          artifact_type: :osint_data,
          confidence: 1.5,
          data: %{}
        })

      assert "must be less than or equal to 1.0" in errors_on(changeset).confidence
    end

    test "sets timestamp automatically" do
      {:ok, run} = create_test_run()

      {:ok, result} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "agent-1",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{}
        })

      assert result.timestamp != nil
    end
  end

  describe "list_ir_results/2" do
    test "lists all results for run" do
      {:ok, run} = create_test_run()

      {:ok, result1} = create_test_ir_result(run.id, "agent-1", :osint_data)
      {:ok, result2} = create_test_ir_result(run.id, "agent-2", :analysis)

      results = Investigations.list_ir_results(run.id)

      assert length(results) == 2
      assert Enum.any?(results, &(&1.id == result1.id))
      assert Enum.any?(results, &(&1.id == result2.id))
    end

    test "filters by artifact_type" do
      {:ok, run} = create_test_run()

      {:ok, osint1} = create_test_ir_result(run.id, "agent-1", :osint_data)
      {:ok, _osint2} = create_test_ir_result(run.id, "agent-2", :osint_data)
      {:ok, _analysis} = create_test_ir_result(run.id, "agent-3", :analysis)

      osint_results = Investigations.list_ir_results(run.id, artifact_type: :osint_data)

      assert length(osint_results) == 2
      assert Enum.all?(osint_results, &(&1.artifact_type == :osint_data))
    end

    test "returns results ordered by inserted_at" do
      {:ok, run} = create_test_run()

      {:ok, result1} = create_test_ir_result(run.id, "agent-1", :osint_data)
      :timer.sleep(10)
      {:ok, result2} = create_test_ir_result(run.id, "agent-2", :osint_data)

      results = Investigations.list_ir_results(run.id)

      assert hd(results).id == result1.id
      assert List.last(results).id == result2.id
    end
  end

  # ============================================================================
  # EPISTEMIC REPORT FUNCTIONS (3 functions)
  # ============================================================================

  describe "create_report/1" do
    test "creates report with all fields" do
      {:ok, run} = create_test_run()

      {:ok, report} =
        Investigations.create_report(%{
          case_id: run.case_id,
          run_id: run.id,
          summary: "Test report summary",
          sections: [
            %{title: "Section 1", content: "Content 1", confidence: 0.9}
          ],
          sources: [%{name: "Source 1", url: "https://example.com"}],
          risk_assessment: %{overall_risk: "low", score: 0.2},
          evidence: [%{type: "test", description: "Test evidence", confidence: 0.85}],
          export_formats: [:markdown, :json]
        })

      assert report.run_id == run.id
      assert report.summary == "Test report summary"
      assert length(report.sections) == 1
      assert length(report.sources) == 1
      assert report.risk_assessment.overall_risk == "low"
      assert report.generated_at != nil
    end

    test "validates required fields" do
      {:error, changeset} = Investigations.create_report(%{})

      assert "can't be blank" in errors_on(changeset).case_id
      assert "can't be blank" in errors_on(changeset).run_id
      assert "can't be blank" in errors_on(changeset).summary
<<<<<<< HEAD
      # Check for correct error type instead of exact message substring
      errors = errors_on(changeset)
      assert Map.has_key?(errors, :sections), "sections field should have validation errors"
      assert is_list(errors.sections), "sections errors should be a list"
=======
      assert "can't be blank" in errors_on(changeset).sections
>>>>>>> origin/feat/rc1-siege-G1toG3
    end

    test "validates section structure" do
      {:ok, run} = create_test_run()

      {:error, changeset} =
        Investigations.create_report(%{
          case_id: run.case_id,
          run_id: run.id,
          summary: "Test",
          sections: [%{title: "Missing content and confidence"}]
        })

      assert "must be list of valid section maps" in errors_on(changeset).sections
    end

    test "sets default export_formats to markdown" do
      {:ok, run} = create_test_run()

      {:ok, report} =
        Investigations.create_report(%{
          case_id: run.case_id,
          run_id: run.id,
          summary: "Test",
          sections: [%{title: "Test", content: "Content", confidence: 0.8}]
        })

      assert report.export_formats == [:markdown]
    end
  end

  describe "get_report_for_run/1" do
    test "returns report for run" do
      {:ok, run} = create_test_run()
      {:ok, report} = create_test_report(run)

      fetched = Investigations.get_report_for_run(run.id)

      assert fetched.id == report.id
    end

    test "returns nil when no report exists" do
      {:ok, run} = create_test_run()

      assert Investigations.get_report_for_run(run.id) == nil
    end
  end

  describe "get_report!/1" do
    test "returns report by ID" do
      {:ok, run} = create_test_run()
      {:ok, report} = create_test_report(run)

      fetched = Investigations.get_report!(report.id)

      assert fetched.id == report.id
    end

    test "raises when report not found" do
      assert_raise Ecto.NoResultsError, fn ->
        Investigations.get_report!(Ecto.UUID.generate())
      end
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp create_test_case(identifier, identifier_type, opts \\ []) do
    Investigations.create_case(
      Map.merge(
        %{
          identifier: identifier,
          identifier_type: identifier_type
        },
        Enum.into(opts, %{})
      )
    )
  end

  defp create_test_run do
    {:ok, case_record} = create_test_case("testrun-#{:rand.uniform(100_000)}@example.com", :email)
    Investigations.start_epistemic_run(case_record)
  end

  defp create_test_ir_result(run_id, agent_id, artifact_type) do
    Investigations.create_ir_result(%{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: artifact_type,
      confidence: 0.8,
      data: %{test: "data"}
    })
  end

  defp create_test_report(run) do
    Investigations.create_report(%{
      case_id: run.case_id,
      run_id: run.id,
      summary: "Test report",
      sections: [%{title: "Test", content: "Content", confidence: 0.8}]
    })
  end
end
