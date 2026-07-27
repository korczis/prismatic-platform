defmodule PrismaticDd.Schemas.EvidenceItemCustodyTest do
  @moduledoc """
  Regression tests for ADR-028 W3 custody ratchet on `dd_evidence_items`.

  A NEW machine-derived evidence item (source_type osint_finding /
  investigation / system) must carry at least one custody link
  (tool_run_id, fetch_record_id, artifact_hash). Human-entered evidence is
  exempt; grandfathered rows (updates) are untouched.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.EvidenceItem

  @valid_hash String.duplicate("ab", 32)
  @case_id Ecto.UUID.generate()

  defp base_attrs(overrides) do
    Map.merge(
      %{
        title: "Custody test evidence",
        category: "legal",
        decision_case_id: @case_id
      },
      overrides
    )
  end

  describe "custody ratchet (ADR-028 W3)" do
    test "new osint_finding evidence WITHOUT custody link is invalid" do
      changeset =
        EvidenceItem.changeset(%EvidenceItem{}, base_attrs(%{source_type: "osint_finding"}))

      refute changeset.valid?
      assert {msg, _} = changeset.errors[:artifact_hash]
      assert msg =~ "custody link"
    end

    test "new system evidence WITHOUT custody link is invalid" do
      changeset = EvidenceItem.changeset(%EvidenceItem{}, base_attrs(%{source_type: "system"}))

      refute changeset.valid?
    end

    test "new osint_finding evidence WITH artifact_hash is valid" do
      changeset =
        EvidenceItem.changeset(
          %EvidenceItem{},
          base_attrs(%{source_type: "osint_finding", artifact_hash: @valid_hash})
        )

      assert changeset.valid?
    end

    test "new osint_finding evidence WITH tool_run_id is valid" do
      changeset =
        EvidenceItem.changeset(
          %EvidenceItem{},
          base_attrs(%{source_type: "osint_finding", tool_run_id: Ecto.UUID.generate()})
        )

      assert changeset.valid?
    end

    test "new manual evidence needs no custody link" do
      changeset = EvidenceItem.changeset(%EvidenceItem{}, base_attrs(%{source_type: "manual"}))

      assert changeset.valid?
    end

    test "grandfathered row (update) is exempt from the ratchet" do
      existing = %EvidenceItem{
        id: Ecto.UUID.generate(),
        title: "Legacy",
        category: "legal",
        source_type: "osint_finding",
        decision_case_id: @case_id
      }

      changeset = EvidenceItem.changeset(existing, %{title: "Legacy updated"})

      assert changeset.valid?
    end

    test "malformed artifact_hash is rejected" do
      changeset =
        EvidenceItem.changeset(
          %EvidenceItem{},
          base_attrs(%{source_type: "osint_finding", artifact_hash: "NOT-A-HASH"})
        )

      refute changeset.valid?
      assert {msg, _} = changeset.errors[:artifact_hash]
      assert msg =~ "SHA-256"
    end
  end

  describe "from_finding/2 custody propagation" do
    test "propagates artifact_hash from finding metadata" do
      finding = %{
        title: "Finding with custody",
        category: "legal",
        confidence: 0.8,
        metadata: %{"artifact_hash" => @valid_hash}
      }

      changeset = EvidenceItem.from_finding(finding, @case_id)

      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :artifact_hash) == @valid_hash
    end

    test "propagates top-level tool_run_id from finding" do
      run_id = Ecto.UUID.generate()

      finding = %{
        title: "Finding with run link",
        category: "legal",
        tool_run_id: run_id
      }

      changeset = EvidenceItem.from_finding(finding, @case_id)

      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :tool_run_id) == run_id
    end

    test "finding without any custody link produces invalid changeset (ratchet)" do
      finding = %{title: "Linkless finding", category: "legal"}

      changeset = EvidenceItem.from_finding(finding, @case_id)

      refute changeset.valid?
    end
  end
end
