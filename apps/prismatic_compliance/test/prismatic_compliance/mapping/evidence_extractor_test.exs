defmodule PrismaticCompliance.Mapping.EvidenceExtractorTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.Mapping.EvidenceExtractor
  alias PrismaticCompliance.Schema.Evidence
  alias PrismaticCompliance.TestFixtures

  describe "extract/2" do
    test "extracts evidence from valid IR results" do
      ir_results = TestFixtures.sample_ir_results()

      assert {:ok, evidence} = EvidenceExtractor.extract(ir_results)

      assert is_list(evidence)
      assert !Enum.empty?(evidence)
      assert Enum.all?(evidence, &match?(%Evidence{}, &1))
    end

    test "filters by confidence threshold" do
      ir_results = TestFixtures.sample_ir_results() ++ TestFixtures.low_confidence_ir_results()

      # Default threshold is 0.7
      assert {:ok, evidence} = EvidenceExtractor.extract(ir_results)

      # All evidence should meet threshold
      assert Enum.all?(evidence, &(&1.confidence >= 0.7))
    end

    test "includes low confidence with option" do
      ir_results = TestFixtures.sample_ir_results() ++ TestFixtures.low_confidence_ir_results()

      assert {:ok, evidence} =
               EvidenceExtractor.extract(ir_results, include_low_confidence: true)

      # Should include low confidence items
      low_conf = Enum.filter(evidence, &(&1.confidence < 0.7))
      assert !Enum.empty?(low_conf)
    end

    test "filters by evidence types" do
      ir_results = TestFixtures.sample_ir_results()

      assert {:ok, evidence} =
               EvidenceExtractor.extract(ir_results, evidence_types: [:analysis])

      assert Enum.all?(evidence, &(&1.evidence_type == :analysis))
    end

    test "filters by agent IDs" do
      ir_results = TestFixtures.sample_ir_results()

      assert {:ok, evidence} =
               EvidenceExtractor.extract(ir_results,
                 agent_ids: ["risk-intelligence-commander"]
               )

      assert Enum.all?(evidence, &(&1.agent_id == "risk-intelligence-commander"))
    end

    test "handles empty input" do
      assert {:ok, []} = EvidenceExtractor.extract([])
    end

    test "filters out invalid results" do
      ir_results = [
        %{invalid: "structure"},
        %{
          id: "valid",
          artifact_type: :analysis,
          confidence: 0.9,
          data: %{valid: true}
        }
      ]

      assert {:ok, evidence} = EvidenceExtractor.extract(ir_results)

      # Only valid result should be extracted
      assert length(evidence) == 1
    end
  end

  describe "extract_single/1" do
    test "extracts evidence from single valid result" do
      ir_result = hd(TestFixtures.sample_ir_results())

      evidence = EvidenceExtractor.extract_single(ir_result)

      assert %Evidence{} = evidence
      assert evidence.agent_id == ir_result.agent_id
    end

    test "returns nil for invalid result" do
      invalid = %{not: "valid"}

      assert EvidenceExtractor.extract_single(invalid) == nil
    end
  end

  describe "group_by_type/1" do
    test "groups evidence by type" do
      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.sample_ir_results())

      groups = EvidenceExtractor.group_by_type(evidence)

      assert is_map(groups)
      assert Map.has_key?(groups, :analysis) or Map.has_key?(groups, :osint_data)

      Enum.each(groups, fn {type, items} ->
        assert Enum.all?(items, &(&1.evidence_type == type))
      end)
    end
  end

  describe "group_by_agent/1" do
    test "groups evidence by agent" do
      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.sample_ir_results())

      groups = EvidenceExtractor.group_by_agent(evidence)

      assert is_map(groups)

      Enum.each(groups, fn {agent_id, items} ->
        assert Enum.all?(items, &(&1.agent_id == agent_id))
      end)
    end
  end

  describe "best_by_type/1" do
    test "returns highest confidence evidence per type" do
      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.sample_ir_results())

      best = EvidenceExtractor.best_by_type(evidence)

      assert is_map(best)

      # Each type should have single highest confidence item
      Enum.each(best, fn {type, item} ->
        all_of_type = Enum.filter(evidence, &(&1.evidence_type == type))
        max_conf = Enum.max_by(all_of_type, & &1.confidence).confidence
        assert item.confidence == max_conf
      end)
    end
  end

  describe "merge_by_source/1" do
    test "merges evidence from same source" do
      evidence = [
        Evidence.new(
          id: "ev-1a",
          source_id: "ir-001",
          evidence_type: :osint_data,
          data: %{field1: "value1"},
          confidence: 0.8
        ),
        Evidence.new(
          id: "ev-1b",
          source_id: "ir-001",
          evidence_type: :osint_data,
          data: %{field2: "value2"},
          confidence: 0.9
        ),
        Evidence.new(
          id: "ev-2",
          source_id: "ir-002",
          evidence_type: :analysis,
          data: %{other: true},
          confidence: 0.85
        )
      ]

      merged = EvidenceExtractor.merge_by_source(evidence)

      # Should have 2 items (one merged from ir-001, one from ir-002)
      assert length(merged) == 2

      # Find the merged item
      merged_item = Enum.find(merged, &(&1.source_id == "ir-001"))
      assert merged_item.data[:field1] == "value1"
      assert merged_item.data[:field2] == "value2"
    end
  end
end
