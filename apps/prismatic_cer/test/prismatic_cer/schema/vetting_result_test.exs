defmodule PrismaticCer.Schema.VettingResultTest do
  @moduledoc """
  Test suite for VettingResult schema.

  Tests cover:
  - Changeset validation
  - Database operations (save, list_recent, get)
  - Result conversion functions
  - Edge cases and error handling
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Schema.VettingResult

  @valid_attrs %{
    id: "VET-test-123",
    ico: "12345678",
    company_name: "Test Company s.r.o.",
    risk_score: 0.35,
    risk_level: :medium,
    compliant: true,
    depth: :standard,
    beneficial_owners_count: 2,
    legal_issues_count: 1,
    findings: [%{"type" => "minor_issue", "source" => "ares"}],
    sources_checked: ["ares", "isir", "or"],
    metadata: %{"checked_by" => "system"},
    vetted_at: ~U[2025-12-01 10:00:00Z]
  }

  describe "changeset/2" do
    test "valid changeset with all required fields" do
      changeset = VettingResult.changeset(%VettingResult{}, @valid_attrs)

      assert changeset.valid?
    end

    test "valid changeset with only required fields" do
      minimal_attrs = %{
        id: "VET-minimal-001",
        ico: "87654321",
        risk_score: 0.1,
        risk_level: :low,
        compliant: true,
        vetted_at: ~U[2025-12-01 10:00:00Z]
      }

      changeset = VettingResult.changeset(%VettingResult{}, minimal_attrs)

      assert changeset.valid?
    end

    test "invalid changeset without required id" do
      attrs = Map.delete(@valid_attrs, :id)
      changeset = VettingResult.changeset(%VettingResult{}, attrs)

      refute changeset.valid?
      assert {:id, {"can't be blank", _}} = hd(changeset.errors)
    end

    test "invalid changeset without required ico" do
      attrs = Map.delete(@valid_attrs, :ico)
      changeset = VettingResult.changeset(%VettingResult{}, attrs)

      refute changeset.valid?
      assert {:ico, {"can't be blank", _}} = hd(changeset.errors)
    end

    test "invalid changeset without required risk_score" do
      attrs = Map.delete(@valid_attrs, :risk_score)
      changeset = VettingResult.changeset(%VettingResult{}, attrs)

      refute changeset.valid?
    end

    test "invalid changeset without required vetted_at" do
      attrs = Map.delete(@valid_attrs, :vetted_at)
      changeset = VettingResult.changeset(%VettingResult{}, attrs)

      refute changeset.valid?
    end

    test "validates ICO format - must be 8 digits" do
      # Test invalid formats (not empty - empty triggers required validation first)
      invalid_icos = ["123", "1234567890", "1234567a", "abcdefgh"]

      for ico <- invalid_icos do
        attrs = Map.put(@valid_attrs, :ico, ico)
        changeset = VettingResult.changeset(%VettingResult{}, attrs)

        refute changeset.valid?,
               "Expected ICO '#{ico}' to be invalid, but changeset was valid"

        assert {:ico, {"must be 8 digits", _}} = hd(changeset.errors)
      end
    end

    test "rejects empty ICO" do
      attrs = Map.put(@valid_attrs, :ico, "")
      changeset = VettingResult.changeset(%VettingResult{}, attrs)

      refute changeset.valid?
      # Empty string triggers required validation
      assert {:ico, {"can't be blank", _}} = hd(changeset.errors)
    end

    test "validates risk_score range - must be 0.0 to 1.0" do
      # Valid boundary values
      for score <- [0.0, 0.5, 1.0] do
        attrs = Map.put(@valid_attrs, :risk_score, score)
        changeset = VettingResult.changeset(%VettingResult{}, attrs)
        assert changeset.valid?, "Expected risk_score #{score} to be valid"
      end

      # Invalid values
      for score <- [-0.1, 1.1, 2.0, -1.0] do
        attrs = Map.put(@valid_attrs, :risk_score, score)
        changeset = VettingResult.changeset(%VettingResult{}, attrs)
        refute changeset.valid?, "Expected risk_score #{score} to be invalid"
      end
    end

    test "validates risk_level enum values" do
      valid_levels = [:minimal, :low, :medium, :high, :critical]

      for level <- valid_levels do
        attrs = Map.put(@valid_attrs, :risk_level, level)
        changeset = VettingResult.changeset(%VettingResult{}, attrs)
        assert changeset.valid?, "Expected risk_level #{level} to be valid"
      end
    end

    test "validates depth enum values" do
      valid_depths = [:basic, :standard, :comprehensive]

      for depth <- valid_depths do
        attrs = Map.put(@valid_attrs, :depth, depth)
        changeset = VettingResult.changeset(%VettingResult{}, attrs)
        assert changeset.valid?, "Expected depth #{depth} to be valid"
      end
    end

    test "defaults are applied correctly" do
      minimal_attrs = %{
        id: "VET-defaults-001",
        ico: "87654321",
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        vetted_at: ~U[2025-12-01 10:00:00Z]
      }

      changeset = VettingResult.changeset(%VettingResult{}, minimal_attrs)

      assert changeset.valid?
      # Check schema defaults are used
      result = Ecto.Changeset.apply_changes(changeset)
      # TACTICAL: Default is now comprehensive
      assert result.depth == :comprehensive
      assert result.beneficial_owners_count == 0
      assert result.legal_issues_count == 0
      assert result.findings == []
      assert result.sources_checked == []
      assert result.metadata == %{}
    end
  end

  describe "from_result/1" do
    test "converts vetting result map to schema attrs" do
      vetting_result = %{
        id: "VET-from-001",
        ico: "12345678",
        company_name: "Test Company",
        risk_score: 0.45,
        risk_level: :medium,
        compliant: true,
        depth: :comprehensive,
        beneficial_owners: [%{name: "Owner 1"}, %{name: "Owner 2"}],
        legal_issues: [%{type: :warning}],
        findings: [%{type: :info}],
        sources_checked: [:ares, :isir],
        metadata: %{version: "1.0"},
        vetted_at: ~U[2025-12-01 12:00:00Z]
      }

      attrs = VettingResult.from_result(vetting_result)

      assert attrs.id == "VET-from-001"
      assert attrs.ico == "12345678"
      assert attrs.company_name == "Test Company"
      assert attrs.risk_score == 0.45
      assert attrs.risk_level == :medium
      assert attrs.compliant == true
      assert attrs.depth == :comprehensive
      assert attrs.beneficial_owners_count == 2
      assert attrs.legal_issues_count == 1
      assert attrs.findings == [%{type: :info}]
      assert attrs.sources_checked == ["ares", "isir"]
      # Metadata now includes beneficial_owners and legal_issues for preservation
      assert attrs.metadata == %{
               "beneficial_owners" => [%{name: "Owner 1"}, %{name: "Owner 2"}],
               "legal_issues" => [%{type: :warning}],
               version: "1.0"
             }

      assert attrs.vetted_at == ~U[2025-12-01 12:00:00Z]
    end

    test "handles missing optional fields" do
      minimal_result = %{
        id: "VET-minimal-002",
        ico: "87654321",
        risk_score: 0.1,
        risk_level: :low,
        compliant: true,
        vetted_at: ~U[2025-12-01 12:00:00Z]
      }

      attrs = VettingResult.from_result(minimal_result)

      assert attrs.id == "VET-minimal-002"
      assert attrs.company_name == nil
      # TACTICAL: Default is now comprehensive
      assert attrs.depth == :comprehensive
      assert attrs.beneficial_owners_count == 0
      assert attrs.legal_issues_count == 0
      assert attrs.findings == []
      assert attrs.sources_checked == []
      # Metadata now includes empty beneficial_owners and legal_issues arrays
      assert attrs.metadata == %{"beneficial_owners" => [], "legal_issues" => []}
    end

    test "converts atom sources to strings" do
      result = %{
        id: "VET-sources-001",
        ico: "12345678",
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        sources_checked: [:ares, :isir, :or, :court_cases],
        vetted_at: ~U[2025-12-01 12:00:00Z]
      }

      attrs = VettingResult.from_result(result)

      assert attrs.sources_checked == ["ares", "isir", "or", "court_cases"]
    end
  end

  describe "to_result/1" do
    test "converts schema to result map format" do
      schema = %VettingResult{
        id: "VET-to-001",
        ico: "12345678",
        company_name: "Test Company",
        risk_score: 0.35,
        risk_level: :medium,
        compliant: true,
        depth: :standard,
        beneficial_owners_count: 3,
        legal_issues_count: 2,
        findings: [%{"type" => "info"}],
        sources_checked: ["ares", "isir"],
        metadata: %{"version" => "1.0"},
        vetted_at: ~U[2025-12-01 12:00:00Z]
      }

      result = VettingResult.to_result(schema)

      assert result.id == "VET-to-001"
      assert result.ico == "12345678"
      assert result.company_name == "Test Company"
      assert result.risk_score == 0.35
      assert result.risk_level == :medium
      assert result.compliant == true
      # TACTICAL: Default is now comprehensive
      assert result.depth == :comprehensive
      assert result.beneficial_owners == []
      assert result.beneficial_owners_count == 3
      assert result.legal_issues == []
      assert result.legal_issues_count == 2
      assert result.findings == [%{"type" => "info"}]
      assert result.sources_checked == [:ares, :isir]
      assert result.metadata == %{"version" => "1.0"}
      assert result.vetted_at == ~U[2025-12-01 12:00:00Z]
    end

    test "converts string sources back to atoms" do
      schema = %VettingResult{
        id: "VET-sources-002",
        ico: "12345678",
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        sources_checked: ["ares", "isir", "or"],
        vetted_at: ~U[2025-12-01 12:00:00Z]
      }

      result = VettingResult.to_result(schema)

      assert result.sources_checked == [:ares, :isir, :or]
    end

    test "safely converts non-existing atom strings" do
      # This test ensures that sources_checked with new/unknown source names
      # don't crash the system when converting from database
      schema = %VettingResult{
        id: "VET-sources-003",
        ico: "12345678",
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        sources_checked: ["ares", "new_source_that_doesnt_exist_as_atom", "isir"],
        vetted_at: ~U[2025-12-01 12:00:00Z]
      }

      # This should not crash even if the atom doesn't exist
      result = VettingResult.to_result(schema)

      # Should successfully convert all sources
      assert length(result.sources_checked) == 3
      assert :ares in result.sources_checked
      assert :isir in result.sources_checked
      # The new source should be converted to an atom
      assert :new_source_that_doesnt_exist_as_atom in result.sources_checked
    end
  end

  describe "round-trip conversion" do
    test "from_result -> changeset -> to_result preserves data" do
      original = %{
        id: "VET-roundtrip-001",
        ico: "12345678",
        company_name: "Roundtrip Test s.r.o.",
        risk_score: 0.55,
        risk_level: :medium,
        compliant: false,
        depth: :comprehensive,
        beneficial_owners: [%{name: "Owner"}],
        legal_issues: [%{type: :warning}],
        findings: [%{type: :risk}],
        sources_checked: [:ares, :isir, :or],
        metadata: %{test: true},
        vetted_at: ~U[2025-12-01 12:00:00Z]
      }

      attrs = VettingResult.from_result(original)
      changeset = VettingResult.changeset(%VettingResult{}, attrs)
      assert changeset.valid?

      schema = Ecto.Changeset.apply_changes(changeset)
      result = VettingResult.to_result(schema)

      # Core fields should match
      assert result.id == original.id
      assert result.ico == original.ico
      assert result.company_name == original.company_name
      assert result.risk_score == original.risk_score
      assert result.risk_level == original.risk_level
      assert result.compliant == original.compliant
      assert result.depth == original.depth
      assert result.vetted_at == original.vetted_at

      # Counts should match list lengths
      assert result.beneficial_owners_count == length(original.beneficial_owners)
      assert result.legal_issues_count == length(original.legal_issues)

      # Sources should be converted back to atoms
      assert result.sources_checked == original.sources_checked
    end
  end
end
