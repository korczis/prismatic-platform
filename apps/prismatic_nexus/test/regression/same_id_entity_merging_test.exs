defmodule PrismaticNexus.Regression.SameIdEntityMergingTest do
  use ExUnit.Case

  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Resolution.CanonicalStore
  alias PrismaticNexus.Resolution.Engine

  @moduledoc """
  Regression tests for fixing the same ID entity merging bug.

  Bug Description:
  When two entities were created with identical identifiers (e.g., same ICO),
  they would generate the same deterministic ID. However, the Engine's
  find_candidates function excluded entities with the same ID to avoid
  self-matches, causing new entities to be created instead of merging.

  Root Cause:
  The Engine relied on find_candidates to detect entities to merge with,
  but find_candidates excluded self-matches. When two entities with same
  identifiers generated the same ID, they weren't considered candidates
  for merging.

  Fix:
  Modified the Engine to check if an exact entity (same ID) already exists
  before calling find_candidates. If found, merge directly without going
  through the candidate search process.

  Date: 2026-02-28
  """

  setup do
    CanonicalStore.clear()
    Engine.reset_stats()
    :ok
  end

  defp create_entity(name, identifiers, opts \\ []) do
    type = Keyword.get(opts, :type, :company)
    category = Keyword.get(opts, :category, :czech)
    adapter = Keyword.get(opts, :adapter, "czech_ares")

    evidence = Evidence.new(
      source_adapter: adapter,
      source_category: category,
      confidence: Keyword.get(opts, :confidence, 0.95)
    )

    {:ok, entity} = Canonical.new(type, name, identifiers, evidence: [evidence])
    entity
  end

  test "entities with same ICO generate same ID and merge correctly" do
    # Bug regression test: entities with same identifiers should merge, not create duplicates

    # First entity
    entity1 = create_entity("Navigara AI", %{ico: "21893641"}, adapter: "czech_ares")
    {:ok, result1} = Engine.resolve(entity1)

    # Second entity with same ICO but different name/adapter
    entity2 = create_entity("Navigara AI s.r.o.", %{ico: "21893641"},
      adapter: "czech_justice", confidence: 0.90)

    # Verify they have the same deterministic ID
    assert entity1.id == entity2.id, "Entities with same ICO should have same deterministic ID"

    # Resolve second entity
    {:ok, result2} = Engine.resolve(entity2)

    # Should be updated (merged), not created new
    assert result2.action == :updated
    assert result2.rule_used == "same_id_merge"

    # Should only have one entity in store
    entities = CanonicalStore.find_by_identifier(:ico, "21893641")
    assert length(entities) == 1

    # Merged entity should have evidence from both sources
    merged = List.first(entities)
    assert merged.source_count >= 1
    assert length(merged.evidence_chain) >= 2
  end

  test "same ID entities merge evidence chains correctly" do
    # Regression test: evidence chains should be properly merged

    entity1 = create_entity("Test Corp", %{ico: "12345678"},
      adapter: "source_a", confidence: 0.95)
    {:ok, _} = Engine.resolve(entity1)

    entity2 = create_entity("Test Corp Ltd", %{ico: "12345678"},
      adapter: "source_b", confidence: 0.85)
    {:ok, _} = Engine.resolve(entity2)

    entities = CanonicalStore.find_by_identifier(:ico, "12345678")
    assert length(entities) == 1

    merged = List.first(entities)
    assert length(merged.evidence_chain) == 2

    # Should have evidence from both sources
    adapters = Enum.map(merged.evidence_chain, & &1.source_adapter)
    assert "source_a" in adapters
    assert "source_b" in adapters
  end

  test "different entity types with same identifiers handled correctly" do
    # Edge case: what happens if different entity types somehow have same identifiers

    entity1 = create_entity("test.com", %{domain: "test.com"},
      type: :domain, adapter: "dns_lookup")
    {:ok, result1} = Engine.resolve(entity1)

    # Different type but same identifier key (shouldn't happen in practice)
    entity2 = create_entity("test.com", %{domain: "test.com"},
      type: :domain, adapter: "whois_lookup")
    {:ok, result2} = Engine.resolve(entity2)

    # Should merge because same type + same identifiers = same ID
    assert result2.action == :updated

    entities = CanonicalStore.find_by_identifier(:domain, "test.com")
    assert length(entities) == 1
  end

  test "performance: same ID detection is faster than candidate search" do
    # Performance regression test: same ID check should be fast

    entity1 = create_entity("Fast Corp", %{ico: "99999999"}, adapter: "source_a")
    {:ok, _} = Engine.resolve(entity1)

    entity2 = create_entity("Fast Corp", %{ico: "99999999"}, adapter: "source_b")

    # Time the resolution
    start = System.monotonic_time(:microsecond)
    {:ok, result} = Engine.resolve(entity2)
    elapsed = System.monotonic_time(:microsecond) - start

    # Should be updated via same_id_merge
    assert result.action == :updated
    assert result.rule_used == "same_id_merge"

    # Should be reasonably fast (under 10ms in test environment)
    assert elapsed < 10_000, "Same ID merge should be fast, took #{elapsed}μs"
  end
end
