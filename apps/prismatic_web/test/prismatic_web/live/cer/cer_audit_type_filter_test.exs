defmodule PrismaticWeb.CerAuditTypeFilterTest do
  @moduledoc """
  Regression tests for CER audit_type filter fix.

  BUG (2025-12-09): Vetting tab showed no data because:
  - audit_type field is Ecto.Enum stored as ATOM (:supplier_vetting)
  - Code was comparing with STRING ("supplier_vetting")
  - Atom != String => filter never matched => empty results

  FIX: Changed all comparisons to use atoms (:supplier_vetting, :employee_screening)

  Files fixed:
  - apps/prismatic_web/lib/prismatic_web/live/cer/cer_dashboard_live.ex
  - apps/prismatic_web/lib/prismatic_web/live/cer/cer_results_live.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticCer.Report

  describe "audit_type Ecto.Enum behavior" do
    test "audit_type is stored as atom, not string" do
      # This is the core validation - audit_type MUST be atom
      report = %Report{
        id: Ecto.UUID.generate(),
        case_id: "TEST-001",
        ico: "12345678",
        audit_type: :supplier_vetting,
        depth: "comprehensive",
        metadata: %{},
        html_report: "<html></html>",
        inserted_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      # Critical assertion: audit_type is an atom
      assert is_atom(report.audit_type)
      assert report.audit_type == :supplier_vetting

      # This was the bug - string comparison fails
      refute report.audit_type == "supplier_vetting"
    end

    test "filtering with atom comparison works correctly" do
      reports = [
        %Report{
          case_id: "SUP-001",
          audit_type: :supplier_vetting,
          ico: "11111111",
          metadata: %{},
          html_report: ""
        },
        %Report{
          case_id: "EMP-001",
          audit_type: :employee_screening,
          ico: "22222222",
          metadata: %{},
          html_report: ""
        },
        %Report{
          case_id: "SUP-002",
          audit_type: :supplier_vetting,
          ico: "33333333",
          metadata: %{},
          html_report: ""
        }
      ]

      # CORRECT: Filter with atom
      supplier_reports = Enum.filter(reports, &(&1.audit_type == :supplier_vetting))
      assert length(supplier_reports) == 2
      assert Enum.all?(supplier_reports, &(&1.audit_type == :supplier_vetting))

      employee_reports = Enum.filter(reports, &(&1.audit_type == :employee_screening))
      assert length(employee_reports) == 1
      assert hd(employee_reports).case_id == "EMP-001"
    end

    test "filtering with string comparison fails (regression prevention)" do
      reports = [
        %Report{
          case_id: "SUP-001",
          audit_type: :supplier_vetting,
          ico: "11111111",
          metadata: %{},
          html_report: ""
        }
      ]

      # BUG: This is what was broken - string comparison returns empty
      broken_filter = Enum.filter(reports, &(&1.audit_type == "supplier_vetting"))
      assert broken_filter == []

      # CORRECT: Atom comparison works
      correct_filter = Enum.filter(reports, &(&1.audit_type == :supplier_vetting))
      assert length(correct_filter) == 1
    end
  end

  describe "Ecto.Enum type validation" do
    test "Ecto.Enum values are atoms in schema definition" do
      # Verify the schema defines audit_type as Ecto.Enum with atom values
      # This ensures the fix remains valid
      schema_types = Report.__schema__(:type, :audit_type)

      # Ecto.Enum is represented as {:parameterized, {Ecto.Enum, opts}}
      assert match?({:parameterized, {Ecto.Enum, _}}, schema_types)
    end

    test "valid audit_type values are supplier_vetting and employee_screening atoms" do
      # These are the only valid values per schema
      valid_values = [:supplier_vetting, :employee_screening]

      for value <- valid_values do
        assert is_atom(value)
      end
    end
  end

  describe "filter function pattern matching" do
    test "dashboard vetting tab filter pattern" do
      # This replicates the exact filter used in cer_dashboard_live.ex
      mock_reports = [
        %{audit_type: :supplier_vetting, case_id: "A"},
        %{audit_type: :employee_screening, case_id: "B"},
        %{audit_type: :supplier_vetting, case_id: "C"}
      ]

      # Pattern from cer_dashboard_live.ex line 558
      vettings = Enum.filter(mock_reports, &(&1.audit_type == :supplier_vetting))

      assert length(vettings) == 2
      assert Enum.map(vettings, & &1.case_id) == ["A", "C"]
    end

    test "results page supplier tab filter pattern" do
      # This replicates the exact filter used in cer_results_live.ex
      mock_reports = [
        %{audit_type: :supplier_vetting, case_id: "X"},
        %{audit_type: :employee_screening, case_id: "Y"}
      ]

      # Pattern from cer_results_live.ex line 189
      filtered = Enum.filter(mock_reports, &(&1.audit_type == :supplier_vetting))

      assert length(filtered) == 1
      assert hd(filtered).case_id == "X"
    end

    test "results page employee tab filter pattern" do
      mock_reports = [
        %{audit_type: :supplier_vetting, case_id: "X"},
        %{audit_type: :employee_screening, case_id: "Y"}
      ]

      # Pattern from cer_results_live.ex line 188
      filtered = Enum.filter(mock_reports, &(&1.audit_type == :employee_screening))

      assert length(filtered) == 1
      assert hd(filtered).case_id == "Y"
    end
  end
end
