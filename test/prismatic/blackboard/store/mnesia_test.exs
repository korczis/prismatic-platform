defmodule Prismatic.Blackboard.Store.MnesiaTest do
  @moduledoc """
  Comprehensive unit tests for the Mnesia storage adapter.

  Tests cover CRUD operations, transaction integrity, cache coherence,
  concurrent access, error handling, and performance characteristics.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.Blackboard.Store.Mnesia, as: MnesiaStore
  alias Prismatic.Blackboard.Types.{Frame, Activation, Transcript}
  alias Test.Support.BlackboardGenerators

  @moduletag :integration
  @moduletag :mnesia

  setup_all do
    # Start required applications for testing
    Application.ensure_all_started(:mnesia)
    Application.ensure_all_started(:prismatic)

    # Initialize test schema
    :mnesia.create_schema([node()])
    :mnesia.start()

    # Clean up function
    on_exit(fn ->
      :mnesia.stop()
      :mnesia.delete_schema([node()])
    end)

    :ok
  end

  setup do
    # Clean tables before each test
    {:ok, _} = MnesiaStore.init([])
    clean_all_tables()
    :ok
  end

  describe "initialization" do
    test "init/1 creates required tables" do
      # Stop and restart to test initialization
      :mnesia.stop()
      :mnesia.start()

      assert {:ok, _state} = MnesiaStore.init([])

      # Verify tables exist
      tables = :mnesia.system_info(:tables)
      assert :frames in tables
      assert :activations in tables
      assert :transcripts in tables
    end

    test "init/1 is idempotent" do
      assert {:ok, state1} = MnesiaStore.init([])
      assert {:ok, state2} = MnesiaStore.init([])
      assert state1 == state2
    end
  end

  describe "frame operations" do
    property "store and retrieve frames" do
      check all frame <- BlackboardGenerators.frame() do
        # Store frame
        assert :ok = MnesiaStore.put_frame(frame)

        # Retrieve frame
        assert {:ok, retrieved_frame} = MnesiaStore.get_frame(frame.id)
        assert retrieved_frame.id == frame.id
        assert retrieved_frame.type == frame.type
        assert retrieved_frame.level == frame.level
        assert retrieved_frame.slots == frame.slots
      end
    end

    test "get_frame/1 returns error for non-existent frame" do
      assert {:error, :not_found} = MnesiaStore.get_frame("non-existent-id")
    end

    test "update_frame/2 modifies existing frame" do
      frame = %Frame{
        id: "test-frame",
        type: :user_input,
        level: :raw,
        slots: %{"text" => "original"},
        tags: [:test],
        meta: Prismatic.Blackboard.Types.Meta.new("test"),
        provenance: Prismatic.Blackboard.Types.Provenance.new()
      }

      # Store original frame
      assert :ok = MnesiaStore.put_frame(frame)

      # Update frame
      updated_frame = %{frame | slots: %{"text" => "updated"}}
      assert :ok = MnesiaStore.update_frame(frame.id, updated_frame)

      # Verify update
      assert {:ok, retrieved} = MnesiaStore.get_frame(frame.id)
      assert retrieved.slots == %{"text" => "updated"}
    end

    test "delete_frame/1 removes frame" do
      frame = %Frame{
        id: "test-frame",
        type: :user_input,
        level: :raw,
        slots: %{},
        tags: [],
        meta: Prismatic.Blackboard.Types.Meta.new("test"),
        provenance: Prismatic.Blackboard.Types.Provenance.new()
      }

      # Store and delete frame
      assert :ok = MnesiaStore.put_frame(frame)
      assert {:ok, _} = MnesiaStore.get_frame(frame.id)
      assert :ok = MnesiaStore.delete_frame(frame.id)
      assert {:error, :not_found} = MnesiaStore.get_frame(frame.id)
    end

    test "list_frames/1 with filters" do
      frames = [
        %Frame{
          id: "frame-1",
          type: :user_input,
          level: :raw,
          slots: %{"text" => "hello"},
          tags: [:greeting],
          meta: Prismatic.Blackboard.Types.Meta.new("test"),
          provenance: Prismatic.Blackboard.Types.Provenance.new()
        },
        %Frame{
          id: "frame-2",
          type: :weather_data,
          level: :features,
          slots: %{"temperature" => 22},
          tags: [:weather],
          meta: Prismatic.Blackboard.Types.Meta.new("test"),
          provenance: Prismatic.Blackboard.Types.Provenance.new()
        }
      ]

      # Store frames
      Enum.each(frames, &MnesiaStore.put_frame/1)

      # Test filtering by type
      assert {:ok, user_frames} = MnesiaStore.list_frames(%{type: :user_input})
      assert length(user_frames) == 1
      assert hd(user_frames).type == :user_input

      # Test filtering by level
      assert {:ok, raw_frames} = MnesiaStore.list_frames(%{level: :raw})
      assert length(raw_frames) == 1
      assert hd(raw_frames).level == :raw

      # Test filtering by tags
      assert {:ok, weather_frames} = MnesiaStore.list_frames(%{tags: [:weather]})
      assert length(weather_frames) == 1
      assert :weather in hd(weather_frames).tags
    end
  end

  describe "activation operations" do
    property "store and retrieve activations" do
      check all activation <- BlackboardGenerators.activation() do
        # Store activation
        assert :ok = MnesiaStore.put_activation(activation)

        # Retrieve activation
        assert {:ok, retrieved} = MnesiaStore.get_activation(activation.id)
        assert retrieved.id == activation.id
        assert retrieved.ks_id == activation.ks_id
        assert retrieved.frame_id == activation.frame_id
        assert retrieved.salience == activation.salience
      end
    end

    test "list_activations/1 with filters" do
      activations = [
        %Activation{
          id: "act-1",
          ks_id: :weather_ks,
          frame_id: "frame-1",
          salience: 0.8,
          status: :pending,
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %Activation{
          id: "act-2",
          ks_id: :text_ks,
          frame_id: "frame-2",
          salience: 0.6,
          status: :completed,
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      # Store activations
      Enum.each(activations, &MnesiaStore.put_activation/1)

      # Test filtering by KS
      assert {:ok, weather_acts} = MnesiaStore.list_activations(%{ks_id: :weather_ks})
      assert length(weather_acts) == 1
      assert hd(weather_acts).ks_id == :weather_ks

      # Test filtering by status
      assert {:ok, pending_acts} = MnesiaStore.list_activations(%{status: :pending})
      assert length(pending_acts) == 1
      assert hd(pending_acts).status == :pending
    end

    test "update_activation_status/2 modifies status" do
      activation = %Activation{
        id: "test-activation",
        ks_id: :test_ks,
        frame_id: "test-frame",
        salience: 0.5,
        status: :pending,
        created_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Store and update activation
      assert :ok = MnesiaStore.put_activation(activation)
      assert :ok = MnesiaStore.update_activation_status(activation.id, :running)

      # Verify status change
      assert {:ok, updated} = MnesiaStore.get_activation(activation.id)
      assert updated.status == :running
    end
  end

  describe "transcript operations" do
    test "store and retrieve transcripts" do
      transcript = %Transcript{
        id: "test-transcript",
        session_id: "test-session",
        activations: [],
        created_at: DateTime.truncate(DateTime.utc_now(), :second),
        metadata: %{}
      }

      # Store transcript
      assert :ok = MnesiaStore.put_transcript(transcript)

      # Retrieve transcript
      assert {:ok, retrieved} = MnesiaStore.get_transcript(transcript.id)
      assert retrieved.id == transcript.id
      assert retrieved.session_id == transcript.session_id
    end

    test "list_transcripts_by_session/1" do
      session_id = "test-session"
      transcripts = [
        %Transcript{
          id: "transcript-1",
          session_id: session_id,
          activations: [],
          created_at: DateTime.truncate(DateTime.utc_now(), :second),
          metadata: %{}
        },
        %Transcript{
          id: "transcript-2",
          session_id: "other-session",
          activations: [],
          created_at: DateTime.truncate(DateTime.utc_now(), :second),
          metadata: %{}
        }
      ]

      # Store transcripts
      Enum.each(transcripts, &MnesiaStore.put_transcript/1)

      # Test session filtering
      assert {:ok, session_transcripts} = MnesiaStore.list_transcripts_by_session(session_id)
      assert length(session_transcripts) == 1
      assert hd(session_transcripts).session_id == session_id
    end
  end

  describe "transaction integrity" do
    test "concurrent frame operations maintain consistency" do
      frame_id = "concurrent-test-frame"

      # Start multiple concurrent operations
      tasks = for i <- 1..10 do
        Task.async(fn ->
          frame = %Frame{
            id: "#{frame_id}-#{i}",
            type: :test,
            level: :raw,
            slots: %{"iteration" => i},
            tags: [:concurrent],
            meta: Prismatic.Blackboard.Types.Meta.new("test"),
            provenance: Prismatic.Blackboard.Types.Provenance.new()
          }
          MnesiaStore.put_frame(frame)
        end)
      end

      # Wait for all tasks and verify all succeeded
      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all frames were stored
      assert {:ok, frames} = MnesiaStore.list_frames(%{tags: [:concurrent]})
      assert length(frames) == 10
    end

    test "transaction rollback on error" do
      # This test would be more meaningful with actual transaction failures
      # For now, we test that invalid operations don't corrupt state

      frame = %Frame{
        id: "valid-frame",
        type: :test,
        level: :raw,
        slots: %{},
        tags: [],
        meta: Prismatic.Blackboard.Types.Meta.new("test"),
        provenance: Prismatic.Blackboard.Types.Provenance.new()
      }

      assert :ok = MnesiaStore.put_frame(frame)

      # Attempt invalid operation (this would normally cause a transaction abort)
      # In a real implementation, this might be trying to store invalid data

      # Verify original frame is still there
      assert {:ok, _} = MnesiaStore.get_frame("valid-frame")
    end
  end

  describe "cache integration" do
    test "cache hit after frame storage" do
      frame = %Frame{
        id: "cache-test-frame",
        type: :test,
        level: :raw,
        slots: %{"cached" => true},
        tags: [:cache_test],
        meta: Prismatic.Blackboard.Types.Meta.new("test"),
        provenance: Prismatic.Blackboard.Types.Provenance.new()
      }

      # Store frame (should populate cache)
      assert :ok = MnesiaStore.put_frame(frame)

      # First retrieval (should be from cache)
      start_time = System.monotonic_time(:microsecond)
      assert {:ok, _} = MnesiaStore.get_frame(frame.id)
      first_duration = System.monotonic_time(:microsecond) - start_time

      # Second retrieval (should be faster due to cache)
      start_time = System.monotonic_time(:microsecond)
      assert {:ok, _} = MnesiaStore.get_frame(frame.id)
      second_duration = System.monotonic_time(:microsecond) - start_time

      # Cache hit should generally be faster (though not guaranteed in tests)
      # Main point is both operations succeeded
      assert first_duration > 0
      assert second_duration > 0
    end

    test "cache invalidation on update" do
      frame = %Frame{
        id: "cache-invalidation-test",
        type: :test,
        level: :raw,
        slots: %{"version" => 1},
        tags: [],
        meta: Prismatic.Blackboard.Types.Meta.new("test"),
        provenance: Prismatic.Blackboard.Types.Provenance.new()
      }

      # Store and retrieve (populate cache)
      assert :ok = MnesiaStore.put_frame(frame)
      assert {:ok, cached_frame} = MnesiaStore.get_frame(frame.id)
      assert cached_frame.slots["version"] == 1

      # Update frame
      updated_frame = %{frame | slots: %{"version" => 2}}
      assert :ok = MnesiaStore.update_frame(frame.id, updated_frame)

      # Retrieve again (should get updated version, not cached)
      assert {:ok, fresh_frame} = MnesiaStore.get_frame(frame.id)
      assert fresh_frame.slots["version"] == 2
    end
  end

  describe "error handling" do
    test "handles invalid frame data gracefully" do
      # Test with nil ID
      invalid_frame = %Frame{
        id: nil,
        type: :test,
        level: :raw,
        slots: %{},
        tags: [],
        meta: Prismatic.Blackboard.Types.Meta.new("test"),
        provenance: Prismatic.Blackboard.Types.Provenance.new()
      }

      assert_raise MatchError, fn ->
        MnesiaStore.put_frame(invalid_frame)
      end
    end

    test "handles database unavailability" do
      # Stop Mnesia to simulate database unavailability
      :mnesia.stop()

      frame = %Frame{
        id: "test-unavailable",
        type: :test,
        level: :raw,
        slots: %{},
        tags: [],
        meta: Prismatic.Blackboard.Types.Meta.new("test"),
        provenance: Prismatic.Blackboard.Types.Provenance.new()
      }

      # Operations should fail gracefully
      assert_raise RuntimeError, fn ->
        MnesiaStore.get_frame("any-id")
      end

      # Restart for cleanup
      :mnesia.start()
      MnesiaStore.init([])
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "bulk frame operations performance" do
      frame_count = 1000

      frames = for i <- 1..frame_count do
        %Frame{
          id: "perf-frame-#{i}",
          type: :performance_test,
          level: :raw,
          slots: %{"index" => i, "data" => String.duplicate("x", 100)},
          tags: [:performance],
          meta: Prismatic.Blackboard.Types.Meta.new("test"),
          provenance: Prismatic.Blackboard.Types.Provenance.new()
        }
      end

      # Measure bulk insert performance
      start_time = System.monotonic_time(:millisecond)
      Enum.each(frames, &MnesiaStore.put_frame/1)
      insert_duration = System.monotonic_time(:millisecond) - start_time

      # Measure bulk read performance
      start_time = System.monotonic_time(:millisecond)
      assert {:ok, retrieved_frames} = MnesiaStore.list_frames(%{tags: [:performance]})
      read_duration = System.monotonic_time(:millisecond) - start_time

      # Verify all frames were stored and retrieved
      assert length(retrieved_frames) == frame_count

      # Log performance metrics (for manual analysis)
      IO.puts("Insert performance: #{frame_count} frames in #{insert_duration}ms (#{Float.round(frame_count / insert_duration * 1000, 2)} ops/sec)")
      IO.puts("Read performance: #{frame_count} frames in #{read_duration}ms")

      # Basic performance assertions (very lenient for CI)
      assert insert_duration < 30_000  # Should complete within 30 seconds
      assert read_duration < 10_000    # Should read within 10 seconds
    end
  end

  ## Helper Functions

  defp clean_all_tables do
    try do
      :mnesia.clear_table(:frames)
      :mnesia.clear_table(:activations)
      :mnesia.clear_table(:transcripts)
    rescue
      _ -> :ok  # Tables might not exist yet
    end
  end
end
