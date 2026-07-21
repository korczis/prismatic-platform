defmodule PrismaticDd.Schemas.EvidenceItemTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.EvidenceItem

  describe "changeset/2" do
    test "valid with required fields" do
      attrs = %{
        title: "Court filing found",
        category: "legal",
        decision_case_id: Ecto.UUID.generate()
      }

      changeset = EvidenceItem.changeset(%EvidenceItem{}, attrs)
      assert changeset.valid?
    end

    test "invalid without title" do
      attrs = %{category: "legal", decision_case_id: Ecto.UUID.generate()}
      changeset = EvidenceItem.changeset(%EvidenceItem{}, attrs)
      refute changeset.valid?
    end

    test "validates category inclusion" do
      attrs = %{title: "Test", category: "invalid_cat", decision_case_id: Ecto.UUID.generate()}
      changeset = EvidenceItem.changeset(%EvidenceItem{}, attrs)
      refute changeset.valid?
    end

    test "validates direction inclusion" do
      attrs = %{title: "Test", category: "legal", direction: "invalid", decision_case_id: Ecto.UUID.generate()}
      changeset = EvidenceItem.changeset(%EvidenceItem{}, attrs)
      refute changeset.valid?
    end

    test "validates reliability bounds" do
      high = %{title: "Test", category: "legal", reliability: 1.5, decision_case_id: Ecto.UUID.generate()}
      changeset = EvidenceItem.changeset(%EvidenceItem{}, high)
      refute changeset.valid?

      low = %{title: "Test", category: "legal", reliability: -0.1, decision_case_id: Ecto.UUID.generate()}
      changeset = EvidenceItem.changeset(%EvidenceItem{}, low)
      refute changeset.valid?
    end

    test "accepts all valid categories" do
      for cat <- EvidenceItem.categories() do
        attrs = %{title: "Test", category: cat, decision_case_id: Ecto.UUID.generate()}
        changeset = EvidenceItem.changeset(%EvidenceItem{}, attrs)
        assert changeset.valid?, "Category '#{cat}' should be valid"
      end
    end
  end

  describe "from_finding/2" do
    test "converts high risk finding to negative evidence" do
      finding = %{
        id: Ecto.UUID.generate(),
        title: "Major lawsuit",
        snippet: "Company faces $10M lawsuit",
        category: "legal",
        risk_level: "high",
        confidence: 0.8,
        source_ref: "court-records-2024",
        # ADR-028 W3: machine-derived evidence must carry a custody link
        tool_run_id: Ecto.UUID.generate()
      }

      changeset = EvidenceItem.from_finding(finding, Ecto.UUID.generate())

      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :direction) == "negative"
      assert Ecto.Changeset.get_change(changeset, :source_type) == "osint_finding"
    end

    test "converts low risk finding to positive evidence" do
      finding = %{
        title: "Clean audit report",
        category: "financial",
        risk_level: "low",
        confidence: 0.9,
        # ADR-028 W3: machine-derived evidence must carry a custody link
        artifact_hash: String.duplicate("ef", 32)
      }

      changeset = EvidenceItem.from_finding(finding, Ecto.UUID.generate())

      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :direction) == "positive"
    end

    test "normalizes confidence from integer to float" do
      finding = %{
        title: "Test",
        category: "legal",
        risk_level: "low",
        confidence: 85
      }

      changeset = EvidenceItem.from_finding(finding, Ecto.UUID.generate())

      assert Ecto.Changeset.get_change(changeset, :reliability) == 0.85
    end
  end
end
