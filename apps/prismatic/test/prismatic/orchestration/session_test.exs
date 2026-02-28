defmodule Prismatic.Orchestration.SessionTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestration.Session

  describe "start/1" do
    test "transitions new session to running" do
      session = %Session{
        id: "test-session-1",
        status: :new,
        started_at: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: %{test: true}
      }

      assert {:ok, started_session} = Session.start(session)
      assert started_session.status == :running
      assert started_session.id == session.id
      assert started_session.metadata == session.metadata
    end

    test "rejects invalid status transitions" do
      session = %Session{
        id: "test-session-2",
        status: :completed,
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:error, {:invalid_transition, :completed, :running}} = Session.start(session)
    end
  end

  describe "complete/2" do
    test "transitions running session to completed with metadata" do
      session = %Session{
        id: "test-session-3",
        status: :running,
        started_at: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: %{initial: true}
      }

      completion_metadata = %{results_count: 5, duration: 1000}

      assert {:ok, completed_session} = Session.complete(session, completion_metadata)
      assert completed_session.status == :completed
      assert not is_nil(completed_session.finished_at)
      assert completed_session.metadata.initial == true
      assert completed_session.metadata.results_count == 5
    end

    test "rejects invalid status transitions" do
      session = %Session{
        id: "test-session-4",
        status: :new,
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:error, {:invalid_transition, :new, :completed}} =
               Session.complete(session, %{})
    end
  end

  describe "fail/2" do
    test "transitions running session to failed with error metadata" do
      session = %Session{
        id: "test-session-5",
        status: :running,
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      error_metadata = %{error_type: "timeout", details: "Agent failed to respond"}

      assert {:ok, failed_session} = Session.fail(session, error_metadata)
      assert failed_session.status == :failed
      assert not is_nil(failed_session.finished_at)
      assert failed_session.metadata.error.error_type == "timeout"
    end

    test "allows transition from new to failed" do
      session = %Session{
        id: "test-session-6",
        status: :new,
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, failed_session} = Session.fail(session, %{reason: "validation_failed"})
      assert failed_session.status == :failed
    end

    test "rejects invalid status transitions" do
      session = %Session{
        id: "test-session-7",
        status: :completed,
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:error, {:invalid_transition, :completed, :failed}} =
               Session.fail(session, %{})
    end
  end

  describe "attach_metadata/2" do
    test "merges new metadata with existing" do
      session = %Session{
        id: "test-session-8",
        status: :running,
        started_at: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: %{existing: "value", count: 1}
      }

      new_metadata = %{count: 2, new_field: "added"}

      assert {:ok, updated_session} = Session.attach_metadata(session, new_metadata)
      assert updated_session.metadata.existing == "value"
      assert updated_session.metadata.count == 2
      assert updated_session.metadata.new_field == "added"
    end

    test "handles nil metadata" do
      session = %Session{
        id: "test-session-9",
        status: :running,
        started_at: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: nil
      }

      new_metadata = %{first: "value"}

      assert {:ok, updated_session} = Session.attach_metadata(session, new_metadata)
      assert updated_session.metadata.first == "value"
    end
  end

  describe "invariants" do
    test "enforces required fields" do
      assert_raise ArgumentError, fn ->
        %Session{}
      end
    end

    test "completed status must have finished_at" do
      # This test verifies the business logic invariant
      session = %Session{
        id: "test-session-10",
        status: :running,
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, completed_session} = Session.complete(session, %{})
      assert not is_nil(completed_session.finished_at)
      assert completed_session.status == :completed
    end

    test "failed status must have finished_at" do
      session = %Session{
        id: "test-session-11",
        status: :running,
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, failed_session} = Session.fail(session, %{error: "test"})
      assert not is_nil(failed_session.finished_at)
      assert failed_session.status == :failed
    end
  end

  describe "list_jobs/1" do
    test "returns empty list for now" do
      session = %Session{
        id: "test-session-12",
        status: :running,
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert {:ok, jobs} = Session.list_jobs(session)
      assert jobs == []
    end
  end
end
