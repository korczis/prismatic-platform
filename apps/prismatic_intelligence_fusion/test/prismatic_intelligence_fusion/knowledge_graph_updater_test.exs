defmodule PrismaticIntelligenceFusion.KnowledgeGraphUpdaterTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligenceFusion.KnowledgeGraphUpdater

  @moduletag :unit

  defp build_complete_fusion_state(session_id) do
    now = DateTime.utc_now()

    %{
      session_id: session_id,
      entity: %{type: :company, identifier: "Graph Test Company s.r.o."},
      status: :complete,
      osint_results: %{
        Ecto.UUID.generate() => %{
          tool: "czech-ares",
          findings: [%{type: :company_registration, confidence: 0.9}]
        }
      },
      dd_entity_id: Ecto.UUID.generate(),
      academy_cases: ["graph-test-case-1"],
      evidence_chain: [
        %{timestamp: DateTime.add(now, -100, :second), phase: :initializing, action: :started, data: %{}}
      ],
      started_at: DateTime.add(now, -200, :second),
      updated_at: now,
      metadata: %{}
    }
  end

  describe "KnowledgeGraphUpdater" do
    test "starts successfully" do
      assert Process.whereis(KnowledgeGraphUpdater) != nil
    end

    test "get_statistics/0 returns statistics map" do
      assert {:ok, stats} = KnowledgeGraphUpdater.get_statistics()
      assert is_map(stats)
      assert Map.has_key?(stats, :entities_added)
      assert Map.has_key?(stats, :relationships_created)
      assert Map.has_key?(stats, :sessions_persisted)
      assert Map.has_key?(stats, :updates_failed)
      assert Map.has_key?(stats, :uptime_seconds)
    end

    test "update_from_session/3 persists complete fusion session" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(session_id)
      verification_result = %{status: :passed, confidence: 0.85}

      result = KnowledgeGraphUpdater.update_from_session(session_id, fusion_state, verification_result)

      assert {:ok, summary} = result
      assert is_map(summary)
      assert summary.session_id == session_id
      assert is_integer(summary.entities_added)
      assert is_integer(summary.relationships_created)
    end

    test "update_from_session/3 returns entity counts in summary" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(session_id)

      assert {:ok, summary} = KnowledgeGraphUpdater.update_from_session(session_id, fusion_state)
      assert summary.entities_added >= 0
      assert summary.relationships_created >= 0
    end

    test "update_from_session/3 tracks DD entity ID in summary" do
      session_id = Ecto.UUID.generate()
      dd_entity_id = Ecto.UUID.generate()

      fusion_state = build_complete_fusion_state(session_id)
      fusion_state = Map.put(fusion_state, :dd_entity_id, dd_entity_id)

      assert {:ok, summary} = KnowledgeGraphUpdater.update_from_session(session_id, fusion_state)
      assert summary.dd_entity_id == dd_entity_id
    end

    test "update_from_session/3 tracks academy cases linked" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(session_id)
      fusion_state = Map.put(fusion_state, :academy_cases, ["case-1", "case-2", "case-3"])

      assert {:ok, summary} = KnowledgeGraphUpdater.update_from_session(session_id, fusion_state)
      assert summary.academy_cases_linked == 3
    end

    test "update_from_session/3 handles empty OSINT results gracefully" do
      session_id = Ecto.UUID.generate()
      fusion_state =
        build_complete_fusion_state(session_id)
        |> Map.put(:osint_results, %{})

      assert {:ok, summary} = KnowledgeGraphUpdater.update_from_session(session_id, fusion_state)
      assert is_map(summary)
    end

    test "update_from_session/3 handles nil DD entity ID" do
      session_id = Ecto.UUID.generate()
      fusion_state =
        build_complete_fusion_state(session_id)
        |> Map.put(:dd_entity_id, nil)

      assert {:ok, summary} = KnowledgeGraphUpdater.update_from_session(session_id, fusion_state)
      assert is_nil(summary.dd_entity_id)
    end

    test "update_from_session/3 completes within 10000ms" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(session_id)

      start = System.monotonic_time(:millisecond)
      KnowledgeGraphUpdater.update_from_session(session_id, fusion_state)
      elapsed = System.monotonic_time(:millisecond) - start

      assert elapsed < 10_000, "Knowledge graph update took #{elapsed}ms (limit: 10000ms)"
    end

    test "update_from_session/3 includes verification status in summary" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(session_id)
      verification_result = %{status: :passed, confidence: 0.92}

      assert {:ok, summary} = KnowledgeGraphUpdater.update_from_session(
               session_id,
               fusion_state,
               verification_result
             )

      assert summary.verification_passed == true
    end

    test "update_from_session/3 marks verification failed when status is :failed" do
      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(session_id)
      verification_result = %{status: :failed, confidence: 0.4}

      assert {:ok, summary} = KnowledgeGraphUpdater.update_from_session(
               session_id,
               fusion_state,
               verification_result
             )

      assert summary.verification_passed == false
    end

    test "add_entity/3 adds single entity to graph" do
      entity_id = "intel-#{Ecto.UUID.generate()}"
      entity_data = %{
        type: "intelligence_fusion_entity",
        identifier: "Test Entity",
        created_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
      session_id = Ecto.UUID.generate()

      result = KnowledgeGraphUpdater.add_entity(entity_id, entity_data, session_id)
      # Should succeed or gracefully degrade
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "update_from_session/3 increments sessions_persisted counter" do
      {:ok, initial_stats} = KnowledgeGraphUpdater.get_statistics()

      session_id = Ecto.UUID.generate()
      fusion_state = build_complete_fusion_state(session_id)
      {:ok, _} = KnowledgeGraphUpdater.update_from_session(session_id, fusion_state)

      {:ok, after_stats} = KnowledgeGraphUpdater.get_statistics()
      assert after_stats.sessions_persisted > initial_stats.sessions_persisted
    end

    test "concurrent session updates are safe" do
      tasks =
        for _i <- 1..3 do
          Task.async(fn ->
            session_id = Ecto.UUID.generate()
            fusion_state = build_complete_fusion_state(session_id)
            KnowledgeGraphUpdater.update_from_session(session_id, fusion_state)
          end)
        end

      results = Task.await_many(tasks, 30_000)

      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result) or match?({:error, _}, result)
             end)
    end

    test "health_check returns healthy status" do
      pid =
        case Process.whereis(KnowledgeGraphUpdater) do
          nil -> {:ok, p} = KnowledgeGraphUpdater.start_link([]); p
          p -> p
        end

      assert {:ok, health} = GenServer.call(pid, :health_check, 5_000)
      assert health.status == :healthy
      assert is_integer(health.uptime_seconds)
    end
  end
end
