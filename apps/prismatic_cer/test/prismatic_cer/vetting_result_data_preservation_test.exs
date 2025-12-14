defmodule PrismaticCer.Schema.VettingResultDataPreservationTest do
  @moduledoc """
  Regression tests for VettingResult data serialization.

  REGRESSION: 2025-12-06 VET-20251206-665602
  Bug: Complex investigation modals showed loading spinner but no content
  Root Cause: to_result/1 returned hardcoded empty arrays for beneficial_owners and legal_issues
  Fix: Store data in metadata during from_result/1, extract during to_result/1
  """

  use ExUnit.Case, async: true

  alias PrismaticCer.Schema.VettingResult

  describe "Data Preservation Pattern (REGRESSION 2025-12-06)" do
    @tag :regression
    test "from_result/1 preserves beneficial_owners in metadata" do
      beneficial_owners = [
        %{name: "Jan Novak", share: 75.0, type: "direct"},
        %{name: "Petr Svoboda", share: 25.0, type: "indirect"}
      ]

      result = %{
        id: "VET-TEST-001",
        ico: "12345678",
        company_name: "Test Company s.r.o.",
        risk_score: 0.35,
        risk_level: :medium,
        compliant: true,
        depth: :comprehensive,
        beneficial_owners: beneficial_owners,
        legal_issues: [],
        findings: [],
        sources_checked: [:ares, :isir],
        vetted_at: DateTime.utc_now()
      }

      attrs = VettingResult.from_result(result)

      # Verify beneficial_owners preserved in metadata
      assert Map.has_key?(attrs.metadata, "beneficial_owners")
      assert attrs.metadata["beneficial_owners"] == beneficial_owners
      assert attrs.beneficial_owners_count == 2
    end

    @tag :regression
    test "from_result/1 preserves legal_issues in metadata" do
      legal_issues = [
        %{type: :insolvency, status: "completed", court: "KS Praha"},
        %{type: :court_case, status: "active", court: "OS Brno"}
      ]

      result = %{
        id: "VET-TEST-002",
        ico: "87654321",
        company_name: "Test Legal s.r.o.",
        risk_score: 0.65,
        risk_level: :high,
        compliant: false,
        depth: :comprehensive,
        beneficial_owners: [],
        legal_issues: legal_issues,
        findings: [],
        sources_checked: [:ares, :isir, :justice],
        vetted_at: DateTime.utc_now()
      }

      attrs = VettingResult.from_result(result)

      # Verify legal_issues preserved in metadata
      assert Map.has_key?(attrs.metadata, "legal_issues")
      assert attrs.metadata["legal_issues"] == legal_issues
      assert attrs.legal_issues_count == 2
    end

    @tag :regression
    test "to_result/1 extracts beneficial_owners from metadata" do
      beneficial_owners = [
        %{"name" => "Jan Novak", "share" => 75.0, "type" => "direct"}
      ]

      vetting_result = %VettingResult{
        id: "VET-TEST-003",
        ico: "11111111",
        company_name: "Extract Test s.r.o.",
        risk_score: 0.25,
        risk_level: :low,
        compliant: true,
        depth: :comprehensive,
        beneficial_owners_count: 1,
        legal_issues_count: 0,
        findings: [],
        sources_checked: ["ares", "isir"],
        metadata: %{"beneficial_owners" => beneficial_owners, "legal_issues" => []},
        vetted_at: DateTime.utc_now()
      }

      result = VettingResult.to_result(vetting_result)

      # CRITICAL: This was the bug - beneficial_owners must NOT be empty
      assert result.beneficial_owners == beneficial_owners
      assert length(result.beneficial_owners) == 1
    end

    @tag :regression
    test "to_result/1 extracts legal_issues from metadata" do
      legal_issues = [
        %{"type" => "insolvency", "status" => "completed"}
      ]

      vetting_result = %VettingResult{
        id: "VET-TEST-004",
        ico: "22222222",
        company_name: "Legal Extract Test s.r.o.",
        risk_score: 0.55,
        risk_level: :medium,
        compliant: true,
        depth: :comprehensive,
        beneficial_owners_count: 0,
        legal_issues_count: 1,
        findings: [],
        sources_checked: ["ares", "isir", "justice"],
        metadata: %{"beneficial_owners" => [], "legal_issues" => legal_issues},
        vetted_at: DateTime.utc_now()
      }

      result = VettingResult.to_result(vetting_result)

      # CRITICAL: This was the bug - legal_issues must NOT be empty
      assert result.legal_issues == legal_issues
      assert length(result.legal_issues) == 1
    end

    @tag :regression
    test "round-trip preserves all data through from_result/to_result cycle" do
      # This is the critical test - simulates the full flow
      original_beneficial_owners = [
        %{name: "Owner A", share: 60.0, type: "direct", ubo: true},
        %{name: "Owner B", share: 40.0, type: "indirect", ubo: false}
      ]

      original_legal_issues = [
        %{type: :insolvency, court: "KS Praha", status: "completed", year: 2020}
      ]

      original_result = %{
        id: "VET-ROUNDTRIP-001",
        ico: "33333333",
        company_name: "Round Trip Test s.r.o.",
        risk_score: 0.42,
        risk_level: :medium,
        compliant: true,
        depth: :comprehensive,
        beneficial_owners: original_beneficial_owners,
        legal_issues: original_legal_issues,
        findings: [%{source: :ares, type: :info, message: "Company active"}],
        sources_checked: [:ares, :isir, :justice, :executors],
        metadata: %{"extra" => "preserved"},
        vetted_at: DateTime.utc_now()
      }

      # Step 1: Convert to DB attrs (from_result)
      attrs = VettingResult.from_result(original_result)

      # Step 2: Simulate DB storage by creating struct from attrs
      db_record = struct(VettingResult, %{
        id: attrs.id,
        ico: attrs.ico,
        company_name: attrs.company_name,
        risk_score: attrs.risk_score,
        risk_level: attrs.risk_level,
        compliant: attrs.compliant,
        depth: attrs.depth,
        beneficial_owners_count: attrs.beneficial_owners_count,
        legal_issues_count: attrs.legal_issues_count,
        findings: attrs.findings,
        sources_checked: attrs.sources_checked,
        metadata: attrs.metadata,
        vetted_at: attrs.vetted_at
      })

      # Step 3: Convert back to result format (to_result)
      restored_result = VettingResult.to_result(db_record)

      # CRITICAL ASSERTIONS: Data must survive the round-trip
      assert length(restored_result.beneficial_owners) == length(original_beneficial_owners),
             "REGRESSION: beneficial_owners lost during serialization!"

      assert length(restored_result.legal_issues) == length(original_legal_issues),
             "REGRESSION: legal_issues lost during serialization!"

      assert restored_result.beneficial_owners_count == 2
      assert restored_result.legal_issues_count == 1
    end

    @tag :regression
    test "backward compatibility: handles missing metadata gracefully" do
      # Simulate old records without beneficial_owners in metadata
      vetting_result = %VettingResult{
        id: "VET-LEGACY-001",
        ico: "44444444",
        company_name: "Legacy Record s.r.o.",
        risk_score: 0.15,
        risk_level: :low,
        compliant: true,
        depth: :standard,
        beneficial_owners_count: 0,
        legal_issues_count: 0,
        findings: [],
        sources_checked: ["ares"],
        metadata: %{},  # Empty metadata - old format
        vetted_at: DateTime.utc_now()
      }

      result = VettingResult.to_result(vetting_result)

      # Should return empty lists, not crash
      assert result.beneficial_owners == []
      assert result.legal_issues == []
    end

    @tag :regression
    test "backward compatibility: handles analysis sub-map format" do
      # Some test data stores beneficial_owners in analysis sub-map
      vetting_result = %VettingResult{
        id: "VET-ALT-001",
        ico: "55555555",
        company_name: "Alt Format s.r.o.",
        risk_score: 0.30,
        risk_level: :low,
        compliant: true,
        depth: :comprehensive,
        beneficial_owners_count: 1,
        legal_issues_count: 0,
        findings: [],
        sources_checked: ["ares"],
        metadata: %{
          "analysis" => %{
            "beneficial_owners" => [%{"name" => "Test Owner", "share" => 100.0}]
          }
        },
        vetted_at: DateTime.utc_now()
      }

      result = VettingResult.to_result(vetting_result)

      # Should extract from analysis sub-map
      assert length(result.beneficial_owners) == 1
    end
  end

  describe "Modal Display Pattern (REGRESSION 2025-12-06)" do
    @tag :regression
    test "comprehensive vetting result has data for modal display" do
      # This test validates the data structure expected by the modal template
      # Modal checks: if !Enum.empty?(@vetting.beneficial_owners)

      beneficial_owners = [
        %{name: "UBO Person", share: 51.0, type: "ubo", nationality: "CZ"}
      ]

      result = %{
        id: "VET-MODAL-001",
        ico: "66666666",
        company_name: "Modal Display Test s.r.o.",
        risk_score: 0.40,
        risk_level: :medium,
        compliant: true,
        depth: :comprehensive,
        beneficial_owners: beneficial_owners,
        legal_issues: [],
        findings: [],
        sources_checked: [:ares, :isir],
        vetted_at: DateTime.utc_now()
      }

      attrs = VettingResult.from_result(result)
      db_record = struct(VettingResult, Map.merge(attrs, %{
        beneficial_owners_count: attrs.beneficial_owners_count,
        legal_issues_count: attrs.legal_issues_count
      }))
      restored = VettingResult.to_result(db_record)

      # This is exactly what the modal template checks
      assert !Enum.empty?(restored.beneficial_owners),
             "REGRESSION: Modal will not display because beneficial_owners is empty!"
    end
  end
end
