defmodule PrismaticPerimeter.Compliance.FrameworkTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter.Compliance.Framework module.

  Tests cover:
  - Framework listing (list_frameworks/0)
  - Framework retrieval (get_framework/1)
  - NIS2 requirements structure and content
  - ZKB 264/2025 requirements structure and content
  - NIS2-ZKB mapping (get_nis2_zkb_mapping/0)
  - NUKIB-specific requirements (get_nukib_requirements/0)
  - Control effectiveness assessment (assess_control_effectiveness/2)
  - Gap identification (identify_gaps/2)
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Compliance.Framework

  # ==========================================================================
  # list_frameworks/0
  # ==========================================================================

  describe "list_frameworks/0" do
    test "returns supported frameworks" do
      frameworks = Framework.list_frameworks()

      assert is_list(frameworks)
      assert :nis2 in frameworks
      assert :zkb_264_2025 in frameworks
      assert length(frameworks) == 2
    end
  end

  # ==========================================================================
  # get_framework/1 - NIS2
  # ==========================================================================

  describe "get_framework/1 for :nis2" do
    test "returns NIS2 framework" do
      assert {:ok, framework} = Framework.get_framework(:nis2)

      assert framework.id == :nis2
      assert framework.name == "NIS2 Directive"
      assert framework.full_name == "Directive (EU) 2022/2555"
      assert framework.version == "2.0.0"
      assert framework.authority == "European Union"
      assert framework.jurisdiction == "European Union"
    end

    test "NIS2 framework has effective date" do
      {:ok, framework} = Framework.get_framework(:nis2)

      assert framework.effective_date == ~D[2024-10-17]
    end

    test "NIS2 framework has penalties defined" do
      {:ok, framework} = Framework.get_framework(:nis2)

      assert Map.has_key?(framework.penalties, :essential)
      assert Map.has_key?(framework.penalties, :important)
      assert String.contains?(framework.penalties.essential, "10,000,000 EUR")
    end

    test "NIS2 framework has 11 requirements" do
      {:ok, framework} = Framework.get_framework(:nis2)

      assert framework.requirement_count == 11
      assert length(framework.requirements) == 11
    end

    test "NIS2 requirements cover key security domains" do
      {:ok, framework} = Framework.get_framework(:nis2)

      requirement_ids = Enum.map(framework.requirements, & &1.id)

      # Risk Management
      assert "NIS2-RM" in requirement_ids
      # Incident Handling
      assert "NIS2-IH" in requirement_ids
      # Business Continuity
      assert "NIS2-BC" in requirement_ids
      # Supply Chain
      assert "NIS2-SC" in requirement_ids
      # Network Security
      assert "NIS2-NS" in requirement_ids
      # Vulnerability Management
      assert "NIS2-VM" in requirement_ids
      # Security Assessment
      assert "NIS2-SA" in requirement_ids
      # Cryptography
      assert "NIS2-CR" in requirement_ids
      # Access Control
      assert "NIS2-AC" in requirement_ids
      # Asset Management
      assert "NIS2-AM" in requirement_ids
      # Incident Reporting
      assert "NIS2-IR" in requirement_ids
    end

    test "NIS2 requirements have correct structure" do
      {:ok, framework} = Framework.get_framework(:nis2)

      Enum.each(framework.requirements, fn req ->
        assert is_binary(req.id)
        assert is_binary(req.name)
        assert is_binary(req.category)
        assert is_binary(req.article)
        assert is_binary(req.description)
        assert is_list(req.controls)
        assert length(req.controls) >= 2
        assert is_list(req.external_indicators)
      end)
    end

    test "NIS2 controls have valid structure" do
      {:ok, framework} = Framework.get_framework(:nis2)

      Enum.each(framework.requirements, fn req ->
        Enum.each(req.controls, fn control ->
          assert is_binary(control.id)
          assert is_binary(control.name)
          assert is_float(control.weight)
          assert control.weight >= 0.0 and control.weight <= 1.0
        end)
      end)
    end

    test "NIS2 framework has positive control count" do
      {:ok, framework} = Framework.get_framework(:nis2)

      assert framework.control_count > 0
      # Each requirement has 3 controls
      assert framework.control_count == 11 * 3
    end

    test "NIS2 requirements have Article references" do
      {:ok, framework} = Framework.get_framework(:nis2)

      Enum.each(framework.requirements, fn req ->
        assert String.starts_with?(req.article, "Article ")
      end)
    end
  end

  # ==========================================================================
  # get_framework/1 - ZKB
  # ==========================================================================

  describe "get_framework/1 for :zkb_264_2025" do
    test "returns ZKB framework" do
      assert {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      assert framework.id == :zkb_264_2025
      assert framework.name == "ZKB 264/2025 Sb."
      assert framework.authority == "Czech Republic (NUKIB)"
      assert framework.jurisdiction == "Czech Republic"
    end

    test "ZKB references NIS2 as EU directive" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      assert framework.eu_directive == "Directive (EU) 2022/2555"
    end

    test "ZKB has NUKIB as regulator" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      assert framework.regulator == "NUKIB (National Cyber and Information Security Agency)"
    end

    test "ZKB has NUKIB reporting timelines" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      assert framework.nukib_reporting.initial_notification == "24 hours"
      assert framework.nukib_reporting.full_report == "72 hours"
      assert framework.nukib_reporting.final_report == "1 month"
    end

    test "ZKB has 10 requirements" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      assert framework.requirement_count == 10
      assert length(framework.requirements) == 10
    end

    test "ZKB requirements have section references" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      Enum.each(framework.requirements, fn req ->
        assert is_binary(req.section)
        assert String.starts_with?(req.section, "Section ")
      end)
    end

    test "ZKB requirements have NIS2 mapping" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      Enum.each(framework.requirements, fn req ->
        assert is_binary(req.nis2_mapping)
        assert String.starts_with?(req.nis2_mapping, "NIS2-")
      end)
    end

    test "ZKB requirements have nukib_specific flag" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      Enum.each(framework.requirements, fn req ->
        assert is_boolean(req.nukib_specific)
      end)
    end

    test "ZKB requirements have controls" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      Enum.each(framework.requirements, fn req ->
        assert is_list(req.controls)
        assert length(req.controls) >= 2
      end)
    end

    test "ZKB framework has positive control count" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      assert framework.control_count > 0
    end
  end

  # ==========================================================================
  # get_framework/1 - Unknown
  # ==========================================================================

  describe "get_framework/1 for unknown framework" do
    test "returns error for unknown framework" do
      assert {:error, :unknown_framework} = Framework.get_framework(:iso_27001)
    end

    test "returns error for invalid atom" do
      assert {:error, :unknown_framework} = Framework.get_framework(:nonexistent)
    end
  end

  # ==========================================================================
  # get_nis2_zkb_mapping/0
  # ==========================================================================

  describe "get_nis2_zkb_mapping/0" do
    test "returns mapping list" do
      mapping = Framework.get_nis2_zkb_mapping()

      assert is_list(mapping)
      # Same as ZKB requirements count
      assert length(mapping) == 10
    end

    test "mapping entries have correct structure" do
      mapping = Framework.get_nis2_zkb_mapping()

      Enum.each(mapping, fn entry ->
        assert is_binary(entry.zkb_id)
        assert is_binary(entry.zkb_name)
        assert is_binary(entry.zkb_section)
        assert is_binary(entry.nis2_id)
        assert is_boolean(entry.nukib_specific)
      end)
    end

    test "mapping references valid NIS2 requirements" do
      mapping = Framework.get_nis2_zkb_mapping()
      {:ok, nis2} = Framework.get_framework(:nis2)
      nis2_ids = Enum.map(nis2.requirements, & &1.id)

      Enum.each(mapping, fn entry ->
        assert entry.nis2_id in nis2_ids or is_nil(entry.nis2_name),
               "NIS2 mapping #{entry.nis2_id} should reference valid NIS2 requirement"
      end)
    end

    test "mapping includes NIS2 names" do
      mapping = Framework.get_nis2_zkb_mapping()

      # Most mappings should have NIS2 names
      with_names = Enum.count(mapping, fn entry -> not is_nil(entry.nis2_name) end)
      assert with_names > 0
    end

    test "mapping includes NIS2 article references" do
      mapping = Framework.get_nis2_zkb_mapping()

      with_articles = Enum.count(mapping, fn entry -> not is_nil(entry.nis2_article) end)
      assert with_articles > 0
    end
  end

  # ==========================================================================
  # get_nukib_requirements/0
  # ==========================================================================

  describe "get_nukib_requirements/0" do
    test "returns only NUKIB-specific requirements" do
      nukib_reqs = Framework.get_nukib_requirements()

      assert is_list(nukib_reqs)
      assert nukib_reqs != []

      Enum.each(nukib_reqs, fn req ->
        assert req.nukib_specific == true
      end)
    end

    test "NUKIB requirements are subset of ZKB requirements" do
      nukib_reqs = Framework.get_nukib_requirements()
      {:ok, zkb} = Framework.get_framework(:zkb_264_2025)

      zkb_ids = Enum.map(zkb.requirements, & &1.id)

      Enum.each(nukib_reqs, fn req ->
        assert req.id in zkb_ids
      end)
    end

    test "includes expected NUKIB-specific categories" do
      nukib_reqs = Framework.get_nukib_requirements()
      categories = Enum.map(nukib_reqs, & &1.category)

      # Asset Management and Risk Management should be NUKIB-specific
      assert "Asset Management" in categories
      assert "Risk Management" in categories
    end
  end

  # ==========================================================================
  # assess_control_effectiveness/2
  # ==========================================================================

  describe "assess_control_effectiveness/2" do
    test "returns controls for valid NIS2 requirement" do
      {:ok, controls} = Framework.assess_control_effectiveness("NIS2-RM", :nis2)

      assert is_list(controls)
      assert length(controls) == 3

      Enum.each(controls, fn control ->
        assert is_binary(control.id)
        assert is_binary(control.name)
        assert control.effectiveness == :not_implemented
        assert control.evidence_count == 0
        assert control.automation_level == :manual
        assert control.findings == []
      end)
    end

    test "returns controls for valid ZKB requirement" do
      {:ok, controls} = Framework.assess_control_effectiveness("ZKB264-AM", :zkb_264_2025)

      assert is_list(controls)
      assert length(controls) >= 2
    end

    test "returns error for unknown requirement" do
      assert {:error, :requirement_not_found} =
               Framework.assess_control_effectiveness("INVALID-99", :nis2)
    end

    test "returns error for unknown framework" do
      assert {:error, :unknown_framework} =
               Framework.assess_control_effectiveness("NIS2-RM", :unknown_framework)
    end

    test "control IDs match requirement prefix" do
      {:ok, controls} = Framework.assess_control_effectiveness("NIS2-RM", :nis2)

      Enum.each(controls, fn control ->
        assert String.starts_with?(control.id, "NIS2-RM-")
      end)
    end

    test "all NIS2 requirements can be assessed" do
      {:ok, framework} = Framework.get_framework(:nis2)

      Enum.each(framework.requirements, fn req ->
        {:ok, controls} = Framework.assess_control_effectiveness(req.id, :nis2)
        assert is_list(controls)
        assert length(controls) >= 2
      end)
    end

    test "all ZKB requirements can be assessed" do
      {:ok, framework} = Framework.get_framework(:zkb_264_2025)

      Enum.each(framework.requirements, fn req ->
        {:ok, controls} = Framework.assess_control_effectiveness(req.id, :zkb_264_2025)
        assert is_list(controls)
        assert length(controls) >= 2
      end)
    end
  end

  # ==========================================================================
  # identify_gaps/2
  # ==========================================================================

  describe "identify_gaps/2" do
    test "returns empty list for compliant requirements" do
      compliant_requirements = [
        %{
          id: "NIS2-RM",
          name: "Risk Management",
          category: "Risk Management",
          status: :compliant,
          score: 0.9,
          controls: [],
          gaps: [],
          remediation_guidance: nil
        }
      ]

      gaps = Framework.identify_gaps(compliant_requirements, :nis2)
      assert gaps == []
    end

    test "identifies gaps for non-compliant requirements" do
      non_compliant = [
        %{
          id: "NIS2-RM",
          name: "Risk Management",
          category: "Risk Management",
          status: :non_compliant,
          score: 0.2,
          controls: [
            %{id: "NIS2-RM-C1", name: "Risk Assessment", effectiveness: :not_implemented, findings: []}
          ],
          gaps: ["Requirement NIS2-RM is non-compliant - immediate action required"],
          remediation_guidance: "Implement risk assessment"
        }
      ]

      gaps = Framework.identify_gaps(non_compliant, :nis2)

      assert gaps != []

      Enum.each(gaps, fn gap ->
        assert is_binary(gap.id)
        assert String.starts_with?(gap.id, "GAP-")
        assert is_binary(gap.requirement_id)
        assert is_binary(gap.requirement_name)
        assert gap.severity in [:critical, :high, :medium, :low]
        assert is_binary(gap.description)
        assert is_binary(gap.impact)
        assert is_binary(gap.remediation)
        assert gap.estimated_effort in [:low, :medium, :high]
      end)
    end

    test "identifies gaps for partial compliance" do
      partial = [
        %{
          id: "NIS2-NS",
          name: "Network Security",
          category: "Technical Security",
          status: :partial,
          score: 0.5,
          controls: [],
          gaps: ["Requirement NIS2-NS is partially compliant - improvements needed"],
          remediation_guidance: nil
        }
      ]

      gaps = Framework.identify_gaps(partial, :nis2)
      assert gaps != []
    end

    test "gaps are sorted by severity" do
      mixed_requirements = [
        %{
          id: "NIS2-NS",
          name: "Network Security",
          category: "Technical Security",
          status: :partial,
          score: 0.6,
          controls: [],
          gaps: ["Minor improvement needed"],
          remediation_guidance: nil
        },
        %{
          id: "NIS2-RM",
          name: "Risk Management",
          category: "Risk Management",
          status: :non_compliant,
          score: 0.1,
          controls: [],
          gaps: ["Critical gap - no risk management"],
          remediation_guidance: nil
        }
      ]

      gaps = Framework.identify_gaps(mixed_requirements, :nis2)

      if length(gaps) >= 2 do
        severities = Enum.map(gaps, & &1.severity)

        severity_orders =
          Enum.map(severities, fn
            :critical -> 0
            :high -> 1
            :medium -> 2
            :low -> 3
            _ -> 4
          end)

        assert severity_orders == Enum.sort(severity_orders),
               "Gaps should be sorted by severity (critical first)"
      end
    end

    test "accepts assessment map with requirements key" do
      assessment = %{
        requirements: [
          %{
            id: "NIS2-RM",
            name: "Risk Management",
            category: "Risk Management",
            status: :non_compliant,
            score: 0.1,
            controls: [],
            gaps: ["Non-compliant"],
            remediation_guidance: nil
          }
        ]
      }

      gaps = Framework.identify_gaps(assessment, :nis2)
      assert gaps != []
    end

    test "gap deadlines depend on severity and framework" do
      non_compliant = [
        %{
          id: "NIS2-RM",
          name: "Risk Management",
          category: "Risk Management",
          status: :non_compliant,
          score: 0.1,
          controls: [],
          gaps: ["Critical gap"],
          remediation_guidance: nil
        }
      ]

      gaps = Framework.identify_gaps(non_compliant, :nis2)

      critical_gaps = Enum.filter(gaps, fn g -> g.severity == :critical end)

      Enum.each(critical_gaps, fn gap ->
        if gap.deadline do
          assert %Date{} = gap.deadline
          assert Date.after?(gap.deadline, Date.utc_today())
        end
      end)
    end

    test "ZKB gaps reference NUKIB impact" do
      non_compliant = [
        %{
          id: "ZKB264-IR",
          name: "Incident Reporting (NUKIB)",
          category: "Incident Reporting",
          status: :non_compliant,
          score: 0.1,
          controls: [],
          gaps: ["NUKIB reporting not configured"],
          remediation_guidance: nil
        }
      ]

      gaps = Framework.identify_gaps(non_compliant, :zkb_264_2025)

      assert gaps != []
      nukib_gap = Enum.at(gaps, 0)
      assert String.contains?(nukib_gap.impact, "NUKIB")
    end
  end
end
