defmodule Prismatic.Orchestrator.Property.SequencerPropertyTest do
  @moduledoc """
  Property-based tests for Orchestrator.Sequencer module.

  Tests universal properties:
  - Monotonicity: Sequences always increase
  - Atomicity: Concurrent increments are thread-safe
  - Determinism: Same scope always returns predictable sequence
  - Scope isolation: Different scopes don't interfere

  Mission: DELTA SQUAD D1 - Property-Based Testing (70% of tests)
  Date: 2025-11-26
  Status: PRODUCTION-READY
  Coverage: Sequencer module (100%)
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.Orchestrator.Sequencer
  alias Prismatic.Orchestrator.TestSupport.Generators

  setup do
    # Reset sequencer state before each test
    Sequencer.init()
    :ok
  end

  # ==========================================================================
  # Property: Monotonicity - Sequences Always Increase
  # ==========================================================================

  property "global session sequences are strictly monotonic" do
    check all(
            increment_count <- integer(1..100),
            max_runs: 50
          ) do
      # Reset to clean state
      Sequencer.init()

      # Generate sequence of session IDs
      sequences =
        Enum.map(1..increment_count, fn _ ->
          Sequencer.next_session()
        end)

      # Property: Each sequence is greater than previous
      sequences
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.each(fn [prev, curr] ->
        assert curr == prev + 1, "Expected #{curr} == #{prev + 1}"
      end)

      # Property: No gaps in sequence
      assert sequences == Enum.to_list(1..increment_count)

      # Property: Final sequence matches count
      assert Sequencer.current_session() == increment_count
    end
  end

  property "session-scoped job sequences are monotonic per session" do
    check all(
            session_count <- integer(1..5),
            jobs_per_session <- integer(1..20),
            max_runs: 30
          ) do
      Sequencer.init()

      # Generate unique session IDs
      session_ids = Enum.map(1..session_count, fn i -> "session-#{i}" end)

      # For each session, generate job sequences
      Enum.each(session_ids, fn session_id ->
        job_sequences =
          Enum.map(1..jobs_per_session, fn _ ->
            Sequencer.next_job(session_id)
          end)

        # Property: Job sequences are 1..N for each session
        assert job_sequences == Enum.to_list(1..jobs_per_session)

        # Property: Current job count matches
        assert Sequencer.current_job(session_id) == jobs_per_session
      end)
    end
  end

  property "job-scoped artifact sequences are monotonic per job" do
    check all(
            job_count <- integer(1..5),
            artifacts_per_job <- integer(1..20),
            max_runs: 30
          ) do
      Sequencer.init()

      job_ids = Enum.map(1..job_count, fn i -> "job-#{i}" end)

      Enum.each(job_ids, fn job_id ->
        artifact_sequences =
          Enum.map(1..artifacts_per_job, fn _ ->
            Sequencer.next_artifact(job_id)
          end)

        # Property: Artifact sequences are 1..N for each job
        assert artifact_sequences == Enum.to_list(1..artifacts_per_job)

        assert Sequencer.current_artifact(job_id) == artifacts_per_job
      end)
    end
  end

  # ==========================================================================
  # Property: Atomicity - Thread-Safe Concurrent Increments
  # ==========================================================================

  @tag :concurrent
  property "concurrent session increments are atomic and gap-free" do
    check all(
            concurrent_count <- integer(10..50),
            max_runs: 20
          ) do
      Sequencer.init()

      # Spawn concurrent tasks incrementing global session counter
      tasks =
        Enum.map(1..concurrent_count, fn _ ->
          Task.async(fn -> Sequencer.next_session() end)
        end)

      # Collect all sequence numbers
      sequences =
        tasks
        |> Enum.map(&Task.await/1)
        |> Enum.sort()

      # Property: All sequences are unique
      assert length(Enum.uniq(sequences)) == concurrent_count

      # Property: Sequences span 1..N with no gaps
      assert sequences == Enum.to_list(1..concurrent_count)

      # Property: Final count matches operation count
      assert Sequencer.current_session() == concurrent_count
    end
  end

  @tag :concurrent
  property "concurrent job increments per session are atomic" do
    check all(
            session_id <- string(:alphanumeric, min_length: 5, max_length: 20),
            concurrent_count <- integer(10..50),
            max_runs: 20
          ) do
      Sequencer.init()

      tasks =
        Enum.map(1..concurrent_count, fn _ ->
          Task.async(fn -> Sequencer.next_job(session_id) end)
        end)

      sequences =
        tasks
        |> Enum.map(&Task.await/1)
        |> Enum.sort()

      # Property: All sequences unique and gap-free
      assert sequences == Enum.to_list(1..concurrent_count)
      assert Sequencer.current_job(session_id) == concurrent_count
    end
  end

  @tag :concurrent
  property "concurrent artifact increments per job are atomic" do
    check all(
            job_id <- string(:alphanumeric, min_length: 5, max_length: 20),
            concurrent_count <- integer(10..50),
            max_runs: 20
          ) do
      Sequencer.init()

      tasks =
        Enum.map(1..concurrent_count, fn _ ->
          Task.async(fn -> Sequencer.next_artifact(job_id) end)
        end)

      sequences =
        tasks
        |> Enum.map(&Task.await/1)
        |> Enum.sort()

      assert sequences == Enum.to_list(1..concurrent_count)
      assert Sequencer.current_artifact(job_id) == concurrent_count
    end
  end

  # ==========================================================================
  # Property: Scope Isolation - Different Scopes Don't Interfere
  # ==========================================================================

  property "different sessions have independent job sequences" do
    check all(
            session_ids <- Generators.unique_id_list_generator("session"),
            increments_per_session <- integer(1..10),
            max_runs: 30
          ) do
      Sequencer.init()

      # Increment job counter for each session
      Enum.each(session_ids, fn session_id ->
        Enum.each(1..increments_per_session, fn _ ->
          Sequencer.next_job(session_id)
        end)
      end)

      # Property: Each session has independent counter at same value
      Enum.each(session_ids, fn session_id ->
        assert Sequencer.current_job(session_id) == increments_per_session
      end)
    end
  end

  property "different jobs have independent artifact sequences" do
    check all(
            job_ids <- Generators.unique_id_list_generator("job"),
            increments_per_job <- integer(1..10),
            max_runs: 30
          ) do
      Sequencer.init()

      Enum.each(job_ids, fn job_id ->
        Enum.each(1..increments_per_job, fn _ ->
          Sequencer.next_artifact(job_id)
        end)
      end)

      Enum.each(job_ids, fn job_id ->
        assert Sequencer.current_artifact(job_id) == increments_per_job
      end)
    end
  end

  # ==========================================================================
  # Property: Determinism - Predictable Sequence Numbers
  # ==========================================================================

  property "resetting sequencer produces identical sequences" do
    check all(
            operation_count <- integer(5..20),
            max_runs: 30
          ) do
      # Run 1: Generate sequences
      Sequencer.init()

      sequences1 =
        Enum.map(1..operation_count, fn _ ->
          Sequencer.next_session()
        end)

      # Run 2: Reset and generate again
      Sequencer.init()

      sequences2 =
        Enum.map(1..operation_count, fn _ ->
          Sequencer.next_session()
        end)

      # Property: Identical sequences after reset
      assert sequences1 == sequences2
      assert sequences1 == Enum.to_list(1..operation_count)
    end
  end

  property "current returns zero for uninitialized scopes" do
    check all(
            session_id <- string(:alphanumeric, min_length: 5, max_length: 20),
            job_id <- string(:alphanumeric, min_length: 5, max_length: 20),
            max_runs: 30
          ) do
      Sequencer.init()

      # Property: Uninitialized scopes return 0
      assert Sequencer.current_job(session_id) == 0
      assert Sequencer.current_artifact(job_id) == 0
    end
  end

  # ==========================================================================
  # Property: Performance - Sub-Microsecond Operations
  # ==========================================================================

  @tag :performance
  property "sequence operations complete in sub-millisecond time" do
    check all(
            operation_count <- integer(1000..5000),
            max_runs: 10
          ) do
      Sequencer.init()

      # Measure time for batch operations
      {time_us, _sequences} =
        :timer.tc(fn ->
          Enum.map(1..operation_count, fn _ ->
            Sequencer.next_session()
          end)
        end)

      # Property: Average operation time < 10 microseconds
      avg_time_us = time_us / operation_count
      assert avg_time_us < 10.0, "Average: #{avg_time_us}μs (target: <10μs)"
    end
  end

  # ==========================================================================
  # Property: Edge Cases - Boundary Conditions
  # ==========================================================================

  property "sequence numbers never overflow (within reasonable bounds)" do
    check all(
            max_sequence <- integer(1..1_000_000),
            max_runs: 5
          ) do
      Sequencer.init()

      # Generate large sequence number
      _sequences =
        Enum.map(1..max_sequence, fn _ ->
          Sequencer.next_session()
        end)

      # Property: Sequence number is correct even for large values
      assert Sequencer.current_session() == max_sequence
    end
  end

  property "empty session IDs are handled correctly" do
    Sequencer.init()

    # Property: Empty string is valid session ID
    seq1 = Sequencer.next_job("")
    seq2 = Sequencer.next_job("")

    assert seq1 == 1
    assert seq2 == 2
    assert Sequencer.current_job("") == 2
  end

  property "reset clears all scoped sequences" do
    check all(
            session_ids <- Generators.unique_id_list_generator("session"),
            increments <- integer(1..10),
            max_runs: 20
          ) do
      Sequencer.init()

      # Create sequences for multiple sessions
      Enum.each(session_ids, fn session_id ->
        Enum.each(1..increments, fn _ ->
          Sequencer.next_job(session_id)
        end)
      end)

      # Reset sequencer
      Sequencer.init()

      # Property: All sequences reset to 0
      assert Sequencer.current_session() == 0

      Enum.each(session_ids, fn session_id ->
        assert Sequencer.current_job(session_id) == 0
      end)
    end
  end
end
