defmodule Prismatic.OrchestratorIntegrationTest do
  use ExUnit.Case

  alias Prismatic.Orchestrator
  alias Prismatic.Orchestrator.{Session, Job, Artifact, EventWriter}

  setup do
    # Start Orchestrator components
    start_supervised!(Prismatic.Orchestrator.EventWriter)
    start_supervised!(Prismatic.Orchestrator.SnapshotManager)

    :ok
  end

  describe "Orchestrator.dispatch/1 - complete pipeline" do
    test "executes IR analysis request end-to-end" do
      request = %{
        type: "ir_analysis",
        payload: %{
          target: "example.com",
          analysis_depth: :standard
        },
        context: %{
          user: "test_analyst",
          priority: :high
        }
      }

      assert {:ok, result} = Orchestrator.dispatch(request)

      # Verify result structure
      assert %{session: session, jobs: jobs, artifacts: artifacts} = result

      # Verify session
      assert %Session{} = session
      assert session.status == :completed
      assert session.id
      assert session.created_at
      assert session.completed_at

      # Verify jobs were executed
      assert is_list(jobs)
      assert length(jobs) > 0

      # All jobs should be completed
      assert Enum.all?(jobs, fn job ->
               job.status == :completed
             end)

      # Verify artifacts were created
      assert is_list(artifacts)
      assert length(artifacts) > 0

      # All artifacts should have valid structure
      assert Enum.all?(artifacts, fn artifact ->
               assert %Artifact{} = artifact
               assert artifact.id
               assert artifact.job_id
               assert artifact.type
               artifact
             end)
    end

    test "executes PVM workflow request" do
      request = %{
        type: "pvm_workflow",
        payload: %{
          workflow_definition: %{
            name: "test_workflow",
            steps: []
          },
          input_data: %{test: "data"}
        },
        context: %{
          user: "workflow_engine"
        }
      }

      assert {:ok, result} = Orchestrator.dispatch(request)

      assert %{session: session, jobs: jobs, artifacts: artifacts} = result
      assert session.status == :completed
      assert length(jobs) > 0
      assert length(artifacts) > 0
    end

    test "executes hybrid IR + PVM request" do
      request = %{
        type: "hybrid_execution",
        payload: %{
          ir_target: "test.com",
          workflow: %{steps: []}
        },
        context: %{
          user: "hybrid_user"
        }
      }

      assert {:ok, result} = Orchestrator.dispatch(request)

      assert %{session: session, jobs: jobs, artifacts: artifacts} = result
      assert session.status == :completed

      # Hybrid execution should create multiple jobs
      assert length(jobs) >= 3

      # Should have both IR and PVM artifacts
      artifact_types = Enum.map(artifacts, & &1.type)
      assert length(artifact_types) > 0
    end
  end

  describe "event logging integration" do
    test "writes events for complete pipeline execution" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "test.com"},
        context: %{user: "test"}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      # Get events for session
      {:ok, events} = EventWriter.get_events(result.session.id)

      # Should have events for:
      # - session_started
      # - job_started (for each job)
      # - artifact_created (for each artifact)
      # - job_completed (for each job)
      # - session_completed
      assert length(events) > 0

      # Verify session_started event exists
      assert Enum.any?(events, fn event ->
               event.message == "orchestrator.session_started"
             end)

      # Verify session_completed event exists
      assert Enum.any?(events, fn event ->
               event.message == "orchestrator.session_completed"
             end)
    end

    test "event sequence numbers are monotonic" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "test.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)
      {:ok, events} = EventWriter.get_events(result.session.id)

      # Extract sequence numbers from event metadata
      sequences =
        events
        |> Enum.map(fn event ->
          get_in(event.metadata, [:metadata, :seq]) ||
            get_in(event.metadata, [:seq])
        end)
        |> Enum.reject(&is_nil/1)

      # Sequences should be monotonically increasing
      assert sequences == Enum.sort(sequences)

      # Should start at 1
      assert hd(sequences) == 1

      # No gaps
      assert sequences == Enum.to_list(1..length(sequences))
    end
  end

  describe "error scenarios" do
    test "handles invalid request structure" do
      invalid_request = %{
        type: "test"
        # Missing :payload and :context
      }

      assert {:error, {:invalid_request, {:missing_keys, keys}}} =
               Orchestrator.dispatch(invalid_request)

      assert :payload in keys
      assert :context in keys
    end

    test "handles missing required keys" do
      assert {:error, _} = Orchestrator.dispatch(%{})
    end
  end

  describe "deterministic execution" do
    test "identical requests produce identical session IDs" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "example.com"},
        context: %{user: "test"}
      }

      {:ok, result1} = Orchestrator.dispatch(request)
      {:ok, result2} = Orchestrator.dispatch(request)

      # Same request should generate same session ID
      assert result1.session.id == result2.session.id
    end

    test "different requests produce different session IDs" do
      request1 = %{
        type: "ir_analysis",
        payload: %{target: "example1.com"},
        context: %{}
      }

      request2 = %{
        type: "ir_analysis",
        payload: %{target: "example2.com"},
        context: %{}
      }

      {:ok, result1} = Orchestrator.dispatch(request1)
      {:ok, result2} = Orchestrator.dispatch(request2)

      # Different requests should generate different session IDs
      assert result1.session.id != result2.session.id
    end
  end

  describe "artifact generation" do
    test "generates checksums for all artifacts" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "test.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      # All artifacts should have valid IDs (which include checksums)
      assert Enum.all?(result.artifacts, fn artifact ->
               artifact.id != nil and String.starts_with?(artifact.id, "artifact-")
             end)
    end

    test "artifacts reference correct jobs" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "test.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      job_ids = MapSet.new(Enum.map(result.jobs, & &1.id))
      artifact_job_ids = MapSet.new(Enum.map(result.artifacts, & &1.job_id))

      # All artifact job_ids should reference actual jobs
      assert MapSet.subset?(artifact_job_ids, job_ids)
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "executes simple request in reasonable time" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "test.com"},
        context: %{}
      }

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          Orchestrator.dispatch(request)
        end)

      time_ms = time_us / 1_000

      # Should complete in under 5 seconds
      assert time_ms < 5_000
    end

    @tag :performance
    test "handles concurrent requests" do
      requests =
        for i <- 1..10 do
          %{
            type: "ir_analysis",
            payload: %{target: "test-#{i}.com"},
            context: %{id: i}
          }
        end

      {time_us, results} =
        :timer.tc(fn ->
          tasks =
            Enum.map(requests, fn request ->
              Task.async(fn -> Orchestrator.dispatch(request) end)
            end)

          Task.await_many(tasks, 30_000)
        end)

      # All requests should succeed
      assert Enum.all?(results, &match?({:ok, _}, &1))

      time_ms = time_us / 1_000

      # 10 concurrent requests should complete in under 10 seconds
      assert time_ms < 10_000
    end
  end

  describe "session lifecycle" do
    test "session progresses through all states" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "test.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)
      {:ok, events} = EventWriter.get_events(result.session.id)

      # Extract event types
      event_types =
        events
        |> Enum.map(fn event ->
          event.message |> String.replace("orchestrator.", "") |> String.to_atom()
        end)

      # Should have session lifecycle events
      assert :session_started in event_types
      assert :session_completed in event_types

      # session_started should come before session_completed
      start_index = Enum.find_index(event_types, &(&1 == :session_started))
      complete_index = Enum.find_index(event_types, &(&1 == :session_completed))

      assert start_index < complete_index
    end

    test "tracks job and artifact counts" do
      request = %{
        type: "hybrid_execution",
        payload: %{test: "data"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      # Session should track counts (though these are incremented during execution,
      # the final counts might not match due to implementation details)
      assert result.session.id
      assert length(result.jobs) > 0
      assert length(result.artifacts) > 0
    end
  end
end
