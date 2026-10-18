defmodule Prismatic.Investigations.PersonReportTemplateTest do
  @moduledoc """
  Comprehensive test suite for PersonReportTemplate module.

  This test suite provides 100% coverage for all private functions that were
  modified to fix variable shadowing issues, plus regression tests to ensure
  the fixes don't break functionality.

  **Regression Tests**: Tests specifically check that the variable shadowing
  fixes in format_key_findings/1, analyze_network_risks/1, and
  format_legal_risk_analysis/1 still produce correct output.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Investigations.PersonReportTemplate

  # Helper function to create a complete person report with all required fields
  defp build_person_report(overrides \\ %{}) do
    base_report = %{
      person: %{
        name: "Jan Novak",
        birth_year: 1985,
        confidence: 0.8
      },
      companies: [],
      legal_history: [],
      investigation_metadata: %{
        investigation_id: "TEST-001",
        sources_queried: ["ares", "justice_cz"],
        queries_executed: 5,
        data_points_found: 10,
        confidence_score: 0.85,
        duration_ms: 1500
      },
      risk_assessment: %{
        level: :low,
        overall_score: 0.25,
        compliance_status: true,
        factors: [],
        recommendations: ["Standard monitoring"]
      },
      report_classification: "INTERNAL",
      generated_at: DateTime.utc_now()
    }

    deep_merge(base_report, overrides)
  end

  # Deep merge helper for nested maps
  defp deep_merge(base, override) when is_map(base) and is_map(override) do
    Map.merge(base, override, fn
      _key, v1, v2 when is_map(v1) and is_map(v2) -> deep_merge(v1, v2)
      _key, _v1, v2 -> v2
    end)
  end

  describe "format_key_findings/1 - Variable Shadowing Regression Tests" do
    test "low confidence person returns correct warning message" do
      person_report =
        build_person_report(%{
          person: %{name: "Jan Novak", birth_year: 1985, confidence: 0.3}
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Should contain low confidence warning
      assert result =~ "Low identity confidence (30.0%)"
      assert result =~ "additional verification recommended"
    end

    test "high confidence person does not show warning" do
      person_report =
        build_person_report(%{
          person: %{name: "Jan Novak", birth_year: 1985, confidence: 0.8}
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Should NOT contain low confidence warning
      refute result =~ "Low identity confidence"
      refute result =~ "additional verification recommended"
    end

    test "no companies returns correct message" do
      person_report = build_person_report(%{companies: []})

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "No business entities found in Czech registries"
    end

    test "many companies returns high activity message" do
      # Create 15 mock companies to trigger high activity branch (>10)
      companies =
        Enum.map(1..15, fn i ->
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
        end)

      person_report = build_person_report(%{companies: companies})

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "High business activity: 15 associated entities"
    end

    test "moderate companies count returns normal message" do
      companies =
        Enum.map(1..5, fn i ->
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
        end)

      person_report = build_person_report(%{companies: companies})

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "5 associated business entities identified"
    end

    test "with legal history returns attention message" do
      legal_history = [
        %{
          type: :court_case,
          case_number: "123",
          date: ~D[2023-01-01],
          description: "Civil case",
          status: "Active"
        },
        %{
          type: :enforcement,
          case_number: "456",
          date: ~D[2023-02-01],
          description: "Debt collection",
          status: "Pending"
        }
      ]

      person_report = build_person_report(%{legal_history: legal_history})

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "2 legal records require attention"
    end

    test "no legal history returns clean message" do
      person_report = build_person_report(%{legal_history: []})

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "No adverse legal records found in public registries"
    end

    test "combines multiple conditions correctly" do
      companies =
        Enum.map(1..3, fn i ->
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
        end)

      legal_history = [
        %{
          type: :court_case,
          case_number: "123",
          date: ~D[2023-01-01],
          description: "Civil case",
          status: "Active"
        }
      ]

      person_report =
        build_person_report(%{
          person: %{name: "Jan Novak", birth_year: 1985, confidence: 0.4},
          companies: companies,
          legal_history: legal_history
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Should contain all relevant messages
      assert result =~ "Low identity confidence (40.0%)"
      assert result =~ "3 associated business entities"
      assert result =~ "1 legal records require attention"
    end
  end

  describe "analyze_network_risks/1 - Variable Shadowing Regression Tests" do
    test "high company count triggers risk message" do
      # Create 20 companies to trigger high count risk (>15)
      # Use "Aktivní" (Czech for Active) - note the source checks for "Aktivní"
      companies =
        Enum.map(1..20, fn i ->
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
        end)

      person_report =
        build_person_report(%{
          companies: companies,
          risk_assessment: %{
            level: :medium,
            overall_score: 0.5,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "High entity count (20)"
    end

    test "high inactive rate triggers risk message" do
      # Create companies where >30% are inactive (60% inactive)
      # Source code checks: status != "Aktivní" to count as inactive
      companies = [
        %{name: "Company 1", ico: "12345671", role: "Owner", status: "Aktivní"},
        %{name: "Company 2", ico: "12345672", role: "Owner", status: "Aktivní"},
        %{name: "Company 3", ico: "12345673", role: "Owner", status: "Neaktivní"},
        %{name: "Company 4", ico: "12345674", role: "Owner", status: "Neaktivní"},
        %{name: "Company 5", ico: "12345675", role: "Owner", status: "Neaktivní"}
      ]

      person_report =
        build_person_report(%{
          companies: companies,
          risk_assessment: %{
            level: :medium,
            overall_score: 0.5,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "High inactive entity rate (60.0%)"
    end

    test "low risk companies return clean message" do
      # All companies are active (status == "Aktivní") - should show no network risks
      # Only 5 companies (< 15) and all active (0% inactive < 30%)
      companies =
        Enum.map(1..5, fn i ->
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
        end)

      person_report =
        build_person_report(%{
          companies: companies,
          risk_assessment: %{
            level: :low,
            overall_score: 0.2,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "No significant network risks identified"
    end

    test "multiple risk factors combine correctly" do
      # 18 companies with high inactive rate (12/18 = 66.7% inactive)
      companies =
        Enum.map(1..18, fn i ->
          %{
            name: "Company #{i}",
            ico: "1234567#{i}",
            role: "Owner",
            status: if(i <= 6, do: "Aktivní", else: "Neaktivní")
          }
        end)

      person_report =
        build_person_report(%{
          companies: companies,
          risk_assessment: %{
            level: :high,
            overall_score: 0.75,
            compliance_status: false,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Should contain both risk factors
      assert result =~ "High entity count (18)"
      assert result =~ "High inactive entity rate (66.7%)"
    end
  end

  describe "format_legal_risk_analysis/1 - Variable Shadowing Regression Tests" do
    test "insolvency records trigger critical alert" do
      legal_records = [
        %{
          type: :insolvency,
          case_number: "INS-123",
          date: ~D[2023-01-01],
          description: "Insolvency proceeding",
          status: "Active"
        },
        %{
          type: :court_case,
          case_number: "CC-456",
          date: ~D[2023-02-01],
          description: "Civil case",
          status: "Pending"
        }
      ]

      person_report =
        build_person_report(%{
          legal_history: legal_records,
          risk_assessment: %{
            level: :critical,
            overall_score: 0.9,
            compliance_status: false,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "[CRITICAL] Insolvency history requires immediate attention"
    end

    test "enforcement proceedings trigger medium alert" do
      legal_records = [
        %{
          type: :enforcement,
          case_number: "ENF-123",
          date: ~D[2023-01-01],
          description: "Enforcement",
          status: "Active"
        },
        %{
          type: :court_case,
          case_number: "CC-456",
          date: ~D[2023-02-01],
          description: "Civil case",
          status: "Pending"
        }
      ]

      person_report =
        build_person_report(%{
          legal_history: legal_records,
          risk_assessment: %{
            level: :medium,
            overall_score: 0.5,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "[MEDIUM] Enforcement proceedings indicate financial difficulties"
    end

    test "court cases trigger low alert" do
      legal_records = [
        %{
          type: :court_case,
          case_number: "CC-123",
          date: ~D[2023-01-01],
          description: "Civil case 1",
          status: "Active"
        },
        %{
          type: :court_case,
          case_number: "CC-456",
          date: ~D[2023-02-01],
          description: "Civil case 2",
          status: "Pending"
        }
      ]

      person_report =
        build_person_report(%{
          legal_history: legal_records,
          risk_assessment: %{
            level: :low,
            overall_score: 0.25,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "[LOW] Court case involvement suggests legal disputes"
    end

    test "no significant legal issues returns clear message" do
      legal_records = [
        %{
          type: :administrative,
          case_number: "ADM-123",
          date: ~D[2023-01-01],
          description: "Admin record",
          status: "Resolved"
        }
      ]

      person_report =
        build_person_report(%{
          legal_history: legal_records,
          risk_assessment: %{
            level: :minimal,
            overall_score: 0.1,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      assert result =~ "[CLEAR] Legal records appear to be procedural/administrative in nature"
    end

    test "multiple legal risk types combine correctly" do
      legal_records = [
        %{
          type: :insolvency,
          case_number: "INS-123",
          date: ~D[2023-01-01],
          description: "Insolvency",
          status: "Active"
        },
        %{
          type: :enforcement,
          case_number: "ENF-456",
          date: ~D[2023-02-01],
          description: "Enforcement",
          status: "Active"
        },
        %{
          type: :court_case,
          case_number: "CC-789",
          date: ~D[2023-03-01],
          description: "Civil case",
          status: "Pending"
        }
      ]

      person_report =
        build_person_report(%{
          legal_history: legal_records,
          risk_assessment: %{
            level: :critical,
            overall_score: 0.95,
            compliance_status: false,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Should contain all three alert types
      assert result =~ "[CRITICAL] Insolvency history requires immediate attention"
      assert result =~ "[MEDIUM] Enforcement proceedings indicate financial difficulties"
      assert result =~ "[LOW] Court case involvement suggests legal disputes"
    end

    test "empty legal records list returns clear message" do
      person_report =
        build_person_report(%{
          legal_history: [],
          risk_assessment: %{
            level: :minimal,
            overall_score: 0.1,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Empty legal_history takes different path - goes to the else branch which shows NO ADVERSE LEGAL RECORDS
      assert result =~ "NO ADVERSE LEGAL RECORDS FOUND"
    end
  end

  # Review finding P1-b (#2094): an assessment whose lookups failed or were
  # cut off must say so, and say which; the bare label is not enough, and an
  # empty legal_history must not read "ISIR: Clear".
  describe "incomplete assessment" do
    defp incomplete_report(level, compliance_status) do
      build_person_report(%{
        risk_assessment: %{
          level: level,
          overall_score: 0.3,
          compliance_status: compliance_status,
          complete: false,
          incomplete_reasons: [
            %{source: :isir, scope: :company, ico: "25083325", reason: :truncated},
            %{source: :isir, scope: :company, ico: nil, reason: :no_ico},
            %{
              source: :isir,
              scope: :company,
              ico: "27074358",
              reason: {:unexpected_page, :no_result_count}
            },
            %{source: :ares, scope: :person_search, reason: :failed},
            %{source: :isir, scope: :person_search, reason: :truncated}
          ],
          factors: [],
          recommendations: []
        },
        legal_history_gaps: [
          %{source: :isir, ico: "25083325", truncated: true, stated_count: 60, returned: 50},
          %{source: :isir, ico: nil, company: "Bez ICO s.r.o.", error: :no_ico},
          %{
            source: :isir,
            ico: "27074358",
            error: {:unexpected_page, :no_result_count}
          }
        ],
        person: %{
          name: "Jan Novak",
          birth_year: 1985,
          confidence: 0.8,
          sources_failed: [:ares],
          sources_truncated: [:isir]
        }
      })
    end

    test "an :incomplete report renders and lists every reason" do
      result = PersonReportTemplate.generate_report(incomplete_report(:incomplete, false))

      assert result =~ "ASSESSMENT INCOMPLETE"
      assert result =~ "[INCOMPLETE]"
      assert result =~ "ISIR, IČO 25083325: truncated, 50 of 60 debtors returned"
      assert result =~ "ISIR, Bez ICO s.r.o.: not looked up, no IČO"
      assert result =~ "ISIR, IČO 27074358: lookup failed ({:unexpected_page, :no_result_count})"
      assert result =~ "Person search, ARES: failed"
      assert result =~ "Person search, ISIR: truncated"
      assert result =~ "UNVERIFIED"
      refute result =~ "COMPLIANCE STATUS: COMPLIANT"
      refute result =~ "COMPLIANCE STATUS: NON-COMPLIANT"
      refute result =~ "ISIR): Clear"
      refute result =~ "All queries executed successfully"
    end

    test "a :medium report with gaps lists the reasons too" do
      result = PersonReportTemplate.generate_report(incomplete_report(:medium, false))

      assert result =~ "ASSESSMENT INCOMPLETE"
      assert result =~ "[MEDIUM]"
      assert result =~ "ISIR, IČO 25083325: truncated, 50 of 60 debtors returned"
    end

    test "a complete report shows no incompleteness section" do
      report =
        build_person_report(%{
          risk_assessment: %{complete: true, incomplete_reasons: []},
          legal_history_gaps: []
        })

      result = PersonReportTemplate.generate_report(report)

      refute result =~ "ASSESSMENT INCOMPLETE"
      refute result =~ "UNVERIFIED"
      assert result =~ "ISIR): Clear"
      assert result =~ "All queries executed successfully"
    end
  end

  describe "Edge cases and boundary conditions" do
    test "handles complete person report gracefully" do
      person_report =
        build_person_report(%{
          risk_assessment: %{
            level: :minimal,
            overall_score: 0.1,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      # Should not crash and return valid report
      result = PersonReportTemplate.generate_report(person_report)
      assert is_binary(result)
      # Reasonable report length
      assert String.length(result) > 100
    end

    test "handles zero company count" do
      person_report =
        build_person_report(%{
          companies: [],
          risk_assessment: %{
            level: :minimal,
            overall_score: 0.1,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)
      assert result =~ "No business entities found in Czech registries"
    end

    test "handles confidence at boundary values" do
      # Test exact 50% threshold - should NOT trigger warning (< 50 condition)
      person_report_50 =
        build_person_report(%{
          person: %{name: "Jan Novak", birth_year: 1985, confidence: 0.5}
        })

      result_50 = PersonReportTemplate.generate_report(person_report_50)
      refute result_50 =~ "Low identity confidence"

      # Test just below threshold - At 49%, should trigger warning
      person_report_49 =
        build_person_report(%{
          person: %{name: "Jan Novak", birth_year: 1985, confidence: 0.49}
        })

      result_49 = PersonReportTemplate.generate_report(person_report_49)
      assert result_49 =~ "Low identity confidence (49.0%)"
    end

    test "handles exactly 15 companies (boundary condition for high entity count)" do
      # Companies need ico and role for format_companies_summary
      companies_14 =
        Enum.map(1..14, fn i ->
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
        end)

      companies_15 =
        Enum.map(1..15, fn i ->
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
        end)

      companies_16 =
        Enum.map(1..16, fn i ->
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
        end)

      # Test just below high count threshold (14 companies, >15 is false)
      person_report_14 =
        build_person_report(%{
          companies: companies_14,
          risk_assessment: %{
            level: :low,
            overall_score: 0.2,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result_14 = PersonReportTemplate.generate_report(person_report_14)
      refute result_14 =~ "High entity count"

      # Test exactly at threshold (15 companies, >15 is false)
      person_report_15 =
        build_person_report(%{
          companies: companies_15,
          risk_assessment: %{
            level: :low,
            overall_score: 0.2,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result_15 = PersonReportTemplate.generate_report(person_report_15)
      refute result_15 =~ "High entity count"

      # Test just above threshold (16 companies, >15 is true)
      person_report_16 =
        build_person_report(%{
          companies: companies_16,
          risk_assessment: %{
            level: :medium,
            overall_score: 0.5,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result_16 = PersonReportTemplate.generate_report(person_report_16)
      assert result_16 =~ "High entity count (16)"
    end

    test "handles exactly 30% inactive rate (boundary condition)" do
      # Create companies where exactly 30% are inactive (3/10)
      companies_30pct =
        Enum.map(1..10, fn i ->
          status = if i <= 7, do: "Aktivní", else: "Neaktivní"
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: status}
        end)

      # Test exactly at threshold (30%, >30 condition should be false)
      person_report_30 =
        build_person_report(%{
          companies: companies_30pct,
          risk_assessment: %{
            level: :low,
            overall_score: 0.2,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result_30 = PersonReportTemplate.generate_report(person_report_30)
      refute result_30 =~ "High inactive entity rate"

      # Test just above threshold (4/11 = 36.4%)
      companies_above_30pct =
        companies_30pct ++
          [%{name: "Company 11", ico: "123456711", role: "Owner", status: "Neaktivní"}]

      person_report_above_30 =
        build_person_report(%{
          companies: companies_above_30pct,
          risk_assessment: %{
            level: :medium,
            overall_score: 0.5,
            compliance_status: true,
            factors: [],
            recommendations: []
          }
        })

      result_above_30 = PersonReportTemplate.generate_report(person_report_above_30)
      assert result_above_30 =~ "High inactive entity rate (36.4%)"
    end
  end

  describe "Regression test: Variable shadowing fixes maintain functionality" do
    test "findings accumulation works correctly despite variable shadowing fix" do
      # This test specifically verifies that the variable shadowing fixes
      # in format_key_findings/1 don't break the accumulation logic
      companies =
        Enum.map(1..12, fn i ->
          %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
        end)

      legal_history = [
        %{
          type: :court_case,
          case_number: "123",
          date: ~D[2023-01-01],
          description: "Civil case",
          status: "Active"
        },
        %{
          type: :enforcement,
          case_number: "456",
          date: ~D[2023-02-01],
          description: "Enforcement",
          status: "Pending"
        }
      ]

      person_report =
        build_person_report(%{
          person: %{name: "Jan Novak", birth_year: 1985, confidence: 0.4},
          companies: companies,
          legal_history: legal_history
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Verify ALL findings are present (variable accumulation works)
      assert result =~ "Low identity confidence (40.0%)"
      assert result =~ "High business activity: 12 associated entities"
      assert result =~ "2 legal records require attention"

      # Verify findings appear in the document
      assert String.contains?(result, "Low identity confidence")
      assert String.contains?(result, "High business activity")
      assert String.contains?(result, "legal records require attention")
    end

    test "risks accumulation works correctly despite variable shadowing fix" do
      # This test specifically verifies that the variable shadowing fixes
      # in analyze_network_risks/1 don't break the accumulation logic

      # Create scenario with both high count (>15) AND high inactive rate (>30%)
      # 20 companies with 15/20 = 75% inactive (only first 5 active)
      companies =
        Enum.map(1..20, fn i ->
          %{
            name: "Company #{i}",
            ico: "1234567#{i}",
            role: "Owner",
            status: if(i <= 5, do: "Aktivní", else: "Neaktivní")
          }
        end)

      person_report =
        build_person_report(%{
          companies: companies,
          risk_assessment: %{
            level: :high,
            overall_score: 0.8,
            compliance_status: false,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Verify BOTH risk factors are present (variable accumulation works)
      assert result =~ "High entity count (20)"
      assert result =~ "High inactive entity rate (75.0%)"

      # Should be combined with comma (order may vary due to list prepending)
      assert result =~ "High entity count (20)" or result =~ "High inactive entity rate (75.0%)"
    end

    test "analysis accumulation works correctly despite variable shadowing fix" do
      # This test specifically verifies that the variable shadowing fixes
      # in format_legal_risk_analysis/1 don't break the accumulation logic

      legal_records = [
        %{
          type: :insolvency,
          case_number: "INS-123",
          date: ~D[2023-01-01],
          description: "Insolvency",
          status: "Active"
        },
        %{
          type: :enforcement,
          case_number: "ENF-456",
          date: ~D[2023-02-01],
          description: "Enforcement",
          status: "Active"
        },
        %{
          type: :court_case,
          case_number: "CC-789",
          date: ~D[2023-03-01],
          description: "Civil case 1",
          status: "Pending"
        },
        %{
          type: :court_case,
          case_number: "CC-999",
          date: ~D[2023-04-01],
          description: "Civil case 2",
          status: "Pending"
        }
      ]

      person_report =
        build_person_report(%{
          legal_history: legal_records,
          risk_assessment: %{
            level: :critical,
            overall_score: 0.95,
            compliance_status: false,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Verify ALL analysis items are present (variable accumulation works)
      assert result =~ "[CRITICAL] Insolvency history requires immediate attention"
      assert result =~ "[MEDIUM] Enforcement proceedings indicate financial difficulties"
      assert result =~ "[LOW] Court case involvement suggests legal disputes"

      # Count bullet points to verify all are included
      bullet_count =
        result
        |> String.graphemes()
        # Unicode bullet character
        |> Enum.count(&(&1 == "\u2022"))

      # Should have bullet points in the legal analysis section
      assert bullet_count >= 3
    end
  end

  describe "Additional regression tests for variable shadowing fixes" do
    test "format_key_findings correctly chains findings_after_* variables" do
      # Specifically tests that the renamed variables (findings_after_confidence,
      # findings_after_companies, findings_after_legal) properly chain together

      # Test case: all three conditions should add findings
      person_report =
        build_person_report(%{
          # < 50% triggers warning
          person: %{name: "Jan Novak", birth_year: 1985, confidence: 0.3},
          companies:
            Enum.map(1..20, fn i ->
              %{name: "Company #{i}", ico: "1234567#{i}", role: "Owner", status: "Aktivní"}
            end),

          # > 10 triggers high activity
          legal_history: [
            %{
              type: :court_case,
              case_number: "CC-1",
              date: ~D[2023-01-01],
              description: "Case",
              status: "Active"
            }
          ]

          # > 0 triggers attention
        })

      result = PersonReportTemplate.generate_report(person_report)

      # All three findings should be present due to proper variable chaining
      assert result =~ "Low identity confidence (30.0%)"
      assert result =~ "High business activity: 20 associated entities"
      assert result =~ "1 legal records require attention"
    end

    test "analyze_network_risks correctly chains risks_after_* variables" do
      # Specifically tests that risks_after_count and risks_after_inactive
      # properly chain together

      # Both conditions should trigger
      companies =
        Enum.map(1..18, fn i ->
          %{
            name: "Company #{i}",
            ico: "1234567#{i}",
            role: "Owner",
            # 13/18 = 72% inactive
            status: if(i <= 5, do: "Aktivní", else: "Neaktivní")
          }
        end)

      person_report =
        build_person_report(%{
          companies: companies,
          risk_assessment: %{
            level: :high,
            overall_score: 0.8,
            compliance_status: false,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      # Both risk factors should be present due to proper variable chaining
      assert result =~ "High entity count (18)"
      assert result =~ "High inactive entity rate"
    end

    test "format_legal_risk_analysis correctly chains analysis_after_* variables" do
      # Specifically tests that analysis_after_insolvency, analysis_after_enforcement,
      # and analysis_after_court properly chain together

      legal_records = [
        %{
          type: :insolvency,
          case_number: "INS-1",
          date: ~D[2023-01-01],
          description: "Insolvency",
          status: "Active"
        },
        %{
          type: :enforcement,
          case_number: "ENF-1",
          date: ~D[2023-02-01],
          description: "Enforcement",
          status: "Active"
        },
        %{
          type: :court_case,
          case_number: "CC-1",
          date: ~D[2023-03-01],
          description: "Court case",
          status: "Pending"
        }
      ]

      person_report =
        build_person_report(%{
          legal_history: legal_records,
          risk_assessment: %{
            level: :critical,
            overall_score: 0.95,
            compliance_status: false,
            factors: [],
            recommendations: []
          }
        })

      result = PersonReportTemplate.generate_report(person_report)

      # All three legal risk types should be present due to proper variable chaining
      assert result =~ "[CRITICAL] Insolvency"
      assert result =~ "[MEDIUM] Enforcement"
      assert result =~ "[LOW] Court case"
    end
  end
end
