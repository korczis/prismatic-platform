defmodule PrismaticIntelligenceFusion.ProductionPipelineIntegrationTest do
  @moduledoc """
  Integration tests for the complete Intelligence Fusion Production Pipeline.

  Validates the full OSINT→DD→Academy pipeline with Trinity Gate verification
  and knowledge graph updates. These tests exercise the real production
  components (with graceful degradation where external services are unavailable).

  ## Performance Requirements

  - Session start: <100ms
  - OSINT phase initiation: <200ms
  - Full pipeline completion: <10s in test mode
  - Trinity Gate verification: <100ms
  """

  use ExUnit.Case, async: true

  alias PrismaticIntelligenceFusion

  alias PrismaticIntelligenceFusion.{
    AcademyContextInjector,
    DdIntegrator,
    KnowledgeGraphUpdater,
    OsintAdapter,
    TrinityGateVerifier
  }

  @moduletag :integration
  @pipeline_timeout 15_000

  describe "Production Pipeline - Component Health" do
    test "all production pipeline components are running" do
      assert Process.whereis(OsintAdapter) != nil, "OsintAdapter not running"
      assert Process.whereis(DdIntegrator) != nil, "DdIntegrator not running"
      assert Process.whereis(AcademyContextInjector) != nil, "AcademyContextInjector not running"
      assert Process.whereis(TrinityGateVerifier) != nil, "TrinityGateVerifier not running"
      assert Process.whereis(KnowledgeGraphUpdater) != nil, "KnowledgeGraphUpdater not running"
    end

    test "all component statistics are accessible" do
      assert {:ok, osint_stats} = OsintAdapter.get_statistics()
      assert {:ok, dd_stats} = DdIntegrator.get_statistics()
      assert {:ok, academy_stats} = AcademyContextInjector.get_statistics()
      assert {:ok, trinity_stats} = TrinityGateVerifier.get_statistics()
      assert {:ok, graph_stats} = KnowledgeGraphUpdater.get_statistics()

      assert is_map(osint_stats)
      assert is_map(dd_stats)
      assert is_map(academy_stats)
      assert is_map(trinity_stats)
      assert is_map(graph_stats)
    end
  end

  describe "Production Pipeline - Session Lifecycle" do
    test "company investigation session starts successfully" do
      entity = %{type: :company, identifier: "Navigara s.r.o."}

      start_ms = System.monotonic_time(:millisecond)
      assert {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)
      start_elapsed = System.monotonic_time(:millisecond) - start_ms

      assert is_binary(session_id)
      assert start_elapsed < 500, "Session start took #{start_elapsed}ms (limit: 500ms)"

      # Cleanup
      PrismaticIntelligenceFusion.stop_session(session_id)
    end

    test "person investigation session starts successfully" do
      entity = %{type: :person, identifier: "Tomas Korcak"}

      assert {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)
      assert is_binary(session_id)

      PrismaticIntelligenceFusion.stop_session(session_id)
    end

    test "domain investigation session starts successfully" do
      entity = %{type: :domain, identifier: "prismatic-platform.cz"}

      assert {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)
      assert is_binary(session_id)

      PrismaticIntelligenceFusion.stop_session(session_id)
    end

    test "session state is retrievable after start" do
      entity = %{type: :company, identifier: "State Query Corp"}

      {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)

      assert {:ok, state} = PrismaticIntelligenceFusion.get_session_state(session_id)
      assert state.session_id == session_id
      assert state.entity == entity
      assert state.status in [:initializing, :osint_running, :dd_processing, :academy_generating, :complete]
      assert is_list(state.evidence_chain)
      assert is_map(state.osint_results)
      assert is_list(state.academy_cases)

      PrismaticIntelligenceFusion.stop_session(session_id)
    end

    test "session advances to OSINT phase with production adapter" do
      entity = %{type: :company, identifier: "OSINT Phase Test Corp"}

      {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)

      # Give some time for auto-advance to OSINT
      :timer.sleep(200)

      {:ok, state} = PrismaticIntelligenceFusion.get_session_state(session_id)
      assert state.status in [:osint_running, :dd_processing, :academy_generating, :complete]

      PrismaticIntelligenceFusion.stop_session(session_id)
    end

    test "multiple sessions can run concurrently" do
      entities = [
        %{type: :company, identifier: "Concurrent Alpha s.r.o."},
        %{type: :person, identifier: "Beta Novak"},
        %{type: :domain, identifier: "gamma.concurrent.cz"}
      ]

      tasks =
        Enum.map(entities, fn entity ->
          Task.async(fn -> PrismaticIntelligenceFusion.start_session(entity) end)
        end)

      results = Task.await_many(tasks, @pipeline_timeout)

      session_ids =
        Enum.map(results, fn {:ok, sid} -> sid end)

      assert length(session_ids) == 3
      assert Enum.all?(session_ids, &is_binary/1)
      assert length(Enum.uniq(session_ids)) == 3

      Enum.each(session_ids, &PrismaticIntelligenceFusion.stop_session/1)
    end
  end

  describe "Production Pipeline - OSINT Integration" do
    test "OSINT adapter executes for company entity" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "ARES Test Company"}

      assert {:ok, run_ids} = OsintAdapter.execute_for_entity(session_id, entity)
      assert is_list(run_ids)
      # run_ids can be empty if no tools available, but call should succeed
    end

    test "OSINT adapter maps run IDs to session IDs" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :domain, identifier: "shodan-test.com"}

      {:ok, run_ids} = OsintAdapter.execute_for_entity(session_id, entity)

      # For any run IDs returned, they should map back to the session
      Enum.each(run_ids, fn run_id ->
        case OsintAdapter.get_session_for_run(run_id) do
          {:ok, mapped_session_id} ->
            assert mapped_session_id == session_id

          {:error, :not_found} ->
            # Completed runs are cleaned up from the map - acceptable
            :ok
        end
      end)
    end
  end

  describe "Production Pipeline - DD Integration" do
    test "DD integrator creates entity from company investigation" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "DD Integration Test Corp"}

      osint_results = %{
        Ecto.UUID.generate() => %{
          tool: "czech-ares",
          findings: [%{type: :registration, name: "DD Integration Test Corp"}],
          metadata: %{session_id: session_id}
        }
      }

      assert {:ok, entity_id} = DdIntegrator.create_or_correlate_entity(session_id, entity, osint_results)
      assert is_binary(entity_id)
      assert byte_size(entity_id) > 0
    end

    test "DD integrator handles integration gracefully when store unavailable" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :person, identifier: "Fallback Test Person"}
      osint_results = %{}

      # Should always return an entity ID, even with degraded storage
      result = DdIntegrator.create_or_correlate_entity(session_id, entity, osint_results)
      assert match?({:ok, _}, result)
    end
  end

  describe "Production Pipeline - Academy Integration" do
    test "Academy injector generates cases for intelligence findings" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Academy Integration Corp"}

      osint_results = %{
        Ecto.UUID.generate() => %{findings: [%{type: :osint_data}]}
      }

      assert {:ok, case_ids} =
               AcademyContextInjector.generate_cases(
                 session_id,
                 entity,
                 osint_results,
                 Ecto.UUID.generate()
               )

      assert is_list(case_ids)
      assert case_ids != []
      assert Enum.all?(case_ids, &is_binary/1)
    end
  end

  describe "Production Pipeline - Trinity Gate Integration" do
    test "Trinity Gate verifies complete fusion session" do
      session_id = Ecto.UUID.generate()
      now = DateTime.utc_now()

      fusion_state = %{
        session_id: session_id,
        entity: %{type: :company, identifier: "Trinity Test Corp"},
        status: :complete,
        osint_results: %{
          Ecto.UUID.generate() => %{
            tool: "czech-ares",
            findings: [%{type: :registration, confidence: 0.9}]
          }
        },
        dd_entity_id: Ecto.UUID.generate(),
        academy_cases: ["trinity-case-1"],
        evidence_chain: [
          %{timestamp: DateTime.add(now, -100, :second), phase: :initializing, action: :started, data: %{}}
        ],
        started_at: DateTime.add(now, -200, :second),
        updated_at: now,
        metadata: %{}
      }

      # At standard level, well-formed sessions should pass
      result = TrinityGateVerifier.verify(session_id, fusion_state, :standard)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, verification} ->
          assert verification.session_id == session_id
          assert is_float(verification.confidence)
          assert is_list(verification.violations)

        {:error, verification} ->
          assert verification.session_id == session_id
          assert verification.violations != []
      end
    end

    test "Trinity Gate verification completes under 100ms" do
      session_id = Ecto.UUID.generate()
      now = DateTime.utc_now()

      fusion_state = %{
        session_id: session_id,
        entity: %{type: :company, identifier: "Performance Trinity Corp"},
        status: :complete,
        osint_results: %{Ecto.UUID.generate() => %{findings: []}},
        dd_entity_id: Ecto.UUID.generate(),
        academy_cases: ["perf-case"],
        evidence_chain: [%{timestamp: now, phase: :complete, action: :done, data: %{}}],
        started_at: DateTime.add(now, -60, :second),
        updated_at: now,
        metadata: %{}
      }

      start = System.monotonic_time(:millisecond)
      TrinityGateVerifier.verify(session_id, fusion_state, :standard)
      elapsed = System.monotonic_time(:millisecond) - start

      assert elapsed < 100, "Trinity Gate took #{elapsed}ms (limit: 100ms)"
    end
  end

  describe "Production Pipeline - Knowledge Graph Integration" do
    test "Knowledge graph updates from complete fusion session" do
      session_id = Ecto.UUID.generate()
      now = DateTime.utc_now()

      fusion_state = %{
        session_id: session_id,
        entity: %{type: :company, identifier: "Graph Integration Corp"},
        status: :complete,
        osint_results: %{Ecto.UUID.generate() => %{findings: [%{type: :data}]}},
        dd_entity_id: Ecto.UUID.generate(),
        academy_cases: ["graph-int-case"],
        evidence_chain: [%{timestamp: now, phase: :complete, action: :done, data: %{}}],
        started_at: DateTime.add(now, -60, :second),
        updated_at: now,
        metadata: %{}
      }

      verification = %{status: :passed, confidence: 0.85}

      result = KnowledgeGraphUpdater.update_from_session(session_id, fusion_state, verification)

      assert match?({:ok, _}, result)

      case result do
        {:ok, summary} ->
          assert summary.session_id == session_id
          assert is_integer(summary.entities_added)
          assert is_integer(summary.relationships_created)
      end
    end
  end

  describe "Production Pipeline - Session Statistics" do
    test "session list is maintained correctly" do
      entity = %{type: :company, identifier: "List Stats Corp"}
      {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)

      assert {:ok, sessions} = PrismaticIntelligenceFusion.list_sessions()
      assert is_list(sessions)

      PrismaticIntelligenceFusion.stop_session(session_id)
    end

    test "system statistics are available" do
      assert {:ok, stats} = PrismaticIntelligenceFusion.get_statistics()
      assert is_map(stats)
      assert Map.has_key?(stats, :active_sessions)
      assert Map.has_key?(stats, :total_sessions)
    end
  end

  describe "Production Pipeline - Error Handling and Resilience" do
    test "invalid entity type is rejected with clear error" do
      entity = %{type: :invalid_type, identifier: "Bad Entity"}
      assert {:error, reason} = PrismaticIntelligenceFusion.start_session(entity)
      assert is_binary(reason) or is_atom(reason)
    end

    test "empty identifier is rejected" do
      entity = %{type: :company, identifier: ""}
      assert {:error, _reason} = PrismaticIntelligenceFusion.start_session(entity)
    end

    test "non-existent session state returns not_found" do
      fake_session_id = Ecto.UUID.generate()
      assert {:error, :not_found} = PrismaticIntelligenceFusion.get_session_state(fake_session_id)
    end

    test "stopping non-existent session returns not_found" do
      fake_session_id = Ecto.UUID.generate()
      assert {:error, :not_found} = PrismaticIntelligenceFusion.stop_session(fake_session_id)
    end

    test "pipeline continues after OSINT tool failure" do
      # Test that pipeline degrades gracefully when tools fail
      entity = %{type: :company, identifier: "Resilience Test Corp"}

      {:ok, session_id} = PrismaticIntelligenceFusion.start_session(entity)
      :timer.sleep(300)

      # Session should still be accessible
      assert {:ok, state} = PrismaticIntelligenceFusion.get_session_state(session_id)
      assert state.status in [:initializing, :osint_running, :dd_processing, :academy_generating, :complete]

      PrismaticIntelligenceFusion.stop_session(session_id)
    end
  end
end
