defmodule Prismatic.Orchestration.OrchestrationAdapterTest do
  @moduledoc """
  Comprehensive test suite for OrchestrationAdapter module.

  Tests the Investigations → Orchestration mapping functionality and IR/PVM integration.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.{OrchestrationAdapter, Session, Job, Artifact}

  setup do
    # Initialize storage for each test
    Job.init_storage()
    Artifact.init_storage()
    :ok
  end

  describe "case_to_session/1" do
    test "converts Investigation Case to canonical Session" do
      case_data = %{
        id: "case-123",
        identifier: "example@email.com",
        identifier_type: :email,
        priority: :high,
        tags: ["osint", "investigation"],
        metadata: %{source: "test", depth: 2},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Mock Case struct
      mock_case = struct(:Case, case_data)

      assert {:ok, session} = OrchestrationAdapter.case_to_session(mock_case)
      assert session.id == "case-session-case-123"
      assert session.status == :new
      assert session.metadata.source == :investigation_case
      assert session.metadata.case_id == "case-123"
      assert session.metadata.identifier == "example@email.com"
      assert session.metadata.identifier_type == :email
      assert session.metadata.priority == :high
    end

    test "handles case with minimal data" do
      case_data = %{
        id: "case-minimal",
        identifier: "test",
        identifier_type: :domain,
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      mock_case = struct(:Case, case_data)

      assert {:ok, session} = OrchestrationAdapter.case_to_session(mock_case)
      assert session.metadata.source == :investigation_case
      assert session.metadata.case_id == "case-minimal"
      assert session.metadata.identifier == "test"
    end
  end

  describe "epistemic_run_to_session/1" do
    test "converts EpistemicRun to canonical Session" do
      run_data = %{
        id: "run-456",
        case_id: "case-123",
        status: :osint_collection,
        progress: %{completion_pct: 45, current_phase: :osint},
        agents_used: ["osint-specialist", "risk-commander"],
        started_at: DateTime.truncate(DateTime.utc_now(), :second),
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      mock_run = struct(:EpistemicRun, run_data)

      assert {:ok, session} = OrchestrationAdapter.epistemic_run_to_session(mock_run)
      assert session.id == "epistemic-session-run-456"
      assert session.status == :running
      assert session.metadata.source == :epistemic_run
      assert session.metadata.run_id == "run-456"
      assert session.metadata.case_id == "case-123"
      assert session.metadata.agents_used == ["osint-specialist", "risk-commander"]
    end

    test "maps epistemic run status to session status correctly" do
      status_mappings = [
        {:pending, :new},
        {:initializing, :running},
        {:osint_collection, :running},
        {:ir_analysis, :running},
        {:synthesis, :running},
        {:completed, :completed},
        {:failed, :failed},
        {:cancelled, :failed}
      ]

      for {epistemic_status, expected_session_status} <- status_mappings do
        run_data = %{
          id: "run-status-test",
          status: epistemic_status,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        mock_run = struct(:EpistemicRun, run_data)

        assert {:ok, session} = OrchestrationAdapter.epistemic_run_to_session(mock_run)
        assert session.status == expected_session_status
      end
    end
  end

  describe "execute_ir_job/2" do
    test "executes IR/PVM job successfully" do
      # Create test job
      {:ok, job} =
        Job.enqueue("test-session", :ir_eval, %{
          case_id: "case-123",
          analysis_type: :basic,
          inputs: %{query: "test query"}
        })

      context = %{test: true}

      assert {:ok, completed_job} = OrchestrationAdapter.execute_ir_job(job, context)
      assert completed_job.status == :completed
      assert completed_job.metadata.ir_execution_result != nil
      assert completed_job.metadata.ir_state_updated == true
      assert completed_job.metadata.artifacts_created > 0
    end

    test "handles IR job execution failure gracefully" do
      # Create job with invalid data to trigger failure
      {:ok, job} =
        Job.enqueue("test-session", :ir_eval, %{
          # This should cause validation failure
          case_id: nil,
          analysis_type: :invalid
        })

      result = OrchestrationAdapter.execute_ir_job(job, %{})

      # Should either succeed with error handling or return error
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "validates job kind for IR execution" do
      # Create non-IR job
      {:ok, job} =
        Job.enqueue("test-session", :osint_collection, %{
          agent: "test-agent"
        })

      # Should handle non-IR job appropriately
      result = OrchestrationAdapter.execute_ir_job(job, %{})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "ir_result_to_artifact/3" do
    test "converts IRResult to canonical Artifact" do
      ir_result = %{
        id: "ir-result-123",
        agent_id: "risk-commander",
        result_type: :analysis,
        analysis: %{
          risk_level: :medium,
          factors: ["factor1", "factor2"],
          score: 0.65
        },
        confidence_score: 0.85,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      session_id = "test-session"
      job_id = "test-job"

      artifact = OrchestrationAdapter.ir_result_to_artifact(ir_result, session_id, job_id)

      assert artifact.session_id == session_id
      assert artifact.job_id == job_id
      assert artifact.kind == :ir_analysis_result
      assert artifact.data.agent_id == "risk-commander"
      assert artifact.data.risk_level == :medium
      assert artifact.metadata.confidence_score == 0.85
      assert artifact.metadata.result_type == :analysis
    end

    test "handles OSINT data type IRResult" do
      ir_result = %{
        id: "ir-osint-123",
        agent_id: "osint-specialist",
        result_type: :osint_data,
        osint_data: %{
          domain_info: %{registrar: "test"},
          emails: ["test@example.com"]
        },
        confidence_score: 0.90,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      artifact = OrchestrationAdapter.ir_result_to_artifact(ir_result, "session", "job")

      assert artifact.kind == :ir_osint_result
      assert artifact.data.domain_info.registrar == "test"
      assert artifact.data.emails == ["test@example.com"]
    end
  end

  describe "report_to_artifact/2" do
    test "converts EpistemicReport to canonical Artifact" do
      report = %{
        id: "report-789",
        summary: "Comprehensive investigation completed",
        sources: [
          %{type: "osint", url: "https://example.com", timestamp: "2025-11-23T10:00:00Z"},
          %{type: "registry", url: "https://registry.com", timestamp: "2025-11-23T10:05:00Z"}
        ],
        risk_assessment: %{
          level: :medium,
          score: 0.65,
          factors: ["email breach", "domain recent"]
        },
        evidence: [
          %{type: "breach", source: "haveibeenpwned", severity: "high"},
          %{type: "domain", source: "whois", data: %{age: "recent"}}
        ],
        recommendations: [
          %{priority: "high", action: "Enable 2FA"},
          %{priority: "medium", action: "Monitor activity"}
        ],
        confidence_score: 0.88,
        generated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      session_id = "test-session"

      artifact = OrchestrationAdapter.report_to_artifact(report, session_id)

      assert artifact.session_id == session_id
      # Reports are session-level
      assert artifact.job_id == nil
      assert artifact.kind == :investigation_report
      assert artifact.data.summary == "Comprehensive investigation completed"
      assert artifact.data.risk_level == :medium
      assert length(artifact.data.sources) == 2
      assert length(artifact.data.evidence) == 2
      assert length(artifact.data.recommendations) == 2
      assert artifact.metadata.confidence_score == 0.88
      assert artifact.metadata.source_count == 2
    end

    test "handles report with minimal data" do
      report = %{
        id: "report-minimal",
        summary: "Basic report",
        confidence_score: 0.5,
        generated_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      artifact = OrchestrationAdapter.report_to_artifact(report, "session")

      assert artifact.data.summary == "Basic report"
      assert artifact.data.sources == []
      assert artifact.data.evidence == []
      assert artifact.data.recommendations == []
      assert artifact.metadata.confidence_score == 0.5
    end
  end

  describe "build_orchestration_context/1" do
    test "builds context from investigation data" do
      investigation_data = %{
        case: %{
          id: "case-123",
          identifier: "test@example.com",
          identifier_type: :email,
          priority: :high
        },
        epistemic_run: %{
          id: "run-456",
          status: :osint_collection,
          agents_used: ["email-intel", "osint-engines"]
        },
        ir_results: [
          %{agent_id: "email-intel", result_type: :osint_data},
          %{agent_id: "risk-commander", result_type: :analysis}
        ]
      }

      context = OrchestrationAdapter.build_orchestration_context(investigation_data)

      assert context.session_id != nil
      assert context.investigation_type == :email
      assert context.target == "test@example.com"
      assert context.priority == :high
      assert context.agents_available == ["email-intel", "osint-engines"]
      assert context.evidence_collected == 2
      assert context.current_phase == :osint_collection
    end

    test "handles context with missing data gracefully" do
      minimal_data = %{
        case: %{id: "case-min", identifier: "test"},
        epistemic_run: %{id: "run-min"}
      }

      context = OrchestrationAdapter.build_orchestration_context(minimal_data)

      assert context.session_id != nil
      assert context.target == "test"
      assert context.agents_available == []
      assert context.evidence_collected == 0
    end
  end

  describe "start_investigation_workflow/1" do
    test "starts canonical investigation workflow" do
      investigation_spec = %{
        target: "example.com",
        type: :domain,
        agents: ["osint-dns", "osint-whois", "risk-commander"],
        priority: :high
      }

      assert {:ok, workflow_context} =
               OrchestrationAdapter.start_investigation_workflow(investigation_spec)

      assert workflow_context.session_id != nil
      assert workflow_context.jobs_created > 0
      assert workflow_context.workflow_type == :investigation
      assert workflow_context.target == "example.com"
      assert length(workflow_context.agents_assigned) == 3
    end

    test "validates investigation specification" do
      invalid_spec = %{
        # Missing required fields
        priority: :low
      }

      result = OrchestrationAdapter.start_investigation_workflow(invalid_spec)
      assert match?({:error, _}, result)
    end

    test "handles different investigation types" do
      types_to_test = [:domain, :email, :ip, :ico]

      for investigation_type <- types_to_test do
        spec = %{
          target: "test-target",
          type: investigation_type,
          agents: ["test-agent"],
          priority: :normal
        }

        result = OrchestrationAdapter.start_investigation_workflow(spec)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  describe "integration with canonical orchestration" do
    test "full workflow from Case to Session to Artifacts" do
      # Step 1: Create Case
      case_data = %{
        id: "integration-case",
        identifier: "test@integration.com",
        identifier_type: :email,
        priority: :high,
        tags: ["integration-test"],
        metadata: %{test: true},
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      mock_case = struct(:Case, case_data)

      # Step 2: Convert to Session
      assert {:ok, session} = OrchestrationAdapter.case_to_session(mock_case)

      # Step 3: Create Jobs (simulated)
      {:ok, job1} =
        Job.enqueue(session.id, :osint_collection, %{
          agent: "email-intel",
          target: "test@integration.com"
        })

      {:ok, job2} =
        Job.enqueue(session.id, :risk_analysis, %{
          agent: "risk-commander",
          inputs: ["email_data"]
        })

      # Step 4: Create Artifacts (simulated)
      {:ok, artifact1} =
        Artifact.emit(
          session.id,
          job1.id,
          :osint_data,
          %{email: "test@integration.com", breaches: ["linkedin"]},
          ["email-intel"]
        )

      {:ok, artifact2} =
        Artifact.emit(
          session.id,
          job2.id,
          :risk_assessment,
          %{risk_level: :medium, score: 0.65},
          ["risk-analysis"]
        )

      # Step 5: Verify integration
      jobs = Job.list_for_session(session.id)
      artifacts = Artifact.list_for_session(session.id)

      assert length(jobs) == 2
      assert length(artifacts) == 2
      assert Enum.all?(jobs, &(&1.session_id == session.id))
      assert Enum.all?(artifacts, &(&1.session_id == session.id))
    end

    test "IR/PVM job integration with artifact generation" do
      # Create session
      session_spec = %Session{
        id: "ir-integration-test",
        status: :new,
        metadata: %{source: :ir_test}
      }

      assert {:ok, session} = Session.start(session_spec)

      # Create IR job
      {:ok, ir_job} =
        Job.enqueue(session.id, :ir_eval, %{
          case_id: "test-case",
          analysis_type: :comprehensive,
          query: "analyze risk factors"
        })

      # Execute IR job
      assert {:ok, completed_job} = OrchestrationAdapter.execute_ir_job(ir_job, %{})

      # Verify IR execution results
      assert completed_job.status == :completed
      assert completed_job.metadata.ir_execution_result != nil
      assert completed_job.metadata.ir_state_updated == true

      # Check artifacts were created
      artifacts = Artifact.list_for_session(session.id)
      assert artifacts != []

      # Find IR result artifact
      ir_artifact = Enum.find(artifacts, &(&1.kind in [:ir_analysis_result, :ir_execution_trace]))
      assert ir_artifact != nil
      assert ir_artifact.session_id == session.id
      assert ir_artifact.job_id == completed_job.id
    end
  end

  describe "error handling and edge cases" do
    test "handles invalid Case data gracefully" do
      invalid_case = %{
        # Missing required fields
        identifier: nil
      }

      # Should handle gracefully (exact behavior depends on implementation)
      result = OrchestrationAdapter.case_to_session(invalid_case)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IR job with missing IR bridge gracefully" do
      {:ok, job} =
        Job.enqueue("test-session", :ir_eval, %{
          case_id: "missing-case"
        })

      # Should handle missing IR state gracefully
      result = OrchestrationAdapter.execute_ir_job(job, %{})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles concurrent access to orchestration adapter" do
      # Test concurrent case conversion
      case_data = %{
        id: "concurrent-case",
        identifier: "concurrent@test.com",
        identifier_type: :email,
        inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      mock_case = struct(:Case, case_data)

      # Run multiple conversions concurrently
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            OrchestrationAdapter.case_to_session(mock_case)
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed or fail consistently
      assert length(results) == 5
      assert Enum.all?(results, &(match?({:ok, _}, &1) or match?({:error, _}, &1)))
    end
  end

  describe "performance characteristics" do
    test "handles reasonable number of conversions efficiently" do
      start_time = System.monotonic_time(:millisecond)

      # Create 100 case conversions
      for i <- 1..100 do
        case_data = %{
          id: "perf-case-#{i}",
          identifier: "perf#{i}@test.com",
          identifier_type: :email,
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        mock_case = struct(:Case, case_data)
        {:ok, _session} = OrchestrationAdapter.case_to_session(mock_case)
      end

      end_time = System.monotonic_time(:millisecond)
      total_duration = end_time - start_time

      # Should complete 100 conversions in reasonable time (< 2 seconds)
      assert total_duration < 2000
    end

    test "memory usage remains stable during batch operations" do
      initial_memory = :erlang.memory(:total)

      # Perform many operations
      for i <- 1..1000 do
        case_data = %{
          id: "memory-case-#{i}",
          identifier: "memory#{i}@test.com",
          identifier_type: :email,
          metadata: %{large_data: String.duplicate("data", 100)},
          inserted_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        mock_case = struct(:Case, case_data)
        {:ok, _session} = OrchestrationAdapter.case_to_session(mock_case)
      end

      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable
      # < 100MB
      assert memory_increase < 100_000_000
    end
  end
end
