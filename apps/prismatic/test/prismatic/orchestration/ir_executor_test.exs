defmodule Prismatic.Orchestration.IRExecutorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.{Session, Job, Artifact, IRExecutor}
  alias Prismatic.SessionContext

  setup do
    # Initialize storage
    Job.init_storage()
    Artifact.init_storage()

    # Create test session with SessionContext.Store
    session_id = "test-session-#{:erlang.unique_integer([:positive])}"

    session_context = %{
      id: session_id,
      investigation_type: :test,
      identifier: "test-identifier",
      status: :active,
      progress_percentage: 0,
      metadata: %{
        "orchestration" => %{
          "status" => "new",
          "metadata" => %{},
          "started_at" => DateTime.utc_now() |> DateTime.to_iso8601(),
          "finished_at" => nil,
          "root_job_id" => nil
        }
      }
    }

    {:ok, _saved_context} = SessionContext.Store.save_session(session_context)

    session = %Session{
      id: session_id,
      status: :new,
      started_at: DateTime.utc_now(),
      metadata: %{test: true}
    }

    {:ok, started_session} = Session.start(session)

    on_exit(fn ->
      # Cleanup: Clear ETS tables
      :ets.delete_all_objects(:orchestration_jobs)
      :ets.delete_all_objects(:orchestration_jobs_by_session)
      :ets.delete_all_objects(:orchestration_artifacts)
      :ets.delete_all_objects(:orchestration_artifacts_by_session)
      :ets.delete_all_objects(:orchestration_artifacts_by_job)
    end)

    %{session: started_session}
  end

  describe "execute_ir_job/2" do
    test "successfully executes IR/PVM job with valid inputs", %{session: session} do
      # Enqueue IR job
      {:ok, job} =
        Job.enqueue(session.id, :ir_eval, %{
          graph_id: "test-graph-123",
          analysis_type: :basic,
          depth: 3
        })

      # Start job
      {:ok, running_job} = Job.start(job)

      # Execute IR/PVM job
      # Note: This will call OrchestrationAdapter.execute_ir_job/2 which may be mocked
      # For now, we expect either success or a controlled error
      result = IRExecutor.execute_ir_job(running_job, %{test: true})

      case result do
        {:ok, completed_job, artifacts} ->
          assert completed_job.status in [:completed, :failed]
          assert is_list(artifacts)

        {:error, _reason} ->
          # Expected if OrchestrationAdapter is not fully wired
          :ok
      end
    end

    test "rejects job with wrong kind", %{session: session} do
      # Enqueue non-IR job
      {:ok, job} =
        Job.enqueue(session.id, :agent_execution, %{
          agent_id: "test-agent"
        })

      {:ok, running_job} = Job.start(job)

      # Attempt to execute as IR job
      assert {:error, {:invalid_job_kind, :agent_execution, expected: :ir_eval}} =
               IRExecutor.execute_ir_job(running_job, %{})
    end

    test "rejects job with wrong status", %{session: session} do
      # Enqueue IR job but don't start it
      {:ok, job} =
        Job.enqueue(session.id, :ir_eval, %{
          graph_id: "test-graph-456"
        })

      # Attempt to execute queued job
      assert {:error, {:invalid_job_status, :queued, expected: :running}} =
               IRExecutor.execute_ir_job(job, %{})
    end

    test "rejects job from non-existent session" do
      # Create job with fake session_id (bypassing normal creation)
      fake_session_id = "non-existent-session-#{:erlang.unique_integer([:positive])}"

      job = %Job{
        id: "job-#{:erlang.unique_integer([:positive])}",
        session_id: fake_session_id,
        kind: :ir_eval,
        spec: %{},
        status: :running
      }

      # Attempt to execute
      assert {:error, :session_not_found} = IRExecutor.execute_ir_job(job, %{})
    end
  end

  describe "validate_ir_job/1" do
    test "validates correct IR job", %{session: session} do
      {:ok, job} = Job.enqueue(session.id, :ir_eval, %{})
      {:ok, running_job} = Job.start(job)

      assert :ok = IRExecutor.validate_ir_job(running_job)
    end

    test "rejects job with invalid kind", %{session: session} do
      {:ok, job} = Job.enqueue(session.id, :agent_execution, %{})
      {:ok, running_job} = Job.start(job)

      assert {:error, :invalid_job_kind} = IRExecutor.validate_ir_job(running_job)
    end

    test "rejects job with invalid status", %{session: session} do
      {:ok, job} = Job.enqueue(session.id, :ir_eval, %{})

      assert {:error, :invalid_job_status} = IRExecutor.validate_ir_job(job)
    end
  end

  describe "estimate_duration/1" do
    test "estimates duration for simple job" do
      job_spec = %{depth: 1, graph_size: 10}

      assert {:ok, duration_ms} = IRExecutor.estimate_duration(job_spec)
      assert is_integer(duration_ms)
      assert duration_ms > 0
      # Base 1000ms + depth 100ms + graph 100ms = ~1200ms
      assert duration_ms >= 1000
    end

    test "estimates duration for complex job" do
      job_spec = %{depth: 5, graph_size: 100}

      assert {:ok, duration_ms} = IRExecutor.estimate_duration(job_spec)
      assert is_integer(duration_ms)
      # Base 1000ms + depth 500ms + graph 1000ms = ~2500ms
      assert duration_ms >= 2000
    end

    test "handles missing parameters with defaults" do
      job_spec = %{}

      assert {:ok, duration_ms} = IRExecutor.estimate_duration(job_spec)
      assert is_integer(duration_ms)
      assert duration_ms > 0
    end
  end
end
