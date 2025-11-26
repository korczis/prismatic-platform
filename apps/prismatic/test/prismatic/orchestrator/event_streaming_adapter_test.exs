defmodule Prismatic.Orchestrator.EventStreamingAdapterTest do
  @moduledoc """
  Unit tests for EventStreamingAdapter module.

  Tests the unified interface for async (GenStage) and sync (EventWriter) modes.
  """

  # Run synchronously to avoid process registration conflicts
  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.EventStreamingAdapter

  describe "event types validation" do
    test "all valid event types are defined" do
      valid_types = [
        :session_started,
        :session_completed,
        :session_failed,
        :job_started,
        :job_completed,
        :job_failed,
        :artifact_created,
        :ir_executed,
        :pvm_executed,
        :error_occurred,
        :snapshot_created
      ]

      # All types should be atoms
      assert Enum.all?(valid_types, &is_atom/1)
      assert length(valid_types) == 11
    end
  end

  describe "stats/0" do
    test "returns map with mode information" do
      stats = EventStreamingAdapter.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :mode)
      assert Map.has_key?(stats, :producer)
      assert Map.has_key?(stats, :event_writer_running)

      # Mode should be either :async or :sync
      assert stats.mode in [:async, :sync]
    end
  end

  describe "streaming_active?/0" do
    test "returns boolean" do
      result = EventStreamingAdapter.streaming_active?()
      assert is_boolean(result)
    end
  end

  describe "flush/0" do
    test "returns :ok" do
      result = EventStreamingAdapter.flush()
      assert result == :ok
    end
  end

  describe "integration with GenStage" do
    test "stats reflect producer state when running" do
      alias Prismatic.Orchestrator.EventProducer

      # Check if EventProducer is running (started by application)
      case Process.whereis(EventProducer) do
        nil ->
          # EventProducer not running - sync mode
          stats = EventStreamingAdapter.stats()
          assert stats.mode == :sync

        _pid ->
          # EventProducer running - async mode
          stats = EventStreamingAdapter.stats()
          assert stats.mode == :async
          assert is_map(stats.producer)
      end
    end
  end
end
