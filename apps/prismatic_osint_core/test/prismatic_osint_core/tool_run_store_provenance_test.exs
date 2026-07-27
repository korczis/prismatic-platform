defmodule PrismaticOsintCore.ToolRunStoreProvenanceTest do
  # async: false - mutates the :prismatic_osint_core, :repo application env
  # and uses the shared ToolRunStore ETS table.
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.ProvenanceArtifacts
  alias PrismaticOsintCore.Testing.ProvenanceStubRepo
  alias PrismaticOsintCore.ToolRunStore

  @result %{"company" => "ACME", "status" => "active"}

  setup do
    original_repo = Application.get_env(:prismatic_osint_core, :repo)

    if GenServer.whereis(ToolRunStore), do: GenServer.stop(ToolRunStore)

    if !Process.whereis(PrismaticOsintCore.TaskSupervisor) do
      start_supervised!({Task.Supervisor, name: PrismaticOsintCore.TaskSupervisor})
    end

    pid =
      case ToolRunStore.start_link([]) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
      end

    if :ets.info(:osint_runs) != :undefined do
      :ets.delete_all_objects(:osint_runs)
    end

    case ProvenanceStubRepo.start_link() do
      {:ok, _stub} -> :ok
      {:error, {:already_started, _stub}} -> :ok
    end

    ProvenanceStubRepo.reset()
    Application.put_env(:prismatic_osint_core, :repo, ProvenanceStubRepo)

    on_exit(fn ->
      Application.put_env(:prismatic_osint_core, :repo, original_repo)
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{store: pid}
  end

  defp create_run(opts \\ []) do
    {:ok, run} =
      ToolRunStore.create_run("provenance-tool", ProvenanceTestModule, "ACME", %{}, opts)

    run
  end

  describe "transactional completion persistence (W4 success path)" do
    test "persists artifact + tool run row and links them" do
      run = create_run()

      assert {:ok, completed} =
               ToolRunStore.update_run(run.id, %{status: :completed, result: @result})

      assert completed.status == :completed
      assert completed.persistence == :persisted
      assert is_binary(completed.artifact_id)

      {:ok, expected_hash} = ProvenanceArtifacts.compute_content_hash(@result)
      assert completed.content_hash == expected_hash

      # Artifact row persisted with the raw payload
      assert [artifact] = ProvenanceStubRepo.artifacts()
      assert artifact.id == completed.artifact_id
      assert artifact.content_hash == expected_hash
      assert artifact.raw_data == @result
      assert artifact.source_id == "provenance-tool"

      # Tool run row upserted under the SAME id as the ETS run, linked to artifact
      assert [tool_run] = ProvenanceStubRepo.tool_runs()
      assert tool_run.id == run.id
      assert tool_run.artifact_id == artifact.id
      assert tool_run.content_hash == expected_hash
      assert tool_run.status == "completed"
    end

    test "reflects provenance linkage in the ETS hot path" do
      run = create_run()
      {:ok, completed} = ToolRunStore.update_run(run.id, %{status: :completed, result: @result})

      run_id = run.id
      assert [{^run_id, ets_run}] = :ets.lookup(:osint_runs, run_id)
      assert ets_run.artifact_id == completed.artifact_id
      assert ets_run.content_hash == completed.content_hash
      assert ets_run.persistence == :persisted
    end

    test "deduplicates identical raw responses across runs" do
      run_a = create_run()
      run_b = create_run()

      {:ok, completed_a} =
        ToolRunStore.update_run(run_a.id, %{status: :completed, result: @result})

      {:ok, completed_b} =
        ToolRunStore.update_run(run_b.id, %{status: :completed, result: @result})

      assert completed_a.artifact_id == completed_b.artifact_id
      assert length(ProvenanceStubRepo.artifacts()) == 1
      assert length(ProvenanceStubRepo.tool_runs()) == 2
    end

    test "non-completion updates do not enter the transactional path" do
      run = create_run()

      {:ok, running} = ToolRunStore.update_run(run.id, %{status: :running})

      assert running.persistence == nil
      assert running.artifact_id == nil
      assert ProvenanceStubRepo.artifacts() == []
    end

    test "failed runs (no result) do not create artifacts" do
      run = create_run()

      {:ok, failed} = ToolRunStore.update_run(run.id, %{status: :failed, error: "boom"})

      assert failed.status == :failed
      assert failed.persistence == nil
      assert ProvenanceStubRepo.artifacts() == []
    end
  end

  describe "bounded retry (W4)" do
    test "retries transient failures and succeeds within the attempt budget" do
      run = create_run()

      # First two artifact inserts fail, third attempt succeeds.
      ProvenanceStubRepo.set_fail_inserts(2)

      assert {:ok, completed} =
               ToolRunStore.update_run(run.id, %{status: :completed, result: @result})

      assert completed.persistence == :persisted
      assert is_binary(completed.artifact_id)
      assert ProvenanceStubRepo.transaction_count() == 3
      assert [_artifact] = ProvenanceStubRepo.artifacts()
    end

    test "returns provenance_write_failed after exhausting all attempts" do
      run = create_run()

      # More failures than the 3-attempt budget.
      ProvenanceStubRepo.set_fail_inserts(10)

      assert {:error, :provenance_write_failed} =
               ToolRunStore.update_run(run.id, %{status: :completed, result: @result})

      assert ProvenanceStubRepo.transaction_count() == 3

      # The completion transaction wrote nothing durable (atomicity
      # preserved). A best-effort "pending" row from create_run may exist,
      # but no completed state and no artifact linkage ever landed.
      assert ProvenanceStubRepo.artifacts() == []
      refute Enum.any?(ProvenanceStubRepo.tool_runs(), &(&1.status == "completed"))
      refute Enum.any?(ProvenanceStubRepo.tool_runs(), & &1.artifact_id)

      # The failure is explicit in the run record, never silent
      {:ok, flagged} = ToolRunStore.get_run(run.id)
      assert flagged.persistence == :failed
      assert flagged.status == :completed
    end

    test "emits write_failed telemetry on final failure" do
      handler_id = "provenance-write-failed-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler_id,
          [:prismatic_osint_core, :provenance, :write_failed],
          fn event, measurements, metadata, test_pid ->
            send(test_pid, {:telemetry, event, measurements, metadata})
          end,
          self()
        )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      run = create_run()
      ProvenanceStubRepo.set_fail_inserts(10)

      assert {:error, :provenance_write_failed} =
               ToolRunStore.update_run(run.id, %{status: :completed, result: @result})

      run_id = run.id

      assert_receive {:telemetry, [:prismatic_osint_core, :provenance, :write_failed],
                      %{attempts: 3}, %{run_id: ^run_id, tool_slug: "provenance-tool"}}
    end
  end

  describe "guarded degradation (explicit, never silent)" do
    test "flags the run when no repo is configured" do
      handler_id = "provenance-degraded-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler_id,
          [:prismatic_osint_core, :provenance, :degraded],
          fn event, measurements, metadata, test_pid ->
            send(test_pid, {:telemetry, event, measurements, metadata})
          end,
          self()
        )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      Application.put_env(:prismatic_osint_core, :repo, nil)

      run = create_run()

      assert {:ok, completed} =
               ToolRunStore.update_run(run.id, %{status: :completed, result: @result})

      assert completed.status == :completed
      assert completed.persistence == {:degraded, :repo_not_configured}
      assert completed.artifact_id == nil

      run_id = run.id

      assert_receive {:telemetry, [:prismatic_osint_core, :provenance, :degraded], %{count: 1},
                      %{run_id: ^run_id, reason: :repo_not_configured}}
    end

    test "flags the run when the configured repo is not started" do
      # A module with no registered process and no Ecto registry entry.
      Application.put_env(:prismatic_osint_core, :repo, PrismaticOsintCore.NoSuchRepo)

      run = create_run()

      assert {:ok, completed} =
               ToolRunStore.update_run(run.id, %{status: :completed, result: @result})

      assert completed.persistence == {:degraded, :repo_not_started}
      assert completed.artifact_id == nil
    end
  end

  describe "provenance field protection" do
    test "external updates cannot forge provenance fields" do
      run = create_run()

      {:ok, updated} =
        ToolRunStore.update_run(run.id, %{
          status: :running,
          artifact_id: "forged",
          content_hash: "forged",
          persistence: :persisted
        })

      assert updated.artifact_id == nil
      assert updated.content_hash == nil
      assert updated.persistence == nil
    end
  end
end
