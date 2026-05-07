defmodule Prismatic.Blackboard.TypesTest do
  @moduledoc """
  Basic tests for Blackboard domain types to verify core functionality.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Blackboard.Types.{Activation, Event, Frame, Transcript}

  describe "Frame" do
    test "creates a new frame with default metadata" do
      frame = Frame.new("test-frame-001", :raw, :user_input, %{text: "Hello, world!"}, [:greeting])

      assert frame.id == "test-frame-001"
      assert frame.level == :raw
      assert frame.type == :user_input
      assert frame.slots == %{text: "Hello, world!"}
      assert frame.tags == [:greeting]
      assert frame.meta.version == 1
      assert is_struct(frame.meta.created_at, DateTime)
      assert is_struct(frame.meta.updated_at, DateTime)
    end

    test "validates frame structure" do
      valid_frame = Frame.new("valid", :raw, :input, %{})
      assert Frame.validate(valid_frame) == :ok

      invalid_frame = %Frame{id: "", level: :raw, type: :input, slots: %{}, meta: %{}}
      assert {:error, :invalid_id} = Frame.validate(invalid_frame)
    end

    test "updates frame slots" do
      frame = Frame.new("test", :raw, :input, %{old: "value"})
      updated = Frame.update_slots(frame, %{new: "data"}, "test-source")

      assert updated.slots == %{old: "value", new: "data"}
      assert updated.meta.version == 2
      assert DateTime.compare(updated.meta.updated_at, frame.meta.updated_at) == :gt
    end
  end

  describe "Activation" do
    test "creates a new activation" do
      activation = Activation.new("act-001", :test_ks, ["frame-001"], 100)

      assert activation.id == "act-001"
      assert activation.ks_id == :test_ks
      assert activation.frame_refs == ["frame-001"]
      assert activation.salience == 100
      assert activation.status == :queued
      assert activation.attempt == 1
    end

    test "marks activation as started" do
      activation = Activation.new("act-001", :test_ks, [], 100)
      started = Activation.mark_started(activation)

      assert started.status == :active
      assert is_struct(started.started_at, DateTime)
    end

    test "marks activation as completed with results" do
      activation = Activation.new("act-001", :test_ks, [], 100)
      |> Activation.mark_started()

      result_frame = Frame.new("result-001", :features, :output, %{data: "processed"})
      completed = Activation.mark_completed(activation, [result_frame])

      assert completed.status == :completed
      assert is_struct(completed.completed_at, DateTime)
      assert length(completed.results) == 1
      assert hd(completed.results).id == "result-001"
    end

    test "marks activation as failed" do
      activation = Activation.new("act-001", :test_ks, [], 100)
      |> Activation.mark_started()

      failed = Activation.mark_failed(activation, :timeout)

      assert failed.status == :failed
      assert failed.error == :timeout
      assert is_struct(failed.completed_at, DateTime)
    end

    test "retries failed activation" do
      activation = Activation.new("act-001", :test_ks, [], 100)
      retried = Activation.retry(activation)

      assert retried.attempt == 2
      assert retried.status == :queued
      assert retried.started_at == nil
      assert retried.completed_at == nil
      assert retried.error == nil
    end
  end

  describe "Transcript" do
    test "creates a new transcript with random seed" do
      transcript = Transcript.new("transcript-001")

      assert transcript.id == "transcript-001"
      assert is_integer(transcript.seed)
      assert is_struct(transcript.run_at, DateTime)
      assert transcript.steps == []
      assert transcript.checksums == %{}
    end

    test "creates transcript with specific seed" do
      transcript = Transcript.new("transcript-001", 12_345)

      assert transcript.seed == 12_345
    end

    test "adds steps to transcript" do
      transcript = Transcript.new("transcript-001")
      step = %{
        step_number: 1,
        activation_id: "act-001",
        frames_before: [],
        frames_after: [],
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        duration_ms: 100,
        checksum: "abc123"
      }

      updated = Transcript.add_step(transcript, step)

      assert length(updated.steps) == 1
      assert hd(updated.steps).step_number == 1
    end

    test "calculates deterministic checksum" do
      transcript1 = Transcript.new("transcript-001", 12_345)
      transcript2 = Transcript.new("transcript-001", 12_345)

      checksum1 = Transcript.calculate_checksum(transcript1)
      checksum2 = Transcript.calculate_checksum(transcript2)

      assert checksum1 == checksum2
      assert is_binary(checksum1)
      assert byte_size(checksum1) == 64  # SHA256 hex encoding
    end
  end

  describe "Event" do
    test "creates a new event with timestamp" do
      event = Event.new(:frame_created, %{frame_id: "f1"})

      assert event.type == :frame_created
      assert event.frame_id == "f1"
      assert is_struct(event.timestamp, DateTime)
      assert event.metadata == %{frame_id: "f1"}
    end

    test "creates event without metadata" do
      event = Event.new(:activation_started)

      assert event.type == :activation_started
      assert event.frame_id == nil
      assert event.activation_id == nil
      assert event.metadata == %{}
    end
  end
end
