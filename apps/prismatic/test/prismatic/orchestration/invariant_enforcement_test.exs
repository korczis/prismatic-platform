defmodule Prismatic.Orchestration.InvariantEnforcementTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.{Session, Job, Artifact}
  alias Prismatic.SessionContext

  setup do
    # Initialize storage
    Job.init_storage()
    Artifact.init_storage()

    on_exit(fn ->
      # Cleanup: Clear ETS tables
      :ets.delete_all_objects(:orchestration_jobs)
      :ets.delete_all_objects(:orchestration_jobs_by_session)
      :ets.delete_all_objects(:orchestration_artifacts)
      :ets.delete_all_objects(:orchestration_artifacts_by_session)
      :ets.delete_all_objects(:orchestration_artifacts_by_job)
    end)

    :ok
  end

  describe "Session→Job invariants" do
    test "Job.enqueue requires valid session_id" do
      # Attempt to create job with non-existent session
      fake_session_id = "non-existent-#{:erlang.unique_integer([:positive])}"

      assert {:error, :session_not_found} =
               Job.enqueue(fake_session_id, :agent_execution, %{})
    end

    test "Job.enqueue succeeds with valid session" do
      # Create valid session
      session_id = "test-session-#{:erlang.unique_integer([:positive])}"
      session_context = create_session_context(session_id)
      {:ok, _} = SessionContext.Store.save_session(session_context)

      session = %Session{
        id: session_id,
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, _started_session} = Session.start(session)

      # Now job creation should succeed
      assert {:ok, job} = Job.enqueue(session_id, :agent_execution, %{})
      assert job.session_id == session_id
      assert job.status == :queued
    end
  end

  describe "Session→Artifact invariants" do
    test "Artifact.emit requires valid session_id" do
      # Attempt to create artifact with non-existent session
      fake_session_id = "non-existent-#{:erlang.unique_integer([:positive])}"

      assert_raise ArgumentError, ~r/session_id .* does not exist/, fn ->
        Artifact.emit(fake_session_id, nil, :test_artifact, %{data: "test"}, [])
      end
    end

    test "Artifact.emit succeeds with valid session" do
      # Create valid session
      session_id = "test-session-#{:erlang.unique_integer([:positive])}"
      session_context = create_session_context(session_id)
      {:ok, _} = SessionContext.Store.save_session(session_context)

      session = %Session{
        id: session_id,
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, _started_session} = Session.start(session)

      # Now artifact creation should succeed
      assert {:ok, artifact} =
               Artifact.emit(session_id, nil, :test_artifact, %{data: "test"}, ["tag1"])

      assert artifact.session_id == session_id
      assert artifact.kind == :test_artifact
    end
  end

  describe "Job→Artifact invariants" do
    test "Artifact.emit requires valid job_id when provided" do
      # Create valid session first
      session_id = "test-session-#{:erlang.unique_integer([:positive])}"
      session_context = create_session_context(session_id)
      {:ok, _} = SessionContext.Store.save_session(session_context)

      session = %Session{
        id: session_id,
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, _started_session} = Session.start(session)

      # Attempt to create artifact with non-existent job_id
      fake_job_id = "non-existent-job-#{:erlang.unique_integer([:positive])}"

      assert_raise ArgumentError, ~r/job_id .* does not exist/, fn ->
        Artifact.emit(session_id, fake_job_id, :test_artifact, %{data: "test"}, [])
      end
    end

    test "Artifact.emit succeeds with valid job_id" do
      # Create valid session
      session_id = "test-session-#{:erlang.unique_integer([:positive])}"
      session_context = create_session_context(session_id)
      {:ok, _} = SessionContext.Store.save_session(session_context)

      session = %Session{
        id: session_id,
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, _started_session} = Session.start(session)

      # Create valid job
      {:ok, job} = Job.enqueue(session_id, :agent_execution, %{})

      # Now artifact creation with job_id should succeed
      assert {:ok, artifact} =
               Artifact.emit(session_id, job.id, :agent_result, %{result: "success"}, [])

      assert artifact.session_id == session_id
      assert artifact.job_id == job.id
    end

    test "Artifact.emit succeeds with nil job_id" do
      # Create valid session
      session_id = "test-session-#{:erlang.unique_integer([:positive])}"
      session_context = create_session_context(session_id)
      {:ok, _} = SessionContext.Store.save_session(session_context)

      session = %Session{
        id: session_id,
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, _started_session} = Session.start(session)

      # Artifact creation with nil job_id should succeed (session-level artifact)
      assert {:ok, artifact} =
               Artifact.emit(session_id, nil, :session_metric, %{metric: "value"}, [])

      assert artifact.session_id == session_id
      assert artifact.job_id == nil
    end
  end

  describe "Job lifecycle invariants" do
    test "Job.start only works on :queued jobs" do
      session_id = "test-session-#{:erlang.unique_integer([:positive])}"
      session_context = create_session_context(session_id)
      {:ok, _} = SessionContext.Store.save_session(session_context)

      session = %Session{
        id: session_id,
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, _started_session} = Session.start(session)

      {:ok, job} = Job.enqueue(session_id, :agent_execution, %{})

      # First start succeeds
      assert {:ok, running_job} = Job.start(job)
      assert running_job.status == :running

      # Second start fails
      assert {:error, {:invalid_transition, :running, :running}} = Job.start(running_job)
    end

    test "Job.complete only works on :running jobs" do
      session_id = "test-session-#{:erlang.unique_integer([:positive])}"
      session_context = create_session_context(session_id)
      {:ok, _} = SessionContext.Store.save_session(session_context)

      session = %Session{
        id: session_id,
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, _started_session} = Session.start(session)

      {:ok, job} = Job.enqueue(session_id, :agent_execution, %{})

      # Completing queued job fails
      assert {:error, {:invalid_transition, :queued, :completed}} = Job.complete(job, %{})

      # Start and complete succeeds
      {:ok, running_job} = Job.start(job)
      assert {:ok, completed_job} = Job.complete(running_job, %{})
      assert completed_job.status == :completed
    end

    test "Job.fail works on :queued and :running jobs" do
      session_id = "test-session-#{:erlang.unique_integer([:positive])}"
      session_context = create_session_context(session_id)
      {:ok, _} = SessionContext.Store.save_session(session_context)

      session = %Session{
        id: session_id,
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, _started_session} = Session.start(session)

      # Test failing queued job
      {:ok, job1} = Job.enqueue(session_id, :agent_execution, %{})
      assert {:ok, failed_job1} = Job.fail(job1, %{reason: "test failure"})
      assert failed_job1.status == :failed

      # Test failing running job
      {:ok, job2} = Job.enqueue(session_id, :agent_execution, %{})
      {:ok, running_job2} = Job.start(job2)
      assert {:ok, failed_job2} = Job.fail(running_job2, %{reason: "runtime error"})
      assert failed_job2.status == :failed
    end
  end

  describe "Session lifecycle invariants" do
    test "Session.start only works on :new sessions" do
      session = %Session{
        id: "test-session-#{:erlang.unique_integer([:positive])}",
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      # First start succeeds
      assert {:ok, running_session} = Session.start(session)
      assert running_session.status == :running

      # Second start fails
      assert {:error, {:invalid_transition, :running, :running}} = Session.start(running_session)
    end

    test "Session.complete only works on :running sessions" do
      session = %Session{
        id: "test-session-#{:erlang.unique_integer([:positive])}",
        status: :new,
        started_at: DateTime.utc_now(),
        metadata: %{}
      }

      # Completing new session fails
      assert {:error, {:invalid_transition, :new, :completed}} = Session.complete(session, %{})

      # Start and complete succeeds
      {:ok, running_session} = Session.start(session)
      assert {:ok, completed_session} = Session.complete(running_session, %{})
      assert completed_session.status == :completed
    end
  end

  # Helper Functions

  defp create_session_context(session_id) do
    %{
      id: session_id,
      investigation_type: :test,
      identifier: "test-#{session_id}",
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
  end
end
