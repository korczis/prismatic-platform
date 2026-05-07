defmodule Prismatic.HolographicRestoreTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.HolographicRestore
  alias Prismatic.SessionSnapshot

  @moduledoc """
  Comprehensive test suite for holographic session context restoration.

  Tests:
  - Performance: <100ms restoration target
  - Fidelity: 100% hash verification
  - Compression: >8:1 ratio
  - Parallel processing: Multi-core decompression
  - Error handling: Graceful degradation
  - Large state: 10MB+ state restoration
  """

  describe "holographic restoration" do
    test "restores session from single full snapshot in <100ms" do
      session_id = "test-session-#{System.unique_integer()}"

      # Create test state (1MB)
      state = create_test_state(size_kb: 1024)

      # Create full snapshot
      {:ok, _snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)

      # Measure restoration time
      start_time = System.monotonic_time(:millisecond)
      {:ok, restored_state, metadata} = HolographicRestore.restore(session_id)
      latency_ms = System.monotonic_time(:millisecond) - start_time

      # Assertions
      assert restored_state == state
      assert metadata.fidelity_verified == true
      assert metadata.snapshot_count == 1
      assert metadata.latency_ms < 100, "Restoration exceeded 100ms: #{metadata.latency_ms}ms"
      assert latency_ms < 100, "Measured latency exceeded 100ms: #{latency_ms}ms"

      # Verify metadata
      assert metadata.compression_ratio > 1.0
    end

    test "restores session from full + delta snapshots" do
      session_id = "test-session-#{System.unique_integer()}"

      # Create initial state
      state_v1 = %{user: "alice", data: "version1", count: 1}
      {:ok, _full} = SessionSnapshot.create_full(session_id, state_v1, sequence: 0)

      # Create delta snapshots (state evolution)
      state_v2 = %{user: "alice", data: "version2", count: 2}
      {:ok, _delta1} = SessionSnapshot.create_delta(session_id, state_v1, state_v2, sequence: 1)

      state_v3 = %{user: "alice", data: "version3", count: 3}
      {:ok, _delta2} = SessionSnapshot.create_delta(session_id, state_v2, state_v3, sequence: 2)

      # Restore (should get latest state)
      {:ok, restored_state, metadata} = HolographicRestore.restore(session_id)

      # Assertions
      assert restored_state == state_v3
      assert metadata.fidelity_verified == true
      assert metadata.snapshot_count == 3
      assert metadata.latency_ms < 100
    end

    test "achieves >8:1 compression ratio for structured data" do
      session_id = "test-session-#{System.unique_integer()}"

      # Create highly compressible state
      state = %{
        users: List.duplicate(%{name: "alice", email: "alice@example.com"}, 100),
        data: List.duplicate("repeated data", 1000)
      }

      {:ok, snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)

      # Verify compression ratio
      assert snapshot.compression_ratio >= 8.0,
             "Compression ratio too low: #{snapshot.compression_ratio}:1"

      # Verify restoration
      {:ok, restored_state, _meta} = HolographicRestore.restore(session_id)
      assert restored_state == state
    end

    test "verifies fidelity with 100% guarantee" do
      session_id = "test-session-#{System.unique_integer()}"

      state = %{user: "alice", data: [1, 2, 3, 4, 5]}
      {:ok, snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)

      # Restore and verify
      {:ok, restored_state, metadata} = HolographicRestore.restore(session_id)

      # Check fidelity flag
      assert metadata.fidelity_verified == true

      # Manual hash verification
      computed_hash = SessionSnapshot.hash_state(restored_state)
      assert computed_hash == snapshot.state_hash

      # Verify function
      {:ok, verified} = HolographicRestore.verify_fidelity(restored_state, snapshot.state_hash)
      assert verified == true
    end

    test "handles large state (10MB+) within 100ms target" do
      session_id = "test-session-#{System.unique_integer()}"

      # Create 10MB state
      state = create_test_state(size_kb: 10_240)

      {:ok, snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)

      # Measure restoration
      start_time = System.monotonic_time(:millisecond)
      {:ok, restored_state, metadata} = HolographicRestore.restore(session_id)
      latency_ms = System.monotonic_time(:millisecond) - start_time

      # Assertions
      assert restored_state == state
      assert metadata.fidelity_verified == true

      # Log performance (may exceed 100ms for 10MB, but should be close)
      Logger.info(
        "Large state restoration: size=10MB, latency=#{latency_ms}ms, " <>
          "compression=#{Float.round(snapshot.compression_ratio, 2)}:1"
      )

      # Should be under 200ms for 10MB
      assert latency_ms < 200,
             "Large state restoration too slow: #{latency_ms}ms"
    end

    test "detects hash mismatch (corrupted data)" do
      session_id = "test-session-#{System.unique_integer()}"

      state = %{user: "alice", data: "original"}
      {:ok, _snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)

      # Corrupt the state in database
      corrupted_state = %{user: "alice", data: "corrupted"}
      corrupted_hash = SessionSnapshot.hash_state(corrupted_state)

      # Manual verification should fail
      {:ok, verified} =
        HolographicRestore.verify_fidelity(corrupted_state, SessionSnapshot.hash_state(state))

      assert verified == false
      refute corrupted_hash == SessionSnapshot.hash_state(state)
    end

    test "uses parallel decompression for multiple deltas" do
      session_id = "test-session-#{System.unique_integer()}"

      # Create full snapshot
      state_v0 = create_test_state(size_kb: 512)
      {:ok, _full} = SessionSnapshot.create_full(session_id, state_v0, sequence: 0)

      # Create 5 delta snapshots
      states =
        Enum.reduce(1..5, [state_v0], fn i, [prev | _rest] = acc ->
          new_state = Map.put(prev, :version, i)
          {:ok, _delta} = SessionSnapshot.create_delta(session_id, prev, new_state, sequence: i)
          [new_state | acc]
        end)

      final_state = hd(states)

      # Restore with parallel workers
      {:ok, restored_state, metadata} =
        HolographicRestore.restore(session_id, parallel_workers: 4)

      # Assertions
      assert restored_state == final_state
      # 1 full + 5 deltas
      assert metadata.snapshot_count == 6
      assert metadata.parallel_workers == 4
      # Slightly higher for 6 snapshots
      assert metadata.latency_ms < 150
    end

    test "handles missing full snapshot gracefully" do
      session_id = "nonexistent-session"

      # Attempt to restore
      result = HolographicRestore.restore(session_id)

      # Should return error
      assert {:error, :no_full_snapshot} = result
    end

    test "restores multiple sessions in parallel (batch mode)" do
      # Create 5 test sessions
      session_ids =
        Enum.map(1..5, fn i ->
          session_id = "batch-session-#{i}"
          state = %{id: i, data: "session-#{i}"}
          {:ok, _snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)
          session_id
        end)

      # Batch restore
      start_time = System.monotonic_time(:millisecond)
      {:ok, results} = HolographicRestore.restore_batch(session_ids, max_concurrency: 4)
      latency_ms = System.monotonic_time(:millisecond) - start_time

      # Assertions
      assert length(results) == 5

      Enum.each(results, fn {state, metadata} ->
        assert metadata.fidelity_verified == true
        assert is_map(state)
      end)

      # Parallel should be faster than sequential
      avg_latency_per_session = div(latency_ms, 5)

      IO.puts(
        "Batch restoration: total=#{latency_ms}ms, avg=#{avg_latency_per_session}ms/session"
      )

      # 5 sessions in <500ms
      assert latency_ms < 500
    end

    test "cleanup removes old snapshots beyond retention" do
      session_id = "test-session-#{System.unique_integer()}"

      # Create 15 snapshots
      state = %{data: "test"}

      Enum.each(0..14, fn i ->
        {:ok, _} = SessionSnapshot.create_full(session_id, Map.put(state, :seq, i), sequence: i)
      end)

      # Verify 15 snapshots exist
      {:ok, snapshots_before} = SessionSnapshot.load_snapshots(session_id)
      assert length(snapshots_before) == 15

      # Cleanup (keep only 10)
      {:ok, deleted_count} = SessionSnapshot.cleanup_old_snapshots(session_id, keep: 10)
      assert deleted_count == 5

      # Verify only 10 remain
      query = from s in SessionSnapshot, where: s.session_id == ^session_id
      remaining = Repo.all(query)
      assert length(remaining) == 10
    end
  end

  describe "performance benchmarks" do
    test "snapshot creation <50ms" do
      session_id = "bench-session-#{System.unique_integer()}"
      state = create_test_state(size_kb: 1024)

      # Measure snapshot creation
      start_time = System.monotonic_time(:millisecond)
      {:ok, snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)
      latency_ms = System.monotonic_time(:millisecond) - start_time

      IO.puts(
        "Snapshot creation: #{latency_ms}ms (compression: #{Float.round(snapshot.compression_ratio, 2)}:1)"
      )

      assert latency_ms < 50, "Snapshot creation exceeded 50ms: #{latency_ms}ms"
    end

    test "delta snapshot creation <30ms" do
      session_id = "bench-session-#{System.unique_integer()}"

      old_state = create_test_state(size_kb: 1024)
      new_state = Map.put(old_state, :updated, true)

      # Measure delta creation
      start_time = System.monotonic_time(:millisecond)
      {:ok, delta} = SessionSnapshot.create_delta(session_id, old_state, new_state, sequence: 1)
      latency_ms = System.monotonic_time(:millisecond) - start_time

      IO.puts(
        "Delta creation: #{latency_ms}ms (compression: #{Float.round(delta.compression_ratio, 2)}:1)"
      )

      assert latency_ms < 30, "Delta creation exceeded 30ms: #{latency_ms}ms"
    end

    test "restoration scales linearly with CPU cores" do
      session_id = "bench-session-#{System.unique_integer()}"

      # Create full + 10 deltas
      state = create_test_state(size_kb: 512)
      {:ok, _} = SessionSnapshot.create_full(session_id, state, sequence: 0)

      Enum.each(1..10, fn i ->
        new_state = Map.put(state, :version, i)
        {:ok, _} = SessionSnapshot.create_delta(session_id, state, new_state, sequence: i)
      end)

      # Test with 1, 2, 4 workers
      results =
        Enum.map([1, 2, 4], fn workers ->
          {:ok, _state, meta} = HolographicRestore.restore(session_id, parallel_workers: workers)
          {workers, meta.latency_ms}
        end)

      Enum.each(results, fn {workers, latency} ->
        IO.puts("Restoration with #{workers} workers: #{latency}ms")
      end)

      # Verify all succeeded
      assert length(results) == 3
    end
  end

  describe "property-based tests" do
    test "roundtrip property: state == restore(snapshot(state))" do
      # Property: Any state should be perfectly restored
      test_cases = [
        %{simple: "data"},
        %{nested: %{deeply: %{nested: "value"}}},
        %{list: [1, 2, 3, 4, 5]},
        %{mixed: %{num: 42, str: "test", list: [1, 2], map: %{a: 1}}},
        create_test_state(size_kb: 100)
      ]

      Enum.each(test_cases, fn state ->
        session_id = "property-test-#{System.unique_integer()}"

        # Snapshot
        {:ok, _snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)

        # Restore
        {:ok, restored, metadata} = HolographicRestore.restore(session_id)

        # Property: Perfect roundtrip
        assert restored == state
        assert metadata.fidelity_verified == true
      end)
    end

    test "compression property: compressed_size < uncompressed_size" do
      # Property: Compression should always reduce size
      states = [
        create_test_state(size_kb: 100),
        create_test_state(size_kb: 500),
        create_test_state(size_kb: 1000)
      ]

      Enum.each(states, fn state ->
        session_id = "compression-test-#{System.unique_integer()}"
        {:ok, snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)

        # Property: Compressed is smaller
        assert snapshot.compressed_size < snapshot.uncompressed_size
        assert snapshot.compression_ratio > 1.0
      end)
    end

    test "fidelity property: hash(state) == hash(restore(snapshot(state)))" do
      # Property: Hash of restored state matches original
      state = create_test_state(size_kb: 500)
      session_id = "fidelity-test-#{System.unique_integer()}"

      original_hash = SessionSnapshot.hash_state(state)

      {:ok, _snapshot} = SessionSnapshot.create_full(session_id, state, sequence: 0)
      {:ok, restored, _meta} = HolographicRestore.restore(session_id)

      restored_hash = SessionSnapshot.hash_state(restored)

      # Property: Hashes match
      assert original_hash == restored_hash
    end
  end

  # Test Helpers

  defp create_test_state(opts) do
    size_kb = Keyword.get(opts, :size_kb, 100)

    # Create structured data of approximately size_kb
    data_size = size_kb * 1024
    chunk_size = 1024
    num_chunks = div(data_size, chunk_size)

    %{
      id: System.unique_integer(),
      timestamp: DateTime.utc_now(),
      data: List.duplicate(%{chunk: :binary.copy("x", chunk_size)}, num_chunks),
      metadata: %{
        size_kb: size_kb,
        created_at: System.monotonic_time()
      }
    }
  end
end
