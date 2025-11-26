defmodule Prismatic.OrchestratorPropertyTest do
  use ExUnit.Case
  use ExUnitProperties

  alias Prismatic.Orchestrator
  alias Prismatic.Orchestrator.{Session, Job, Artifact, Sequencer}

  setup do
    start_supervised!(Prismatic.Orchestrator.EventWriter)
    start_supervised!(Prismatic.Orchestrator.SnapshotManager)

    :ok
  end

  # Property generators

  defp request_generator do
    gen all(
          type <- member_of(["ir_analysis", "pvm_workflow", "hybrid_execution"]),
          target <- string(:alphanumeric, min_length: 5, max_length: 30),
          user <- string(:alphanumeric, min_length: 3, max_length: 20),
          priority <- member_of([:low, :normal, :high, :urgent])
        ) do
      %{
        type: type,
        payload: %{target: target},
        context: %{user: user, priority: priority}
      }
    end
  end

  defp session_generator do
    gen all(
          request <- request_generator(),
          metadata <- map_of(atom(:alphanumeric), term()),
          context <- map_of(atom(:alphanumeric), string(:alphanumeric))
        ) do
      Session.new(request, metadata, context)
    end
  end

  describe "sequence number properties" do
    property "sequence numbers are always monotonic for single session" do
      check all(session_id <- string(:alphanumeric, min_length: 5, max_length: 20)) do
        # Generate 100 sequence numbers
        sequences =
          for _ <- 1..100 do
            Sequencer.next_session(session_id)
          end

        # Property 1: Sequences are monotonically increasing
        assert sequences == Enum.sort(sequences)

        # Property 2: All sequences are unique
        assert length(Enum.uniq(sequences)) == length(sequences)

        # Property 3: No gaps in sequence
        first = hd(sequences)
        last = List.last(sequences)
        expected_range = Enum.to_list(first..last)

        assert sequences == expected_range
      end
    end

    property "concurrent sequence generation produces unique values" do
      check all(
              session_id <- string(:alphanumeric, min_length: 5, max_length: 20),
              num_tasks <- integer(2..10),
              seqs_per_task <- integer(10..50)
            ) do
        # Generate sequences concurrently
        tasks =
          for _ <- 1..num_tasks do
            Task.async(fn ->
              for _ <- 1..seqs_per_task do
                Sequencer.next_session(session_id)
              end
            end)
          end

        results = Task.await_many(tasks, 5_000)
        all_sequences = List.flatten(results)

        # Property: All sequences are unique despite concurrency
        unique_count = length(Enum.uniq(all_sequences))
        total_count = length(all_sequences)

        assert unique_count == total_count,
               "Non-unique sequences: #{unique_count}/#{total_count}"

        # Property: Each task's sequences are monotonic
        Enum.each(results, fn task_sequences ->
          assert task_sequences == Enum.sort(task_sequences)
        end)
      end
    end
  end

  describe "session determinism properties" do
    property "identical requests produce identical session IDs" do
      check all(request <- request_generator()) do
        session1 = Session.new(request, %{}, %{})
        session2 = Session.new(request, %{}, %{})

        # Property: Deterministic ID generation
        assert session1.id == session2.id
      end
    end

    property "session timestamps are always truncated to seconds" do
      check all(request <- request_generator()) do
        session = Session.new(request, %{}, %{})

        # Property: No microsecond precision (deterministic)
        assert session.created_at.microsecond == {0, 0}
      end
    end

    property "session lifecycle maintains timestamp ordering" do
      check all(request <- request_generator()) do
        session = Session.new(request, %{}, %{})
        completed = Session.complete(session)

        # Property: created_at <= completed_at
        assert DateTime.compare(session.created_at, completed.completed_at) in [:lt, :eq]

        # Property: completed session has both timestamps
        assert completed.created_at != nil
        assert completed.completed_at != nil
      end
    end
  end

  describe "job properties" do
    property "job sequence numbers match creation order" do
      check all(
              session_id <- string(:alphanumeric),
              num_jobs <- integer(1..20)
            ) do
        jobs =
          for seq <- 1..num_jobs do
            Job.new(session_id, seq, :ir_execution, %{})
          end

        sequences = Enum.map(jobs, & &1.seq)

        # Property: Sequences match expected order
        assert sequences == Enum.to_list(1..num_jobs)
      end
    end

    property "job status transitions are valid" do
      check all(request <- request_generator()) do
        job = Job.new("test-session", 1, :ir_execution, %{})

        # Valid transition: pending -> running -> completed
        {:ok, running} = Job.update_status(job, :running)
        {:ok, completed} = Job.complete(running, %{result: "success"})

        assert job.status == :pending
        assert running.status == :running
        assert completed.status == :completed

        # Property: Timestamps are monotonic
        assert running.started_at != nil
        assert completed.completed_at != nil
        assert DateTime.compare(running.started_at, completed.completed_at) in [:lt, :eq]
      end
    end

    property "job dependencies determine execution readiness" do
      check all(
              deps <- list_of(string(:alphanumeric), min_length: 0, max_length: 10),
              completed <- list_of(string(:alphanumeric), min_length: 0, max_length: 15)
            ) do
        job = Job.new("session", 1, :ir_execution, %{}, dependencies: deps)

        ready = Job.ready_to_execute?(job, completed)

        # Property: Job is ready iff all dependencies are in completed list
        expected_ready =
          case deps do
            [] -> true
            deps -> Enum.all?(deps, fn dep -> dep in completed end)
          end

        assert ready == expected_ready
      end
    end
  end

  describe "artifact properties" do
    property "artifact data is always JSON-safe" do
      check all(
              job_id <- string(:alphanumeric),
              seq <- positive_integer(),
              # Generate JSON-safe data
              data <-
                map_of(
                  atom(:alphanumeric),
                  one_of([
                    integer(),
                    float(),
                    string(:alphanumeric),
                    boolean(),
                    list_of(integer())
                  ])
                ),
              type <- member_of(Artifact.artifact_types())
            ) do
        artifact = Artifact.new(job_id, seq, type, data, %{})

        # Property: Data can be JSON encoded
        assert {:ok, _json} = Jason.encode(artifact.data)

        # Property: Round-trip preserves data
        {:ok, json} = Jason.encode(artifact.data)
        {:ok, decoded} = Jason.decode(json)

        # Convert atom keys to strings for comparison
        data_as_strings = Map.new(data, fn {k, v} -> {to_string(k), v} end)
        assert decoded == data_as_strings
      end
    end

    property "artifact metadata is enriched with required fields" do
      check all(
              job_id <- string(:alphanumeric),
              seq <- positive_integer(),
              type <- member_of(Artifact.artifact_types()),
              custom_meta <- map_of(atom(:alphanumeric), string(:alphanumeric))
            ) do
        artifact = Artifact.new(job_id, seq, type, %{}, custom_meta)

        # Property: Required metadata fields present
        assert artifact.metadata[:artifact_type] == type
        assert artifact.metadata[:sequence] == seq
        assert artifact.metadata[:created_at] != nil

        # Property: Custom metadata preserved
        Enum.each(custom_meta, fn {key, value} ->
          assert artifact.metadata[key] == value
        end)
      end
    end
  end

  describe "orchestrator dispatch properties" do
    property "dispatch always produces valid result structure" do
      check all(request <- request_generator(), max_runs: 10) do
        case Orchestrator.dispatch(request) do
          {:ok, result} ->
            # Property: Result has required keys
            assert Map.has_key?(result, :session)
            assert Map.has_key?(result, :jobs)
            assert Map.has_key?(result, :artifacts)

            # Property: Session is complete
            assert result.session.status == :completed
            assert result.session.completed_at != nil

            # Property: All jobs are complete or failed
            assert Enum.all?(result.jobs, fn job ->
                     job.status in [:completed, :failed]
                   end)

            # Property: Artifacts reference actual jobs
            job_ids = MapSet.new(Enum.map(result.jobs, & &1.id))
            artifact_job_ids = MapSet.new(Enum.map(result.artifacts, & &1.job_id))

            assert MapSet.subset?(artifact_job_ids, job_ids)

          {:error, _reason} ->
            # Errors are acceptable (e.g., invalid request)
            :ok
        end
      end
    end

    property "deterministic requests produce deterministic results" do
      check all(request <- request_generator(), max_runs: 5) do
        {:ok, result1} = Orchestrator.dispatch(request)
        {:ok, result2} = Orchestrator.dispatch(request)

        # Property: Same session ID
        assert result1.session.id == result2.session.id

        # Property: Same number of jobs
        assert length(result1.jobs) == length(result2.jobs)

        # Property: Same number of artifacts
        assert length(result1.artifacts) == length(result2.artifacts)
      end
    end
  end

  describe "event replay properties" do
    property "event sequences are gap-free and monotonic" do
      check all(request <- request_generator(), max_runs: 5) do
        {:ok, result} = Orchestrator.dispatch(request)

        # Get events
        {:ok, events} = Prismatic.Orchestrator.EventWriter.get_events(result.session.id)

        # Extract sequence numbers
        sequences =
          events
          |> Enum.map(fn event ->
            get_in(event.metadata, [:metadata, :seq]) ||
              get_in(event.metadata, [:seq])
          end)
          |> Enum.reject(&is_nil/1)

        # Property: Sequences are sorted
        assert sequences == Enum.sort(sequences)

        # Property: No gaps
        if length(sequences) > 0 do
          first = hd(sequences)
          last = List.last(sequences)
          expected = Enum.to_list(first..last)

          assert sequences == expected
        end
      end
    end
  end

  describe "concurrent execution properties" do
    property "concurrent dispatches produce unique sessions" do
      check all(
              requests <- uniq_list_of(request_generator(), min_length: 2, max_length: 10),
              max_runs: 5
            ) do
        # Execute concurrently
        tasks =
          Enum.map(requests, fn request ->
            Task.async(fn -> Orchestrator.dispatch(request) end)
          end)

        results = Task.await_many(tasks, 30_000)

        # Extract successful results
        sessions =
          results
          |> Enum.filter(&match?({:ok, _}, &1))
          |> Enum.map(fn {:ok, result} -> result.session.id end)

        # Property: All session IDs are unique
        assert length(Enum.uniq(sessions)) == length(sessions)
      end
    end
  end
end
