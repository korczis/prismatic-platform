defmodule PrismaticDd.Schemas.HypothesisRecordTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.HypothesisRecord

  describe "changeset/2" do
    test "valid with required fields" do
      attrs = %{label: "Target is investable", decision_case_id: Ecto.UUID.generate()}
      changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
      assert changeset.valid?
    end

    test "invalid without label" do
      attrs = %{decision_case_id: Ecto.UUID.generate()}
      changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
      refute changeset.valid?
    end

    test "invalid without decision_case_id" do
      attrs = %{label: "Test hypothesis"}
      changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
      refute changeset.valid?
    end

    test "validates category inclusion" do
      attrs = %{label: "Test", decision_case_id: Ecto.UUID.generate(), category: "invalid"}
      changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
      refute changeset.valid?
    end

    test "validates status inclusion" do
      attrs = %{label: "Test", decision_case_id: Ecto.UUID.generate(), status: "invalid"}
      changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
      refute changeset.valid?
    end

    test "validates prior_confidence bounds" do
      attrs = %{label: "Test", decision_case_id: Ecto.UUID.generate(), prior_confidence: 1.5}
      changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
      refute changeset.valid?
    end

    test "validates label minimum length" do
      attrs = %{label: "AB", decision_case_id: Ecto.UUID.generate()}
      changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid categories" do
      for cat <- HypothesisRecord.categories() do
        attrs = %{label: "Test hypothesis", decision_case_id: Ecto.UUID.generate(), category: cat}
        changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
        assert changeset.valid?, "Category '#{cat}' should be valid"
      end
    end

    test "defaults to risk category" do
      attrs = %{label: "Test hypothesis", decision_case_id: Ecto.UUID.generate()}
      changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :category) == "risk"
    end

    test "defaults prior_confidence to 0.5" do
      attrs = %{label: "Test hypothesis", decision_case_id: Ecto.UUID.generate()}
      changeset = HypothesisRecord.changeset(%HypothesisRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :prior_confidence) == 0.5
    end
  end

  describe "evidence_strength/1" do
    test "returns 0.5 when no evidence linked" do
      h = %HypothesisRecord{supporting_evidence_ids: [], contradicting_evidence_ids: []}
      assert HypothesisRecord.evidence_strength(h) == 0.5
    end

    test "returns 1.0 when only supporting evidence" do
      h = %HypothesisRecord{
        supporting_evidence_ids: [Ecto.UUID.generate(), Ecto.UUID.generate()],
        contradicting_evidence_ids: []
      }
      assert HypothesisRecord.evidence_strength(h) == 1.0
    end

    test "returns 0.0 when only contradicting evidence" do
      h = %HypothesisRecord{
        supporting_evidence_ids: [],
        contradicting_evidence_ids: [Ecto.UUID.generate()]
      }
      assert HypothesisRecord.evidence_strength(h) == 0.0
    end

    test "returns balanced ratio" do
      h = %HypothesisRecord{
        supporting_evidence_ids: [Ecto.UUID.generate()],
        contradicting_evidence_ids: [Ecto.UUID.generate()]
      }
      assert HypothesisRecord.evidence_strength(h) == 0.5
    end
  end
end
