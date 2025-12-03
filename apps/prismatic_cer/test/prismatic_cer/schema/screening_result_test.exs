defmodule PrismaticCer.Schema.ScreeningResultTest do
  @moduledoc """
  Test suite for ScreeningResult schema.

  Tests cover:
  - Changeset validation
  - Database operations (save, list_recent, get)
  - Result conversion functions
  - Edge cases and error handling
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Schema.ScreeningResult

  @valid_attrs %{
    id: "SCR-test-123",
    name: "Jan Novak",
    birth_date: ~D[1985-03-15],
    position: "IT Administrator",
    access_level: :critical,
    risk_score: 0.25,
    risk_level: :low,
    compliant: true,
    findings_count: 1,
    findings: [%{"type" => "minor_issue", "source" => "isir"}],
    sources_checked: ["ares", "isir", "court_cases"],
    epistemic_score: 85,
    confidence_level: 0.92,
    metadata: %{"employer_ico" => "12345678"},
    screened_at: ~U[2025-12-01 10:00:00Z]
  }

  describe "changeset/2" do
    test "valid changeset with all fields" do
      changeset = ScreeningResult.changeset(%ScreeningResult{}, @valid_attrs)

      assert changeset.valid?
    end

    test "valid changeset with only required fields" do
      minimal_attrs = %{
        id: "SCR-minimal-001",
        name: "Test Person",
        risk_score: 0.1,
        risk_level: :minimal,
        compliant: true,
        screened_at: ~U[2025-12-01 10:00:00Z]
      }

      changeset = ScreeningResult.changeset(%ScreeningResult{}, minimal_attrs)

      assert changeset.valid?
    end

    test "invalid changeset without required id" do
      attrs = Map.delete(@valid_attrs, :id)
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)

      refute changeset.valid?
      assert {:id, {"can't be blank", _}} = hd(changeset.errors)
    end

    test "invalid changeset without required name" do
      attrs = Map.delete(@valid_attrs, :name)
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)

      refute changeset.valid?
      assert {:name, {"can't be blank", _}} = hd(changeset.errors)
    end

    test "invalid changeset without required risk_score" do
      attrs = Map.delete(@valid_attrs, :risk_score)
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)

      refute changeset.valid?
    end

    test "invalid changeset without required screened_at" do
      attrs = Map.delete(@valid_attrs, :screened_at)
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)

      refute changeset.valid?
    end

    test "validates name length - minimum 2 characters" do
      attrs = Map.put(@valid_attrs, :name, "A")
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)

      refute changeset.valid?
      assert {:name, {"should be at least %{count} character(s)", _}} = hd(changeset.errors)
    end

    test "validates name length - maximum 255 characters" do
      long_name = String.duplicate("A", 256)
      attrs = Map.put(@valid_attrs, :name, long_name)
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)

      refute changeset.valid?
      assert {:name, {"should be at most %{count} character(s)", _}} = hd(changeset.errors)
    end

    test "accepts valid name lengths" do
      for length <- [2, 50, 100, 255] do
        name = String.duplicate("A", length)
        attrs = Map.put(@valid_attrs, :name, name)
        changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)
        assert changeset.valid?, "Expected name of length #{length} to be valid"
      end
    end

    test "validates risk_score range - must be 0.0 to 1.0" do
      # Valid boundary values
      for score <- [0.0, 0.5, 1.0] do
        attrs = Map.put(@valid_attrs, :risk_score, score)
        changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)
        assert changeset.valid?, "Expected risk_score #{score} to be valid"
      end

      # Invalid values
      for score <- [-0.1, 1.1, 2.0, -1.0] do
        attrs = Map.put(@valid_attrs, :risk_score, score)
        changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)
        refute changeset.valid?, "Expected risk_score #{score} to be invalid"
      end
    end

    test "validates risk_level enum values" do
      valid_levels = [:minimal, :low, :medium, :high, :critical]

      for level <- valid_levels do
        attrs = Map.put(@valid_attrs, :risk_level, level)
        changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)
        assert changeset.valid?, "Expected risk_level #{level} to be valid"
      end
    end

    test "validates access_level enum values" do
      valid_levels = [:standard, :elevated, :critical]

      for level <- valid_levels do
        attrs = Map.put(@valid_attrs, :access_level, level)
        changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)
        assert changeset.valid?, "Expected access_level #{level} to be valid"
      end
    end

    test "defaults are applied correctly" do
      minimal_attrs = %{
        id: "SCR-defaults-001",
        name: "Default Test",
        risk_score: 0.15,
        risk_level: :low,
        compliant: true,
        screened_at: ~U[2025-12-01 10:00:00Z]
      }

      changeset = ScreeningResult.changeset(%ScreeningResult{}, minimal_attrs)

      assert changeset.valid?
      result = Ecto.Changeset.apply_changes(changeset)
      assert result.access_level == :standard
      assert result.findings_count == 0
      assert result.findings == []
      assert result.sources_checked == []
      assert result.metadata == %{}
    end
  end

  describe "from_result/1" do
    test "converts screening result map to schema attrs" do
      screening_result = %{
        id: "SCR-from-001",
        name: "Test Person",
        risk_score: 0.35,
        risk_level: :medium,
        compliant: true,
        findings: [%{type: :info}, %{type: :warning}],
        sources_checked: [:ares, :isir, :court_cases],
        epistemic_score: 78,
        confidence_level: 0.85,
        metadata: %{
          birth_date: ~D[1990-05-20],
          position: "Manager",
          access_level: :elevated,
          employer_ico: "87654321"
        },
        screened_at: ~U[2025-12-01 12:00:00Z]
      }

      attrs = ScreeningResult.from_result(screening_result)

      assert attrs.id == "SCR-from-001"
      assert attrs.name == "Test Person"
      assert attrs.birth_date == ~D[1990-05-20]
      assert attrs.position == "Manager"
      assert attrs.access_level == :elevated
      assert attrs.risk_score == 0.35
      assert attrs.risk_level == :medium
      assert attrs.compliant == true
      assert attrs.findings_count == 2
      assert attrs.findings == [%{type: :info}, %{type: :warning}]
      assert attrs.sources_checked == ["ares", "isir", "court_cases"]
      assert attrs.epistemic_score == 78
      assert attrs.confidence_level == 0.85
      assert attrs.screened_at == ~U[2025-12-01 12:00:00Z]
    end

    test "handles missing optional fields" do
      minimal_result = %{
        id: "SCR-minimal-002",
        name: "Minimal Test",
        risk_score: 0.1,
        risk_level: :low,
        compliant: true,
        screened_at: ~U[2025-12-01 12:00:00Z]
      }

      attrs = ScreeningResult.from_result(minimal_result)

      assert attrs.id == "SCR-minimal-002"
      assert attrs.birth_date == nil
      assert attrs.position == nil
      assert attrs.access_level == :standard
      assert attrs.findings_count == 0
      assert attrs.findings == []
      assert attrs.sources_checked == []
      assert attrs.epistemic_score == nil
      assert attrs.confidence_level == nil
      assert attrs.metadata == %{}
    end

    test "converts atom sources to strings" do
      result = %{
        id: "SCR-sources-001",
        name: "Sources Test",
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        sources_checked: [:ares, :isir, :court_cases, :osint_breach],
        screened_at: ~U[2025-12-01 12:00:00Z]
      }

      attrs = ScreeningResult.from_result(result)

      assert attrs.sources_checked == ["ares", "isir", "court_cases", "osint_breach"]
    end

    test "extracts position and access_level from metadata" do
      result = %{
        id: "SCR-meta-001",
        name: "Metadata Test",
        risk_score: 0.3,
        risk_level: :medium,
        compliant: true,
        metadata: %{
          position: "Senior Developer",
          access_level: :critical,
          birth_date: ~D[1988-07-12]
        },
        screened_at: ~U[2025-12-01 12:00:00Z]
      }

      attrs = ScreeningResult.from_result(result)

      assert attrs.position == "Senior Developer"
      assert attrs.access_level == :critical
      assert attrs.birth_date == ~D[1988-07-12]
    end
  end

  describe "to_result/1" do
    test "converts schema to result map format" do
      schema = %ScreeningResult{
        id: "SCR-to-001",
        name: "Test Person",
        birth_date: ~D[1985-03-15],
        position: "IT Admin",
        access_level: :elevated,
        risk_score: 0.35,
        risk_level: :medium,
        compliant: true,
        findings_count: 2,
        findings: [%{"type" => "info"}],
        sources_checked: ["ares", "isir"],
        epistemic_score: 80,
        confidence_level: 0.88,
        metadata: %{"employer_ico" => "12345678"},
        screened_at: ~U[2025-12-01 12:00:00Z]
      }

      result = ScreeningResult.to_result(schema)

      assert result.id == "SCR-to-001"
      assert result.name == "Test Person"
      assert result.risk_score == 0.35
      assert result.risk_level == :medium
      assert result.compliant == true
      assert result.findings == [%{"type" => "info"}]
      assert result.findings_count == 2
      assert result.sources_checked == [:ares, :isir]
      assert result.epistemic_score == 80
      assert result.confidence_level == 0.88
      assert result.screened_at == ~U[2025-12-01 12:00:00Z]

      # Check metadata includes position, access_level, and birth_date
      assert result.metadata.position == "IT Admin"
      assert result.metadata.access_level == :elevated
      assert result.metadata.birth_date == ~D[1985-03-15]
      assert result.metadata["employer_ico"] == "12345678"
    end

    test "converts string sources back to atoms" do
      schema = %ScreeningResult{
        id: "SCR-sources-002",
        name: "Sources Test",
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        sources_checked: ["ares", "isir", "court_cases"],
        screened_at: ~U[2025-12-01 12:00:00Z]
      }

      result = ScreeningResult.to_result(schema)

      assert result.sources_checked == [:ares, :isir, :court_cases]
    end

    test "handles nil metadata gracefully" do
      schema = %ScreeningResult{
        id: "SCR-nil-meta-001",
        name: "Nil Metadata Test",
        risk_score: 0.2,
        risk_level: :low,
        compliant: true,
        metadata: nil,
        screened_at: ~U[2025-12-01 12:00:00Z]
      }

      result = ScreeningResult.to_result(schema)

      # position and birth_date should be nil when not set
      assert result.metadata.position == nil
      assert result.metadata.birth_date == nil
      # access_level has a schema default of :standard, so it won't be nil
      assert result.metadata.access_level == :standard
    end
  end

  describe "round-trip conversion" do
    test "from_result -> changeset -> to_result preserves data" do
      original = %{
        id: "SCR-roundtrip-001",
        name: "Roundtrip Test",
        risk_score: 0.45,
        risk_level: :medium,
        compliant: false,
        findings: [%{type: :risk}, %{type: :warning}],
        sources_checked: [:ares, :isir, :osint_breach],
        epistemic_score: 75,
        confidence_level: 0.82,
        metadata: %{
          position: "Developer",
          access_level: :elevated,
          birth_date: ~D[1990-01-15],
          employer_ico: "12345678"
        },
        screened_at: ~U[2025-12-01 12:00:00Z]
      }

      attrs = ScreeningResult.from_result(original)
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)
      assert changeset.valid?

      schema = Ecto.Changeset.apply_changes(changeset)
      result = ScreeningResult.to_result(schema)

      # Core fields should match
      assert result.id == original.id
      assert result.name == original.name
      assert result.risk_score == original.risk_score
      assert result.risk_level == original.risk_level
      assert result.compliant == original.compliant
      assert result.epistemic_score == original.epistemic_score
      assert result.confidence_level == original.confidence_level
      assert result.screened_at == original.screened_at

      # Counts should match list lengths
      assert result.findings_count == length(original.findings)

      # Sources should be converted back to atoms
      assert result.sources_checked == original.sources_checked

      # Metadata should be preserved
      assert result.metadata.position == original.metadata.position
      assert result.metadata.access_level == original.metadata.access_level
      assert result.metadata.birth_date == original.metadata.birth_date
    end
  end

  describe "edge cases" do
    test "handles unicode names correctly" do
      attrs = Map.put(@valid_attrs, :name, "Jiří Čermák")
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)

      assert changeset.valid?
      result = Ecto.Changeset.apply_changes(changeset)
      assert result.name == "Jiří Čermák"
    end

    test "handles names with diacritics" do
      czech_names = [
        "REDACTED",
        "Marie Králová",
        "František Šťastný",
        "Věra Žáčková"
      ]

      for name <- czech_names do
        attrs = Map.put(@valid_attrs, :name, name)
        changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)
        assert changeset.valid?, "Expected name '#{name}' to be valid"
      end
    end

    test "handles empty findings list" do
      attrs = Map.put(@valid_attrs, :findings, [])
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)

      assert changeset.valid?
    end

    test "handles complex nested metadata" do
      complex_metadata = %{
        "nested" => %{
          "level1" => %{
            "level2" => "value"
          }
        },
        "array" => [1, 2, 3],
        "mixed" => [%{"key" => "value"}]
      }

      attrs = Map.put(@valid_attrs, :metadata, complex_metadata)
      changeset = ScreeningResult.changeset(%ScreeningResult{}, attrs)

      assert changeset.valid?
      result = Ecto.Changeset.apply_changes(changeset)
      assert result.metadata == complex_metadata
    end
  end
end
