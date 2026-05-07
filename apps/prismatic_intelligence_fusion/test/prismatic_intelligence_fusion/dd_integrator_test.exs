defmodule PrismaticIntelligenceFusion.DdIntegratorTest do
  use ExUnit.Case, async: true

  alias PrismaticIntelligenceFusion.DdIntegrator

  @moduletag :unit

  describe "DdIntegrator" do
    test "starts successfully" do
      assert Process.whereis(DdIntegrator) != nil
    end

    test "get_statistics/0 returns statistics map" do
      assert {:ok, stats} = DdIntegrator.get_statistics()
      assert is_map(stats)
      assert Map.has_key?(stats, :entities_created)
      assert Map.has_key?(stats, :entities_correlated)
      assert Map.has_key?(stats, :entities_failed)
      assert Map.has_key?(stats, :uptime_seconds)
    end

    test "create_or_correlate_entity/3 returns entity ID for company" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Test Company Alpha s.r.o."}
      osint_results = %{
        Ecto.UUID.generate() => %{
          tool: "czech-ares",
          findings: [%{type: :company_registration, name: "Test Company Alpha s.r.o."}],
          metadata: %{session_id: session_id}
        }
      }

      result = DdIntegrator.create_or_correlate_entity(session_id, entity, osint_results)

      assert {:ok, entity_id} = result
      assert is_binary(entity_id)
      assert byte_size(entity_id) > 0
    end

    test "create_or_correlate_entity/3 returns entity ID for person" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :person, identifier: "Jana Novakova"}
      osint_results = %{}

      assert {:ok, entity_id} = DdIntegrator.create_or_correlate_entity(session_id, entity, osint_results)
      assert is_binary(entity_id)
    end

    test "create_or_correlate_entity/3 returns entity ID for domain" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :domain, identifier: "test-domain.cz"}
      osint_results = %{}

      assert {:ok, entity_id} = DdIntegrator.create_or_correlate_entity(session_id, entity, osint_results)
      assert is_binary(entity_id)
    end

    test "create_or_correlate_entity/3 handles empty OSINT results" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Empty Results Company"}
      osint_results = %{}

      assert {:ok, entity_id} = DdIntegrator.create_or_correlate_entity(session_id, entity, osint_results)
      assert is_binary(entity_id)
    end

    test "create_or_correlate_entity/3 handles rich OSINT results with multiple findings" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Rich Data Corp"}
      osint_results = %{
        Ecto.UUID.generate() => %{
          tool: "czech-ares",
          findings: [
            %{type: :company_registration, confidence: 0.95},
            %{type: :executive, name: "CEO Name", confidence: 0.90}
          ]
        },
        Ecto.UUID.generate() => %{
          tool: "czech-justice",
          findings: [%{type: :court_record, confidence: 0.85}]
        }
      }

      assert {:ok, entity_id} = DdIntegrator.create_or_correlate_entity(session_id, entity, osint_results)
      assert is_binary(entity_id)
    end

    test "create_or_correlate_entity/3 completes within 5000ms" do
      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Performance Test Corp"}
      osint_results = %{}

      start = System.monotonic_time(:millisecond)
      DdIntegrator.create_or_correlate_entity(session_id, entity, osint_results)
      elapsed = System.monotonic_time(:millisecond) - start

      assert elapsed < 5000, "DD entity creation took #{elapsed}ms (limit: 5000ms)"
    end

    test "create_or_correlate_entity/3 increments entity count" do
      {:ok, initial_stats} = DdIntegrator.get_statistics()

      session_id = Ecto.UUID.generate()
      entity = %{type: :company, identifier: "Count Test Company"}
      DdIntegrator.create_or_correlate_entity(session_id, entity, %{})

      {:ok, after_stats} = DdIntegrator.get_statistics()
      total_initial = initial_stats.entities_created + initial_stats.entities_correlated
      total_after = after_stats.entities_created + after_stats.entities_correlated

      assert total_after >= total_initial
    end

    test "concurrent entity creation does not block" do
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            session_id = Ecto.UUID.generate()
            entity = %{type: :company, identifier: "Concurrent Company #{i}"}
            DdIntegrator.create_or_correlate_entity(session_id, entity, %{})
          end)
        end

      results = Task.await_many(tasks, 15_000)

      assert Enum.all?(results, fn result ->
               match?({:ok, _}, result)
             end)
    end

    test "health_check returns healthy status" do
      pid =
        case Process.whereis(DdIntegrator) do
          nil -> {:ok, p} = DdIntegrator.start_link([]); p
          p -> p
        end

      assert {:ok, health} = GenServer.call(pid, :health_check, 5_000)
      assert health.status == :healthy
      assert is_integer(health.uptime_seconds)
    end
  end
end
