defmodule Prismatic.Orchestrator.EventWriterBlackboardIntegrationTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.{EventWriter, BlackboardFrames}

  setup do
    # Start EventWriter for integration tests
    {:ok, _pid} = start_supervised(EventWriter)

    # Unique session ID for each test
    session_id = "test-session-#{:rand.uniform(100_000)}"

    %{session_id: session_id}
  end

  describe "EventWriter + BlackboardFrames integration" do
    test "write_event creates corresponding Blackboard frame", %{session_id: session_id} do
      # Write event via EventWriter
      :ok =
        EventWriter.write_event(:session_started, session_id, %{
          metadata: %{type: "ir_analysis"},
          context: %{user: "test"}
        })

      # Verify frame was created in Blackboard
      {:ok, frames} = BlackboardFrames.get_session_frames(session_id)
      assert length(frames) == 1

      frame = hd(frames)
      assert frame.session_id == session_id
      assert frame.event_type == :session_started
      assert frame.seq == 1
      assert frame.data.metadata.type == "ir_analysis"
      assert frame.data.context.user == "test"
    end

    test "multiple events create multiple frames in sequence", %{session_id: session_id} do
      # Write sequence of events
      :ok = EventWriter.write_event(:session_started, session_id, %{})
      :ok = EventWriter.write_event(:job_started, session_id, %{job_id: "job-1"})

      :ok =
        EventWriter.write_event(:job_completed, session_id, %{job_id: "job-1", result: :success})

      :ok = EventWriter.write_event(:session_completed, session_id, %{})

      # Verify frames
      {:ok, frames} = BlackboardFrames.get_session_frames(session_id)
      assert length(frames) == 4

      event_types = Enum.map(frames, & &1.event_type)
      assert event_types == [:session_started, :job_started, :job_completed, :session_completed]

      # Verify sequence numbers
      seqs = Enum.map(frames, & &1.seq)
      assert seqs == [1, 2, 3, 4]
    end

    test "latest frame pointer is updated correctly", %{session_id: session_id} do
      # Write events
      :ok = EventWriter.write_event(:session_started, session_id, %{})
      :ok = EventWriter.write_event(:job_started, session_id, %{job_id: "job-1"})

      # Check latest frame
      {:ok, latest} = BlackboardFrames.get_latest_frame(session_id)
      assert latest.event_type == :job_started
      assert latest.seq == 2

      # Write another event
      :ok = EventWriter.write_event(:job_completed, session_id, %{job_id: "job-1"})

      # Latest frame should update
      {:ok, updated_latest} = BlackboardFrames.get_latest_frame(session_id)
      assert updated_latest.event_type == :job_completed
      assert updated_latest.seq == 3
    end

    test "frame broadcasts work with subscriptions", %{session_id: session_id} do
      # Subscribe to session frames
      :ok = BlackboardFrames.subscribe_to_session_frames(session_id)

      # Write event
      :ok = EventWriter.write_event(:session_started, session_id, %{test: true})

      # Should receive broadcast
      assert_receive {:frame_update, frame}, 100
      assert frame.session_id == session_id
      assert frame.event_type == :session_started
      assert frame.data.test == true
    end

    test "frames are created successfully for all events", %{session_id: session_id} do
      # Write valid event
      :ok = EventWriter.write_event(:session_started, session_id, %{valid: true})

      # Frame should be created successfully
      {:ok, frames} = BlackboardFrames.get_session_frames(session_id)
      assert length(frames) >= 1

      # Latest frame should match the event
      {:ok, latest} = BlackboardFrames.get_latest_frame(session_id)
      assert latest.event_type == :session_started
      assert latest.data.valid == true
    end

    test "concurrent event writes create frames correctly", %{session_id: session_id} do
      # Write events concurrently from multiple processes
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            EventWriter.write_event(:job_started, session_id, %{job_seq: i})
          end)
        end

      # Wait for all writes
      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))

      # Verify frames
      {:ok, frames} = BlackboardFrames.get_session_frames(session_id)
      assert length(frames) == 10

      # All frames should have unique sequence numbers
      seqs = Enum.map(frames, & &1.seq)
      assert length(Enum.uniq(seqs)) == 10
    end
  end

  describe "performance characteristics" do
    test "frame creation adds <1ms overhead to event writing", %{session_id: session_id} do
      # Measure event writing time
      start_time = System.monotonic_time(:microsecond)

      for i <- 1..100 do
        EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      end_time = System.monotonic_time(:microsecond)
      duration_us = end_time - start_time
      avg_per_event = duration_us / 100

      # Should be <1000μs (1ms) per event including frame creation
      assert avg_per_event < 1000,
             "Average time per event+frame: #{avg_per_event}μs (expected <1000μs)"

      # Verify all frames were created
      {:ok, frames} = BlackboardFrames.get_session_frames(session_id)
      assert length(frames) == 100
    end

    test "frame queries are fast even with many events", %{session_id: session_id} do
      # Create 1000 events
      for i <- 1..1000 do
        EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      # Measure query time
      query_start = System.monotonic_time(:millisecond)
      {:ok, frames} = BlackboardFrames.get_session_frames(session_id)
      query_end = System.monotonic_time(:millisecond)
      query_duration = query_end - query_start

      assert length(frames) == 1000
      # Should complete in <5ms for 1000 frames
      assert query_duration < 5, "Query took #{query_duration}ms for 1000 frames"

      # Latest frame query should be instant
      latest_start = System.monotonic_time(:millisecond)
      {:ok, latest} = BlackboardFrames.get_latest_frame(session_id)
      latest_end = System.monotonic_time(:millisecond)
      latest_duration = latest_end - latest_start

      assert latest.seq == 1000
      assert latest_duration < 1, "Latest frame query took #{latest_duration}ms"
    end
  end

  describe "real-world orchestrator scenarios" do
    test "complete session lifecycle creates proper frame trail", %{session_id: session_id} do
      # Session started
      :ok =
        EventWriter.write_event(:session_started, session_id, %{
          metadata: %{type: "ir_analysis", priority: :high}
        })

      # Job 1: IR analysis
      :ok =
        EventWriter.write_event(:job_started, session_id, %{
          job_id: "job-1",
          type: :ir_analysis,
          payload: %{target: "example.com"}
        })

      :ok =
        EventWriter.write_event(:artifact_created, session_id, %{
          job_id: "job-1",
          artifact_id: "artifact-1",
          type: :ir_result
        })

      :ok =
        EventWriter.write_event(:job_completed, session_id, %{
          job_id: "job-1",
          duration_ms: 1234
        })

      # Job 2: PVM workflow
      :ok =
        EventWriter.write_event(:job_started, session_id, %{
          job_id: "job-2",
          type: :pvm_workflow
        })

      :ok =
        EventWriter.write_event(:artifact_created, session_id, %{
          job_id: "job-2",
          artifact_id: "artifact-2",
          type: :pvm_result
        })

      :ok =
        EventWriter.write_event(:job_completed, session_id, %{
          job_id: "job-2",
          duration_ms: 5678
        })

      # Session completed
      :ok =
        EventWriter.write_event(:session_completed, session_id, %{
          total_duration_ms: 6912,
          jobs_completed: 2,
          artifacts_created: 2
        })

      # Verify complete frame trail
      {:ok, frames} = BlackboardFrames.get_session_frames(session_id)
      assert length(frames) == 8

      expected_types = [
        :session_started,
        :job_started,
        :artifact_created,
        :job_completed,
        :job_started,
        :artifact_created,
        :job_completed,
        :session_completed
      ]

      assert Enum.map(frames, & &1.event_type) == expected_types

      # Verify latest frame
      {:ok, latest} = BlackboardFrames.get_latest_frame(session_id)
      assert latest.event_type == :session_completed
      assert latest.data.jobs_completed == 2
    end

    test "failed job creates proper error frames", %{session_id: session_id} do
      :ok = EventWriter.write_event(:session_started, session_id, %{})

      :ok =
        EventWriter.write_event(:job_started, session_id, %{
          job_id: "job-1",
          type: :ir_analysis
        })

      :ok =
        EventWriter.write_event(:job_failed, session_id, %{
          job_id: "job-1",
          error: "timeout",
          error_details: %{reason: "IR Engine timeout after 30s"}
        })

      :ok =
        EventWriter.write_event(:session_failed, session_id, %{
          error: "job failure",
          failed_jobs: ["job-1"]
        })

      {:ok, frames} = BlackboardFrames.get_session_frames(session_id)
      assert length(frames) == 4

      # Find failure frames
      job_failed_frame = Enum.find(frames, &(&1.event_type == :job_failed))
      assert job_failed_frame.data.error == "timeout"

      session_failed_frame = Enum.find(frames, &(&1.event_type == :session_failed))
      assert session_failed_frame.data.failed_jobs == ["job-1"]
    end
  end
end
