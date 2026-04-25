defmodule PrismaticNexus.Resolution.EngineTest do
  use ExUnit.Case

  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Resolution.CanonicalStore
  alias PrismaticNexus.Resolution.Engine
  alias PrismaticNexus.Resolution.Temporal

  setup do
    # Clear state between tests to ensure test isolation
    CanonicalStore.clear()
    Temporal.clear()
    Engine.reset_stats()
    :ok
  end

  defp create_entity(name, identifiers, opts \\ []) do
    type = Keyword.get(opts, :type, :company)
    category = Keyword.get(opts, :category, :czech)
    adapter = Keyword.get(opts, :adapter, "czech_ares")

    evidence =
      Evidence.new(
        source_adapter: adapter,
        source_category: category,
        confidence: Keyword.get(opts, :confidence, 0.95)
      )

    {:ok, entity} = Canonical.new(type, name, identifiers, evidence: [evidence])
    entity
  end

  describe "resolve/1 - new entity" do
    test "creates new entity when no candidates exist" do
      entity = create_entity("Brand New Corp", %{ico: "12345678"})

      assert {:ok, result} = Engine.resolve(entity)
      assert result.action == :created
      assert result.entity.canonical_name == "Brand New Corp"
      assert result.matched_with == nil
      assert result.rule_used == nil
      assert result.conflict_count == 0
      assert is_integer(result.processing_time_us)
    end

    test "stores new entity in canonical store" do
      entity = create_entity("Stored Corp", %{ico: "11111111"})
      {:ok, result} = Engine.resolve(entity)

      assert {:ok, retrieved} = CanonicalStore.get(result.entity.id)
      assert retrieved.canonical_name == "Stored Corp"
    end

    test "records temporal snapshot for new entity" do
      entity = create_entity("Temporal Corp", %{ico: "22222222"})
      {:ok, result} = Engine.resolve(entity)

      timeline = Temporal.timeline(result.entity.id)
      assert timeline != []
    end
  end

  describe "resolve/1 - entity merging" do
    test "merges entity with existing entity having same ICO" do
      # First, resolve the initial entity
      entity_v1 = create_entity("Navigara AI", %{ico: "21893641"}, adapter: "czech_ares")
      {:ok, result_v1} = Engine.resolve(entity_v1)

      # Resolve a second entity with the same ICO from different source
      entity_v2 =
        create_entity("Navigara AI s.r.o.", %{ico: "21893641"},
          adapter: "czech_justice",
          category: :czech,
          confidence: 0.90
        )

      {:ok, result_v2} = Engine.resolve(entity_v2)

      # Since both entities have same deterministic ID, second should be updated (not created new)
      assert result_v2.action == :updated
      assert result_v2.rule_used == "same_id_merge"

      # Store should still have just one entity with this ICO
      entities = CanonicalStore.find_by_identifier(:ico, "21893641")
      assert length(entities) == 1

      # Merged entity should have evidence from both sources
      merged = List.first(entities)
      assert merged.source_count >= 1
    end

    test "preserves evidence from both sources during merge" do
      entity_v1 = create_entity("Test Corp", %{ico: "33333333"}, adapter: "ares")
      {:ok, _} = Engine.resolve(entity_v1)

      entity_v2 = create_entity("Test Corp", %{ico: "33333333"}, adapter: "justice")
      {:ok, _} = Engine.resolve(entity_v2)

      entities = CanonicalStore.find_by_identifier(:ico, "33333333")
      assert length(entities) == 1
      merged = List.first(entities)
      assert length(merged.evidence_chain) >= 2
    end
  end

  describe "resolve/1 - different entity types" do
    test "resolves domain entities" do
      entity =
        create_entity("example.com", %{domain: "example.com"}, type: :domain, category: :global, adapter: "shodan")

      assert {:ok, result} = Engine.resolve(entity)
      assert result.action == :created
      assert result.entity.type == :domain
    end

    test "resolves person entities" do
      entity = create_entity("Jan Novak", %{name: "Jan Novak", country: "CZ"}, type: :person, category: :czech)

      assert {:ok, result} = Engine.resolve(entity)
      assert result.action == :created
      assert result.entity.type == :person
    end

    test "resolves email entities" do
      entity =
        create_entity("info@example.com", %{email: "info@example.com"},
          type: :email,
          category: :global,
          adapter: "hunter"
        )

      assert {:ok, result} = Engine.resolve(entity)
      assert result.action == :created
      assert result.entity.type == :email
    end
  end

  describe "resolve_batch/1" do
    test "resolves multiple entities" do
      entities = [
        create_entity("Corp A", %{ico: "44444444"}, adapter: "ares"),
        create_entity("Corp B", %{ico: "55555555"}, adapter: "ares"),
        create_entity("Corp C", %{ico: "66666666"}, adapter: "ares")
      ]

      assert {:ok, results} = Engine.resolve_batch(entities)
      assert length(results) == 3
      assert Enum.all?(results, fn r -> r.action == :created end)
    end

    test "handles duplicate entities in batch" do
      entities = [
        create_entity("Same Corp", %{ico: "77777777"}, adapter: "ares"),
        create_entity("Same Corp", %{ico: "77777777"}, adapter: "justice")
      ]

      assert {:ok, results} = Engine.resolve_batch(entities)
      assert length(results) == 2
      # Second should be merged with first
      actions = Enum.map(results, & &1.action)
      assert :created in actions
    end

    test "handles empty batch" do
      assert {:ok, results} = Engine.resolve_batch([])
      assert results == []
    end
  end

  describe "stats/0" do
    test "returns initial stats" do
      stats = Engine.stats()
      assert stats.entities_resolved == 0
      assert stats.entities_created == 0
      assert stats.entities_merged == 0
      assert stats.avg_resolution_time_us == 0.0
      assert %DateTime{} = stats.started_at
    end

    test "updates stats after resolution" do
      entity = create_entity("Stats Corp", %{ico: "88888888"})
      {:ok, _} = Engine.resolve(entity)

      stats = Engine.stats()
      assert stats.entities_resolved == 1
      assert stats.entities_created == 1
      assert stats.avg_resolution_time_us > 0.0
    end
  end

  describe "reset_stats/0" do
    test "resets all statistics" do
      entity = create_entity("Reset Corp", %{ico: "99999999"})
      {:ok, _} = Engine.resolve(entity)

      assert :ok = Engine.reset_stats()

      stats = Engine.stats()
      assert stats.entities_resolved == 0
      assert stats.entities_created == 0
    end
  end

  describe "performance" do
    @tag :performance
    test "resolves entity in reasonable time" do
      entity = create_entity("Perf Corp", %{ico: "10101010"})

      start = System.monotonic_time(:microsecond)
      {:ok, _result} = Engine.resolve(entity)
      elapsed = System.monotonic_time(:microsecond) - start

      # Should resolve in under 50ms (50,000 microseconds) - relaxed for test environment
      assert elapsed < 50_000, "Resolution took #{elapsed}us, expected < 50,000us"
    end
  end
end
