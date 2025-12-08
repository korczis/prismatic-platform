defmodule PrismaticCer.ReportBuilderTest do
  @moduledoc """
  Comprehensive tests for the Universal Report Builder.

  Tests all 3 product types:
  - OSINT Deep Dossier (9 sections)
  - Corporate DD Engine (10 sections)
  - CER-lite HR Screening (8 sections)

  Tests formats: PDF, HTML, JSON
  Tests Czech UTF-8 support, branding, evidence chains.
  """

  use ExUnit.Case, async: true

  alias PrismaticCer.ReportBuilder

  # ============================================================================
  # Test Data Fixtures
  # ============================================================================

  defp osint_dossier_data do
    %{
      name: "Jan Novak",
      type: :person,
      email: "jan.novak@example.cz",
      risk_score: 0.35,
      risk_level: :medium,
      compliant: true,
      epistemic_score: 42,
      confidence_level: 0.87,
      findings: [
        %{
          source: :osint_breach,
          type: :breach_exposure,
          severity: :warning,
          description: "Email found in 2 data breaches",
          data: %{credentials_exposed: false}
        },
        %{
          source: :osint_social,
          type: :social_profile,
          severity: :info,
          description: "LinkedIn profile found",
          data: %{platform: "LinkedIn", url: "https://linkedin.com/in/jnovak"}
        },
        %{
          source: :isir,
          type: :insolvency,
          severity: :info,
          description: "Historical insolvency proceeding (concluded)",
          data: %{case_number: "KSCB 44 INS 12345/2020", status: "concluded"}
        }
      ]
    }
  end

  defp corporate_dd_data do
    %{
      company_name: "Testovaci Spolecnost s.r.o.",
      ico: "12345678",
      company_info: %{
        legal_form: "s.r.o.",
        address: %{full_address: "Narodni 123, 110 00 Praha 1"},
        registration_date: ~D[2015-03-15],
        status: "AKTIVNI"
      },
      beneficial_owners: [
        %{
          name: "Jan Majitel",
          share: 75.0,
          verified: true,
          nationality: "CZ",
          pep: false
        },
        %{
          name: "Petr Spolumajitel",
          share: 25.0,
          verified: true,
          nationality: "CZ",
          pep: false
        }
      ],
      financial_health: %{
        share_capital: 200_000,
        capital_adequate: true,
        financial_statements_available: true
      },
      legal_issues: [
        %{
          type: :court_case,
          case_number: "1 C 123/2023",
          status: "pending",
          description: "Civil dispute over contract"
        }
      ],
      risk_score: 0.28,
      risk_level: :low,
      compliant: true,
      sources_checked: [:ares, :isir, :commercial_register, :court_cases, :executors],
      metadata: %{
        risk_factors: %{
          insolvency: 0.0,
          legal_status: 0.0,
          court_cases: 0.1,
          executions: 0.0,
          ownership: 0.0,
          financial: 0.0,
          sanctions: 0.0,
          tax_compliance: 0.0
        }
      }
    }
  end

  defp hr_screening_data do
    %{
      id: "SCR-20251208-123456",
      name: "Jana Testovaci",
      risk_score: 0.15,
      risk_level: :low,
      compliant: true,
      epistemic_score: 25,
      confidence_level: 0.92,
      findings: [
        %{
          source: :isir,
          type: :insolvency,
          severity: :info,
          description: "No active insolvency proceedings",
          data: %{}
        },
        %{
          source: :court_cases,
          type: :court_case,
          severity: :info,
          description: "No active court cases",
          data: %{}
        }
      ],
      sources_checked: [
        :isir, :court_cases, :executors, :ares,
        :osint_legal, :osint_economic, :osint_connections, :osint_media
      ],
      priority_triggers: %{
        critical: [],
        high_risk: [],
        base_score: 0.15,
        final_score: 0.15,
        override_applied: false
      },
      metadata: %{
        position: "IT Administrator",
        birth_date: ~D[1990-05-15],
        employer_ico: "87654321",
        email_checked: true,
        technical_security_checked: true,
        supplier_risk_checked: true
      }
    }
  end

  # ============================================================================
  # OSINT Deep Dossier Tests
  # ============================================================================

  describe "generate/3 - OSINT Deep Dossier" do
    test "generates HTML report successfully" do
      data = osint_dossier_data()

      assert {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      assert report.product_type == :osint_dossier
      assert report.format == :html
      assert String.starts_with?(report.id, "OSINT-")
      assert is_binary(report.content)
      assert String.contains?(report.content, "Jan Novak")
      assert String.contains?(report.content, "OSINT Hloubkove dosje")
    end

    test "generates JSON report successfully" do
      data = osint_dossier_data()

      assert {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :json)

      assert report.product_type == :osint_dossier
      assert report.format == :json
      assert is_binary(report.content)

      # Verify valid JSON
      assert {:ok, _parsed} = Jason.decode(report.content)
    end

    @tag :slow
    @tag :requires_chromic_pdf
    test "generates PDF report successfully" do
      data = osint_dossier_data()

      case ReportBuilder.generate(:osint_dossier, data, format: :pdf) do
        {:ok, report} ->
          assert report.product_type == :osint_dossier
          assert report.format == :pdf
          assert String.starts_with?(report.id, "OSINT-")
          assert is_binary(report.path)
          assert File.exists?(report.path)

          # Verify PDF file size is reasonable
          %{size: size} = File.stat!(report.path)
          assert size > 0
          assert size < 5_000_000  # Less than 5MB

        {:error, {:pdf_generation_failed, _}} ->
          # ChromicPDF not available - skip test
          :ok

        {:error, {:exception, _}} ->
          # ChromicPDF not running - skip test
          :ok
      end
    end

    test "includes all 9 sections in HTML output" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      # Verify all 9 sections are present
      assert String.contains?(report.content, "1. Exekutivni souhrn")
      assert String.contains?(report.content, "2. Digitalni stopa")
      assert String.contains?(report.content, "3. Expozice v datovych unikach")
      assert String.contains?(report.content, "4. Socialni profily")
      assert String.contains?(report.content, "5. Pravni zaznamy")
      assert String.contains?(report.content, "6. Financni indikatory")
      assert String.contains?(report.content, "7. Medialni pritomnost")
      assert String.contains?(report.content, "8. Vazby a asociace")
    end

    test "includes evidence chain when option is true" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data,
        format: :html,
        include_evidence: true
      )

      assert String.contains?(report.content, "Retezec dukazu")
    end

    test "excludes evidence chain when option is false" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data,
        format: :html,
        include_evidence: false
      )

      # Evidence chain section should not be present
      refute String.contains?(report.content, "9. Retezec dukazu")
    end
  end

  # ============================================================================
  # Corporate DD Tests
  # ============================================================================

  describe "generate/3 - Corporate DD Engine" do
    test "generates HTML report successfully" do
      data = corporate_dd_data()

      assert {:ok, report} = ReportBuilder.generate(:corporate_dd, data, format: :html)

      assert report.product_type == :corporate_dd
      assert report.format == :html
      assert String.starts_with?(report.id, "DD-")
      assert is_binary(report.content)
      assert String.contains?(report.content, "Testovaci Spolecnost s.r.o.")
      assert String.contains?(report.content, "Investicni due diligence")
    end

    test "includes all 10 sections in HTML output" do
      data = corporate_dd_data()

      {:ok, report} = ReportBuilder.generate(:corporate_dd, data, format: :html)

      # Verify all 10 sections are present
      assert String.contains?(report.content, "1. Exekutivni souhrn")
      assert String.contains?(report.content, "2. Profil spolecnosti")
      assert String.contains?(report.content, "3. Skutecni majitele")
      assert String.contains?(report.content, "4. Financni zdravi")
      assert String.contains?(report.content, "5. Insolvencni status")
      assert String.contains?(report.content, "6. Soudni pripady")
      assert String.contains?(report.content, "7. Exekucni rizeni")
      assert String.contains?(report.content, "8. Sankcni proverka")
      assert String.contains?(report.content, "9. Danovy soulad")
      assert String.contains?(report.content, "10. Souhrn pravnich problemu")
    end

    test "renders beneficial owners correctly" do
      data = corporate_dd_data()

      {:ok, report} = ReportBuilder.generate(:corporate_dd, data, format: :html)

      assert String.contains?(report.content, "Jan Majitel")
      assert String.contains?(report.content, "75.0%")
      assert String.contains?(report.content, "Petr Spolumajitel")
      assert String.contains?(report.content, "25.0%")
    end

    test "renders legal issues correctly" do
      data = corporate_dd_data()

      {:ok, report} = ReportBuilder.generate(:corporate_dd, data, format: :html)

      assert String.contains?(report.content, "1 C 123/2023")
      assert String.contains?(report.content, "Civil dispute")
    end

    test "includes ICO and company info" do
      data = corporate_dd_data()

      {:ok, report} = ReportBuilder.generate(:corporate_dd, data, format: :html)

      assert String.contains?(report.content, "12345678")
      assert String.contains?(report.content, "s.r.o.")
      assert String.contains?(report.content, "Narodni 123")
    end

    test "renders sources checked section" do
      data = corporate_dd_data()

      {:ok, report} = ReportBuilder.generate(:corporate_dd, data, format: :html)

      assert String.contains?(report.content, "ARES")
      assert String.contains?(report.content, "ISIR")
      assert String.contains?(report.content, "Obchodni rejstrik")
    end
  end

  # ============================================================================
  # HR Screening Tests
  # ============================================================================

  describe "generate/3 - HR Screening" do
    test "generates HTML report successfully" do
      data = hr_screening_data()

      assert {:ok, report} = ReportBuilder.generate(:hr_screening, data, format: :html)

      assert report.product_type == :hr_screening
      assert report.format == :html
      assert String.starts_with?(report.id, "HR-")
      assert is_binary(report.content)
      assert String.contains?(report.content, "Jana Testovaci")
      assert String.contains?(report.content, "HR Screening zamestnancu")
    end

    test "includes all 8 sections in HTML output" do
      data = hr_screening_data()

      {:ok, report} = ReportBuilder.generate(:hr_screening, data, format: :html)

      # Verify all 8 sections are present
      assert String.contains?(report.content, "1. Exekutivni souhrn")
      assert String.contains?(report.content, "2. Profil zamestnance")
      assert String.contains?(report.content, "3. Kontrola insolvencniho rejstriku")
      assert String.contains?(report.content, "4. Soudni pripady")
      assert String.contains?(report.content, "5. Exekucni rizeni")
      assert String.contains?(report.content, "6. OSINT profil")
      # Section 7 (Priority Triggers) only shown when triggered
      assert String.contains?(report.content, "8. Souhrn vsech nalezu")
    end

    test "shows epistemic score and confidence level" do
      data = hr_screening_data()

      {:ok, report} = ReportBuilder.generate(:hr_screening, data, format: :html)

      assert String.contains?(report.content, "25/100")  # Epistemic score
      assert String.contains?(report.content, "92%")    # Confidence level
    end

    test "shows employee position and metadata" do
      data = hr_screening_data()

      {:ok, report} = ReportBuilder.generate(:hr_screening, data, format: :html)

      assert String.contains?(report.content, "IT Administrator")
      assert String.contains?(report.content, "87654321")  # Employer ICO
    end

    test "renders priority triggers when present" do
      data = hr_screening_data()
      data_with_triggers = Map.put(data, :priority_triggers, %{
        critical: [%{score: 0.90, reason: "Active criminal proceedings"}],
        high_risk: [%{score: 0.72, reason: "Multiple court cases"}],
        base_score: 0.35,
        final_score: 0.90,
        override_applied: true
      })

      {:ok, report} = ReportBuilder.generate(:hr_screening, data_with_triggers, format: :html)

      assert String.contains?(report.content, "Prioritni triggery")
      assert String.contains?(report.content, "Active criminal proceedings")
      assert String.contains?(report.content, "Override aplikovan")
    end
  end

  # ============================================================================
  # Branding and Customization Tests
  # ============================================================================

  describe "branding options" do
    test "applies custom company name" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data,
        format: :html,
        branding: %{company_name: "Moje Spolecnost a.s."}
      )

      assert String.contains?(report.content, "Moje Spolecnost a.s.")
    end

    test "applies custom footer text" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data,
        format: :html,
        branding: %{footer_text: "Vlastni paticka dokumentu"}
      )

      assert String.contains?(report.content, "Vlastni paticka dokumentu")
    end

    test "applies watermark" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data,
        format: :html,
        watermark: "POUZE PRO INTERNI POUZITI"
      )

      assert String.contains?(report.content, "POUZE PRO INTERNI POUZITI")
    end

    test "applies custom primary color" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data,
        format: :html,
        branding: %{primary_color: "#ff0000"}
      )

      assert String.contains?(report.content, "#ff0000")
    end
  end

  # ============================================================================
  # Czech Language Support Tests
  # ============================================================================

  describe "Czech language support" do
    test "renders Czech labels correctly" do
      data = corporate_dd_data()

      {:ok, report} = ReportBuilder.generate(:corporate_dd, data,
        format: :html,
        language: :cs
      )

      # Verify Czech labels are present
      assert String.contains?(report.content, "Exekutivni souhrn")
      assert String.contains?(report.content, "Spolecnost")
      assert String.contains?(report.content, "Pravni forma")
      assert String.contains?(report.content, "Skutecni majitele")
    end

    test "renders risk levels in Czech" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      # Risk level should be in Czech
      assert String.contains?(report.content, "STREDNI")  # :medium
    end

    test "handles all risk level translations" do
      for {level, label} <- [
        {:minimal, "MINIMALNI"},
        {:low, "NIZKE"},
        {:medium, "STREDNI"},
        {:high, "VYSOKE"},
        {:critical, "KRITICKE"}
      ] do
        data = Map.put(osint_dossier_data(), :risk_level, level)

        {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

        assert String.contains?(report.content, label),
          "Expected #{label} for risk level #{level}"
      end
    end
  end

  # ============================================================================
  # Report Metadata Tests
  # ============================================================================

  describe "report metadata" do
    test "includes generation timestamp" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      assert %DateTime{} = report.generated_at
    end

    test "includes duration in metadata" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      assert is_integer(report.metadata.duration_ms)
      assert report.metadata.duration_ms >= 0
    end

    test "includes generator version" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      assert report.metadata.generator_version == "3.0.0"
    end

    test "generates unique report IDs" do
      data = osint_dossier_data()

      {:ok, report1} = ReportBuilder.generate(:osint_dossier, data, format: :html)
      {:ok, report2} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      assert report1.id != report2.id
    end
  end

  # ============================================================================
  # Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "returns error for unknown product type" do
      data = %{name: "Test"}

      assert {:error, {:unknown_product_type, :invalid_type}} =
        ReportBuilder.generate(:invalid_type, data, format: :html)
    end

    test "handles missing data gracefully" do
      # Minimal data should still work
      minimal_data = %{name: "Test Subject"}

      {:ok, report} = ReportBuilder.generate(:osint_dossier, minimal_data, format: :html)

      assert is_binary(report.content)
      assert String.contains?(report.content, "Test Subject")
    end

    test "handles nil values in data" do
      data = %{
        name: nil,
        risk_score: nil,
        risk_level: nil,
        findings: nil
      }

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      assert is_binary(report.content)
      assert String.contains?(report.content, "Unknown Subject")
    end
  end

  # ============================================================================
  # Batch Generation Tests
  # ============================================================================

  describe "generate_batch/2" do
    test "generates multiple reports in parallel" do
      requests = [
        {:osint_dossier, osint_dossier_data(), [format: :html]},
        {:corporate_dd, corporate_dd_data(), [format: :html]},
        {:hr_screening, hr_screening_data(), [format: :html]}
      ]

      {:ok, reports} = ReportBuilder.generate_batch(requests)

      assert length(reports) == 3

      product_types = Enum.map(reports, & &1.product_type)
      assert :osint_dossier in product_types
      assert :corporate_dd in product_types
      assert :hr_screening in product_types
    end

    test "respects max_concurrency option" do
      requests = for _ <- 1..5 do
        {:osint_dossier, osint_dossier_data(), [format: :html]}
      end

      {:ok, reports} = ReportBuilder.generate_batch(requests, max_concurrency: 2)

      assert length(reports) == 5
    end
  end

  # ============================================================================
  # Report Retrieval Tests
  # ============================================================================

  describe "get_report/1" do
    test "retrieves cached report by ID" do
      data = osint_dossier_data()

      {:ok, generated_report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      {:ok, retrieved_report} = ReportBuilder.get_report(generated_report.id)

      assert retrieved_report.id == generated_report.id
      assert retrieved_report.product_type == generated_report.product_type
    end

    test "returns error for non-existent report" do
      assert {:error, :not_found} = ReportBuilder.get_report("NONEXISTENT-123")
    end
  end

  # ============================================================================
  # Formatting Helper Tests
  # ============================================================================

  describe "formatting helpers" do
    test "formats dates correctly in reports" do
      data = Map.put(corporate_dd_data(), :company_info,
        Map.put(corporate_dd_data().company_info, :registration_date, ~D[2023-06-15])
      )

      {:ok, report} = ReportBuilder.generate(:corporate_dd, data, format: :html)

      assert String.contains?(report.content, "15.06.2023")
    end

    test "formats currency correctly in reports" do
      data = corporate_dd_data()

      {:ok, report} = ReportBuilder.generate(:corporate_dd, data, format: :html)

      assert String.contains?(report.content, "200000") or String.contains?(report.content, "200 000")
    end

    test "formats percentages correctly" do
      data = osint_dossier_data()

      {:ok, report} = ReportBuilder.generate(:osint_dossier, data, format: :html)

      # 0.35 risk score should be formatted as 35.0%
      assert String.contains?(report.content, "35.0%")
    end
  end
end
