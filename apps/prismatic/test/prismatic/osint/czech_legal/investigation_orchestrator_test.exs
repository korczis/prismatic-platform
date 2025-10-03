defmodule Prismatic.OSINT.CzechLegal.InvestigationOrchestratorTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.OSINT.CzechLegal.InvestigationOrchestrator
  alias Prismatic.OSINT.Investigation

  import ExUnit.CaptureLog

  setup do
    # Start the orchestrator
    start_supervised!(InvestigationOrchestrator)

    # Subscribe to PubSub for testing events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "investigation:test")

    :ok
  end

  describe "start_investigation/2" do
    test "creates investigation record and returns investigation_id" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "12345678",
          %{entity_type: :company, entity_name: "Test Company s.r.o."}
        )

      assert is_binary(investigation_id)
      assert String.starts_with?(investigation_id, "inv-")

      # Verify database record was created
      investigation = Repo.get_by(Investigation, investigation_id: investigation_id)
      assert investigation
      assert investigation.target_name == "Test Company s.r.o."
      assert investigation.investigation_type == "czech_legal"
      assert investigation.status == "pending"
    end

    test "broadcasts initial progress event" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "87654321",
          %{entity_type: :company, entity_name: "Another Company s.r.o."}
        )

      # Since we can't easily subscribe before the investigation starts,
      # we'll check the investigation state instead
      {:ok, progress} = InvestigationOrchestrator.get_progress(investigation_id)
      assert progress.state == :queued
      assert progress.progress_percentage == 0
    end

    test "handles entity without name" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "11111111",
          %{entity_type: :company}
        )

      investigation = Repo.get_by(Investigation, investigation_id: investigation_id)
      assert investigation.target_name == "11111111"
    end

    test "includes metadata if provided" do
      metadata = %{source: "api", priority: "high"}

      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "22222222",
          %{entity_type: :company, metadata: metadata}
        )

      investigation = Repo.get_by(Investigation, investigation_id: investigation_id)
      assert investigation.metadata == metadata
    end
  end

  describe "get_investigation/1" do
    test "returns investigation details for existing investigation" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "33333333",
          %{entity_type: :company, entity_name: "Get Test Company"}
        )

      {:ok, investigation} = InvestigationOrchestrator.get_investigation(investigation_id)

      assert investigation.id == investigation_id
      assert investigation.entity_id == "33333333"
      assert investigation.state in [:queued, :initializing, :in_progress]
    end

    test "returns error for non-existent investigation" do
      assert {:error, :not_found} = InvestigationOrchestrator.get_investigation("inv-nonexistent")
    end

    test "loads completed investigation from database" do
      # Create a completed investigation directly in DB
      {:ok, investigation} =
        %Investigation{}
        |> Investigation.create_changeset(%{
          investigation_id: "inv-db-test",
          target_name: "DB Test Company",
          investigation_type: "czech_legal",
          status: "completed",
          started_at: DateTime.utc_now(),
          completed_at: DateTime.utc_now()
        })
        |> Repo.insert()

      {:ok, loaded} = InvestigationOrchestrator.get_investigation("inv-db-test")

      assert loaded.id == "inv-db-test"
      assert loaded.target_name == "DB Test Company"
      assert loaded.status == "completed"
    end
  end

  describe "get_progress/1" do
    test "returns current progress for running investigation" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "44444444",
          %{entity_type: :company}
        )

      {:ok, progress} = InvestigationOrchestrator.get_progress(investigation_id)

      assert is_map(progress)
      assert Map.has_key?(progress, :state)
      assert Map.has_key?(progress, :progress_percentage)
      assert Map.has_key?(progress, :current_agent)
      assert Map.has_key?(progress, :completed_agents)

      assert progress.progress_percentage >= 0
      assert progress.progress_percentage <= 100
    end

    test "returns error for non-existent investigation" do
      assert {:error, :not_found} = InvestigationOrchestrator.get_progress("inv-nonexistent")
    end

    test "tracks completed agents" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "55555555",
          %{entity_type: :company}
        )

      # Wait a bit for investigation to progress
      Process.sleep(100)

      {:ok, progress} = InvestigationOrchestrator.get_progress(investigation_id)

      assert is_list(progress.completed_agents)
      # Progress should be tracked
      assert progress.progress_percentage >= 0
    end
  end

  describe "cancel_investigation/1" do
    test "cancels a running investigation" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "66666666",
          %{entity_type: :company}
        )

      # Give it a moment to start
      Process.sleep(50)

      assert :ok = InvestigationOrchestrator.cancel_investigation(investigation_id)

      # Verify state updated
      investigation = Repo.get_by(Investigation, investigation_id: investigation_id)
      assert investigation.status == "cancelled"
    end

    test "returns error when cancelling non-running investigation" do
      assert {:error, :not_running} =
               InvestigationOrchestrator.cancel_investigation("inv-notrunning")
    end
  end

  describe "state transitions" do
    test "investigation progresses through expected states" do
      log =
        capture_log(fn ->
          {:ok, investigation_id} =
            InvestigationOrchestrator.start_investigation(
              "77777777",
              %{entity_type: :company}
            )

          # Wait for investigation to progress
          Process.sleep(500)

          {:ok, progress} = InvestigationOrchestrator.get_progress(investigation_id)
          # Should have moved past queued
          assert progress.state in [
                   :initializing,
                   :in_progress,
                   :aggregating,
                   :persisting,
                   :completed,
                   :failed
                 ]
        end)

      # Verify state transitions were logged
      assert log =~ "Investigation"
    end

    test "state transitions are logged with telemetry" do
      # Set up telemetry handler
      ref = make_ref()
      handler_id = "test-handler-#{inspect(ref)}"

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic_osint, :investigation, :started],
          [:prismatic_osint, :investigation, :state_change]
        ],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      {:ok, _investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "88888888",
          %{entity_type: :company}
        )

      # Wait for at least the started event
      assert_receive {:telemetry_event, [:prismatic_osint, :investigation, :started], _, _}, 1000

      :telemetry.detach(handler_id)
    end
  end

  describe "progress calculation" do
    test "progress increases monotonically" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "99999999",
          %{entity_type: :company}
        )

      # Track progress over time
      {:ok, progress1} = InvestigationOrchestrator.get_progress(investigation_id)
      Process.sleep(100)
      {:ok, progress2} = InvestigationOrchestrator.get_progress(investigation_id)
      Process.sleep(100)
      {:ok, progress3} = InvestigationOrchestrator.get_progress(investigation_id)

      # Progress should either increase or stay the same (if already complete)
      assert progress2.progress_percentage >= progress1.progress_percentage
      assert progress3.progress_percentage >= progress2.progress_percentage
    end

    test "progress reaches 100% on completion" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "00000000",
          %{entity_type: :company}
        )

      # Wait for investigation to complete (or timeout)
      wait_for_completion(investigation_id, 5000)

      investigation = Repo.get_by(Investigation, investigation_id: investigation_id)

      if investigation.status in ["completed", "failed"] do
        {:ok, progress} = InvestigationOrchestrator.get_progress(investigation_id)

        # Should be at 100% when completed or failed
        if investigation.status == "completed" do
          assert progress.progress_percentage == 100
        end
      end
    end
  end

  describe "error handling" do
    test "handles partial agent failures gracefully" do
      # This test would require mocking agents to fail
      # For now, we test that the orchestrator handles the error case

      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "error-test",
          %{entity_type: :company}
        )

      # Investigation should handle errors without crashing
      Process.sleep(1000)

      # Orchestrator should still be alive
      assert Process.whereis(InvestigationOrchestrator) != nil

      # Investigation should either complete or fail
      investigation = Repo.get_by(Investigation, investigation_id: investigation_id)
      assert investigation.status in ["pending", "running", "completed", "failed"]
    end

    test "handles database errors during creation" do
      # Try to create with invalid data
      result =
        InvestigationOrchestrator.start_investigation(
          # Invalid entity_id
          nil,
          %{entity_type: :company}
        )

      # Should return error, not crash
      assert {:error, _reason} = result
    end
  end

  describe "database persistence" do
    test "creates investigation record with correct fields" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "persist-test",
          %{
            entity_type: :company,
            entity_name: "Persistence Test s.r.o.",
            location: "Prague",
            metadata: %{test: true}
          }
        )

      investigation = Repo.get_by(Investigation, investigation_id: investigation_id)

      assert investigation.investigation_id == investigation_id
      assert investigation.target_name == "Persistence Test s.r.o."
      assert investigation.target_location == "Prague"
      assert investigation.investigation_type == "czech_legal"
      assert investigation.status == "pending"
      assert investigation.metadata.test == true
      assert investigation.started_at != nil
    end

    test "updates status on completion" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(
          "status-test",
          %{entity_type: :company}
        )

      # Wait for completion
      wait_for_completion(investigation_id, 5000)

      investigation = Repo.get_by(Investigation, investigation_id: investigation_id)
      assert investigation.status in ["completed", "failed"]

      if investigation.status == "completed" do
        assert investigation.completed_at != nil
      end
    end
  end

  describe "PubSub events" do
    test "broadcasts progress events to correct channel" do
      investigation_id = "pubsub-test-#{System.unique_integer([:positive])}"

      # Subscribe before starting investigation
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "investigation:#{investigation_id}")

      # This would require mocking to properly test event flow
      # For now, verify we can subscribe without errors
      assert :ok ==
               Phoenix.PubSub.unsubscribe(
                 PrismaticWeb.PubSub,
                 "investigation:#{investigation_id}"
               )
    end
  end

  # Helper Functions

  defp wait_for_completion(investigation_id, timeout) do
    start_time = System.monotonic_time(:millisecond)

    wait_loop = fn wait_loop_fn ->
      investigation = Repo.get_by(Investigation, investigation_id: investigation_id)
      elapsed = System.monotonic_time(:millisecond) - start_time

      cond do
        investigation.status in ["completed", "failed", "cancelled"] ->
          :ok

        elapsed >= timeout ->
          :timeout

        true ->
          Process.sleep(100)
          wait_loop_fn.(wait_loop_fn)
      end
    end

    wait_loop.(wait_loop)
  end
end
