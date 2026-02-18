defmodule PrismaticNexus.Resolution.ConflictTest do
  use ExUnit.Case, async: true

  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Resolution.Conflict

  describe "detect_conflicts/2" do
    test "detects attribute value conflicts" do
      entity_a = %{
        attributes: %{name: "Navigara AI s.r.o.", status: "active"},
        identifiers: %{},
        evidence_chain: [],
        confidence: 0.9
      }

      entity_b = %{
        attributes: %{name: "Navigara AI", status: "inactive"},
        identifiers: %{},
        evidence_chain: [],
        confidence: 0.8
      }

      conflicts = Conflict.detect_conflicts(entity_a, entity_b)
      assert length(conflicts) > 0

      field_names = Enum.map(conflicts, & &1.field)
      assert :status in field_names
    end

    test "detects identifier conflicts" do
      entity_a = %{
        attributes: %{},
        identifiers: %{dic: "CZ12345"},
        evidence_chain: [],
        confidence: 0.9
      }

      entity_b = %{
        attributes: %{},
        identifiers: %{dic: "CZ99999"},
        evidence_chain: [],
        confidence: 0.8
      }

      conflicts = Conflict.detect_conflicts(entity_a, entity_b)
      field_names = Enum.map(conflicts, & &1.field)
      assert :dic in field_names
    end

    test "detects type conflicts" do
      entity_a = %{type: :company, attributes: %{}, identifiers: %{}, evidence_chain: [], confidence: 0.9}
      entity_b = %{type: :organization, attributes: %{}, identifiers: %{}, evidence_chain: [], confidence: 0.8}

      conflicts = Conflict.detect_conflicts(entity_a, entity_b)
      assert Enum.any?(conflicts, fn c -> c.conflict_type == :type end)
    end

    test "returns empty list for identical entities" do
      entity = %{
        attributes: %{name: "Same"},
        identifiers: %{ico: "12345"},
        type: :company,
        evidence_chain: [],
        confidence: 0.9
      }

      conflicts = Conflict.detect_conflicts(entity, entity)
      assert conflicts == []
    end

    test "ignores attributes present in only one entity" do
      entity_a = %{attributes: %{name: "Test", extra: "only_a"}, identifiers: %{}, evidence_chain: [], confidence: 0.9}
      entity_b = %{attributes: %{name: "Test"}, identifiers: %{}, evidence_chain: [], confidence: 0.8}

      conflicts = Conflict.detect_conflicts(entity_a, entity_b)
      field_names = Enum.map(conflicts, & &1.field)
      refute :extra in field_names
    end
  end

  describe "resolve/2 - prefer_higher_confidence" do
    test "selects value from higher-confidence source" do
      conflict = %{
        field: :status,
        values: [
          %{value: "active", source: "ares", confidence: 0.95, timestamp: DateTime.utc_now()},
          %{value: "inactive", source: "web", confidence: 0.60, timestamp: DateTime.utc_now()}
        ],
        conflict_type: :value
      }

      resolution = Conflict.resolve(conflict, :prefer_higher_confidence)
      assert resolution.resolved_value == "active"
      assert resolution.source == "ares"
      assert resolution.strategy_used == :prefer_higher_confidence
      assert length(resolution.alternatives) == 1
    end
  end

  describe "resolve/2 - prefer_newer" do
    test "selects most recent value" do
      old_time = DateTime.add(DateTime.utc_now(), -3600, :second)
      new_time = DateTime.utc_now()

      conflict = %{
        field: :address,
        values: [
          %{value: "Old Address", source: "ares", confidence: 0.95, timestamp: old_time},
          %{value: "New Address", source: "web", confidence: 0.60, timestamp: new_time}
        ],
        conflict_type: :value
      }

      resolution = Conflict.resolve(conflict, :prefer_newer)
      assert resolution.resolved_value == "New Address"
      assert resolution.strategy_used == :prefer_newer
    end
  end

  describe "resolve/2 - prefer_official" do
    test "prefers official registry source" do
      conflict = %{
        field: :name,
        values: [
          %{value: "Web Name", source: "global_shodan", confidence: 0.95, timestamp: DateTime.utc_now()},
          %{value: "Official Name", source: "czech_ares", confidence: 0.90, timestamp: DateTime.utc_now()}
        ],
        conflict_type: :value
      }

      resolution = Conflict.resolve(conflict, :prefer_official)
      assert resolution.resolved_value == "Official Name"
      assert resolution.strategy_used == :prefer_official
    end
  end

  describe "resolve/2 - plurality_weighted" do
    test "selects value with highest weighted votes" do
      conflict = %{
        field: :industry,
        values: [
          %{value: "IT", source: "ares", confidence: 0.9, timestamp: DateTime.utc_now()},
          %{value: "IT", source: "justice", confidence: 0.8, timestamp: DateTime.utc_now()},
          %{value: "Finance", source: "web", confidence: 0.5, timestamp: DateTime.utc_now()}
        ],
        conflict_type: :value
      }

      resolution = Conflict.resolve(conflict, :plurality_weighted)
      assert resolution.resolved_value == "IT"
      assert resolution.strategy_used == :plurality_weighted
    end
  end

  describe "resolve/2 - preserve_all" do
    test "keeps all values" do
      conflict = %{
        field: :alias,
        values: [
          %{value: "Name A", source: "a", confidence: 0.9, timestamp: DateTime.utc_now()},
          %{value: "Name B", source: "b", confidence: 0.8, timestamp: DateTime.utc_now()}
        ],
        conflict_type: :value
      }

      resolution = Conflict.resolve(conflict, :preserve_all)
      assert is_list(resolution.resolved_value)
      assert "Name A" in resolution.resolved_value
      assert "Name B" in resolution.resolved_value
      assert resolution.strategy_used == :preserve_all
    end
  end

  describe "resolve_all/2" do
    test "resolves all conflicts and returns summary" do
      conflicts = [
        %{
          field: :status,
          values: [
            %{value: "active", source: "a", confidence: 0.9, timestamp: DateTime.utc_now()},
            %{value: "inactive", source: "b", confidence: 0.5, timestamp: DateTime.utc_now()}
          ],
          conflict_type: :value
        },
        %{
          field: :industry,
          values: [
            %{value: "IT", source: "a", confidence: 0.8, timestamp: DateTime.utc_now()},
            %{value: "Finance", source: "b", confidence: 0.7, timestamp: DateTime.utc_now()}
          ],
          conflict_type: :value
        }
      ]

      result = Conflict.resolve_all(conflicts)
      assert result.conflict_count == 2
      assert Map.has_key?(result.resolved_fields, :status)
      assert Map.has_key?(result.resolved_fields, :industry)
      assert length(result.resolutions) == 2
    end

    test "handles empty conflict list" do
      result = Conflict.resolve_all([])
      assert result.conflict_count == 0
      assert result.resolved_fields == %{}
      assert result.resolutions == []
    end
  end

  describe "merge_with_resolution/3" do
    test "merges entities with conflict resolution" do
      evidence_a = Evidence.new(source_adapter: "ares", source_category: :czech, confidence: 0.95)
      evidence_b = Evidence.new(source_adapter: "shodan", source_category: :global, confidence: 0.75)

      entity_a = %{
        type: :company,
        attributes: %{name: "Navigara AI s.r.o.", status: "active"},
        identifiers: %{ico: "21893641"},
        evidence_chain: [evidence_a],
        confidence: 0.95,
        tags: MapSet.new(["czech"])
      }

      entity_b = %{
        type: :company,
        attributes: %{name: "Navigara AI", website: "navigara.ai"},
        identifiers: %{ico: "21893641", domain: "navigara.ai"},
        evidence_chain: [evidence_b],
        confidence: 0.75,
        tags: MapSet.new(["tech"])
      }

      {:ok, merged, resolutions} = Conflict.merge_with_resolution(entity_a, entity_b)

      # Higher confidence entity should be base
      assert merged.confidence == 0.95
      assert merged.identifiers[:ico] == "21893641"
      assert merged.identifiers[:domain] == "navigara.ai"
      assert MapSet.member?(merged.tags, "czech")
      assert MapSet.member?(merged.tags, "tech")
      assert length(merged.evidence_chain) == 2
      assert is_list(resolutions)
    end
  end
end
