defmodule Prismatic.Contestability.DecisionArtifactTest do
  @moduledoc false
  use ExUnit.Case, async: true

  alias Prismatic.Contestability.DecisionArtifact

  @valid_attrs %{
    claim: "Entity is high-risk",
    confidence: 0.85,
    uncertainty: "Based on 3 of 8 possible sources; 5 sources unavailable",
    evidence_lineage: [
      %{source: "ares", ref: "ICO:12345678", retrieved_at: ~U[2026-03-27 10:00:00Z]}
    ],
    dissent: [
      %{
        position: "Insufficient data for high-risk classification",
        source: "data_completeness_check"
      }
    ],
    alternative_hypotheses: ["Entity is medium-risk with incomplete data"],
    accountability: %{producer: "risk-intelligence-commander", version: "1.0.0"},
    decision_context: %{case_id: "case-001", run_id: "run-001"}
  }

  describe "new/1" do
    test "creates artifact with all required fields" do
      assert {:ok, artifact} = DecisionArtifact.new(@valid_attrs)
      assert artifact.claim == "Entity is high-risk"
      assert artifact.confidence == 0.85
      assert is_binary(artifact.decision_id)
      assert %DateTime{} = artifact.timestamp
    end

    test "auto-generates decision_id" do
      assert {:ok, a1} = DecisionArtifact.new(@valid_attrs)
      assert {:ok, a2} = DecisionArtifact.new(@valid_attrs)
      assert a1.decision_id != a2.decision_id
    end

    test "accepts custom decision_id" do
      attrs = Map.put(@valid_attrs, :decision_id, "custom-id-001")
      assert {:ok, artifact} = DecisionArtifact.new(attrs)
      assert artifact.decision_id == "custom-id-001"
    end

    test "accepts custom timestamp" do
      ts = ~U[2026-01-01 00:00:00Z]
      attrs = Map.put(@valid_attrs, :timestamp, ts)
      assert {:ok, artifact} = DecisionArtifact.new(attrs)
      assert artifact.timestamp == ts
    end

    test "fails with missing claim" do
      attrs = Map.delete(@valid_attrs, :claim)
      assert {:error, msg} = DecisionArtifact.new(attrs)
      assert msg =~ "claim"
    end

    test "fails with missing confidence" do
      attrs = Map.delete(@valid_attrs, :confidence)
      assert {:error, msg} = DecisionArtifact.new(attrs)
      assert msg =~ "confidence"
    end

    test "fails with missing uncertainty" do
      attrs = Map.delete(@valid_attrs, :uncertainty)
      assert {:error, msg} = DecisionArtifact.new(attrs)
      assert msg =~ "uncertainty"
    end

    test "fails with missing evidence_lineage" do
      attrs = Map.delete(@valid_attrs, :evidence_lineage)
      assert {:error, msg} = DecisionArtifact.new(attrs)
      assert msg =~ "evidence_lineage"
    end

    test "fails with missing dissent" do
      attrs = Map.delete(@valid_attrs, :dissent)
      assert {:error, msg} = DecisionArtifact.new(attrs)
      assert msg =~ "dissent"
    end

    test "fails with missing accountability" do
      attrs = Map.delete(@valid_attrs, :accountability)
      assert {:error, msg} = DecisionArtifact.new(attrs)
      assert msg =~ "accountability"
    end

    test "fails with missing decision_context" do
      attrs = Map.delete(@valid_attrs, :decision_context)
      assert {:error, msg} = DecisionArtifact.new(attrs)
      assert msg =~ "decision_context"
    end

    test "reports all missing fields at once" do
      assert {:error, msg} = DecisionArtifact.new(%{})
      assert msg =~ "claim"
      assert msg =~ "confidence"
      assert msg =~ "uncertainty"
      assert msg =~ "dissent"
    end

    test "fails with non-map input" do
      assert {:error, "Attributes must be a map"} = DecisionArtifact.new("not a map")
      assert {:error, "Attributes must be a map"} = DecisionArtifact.new(nil)
    end

    test "preserves all evidence lineage entries" do
      evidence = [
        %{source: "ares", ref: "ICO:111", retrieved_at: ~U[2026-01-01 00:00:00Z]},
        %{source: "justice", ref: "CASE:222", retrieved_at: ~U[2026-01-02 00:00:00Z]},
        %{source: "sanctions", ref: "LIST:333", retrieved_at: ~U[2026-01-03 00:00:00Z]}
      ]

      attrs = Map.put(@valid_attrs, :evidence_lineage, evidence)
      assert {:ok, artifact} = DecisionArtifact.new(attrs)
      assert length(artifact.evidence_lineage) == 3
    end

    test "preserves multiple dissent entries" do
      dissent = [
        %{position: "Risk is overstated", source: "analyst_a"},
        %{position: "Data quality too low", source: "qa_check"}
      ]

      attrs = Map.put(@valid_attrs, :dissent, dissent)
      assert {:ok, artifact} = DecisionArtifact.new(attrs)
      assert length(artifact.dissent) == 2
    end
  end
end
