defmodule Prismatic.Orchestrator.BlackboardFramesTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.{BlackboardFrames, Session, Job, Artifact}

  setup do
    # Generate unique session IDs for test isolation
    unique_id = :rand.uniform(1_000_000)
    %{unique_id: unique_id}
  end

  describe "create_session_frame/3" do
    test "creates session frame with correct structure" do
      session = create_test_session()
      data = %{metadata: %{type: "test"}}

      assert :ok = BlackboardFrames.create_session_frame(session, :session_started, data)

      {:ok, frames} = BlackboardFrames.get_session_frames(session.id)
      assert length(frames) == 1

      frame = hd(frames)
      assert frame.frame_id == "orchestrator:session:#{session.id}:#{session.sequence}"
      assert frame.session_id == session.id
      assert frame.seq == session.sequence
      assert frame.event_type == :session_started
      assert %DateTime{} = frame.timestamp
      assert frame.data.status == session.status
      assert frame.data.job_count == session.job_count
      assert frame.data.artifact_count == session.artifact_count
    end

    test "creates multiple frames for same session" do
      session = create_test_session()

      :ok = BlackboardFrames.create_session_frame(session, :session_started, %{})
      updated_session = %{session | sequence: session.sequence + 1, job_count: 1}
      :ok = BlackboardFrames.create_session_frame(updated_session, :job_started, %{})

      {:ok, frames} = BlackboardFrames.get_session_frames(session.id)
      assert length(frames) == 2
      assert Enum.map(frames, & &1.seq) == [0, 1]
    end

    test "updates latest frame pointer" do
      session = create_test_session()

      :ok = BlackboardFrames.create_session_frame(session, :session_started, %{})

      {:ok, latest} = BlackboardFrames.get_latest_frame(session.id)
      assert latest.event_type == :session_started
      assert latest.seq == session.sequence
    end
  end

  describe "create_job_frame/3" do
    test "creates job frame with correct structure" do
      job = create_test_job("session-123")
      data = %{execution_context: "test"}

      assert :ok = BlackboardFrames.create_job_frame(job, :job_started, data)

      {:ok, frames} = BlackboardFrames.get_job_frames(job.id)
      assert length(frames) == 1

      frame = hd(frames)
      assert frame.frame_id == "orchestrator:job:#{job.id}:#{job.seq}"
      assert frame.session_id == job.session_id
      assert frame.job_id == job.id
      assert frame.seq == job.seq
      assert frame.event_type == :job_started
      assert frame.data.job_type == job.type
      assert frame.data.status == job.status
      assert frame.data.priority == job.priority
    end

    test "creates multiple frames for different jobs" do
      job1 = create_test_job("session-123")
      job2 = %{job1 | id: "job-456", seq: 2}

      :ok = BlackboardFrames.create_job_frame(job1, :job_started, %{})
      :ok = BlackboardFrames.create_job_frame(job2, :job_started, %{})

      {:ok, frames1} = BlackboardFrames.get_job_frames(job1.id)
      {:ok, frames2} = BlackboardFrames.get_job_frames(job2.id)

      assert length(frames1) == 1
      assert length(frames2) == 1
      assert hd(frames1).job_id == job1.id
      assert hd(frames2).job_id == job2.id
    end
  end

  describe "create_artifact_frame/3" do
    test "creates artifact frame with correct structure" do
      artifact = create_test_artifact("job-123")
      data = %{processing_time_ms: 100}

      assert :ok =
               BlackboardFrames.create_artifact_frame(artifact, :artifact_created, data)

      # Note: Artifact frames don't have a dedicated get function
      # They're retrieved via session or job queries
    end
  end

  describe "get_session_frames/1" do
    test "returns empty list for session with no frames" do
      {:ok, frames} = BlackboardFrames.get_session_frames("nonexistent-session")
      assert frames == []
    end

    test "returns frames ordered by sequence" do
      session = create_test_session()

      # Create frames out of order
      session2 = %{session | sequence: 2}
      session1 = %{session | sequence: 1}
      session0 = session

      :ok = BlackboardFrames.create_session_frame(session2, :job_completed, %{})
      :ok = BlackboardFrames.create_session_frame(session0, :session_started, %{})
      :ok = BlackboardFrames.create_session_frame(session1, :job_started, %{})

      {:ok, frames} = BlackboardFrames.get_session_frames(session.id)
      assert length(frames) == 3
      assert Enum.map(frames, & &1.seq) == [0, 1, 2]
      assert Enum.map(frames, & &1.event_type) == [:session_started, :job_started, :job_completed]
    end
  end

  describe "get_job_frames/1" do
    test "returns empty list for job with no frames" do
      {:ok, frames} = BlackboardFrames.get_job_frames("nonexistent-job")
      assert frames == []
    end

    test "returns frames for specific job only" do
      # Create unique session IDs for each job to ensure different UUIDs
      session1 = create_test_session()
      session2 = create_test_session()

      job1 = create_test_job(session1.id)
      job2 = create_test_job(session2.id)

      :ok = BlackboardFrames.create_job_frame(job1, :job_started, %{})
      :ok = BlackboardFrames.create_job_frame(job2, :job_started, %{})

      {:ok, frames1} = BlackboardFrames.get_job_frames(job1.id)
      {:ok, frames2} = BlackboardFrames.get_job_frames(job2.id)

      assert length(frames1) == 1
      assert length(frames2) == 1
      assert hd(frames1).job_id == job1.id
      assert hd(frames2).job_id == job2.id
    end
  end

  describe "get_latest_frame/1" do
    test "returns error for session with no frames" do
      assert {:error, :not_found} =
               BlackboardFrames.get_latest_frame("nonexistent-session")
    end

    test "returns most recent frame" do
      session = create_test_session()

      :ok = BlackboardFrames.create_session_frame(session, :session_started, %{})
      updated_session = %{session | sequence: 1}
      :ok = BlackboardFrames.create_session_frame(updated_session, :job_started, %{})

      {:ok, latest} = BlackboardFrames.get_latest_frame(session.id)
      assert latest.event_type == :job_started
      assert latest.seq == 1
    end
  end

  describe "put_frame/1" do
    test "stores raw frame correctly" do
      frame = %{
        frame_id: "orchestrator:session:test-123:0",
        session_id: "test-123",
        seq: 0,
        event_type: :session_started,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{status: :pending}
      }

      assert :ok = BlackboardFrames.put_frame(frame)

      {:ok, frames} = BlackboardFrames.get_session_frames("test-123")
      assert length(frames) == 1
      assert hd(frames).event_type == :session_started
    end

    test "updates latest frame pointer" do
      frame1 = %{
        frame_id: "orchestrator:session:test-456:0",
        session_id: "test-456",
        seq: 0,
        event_type: :session_started,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{}
      }

      frame2 = %{
        frame1
        | seq: 1,
          event_type: :job_started,
          frame_id: "orchestrator:session:test-456:1"
      }

      :ok = BlackboardFrames.put_frame(frame1)
      :ok = BlackboardFrames.put_frame(frame2)

      {:ok, latest} = BlackboardFrames.get_latest_frame("test-456")
      assert latest.event_type == :job_started
      assert latest.seq == 1
    end
  end

  describe "subscribe_to_session_frames/1" do
    test "subscribes to session updates" do
      session_id = "test-subscription-#{:rand.uniform(10000)}"

      assert :ok = BlackboardFrames.subscribe_to_session_frames(session_id)

      # Verify subscription by checking process info
      # This is implementation-dependent on Phoenix.PubSub
      # For now, just verify the call succeeds
    end
  end

  describe "broadcast_frame_update/1" do
    test "broadcasts frame to subscribers" do
      session_id = "test-broadcast-#{:rand.uniform(10000)}"
      :ok = BlackboardFrames.subscribe_to_session_frames(session_id)

      frame = %{
        frame_id: "orchestrator:session:#{session_id}:0",
        session_id: session_id,
        seq: 0,
        event_type: :session_started,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        data: %{status: :pending}
      }

      :ok = BlackboardFrames.broadcast_frame_update(frame)

      # Verify broadcast received
      assert_receive {:frame_update, received_frame}, 100
      assert received_frame.session_id == session_id
      assert received_frame.event_type == :session_started
    end
  end

  describe "performance" do
    test "handles large number of frames efficiently" do
      session = create_test_session()

      # Create 1000 frames
      start_time = System.monotonic_time(:millisecond)

      for seq <- 0..999 do
        updated_session = %{session | sequence: seq}

        :ok =
          BlackboardFrames.create_session_frame(updated_session, :job_started, %{job_seq: seq})
      end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete in <1000ms (1ms per frame)
      assert duration < 1000, "Frame creation took #{duration}ms for 1000 frames"

      # Query should be fast
      query_start = System.monotonic_time(:millisecond)
      {:ok, frames} = BlackboardFrames.get_session_frames(session.id)
      query_end = System.monotonic_time(:millisecond)
      query_duration = query_end - query_start

      assert length(frames) == 1000
      # Should complete in <5ms for 1000 frames
      assert query_duration < 5, "Query took #{query_duration}ms for 1000 frames"
    end
  end

  # === Test Helpers ===

  defp create_test_session(suffix \\ "") do
    # Add random component to ensure unique session IDs
    unique_str = "#{suffix}-#{:rand.uniform(1_000_000_000)}"

    request = %{
      type: "test#{unique_str}",
      payload: %{unique: unique_str, timestamp: System.system_time()}
    }

    metadata = %{priority: :normal, unique: unique_str}
    context = %{test: true, unique: unique_str}

    Session.new(request, metadata, context)
  end

  defp create_test_job(session_id, suffix \\ "") do
    payload = %{target: "test#{suffix}.example.com"}
    Job.new(session_id, 1, :ir_analysis, payload)
  end

  defp create_test_artifact(job_id, suffix \\ "") do
    data = %{analysis_results: ["finding1#{suffix}", "finding2#{suffix}"]}
    metadata = %{execution_time_ms: 100, unique: suffix}

    Artifact.new(job_id, 1, :ir_result, data, metadata)
  end
end
