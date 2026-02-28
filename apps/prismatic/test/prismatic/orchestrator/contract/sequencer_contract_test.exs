defmodule Prismatic.Orchestrator.Contract.SequencerContractTest do
  @moduledoc """
  Contract tests for Sequencer module API compliance.

  Verifies that Sequencer module implements expected behavior contracts:
  - init/0: Initializes ETS tables
  - next_session/0: Returns monotonic integers starting from 1
  - next_job/1: Returns per-session monotonic integers
  - next_artifact/1: Returns per-job monotonic integers
  - current_*: Returns current sequence without incrementing
  - reset/0: Clears all sequences (testing only)

  Mission: DELTA SQUAD D2 - Contract Testing (20% of tests)
  Date: 2025-11-26
  Status: PRODUCTION-READY
  Coverage: Sequencer API contract (100%)
  """

  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.Sequencer

  setup do
    Sequencer.init()
    :ok
  end

  # ==========================================================================
  # Contract: init/0
  # ==========================================================================

  describe "init/0 contract" do
    test "creates ETS tables for sequence storage" do
      # Call init (already called in setup, but safe to call again)
      :ok = Sequencer.init()

      # Contract: ETS table :orchestrator_sequences must exist
      assert :ets.whereis(:orchestrator_sequences) != :undefined

      # Contract: ETS table :orchestrator_session_sequences must exist
      assert :ets.whereis(:orchestrator_session_sequences) != :undefined
    end

    test "is idempotent - can be called multiple times safely" do
      # Contract: Multiple init calls don't crash
      assert :ok = Sequencer.init()
      assert :ok = Sequencer.init()
      assert :ok = Sequencer.init()

      # Contract: Tables still exist
      assert :ets.whereis(:orchestrator_sequences) != :undefined
    end

    test "preserves sequences when tables already exist" do
      # Generate some sequences
      Sequencer.next_session()
      Sequencer.next_job("session-1")

      # Save current values
      session_count = Sequencer.current_session()
      job_count = Sequencer.current_job("session-1")

      # Call init (tables already exist, should be idempotent)
      :ok = Sequencer.init()

      # Contract: Sequences preserved when tables exist
      assert Sequencer.current_session() == session_count
      assert Sequencer.current_job("session-1") == job_count
    end
  end

  # ==========================================================================
  # Contract: next_session/0
  # ==========================================================================

  describe "next_session/0 contract" do
    test "returns positive integer" do
      seq = Sequencer.next_session()

      # Contract: Returns integer >= 1
      assert is_integer(seq)
      assert seq >= 1
    end

    test "starts from 1 on first call" do
      # Contract: First call returns 1
      assert Sequencer.next_session() == 1
    end

    test "increments on each call" do
      seq1 = Sequencer.next_session()
      seq2 = Sequencer.next_session()
      seq3 = Sequencer.next_session()

      # Contract: Each call increments by 1
      assert seq2 == seq1 + 1
      assert seq3 == seq2 + 1
    end

    test "is thread-safe (atomic)" do
      # Contract: Concurrent calls return unique sequences
      tasks =
        Enum.map(1..100, fn _ ->
          Task.async(fn -> Sequencer.next_session() end)
        end)

      sequences = Enum.map(tasks, &Task.await/1)

      # All sequences must be unique
      assert length(Enum.uniq(sequences)) == 100
    end
  end

  # ==========================================================================
  # Contract: next_job/1
  # ==========================================================================

  describe "next_job/1 contract" do
    test "returns positive integer" do
      seq = Sequencer.next_job("session-123")

      # Contract: Returns integer >= 1
      assert is_integer(seq)
      assert seq >= 1
    end

    test "starts from 1 for each session" do
      # Contract: First call per session returns 1
      assert Sequencer.next_job("session-1") == 1
      assert Sequencer.next_job("session-2") == 1
      assert Sequencer.next_job("session-3") == 1
    end

    test "increments independently per session" do
      # Session 1
      s1_seq1 = Sequencer.next_job("session-1")
      s1_seq2 = Sequencer.next_job("session-1")

      # Session 2
      s2_seq1 = Sequencer.next_job("session-2")
      s2_seq2 = Sequencer.next_job("session-2")

      # Contract: Each session has independent sequence
      assert s1_seq1 == 1
      assert s1_seq2 == 2
      assert s2_seq1 == 1
      assert s2_seq2 == 2
    end

    test "accepts any string as session_id" do
      # Contract: Works with various session ID formats
      assert Sequencer.next_job("") == 1
      assert Sequencer.next_job("session-123") == 1
      assert Sequencer.next_job("very-long-session-id-with-dashes") == 1
      assert Sequencer.next_job("UTF8-シリーズ") == 1
    end

    test "is thread-safe per session" do
      session_id = "concurrent-session"

      tasks =
        Enum.map(1..100, fn _ ->
          Task.async(fn -> Sequencer.next_job(session_id) end)
        end)

      sequences = Enum.map(tasks, &Task.await/1)

      # Contract: All sequences unique and cover 1..100
      assert Enum.sort(sequences) == Enum.to_list(1..100)
    end
  end

  # ==========================================================================
  # Contract: next_artifact/1
  # ==========================================================================

  describe "next_artifact/1 contract" do
    test "returns positive integer" do
      seq = Sequencer.next_artifact("job-456")

      # Contract: Returns integer >= 1
      assert is_integer(seq)
      assert seq >= 1
    end

    test "starts from 1 for each job" do
      # Contract: First call per job returns 1
      assert Sequencer.next_artifact("job-1") == 1
      assert Sequencer.next_artifact("job-2") == 1
      assert Sequencer.next_artifact("job-3") == 1
    end

    test "increments independently per job" do
      # Job 1
      j1_seq1 = Sequencer.next_artifact("job-1")
      j1_seq2 = Sequencer.next_artifact("job-1")

      # Job 2
      j2_seq1 = Sequencer.next_artifact("job-2")
      j2_seq2 = Sequencer.next_artifact("job-2")

      # Contract: Each job has independent sequence
      assert j1_seq1 == 1
      assert j1_seq2 == 2
      assert j2_seq1 == 1
      assert j2_seq2 == 2
    end

    test "accepts any string as job_id" do
      # Contract: Works with various job ID formats
      assert Sequencer.next_artifact("") == 1
      assert Sequencer.next_artifact("job-789") == 1
      assert Sequencer.next_artifact("very-long-job-id-with-dashes") == 1
    end

    test "is thread-safe per job" do
      job_id = "concurrent-job"

      tasks =
        Enum.map(1..100, fn _ ->
          Task.async(fn -> Sequencer.next_artifact(job_id) end)
        end)

      sequences = Enum.map(tasks, &Task.await/1)

      # Contract: All sequences unique and cover 1..100
      assert Enum.sort(sequences) == Enum.to_list(1..100)
    end
  end

  # ==========================================================================
  # Contract: current_session/0
  # ==========================================================================

  describe "current_session/0 contract" do
    test "returns current session count without incrementing" do
      # Initial state
      assert Sequencer.current_session() == 0

      # Increment
      Sequencer.next_session()
      Sequencer.next_session()

      # Contract: Returns 2 without incrementing
      assert Sequencer.current_session() == 2
      assert Sequencer.current_session() == 2
      assert Sequencer.current_session() == 2
    end

    test "returns 0 when no sessions created" do
      # Contract: Returns 0 initially
      assert Sequencer.current_session() == 0
    end
  end

  # ==========================================================================
  # Contract: current_job/1
  # ==========================================================================

  describe "current_job/1 contract" do
    test "returns current job count for session without incrementing" do
      session_id = "session-test"

      # Initial state
      assert Sequencer.current_job(session_id) == 0

      # Increment
      Sequencer.next_job(session_id)
      Sequencer.next_job(session_id)

      # Contract: Returns 2 without incrementing
      assert Sequencer.current_job(session_id) == 2
      assert Sequencer.current_job(session_id) == 2
    end

    test "returns 0 for uninitialized session" do
      # Contract: Returns 0 for unknown session
      assert Sequencer.current_job("unknown-session") == 0
    end
  end

  # ==========================================================================
  # Contract: current_artifact/1
  # ==========================================================================

  describe "current_artifact/1 contract" do
    test "returns current artifact count for job without incrementing" do
      job_id = "job-test"

      # Initial state
      assert Sequencer.current_artifact(job_id) == 0

      # Increment
      Sequencer.next_artifact(job_id)
      Sequencer.next_artifact(job_id)

      # Contract: Returns 2 without incrementing
      assert Sequencer.current_artifact(job_id) == 2
      assert Sequencer.current_artifact(job_id) == 2
    end

    test "returns 0 for uninitialized job" do
      # Contract: Returns 0 for unknown job
      assert Sequencer.current_artifact("unknown-job") == 0
    end
  end

  # ==========================================================================
  # Contract: reset/0 (Testing Only)
  # ==========================================================================

  describe "reset/0 contract (testing)" do
    test "clears all sequences to zero" do
      # Create various sequences
      Sequencer.next_session()
      Sequencer.next_session()
      Sequencer.next_job("session-1")
      Sequencer.next_artifact("job-1")

      # Reset
      :ok = Sequencer.reset()

      # Contract: All sequences are 0
      assert Sequencer.current_session() == 0
      assert Sequencer.current_job("session-1") == 0
      assert Sequencer.current_artifact("job-1") == 0
    end

    test "allows starting fresh after reset" do
      # Generate sequences
      Sequencer.next_session()
      Sequencer.next_session()

      # Reset
      Sequencer.reset()

      # Contract: Next call starts from 1 again
      assert Sequencer.next_session() == 1
    end
  end

  # ==========================================================================
  # Contract: Performance Guarantees
  # ==========================================================================

  describe "performance contract" do
    @tag :performance
    test "next_session completes in < 10 microseconds average" do
      iterations = 10_000

      {time_us, _} =
        :timer.tc(fn ->
          Enum.each(1..iterations, fn _ ->
            Sequencer.next_session()
          end)
        end)

      avg_time_us = time_us / iterations

      # Contract: Average operation time < 10μs
      assert avg_time_us < 10.0,
             "Expected < 10μs, got #{Float.round(avg_time_us, 2)}μs"
    end

    @tag :performance
    test "next_job completes in < 10 microseconds average" do
      iterations = 10_000
      session_id = "perf-session"

      {time_us, _} =
        :timer.tc(fn ->
          Enum.each(1..iterations, fn _ ->
            Sequencer.next_job(session_id)
          end)
        end)

      avg_time_us = time_us / iterations

      # Contract: Average operation time < 10μs
      assert avg_time_us < 10.0,
             "Expected < 10μs, got #{Float.round(avg_time_us, 2)}μs"
    end
  end
end
