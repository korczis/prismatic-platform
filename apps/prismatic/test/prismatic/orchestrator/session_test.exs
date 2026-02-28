defmodule Prismatic.Orchestrator.SessionTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.Session

  describe "Session.new/3" do
    test "creates session with deterministic ID" do
      request = %{type: "ir_analysis", payload: %{target: "example.com"}}
      metadata = %{priority: :high}
      context = %{user: "analyst"}

      session1 = Session.new(request, metadata, context)
      session2 = Session.new(request, metadata, context)

      # Same request should generate same session ID
      assert session1.id == session2.id
      assert String.starts_with?(session1.id, "session-")
    end

    test "creates session with required fields" do
      request = %{type: "ir_analysis", payload: %{}}
      metadata = %{}
      context = %{}

      session = Session.new(request, metadata, context)

      assert session.id
      assert session.created_at
      assert session.metadata == metadata
      assert session.context == context
      assert session.status == :pending
      assert session.sequence == 0
    end

    test "truncates timestamp to seconds for determinism" do
      request = %{type: "test", payload: %{}}
      session = Session.new(request, %{}, %{})

      # Timestamp should have zero microseconds
      assert session.created_at.microsecond == {0, 0}
    end
  end

  describe "Session.update_status/2" do
    setup do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      {:ok, session: session}
    end

    test "updates status to running", %{session: session} do
      updated = Session.update_status(session, :running)

      assert updated.status == :running
      assert updated.completed_at == nil
    end

    test "updates status to completed with timestamp", %{session: session} do
      updated = Session.update_status(session, :completed)

      assert updated.status == :completed
      assert updated.completed_at != nil
    end

    test "updates status to failed with timestamp", %{session: session} do
      updated = Session.update_status(session, :failed)

      assert updated.status == :failed
      assert updated.completed_at != nil
    end

    test "updates status to cancelled with timestamp", %{session: session} do
      updated = Session.update_status(session, :cancelled)

      assert updated.status == :cancelled
      assert updated.completed_at != nil
    end
  end

  describe "Session.complete/1" do
    test "marks session as completed" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      completed = Session.complete(session)

      assert completed.status == :completed
      assert completed.completed_at != nil
      assert DateTime.compare(completed.completed_at, session.created_at) in [:gt, :eq]
    end
  end

  describe "Session.fail/2" do
    test "marks session as failed with error" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      error = {:timeout, "Operation timed out"}
      failed = Session.fail(session, error)

      assert failed.status == :failed
      assert failed.completed_at != nil
      assert failed.error == error
    end
  end

  describe "Session.cancel/1" do
    test "marks session as cancelled" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      cancelled = Session.cancel(session)

      assert cancelled.status == :cancelled
      assert cancelled.completed_at != nil
    end
  end

  describe "Session.increment_job_count/1" do
    test "increments job count and sequence" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})

      updated = Session.increment_job_count(session)

      assert updated.job_count == 1
      assert updated.sequence == 1

      updated2 = Session.increment_job_count(updated)
      assert updated2.job_count == 2
      assert updated2.sequence == 2
    end
  end

  describe "Session.increment_artifact_count/1" do
    test "increments artifact count and sequence" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})

      updated = Session.increment_artifact_count(session)

      assert updated.artifact_count == 1
      assert updated.sequence == 1
    end
  end

  describe "Session.summary/1" do
    test "returns session summary" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      summary = Session.summary(session)

      assert summary.id == session.id
      assert summary.status == :pending
      assert summary.job_count == 0
      assert summary.artifact_count == 0
      assert summary.sequence == 0
      assert summary.created_at == session.created_at
      assert summary.completed_at == nil
      assert summary.duration_ms == nil
    end

    test "calculates duration for completed session" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      completed = Session.complete(session)

      summary = Session.summary(completed)

      assert summary.duration_ms != nil
      assert summary.duration_ms >= 0
    end
  end

  describe "Session.validate/1" do
    test "validates correct session" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      assert Session.validate(session) == :ok
    end

    test "rejects completed session without timestamp" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      invalid = %{session | status: :completed, completed_at: nil}

      assert {:error, :completed_without_timestamp} = Session.validate(invalid)
    end

    test "rejects failed session without error" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      invalid = %{session | status: :failed, error: nil}

      assert {:error, :failed_without_error} = Session.validate(invalid)
    end

    test "rejects invalid timestamp order" do
      session = Session.new(%{type: "test", payload: %{}}, %{}, %{})
      # Create invalid state with completion before creation
      past = DateTime.add(session.created_at, -3600, :second)
      invalid = %{session | status: :completed, completed_at: past}

      assert {:error, :invalid_timestamp_order} = Session.validate(invalid)
    end
  end
end
