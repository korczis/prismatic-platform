defmodule AiTransparencyTest do
  use ExUnit.Case, async: true

  setup do
    AppAiTransparency.DataProvenance.init()
    AppAiTransparency.DecisionAudit.init()
    :ok
  end

  defp unique_id(prefix \\ "facade") do
    "#{prefix}_#{System.unique_integer([:positive])}"
  end

  describe "track_data/1" do
    test "tracks valid data provenance" do
      eid = unique_id()

      spec = %{
        entity_id: eid,
        source: :sensor_array,
        transformations: [%{type: :normalize, params: %{min: 0, max: 100}}]
      }

      assert {:ok, record} = AppAiTransparency.track_data(spec)
      assert record.entity_id == eid
      assert record.source == :sensor_array
      assert is_list(record.transformations)
      assert length(record.transformations) == 1
      assert is_binary(record.id)
      assert %DateTime{} = record.tracked_at
    end

    test "rejects spec without entity_id" do
      spec = %{source: :sensor, transformations: []}
      assert {:error, :missing_entity_id} = AppAiTransparency.track_data(spec)
    end

    test "rejects spec without source" do
      spec = %{entity_id: unique_id(), transformations: []}
      assert {:error, :missing_source} = AppAiTransparency.track_data(spec)
    end

    test "tracks data with empty transformations" do
      eid = unique_id()
      spec = %{entity_id: eid, source: :sensor, transformations: []}
      assert {:ok, record} = AppAiTransparency.track_data(spec)
      assert record.transformations == []
    end

    test "tracks data with metadata" do
      eid = unique_id()
      spec = %{entity_id: eid, source: :sensor, transformations: [], metadata: %{version: "2.0"}}
      assert {:ok, record} = AppAiTransparency.track_data(spec)
      assert record.metadata == %{version: "2.0"}
    end
  end

  describe "get_provenance/1" do
    test "retrieves tracked provenance" do
      eid = unique_id()

      {:ok, _} =
        AppAiTransparency.track_data(%{
          entity_id: eid,
          source: :sensor_array,
          transformations: []
        })

      assert {:ok, record} = AppAiTransparency.get_provenance(eid)
      assert record.entity_id == eid
      assert record.source == :sensor_array
    end

    test "returns error for unknown entity" do
      assert {:error, :not_found} = AppAiTransparency.get_provenance(unique_id("nonexistent"))
    end
  end

  describe "audit_decision/1" do
    test "logs a valid decision" do
      did = unique_id("dec")

      spec = %{
        decision_id: did,
        system_id: "recommender_v2",
        action: :approve,
        reasoning: "Score exceeds threshold",
        inputs: %{score: 0.95},
        outputs: %{approved: true},
        confidence: 0.92
      }

      assert {:ok, entry} = AppAiTransparency.audit_decision(spec)
      assert entry.decision_id == did
      assert entry.system_id == "recommender_v2"
      assert entry.action == :approve
      assert entry.reasoning == "Score exceeds threshold"
      assert entry.confidence == 0.92
      assert %DateTime{} = entry.logged_at
    end

    test "rejects decision without decision_id" do
      spec = %{
        system_id: "sys",
        action: :approve,
        reasoning: "reason",
        inputs: %{},
        outputs: %{},
        confidence: 0.5
      }

      assert {:error, :missing_decision_id} = AppAiTransparency.audit_decision(spec)
    end

    test "rejects decision without system_id" do
      spec = %{
        decision_id: unique_id("dec"),
        action: :approve,
        reasoning: "reason",
        inputs: %{},
        outputs: %{},
        confidence: 0.5
      }

      assert {:error, :missing_system_id} = AppAiTransparency.audit_decision(spec)
    end

    test "rejects decision without confidence" do
      spec = %{
        decision_id: unique_id("dec"),
        system_id: "sys",
        action: :approve,
        reasoning: "reason",
        inputs: %{},
        outputs: %{}
      }

      assert {:error, :missing_confidence} = AppAiTransparency.audit_decision(spec)
    end

    test "rejects confidence out of range" do
      spec = %{
        decision_id: unique_id("dec"),
        system_id: "sys",
        action: :approve,
        reasoning: "reason",
        inputs: %{},
        outputs: %{},
        confidence: 1.5
      }

      assert {:error, :confidence_out_of_range} = AppAiTransparency.audit_decision(spec)
    end
  end

  describe "list_decisions/1" do
    test "lists decisions by system_id" do
      sys_id = unique_id("sys")

      {:ok, _} =
        AppAiTransparency.audit_decision(%{
          decision_id: unique_id("dec"),
          system_id: sys_id,
          action: :approve,
          reasoning: "reason",
          inputs: %{},
          outputs: %{},
          confidence: 0.9
        })

      {:ok, _} =
        AppAiTransparency.audit_decision(%{
          decision_id: unique_id("dec"),
          system_id: sys_id,
          action: :reject,
          reasoning: "reason",
          inputs: %{},
          outputs: %{},
          confidence: 0.8
        })

      assert {:ok, decisions} = AppAiTransparency.list_decisions(system_id: sys_id)
      assert length(decisions) == 2
    end

    test "returns empty list for unknown system" do
      assert {:ok, []} = AppAiTransparency.list_decisions(system_id: unique_id("unknown"))
    end

    test "filters by system_id" do
      sys1 = unique_id("sys1")
      sys2 = unique_id("sys2")

      {:ok, _} =
        AppAiTransparency.audit_decision(%{
          decision_id: unique_id("dec"),
          system_id: sys1,
          action: :approve,
          reasoning: "reason",
          inputs: %{},
          outputs: %{},
          confidence: 0.9
        })

      {:ok, _} =
        AppAiTransparency.audit_decision(%{
          decision_id: unique_id("dec"),
          system_id: sys2,
          action: :approve,
          reasoning: "reason",
          inputs: %{},
          outputs: %{},
          confidence: 0.9
        })

      assert {:ok, filtered} = AppAiTransparency.list_decisions(system_id: sys1)
      assert length(filtered) == 1
      assert hd(filtered).system_id == sys1
    end
  end

  describe "generate_report/1" do
    test "generates a full report" do
      eid = unique_id()

      {:ok, _} =
        AppAiTransparency.track_data(%{entity_id: eid, source: :sensor, transformations: []})

      {:ok, _} =
        AppAiTransparency.audit_decision(%{
          decision_id: unique_id("dec"),
          system_id: eid,
          action: :process,
          reasoning: "reason",
          inputs: %{},
          outputs: %{},
          confidence: 0.85
        })

      assert {:ok, report} = AppAiTransparency.generate_report(%{entity_id: eid})
      assert report.entity_id == eid
      assert report.format == :full
      assert Map.has_key?(report, :provenance)
      assert Map.has_key?(report, :decision_audit)
      assert Map.has_key?(report, :metrics)
      assert Map.has_key?(report, :data_sources)
      assert %DateTime{} = report.generated_at
    end

    test "rejects report without entity_id" do
      assert {:error, :missing_entity_id} = AppAiTransparency.generate_report(%{})
    end
  end

  describe "compute_metrics/1" do
    test "computes metrics for an entity with data" do
      eid = unique_id()

      {:ok, _} =
        AppAiTransparency.track_data(%{entity_id: eid, source: :sensor, transformations: []})

      assert {:ok, result} = AppAiTransparency.compute_metrics(%{entity_id: eid})
      assert result.entity_id == eid
      assert is_map(result.metrics)
      assert is_float(result.overall_score)
      assert is_map(result.thresholds_met)
      assert is_boolean(result.all_thresholds_met)
      assert %DateTime{} = result.computed_at
    end

    test "computes metrics for entity without data" do
      eid = unique_id("missing")
      assert {:ok, result} = AppAiTransparency.compute_metrics(%{entity_id: eid})
      assert result.overall_score >= 0.0
      assert result.overall_score < 0.5
    end
  end

  describe "propagate/1" do
    test "propagates a valid event" do
      assert :ok = AppAiTransparency.propagate(%{entity_id: "test", data: %{}})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_event} = AppAiTransparency.propagate("not a map")
    end
  end

  describe "create_knowledge/2" do
    test "creates a knowledge state" do
      assert {:ok, knowledge} = AppAiTransparency.create_knowledge(:transparency, %{score: 0.95})
      assert knowledge.domain == :transparency
      assert knowledge.data == %{score: 0.95}
      assert knowledge.crdt_type == :lww_register
      assert %DateTime{} = knowledge.created_at
    end

    test "rejects invalid arguments" do
      assert {:error, :invalid_args} = AppAiTransparency.create_knowledge("not_atom", %{})
    end
  end
end
