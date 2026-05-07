defmodule Prismatic.E2E.EpistemicOsintMvpTest do
  @moduledoc """
  End-to-end test for Epistemic OSINT MVP.

  Tests the complete email investigation pipeline from case creation
  through OSINT collection, IR analysis, report synthesis, and export.

  ## Test Scenario

  1. Create case for email investigation
  2. Start epistemic run
  3. Mock agent responses (3 OSINT + 2 IR agents)
  4. Verify IRResults created (5 total)
  5. Verify EpistemicReport synthesized
  6. Verify markdown export works

  ## Agents Involved

  - email-intelligence-specialist (OSINT)
  - osint-engines-specialist (OSINT)
  - czech-business-intelligence-specialist (OSINT)
  - risk-intelligence-commander (IR)
  - identity-intelligence-commander (IR)
  """

  use ExUnit.Case, async: true
  use Prismatic.DataCase

  import Ecto.Query

  alias Prismatic.Investigations
  alias Prismatic.Investigations.{Case, EpistemicReport, EpistemicRun, IRResult}
  alias Prismatic.Repo

  @moduletag :e2e

  describe "Epistemic OSINT MVP E2E - Email Investigation" do
    test "complete email investigation pipeline from case to markdown export" do
      # Step 1: Create case for email investigation
      test_email = "jan.hladik@example.com"

      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: test_email,
          identifier_type: :email,
          priority: :high,
          title: "E2E Test - Email Investigation",
          description: "End-to-end test case for MVP"
        })

      assert case_record.identifier == test_email
      assert case_record.identifier_type == :email
      assert case_record.status == :initialized

      # Step 2: Start epistemic run
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      assert run.status == :pending
      assert run.case_id == case_record.id
      assert run.progress.completion_pct == 0

      # Step 2.5: Update run to initializing
      {:ok, run} =
        run
        |> EpistemicRun.start()
        |> Repo.update()

      assert run.status == :initializing
      assert run.started_at != nil

      # Step 3: Simulate OSINT collection phase
      {:ok, run} =
        Investigations.update_run_progress(run, :osint_collection, 10, %{
          agents_active: ["email-intelligence-specialist"]
        })

      assert run.status == :collecting
      assert run.progress.current_phase == :osint_collection
      assert run.progress.completion_pct == 10

      # Step 4: Create mock OSINT results from 3 agents

      # 4.1: email-intelligence-specialist result
      {:ok, osint_result_1} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "email-intelligence-specialist",
          artifact_type: :osint_data,
          confidence: 0.87,
          data: %{
            email: test_email,
            sources: ["haveibeenpwned", "hunter.io", "emailrep.io"],
            breaches: [
              %{name: "LinkedIn 2021", severity: "high", date: "2021-06-01"},
              %{name: "Adobe 2013", severity: "medium", date: "2013-10-01"}
            ],
            reputation_score: 0.65,
            verified: true
          },
          source: "haveibeenpwned"
        })

      assert osint_result_1.agent_id == "email-intelligence-specialist"
      assert osint_result_1.artifact_type == :osint_data
      assert osint_result_1.confidence == 0.87

      # 4.2: osint-engines-specialist result
      {:ok, osint_result_2} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "osint-engines-specialist",
          artifact_type: :osint_data,
          confidence: 0.78,
          data: %{
            search_results: [
              %{
                engine: "google",
                title: "Jan Hladik - LinkedIn Profile",
                url: "https://linkedin.com/in/jan-hladik"
              },
              %{
                engine: "bing",
                title: "Jan Hladik Publications",
                url: "https://scholar.google.com/..."
              }
            ],
            social_profiles: [
              %{platform: "linkedin", url: "https://linkedin.com/in/jan-hladik"},
              %{platform: "github", url: "https://github.com/jan-hladik"}
            ]
          },
          source: "multi-engine-search"
        })

      assert osint_result_2.agent_id == "osint-engines-specialist"
      assert osint_result_2.confidence == 0.78

      # 4.3: czech-business-intelligence-specialist result
      {:ok, osint_result_3} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "czech-business-intelligence-specialist",
          artifact_type: :osint_data,
          confidence: 0.92,
          data: %{
            domain: "example.com",
            czech_registry_matches: [
              %{
                ico: "12345678",
                name: "Example s.r.o.",
                status: "active",
                registered: "2015-03-15"
              }
            ],
            whois: %{
              registrar: "GoDaddy",
              creation_date: "2015-03-10",
              country: "CZ"
            }
          },
          source: "ares-api"
        })

      assert osint_result_3.agent_id == "czech-business-intelligence-specialist"
      assert osint_result_3.confidence == 0.92

      # Step 5: Transition to IR analysis phase
      {:ok, run} =
        Investigations.update_run_progress(run, :ir_analysis, 50, %{
          agents_active: ["risk-intelligence-commander"],
          artifacts_collected: 3
        })

      assert run.status == :analyzing
      assert run.progress.completion_pct == 50

      # Step 6: Create mock IR analysis results from 2 agents

      # 6.1: risk-intelligence-commander result
      {:ok, ir_result_1} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "risk-intelligence-commander",
          artifact_type: :analysis,
          confidence: 0.85,
          data: %{
            risk_level: :medium,
            risk_score: 0.63,
            risk_factors: [
              "Email found in 2 data breaches",
              "Domain registered in Czech Republic",
              "Medium reputation score"
            ],
            mitigation: [
              "Enable multi-factor authentication",
              "Monitor for phishing attempts",
              "Consider password reset"
            ]
          }
        })

      assert ir_result_1.agent_id == "risk-intelligence-commander"
      assert ir_result_1.artifact_type == :analysis

      # 6.2: identity-intelligence-commander result
      {:ok, ir_result_2} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "identity-intelligence-commander",
          artifact_type: :analysis,
          confidence: 0.90,
          data: %{
            identity_verified: true,
            verification_sources: ["linkedin", "github", "czech_registry"],
            identity_confidence: 0.88,
            identity_attributes: %{
              name: "Jan Hladik",
              location: "Czech Republic",
              professional_network: "IT/Software Development"
            },
            correlation_score: 0.85
          }
        })

      assert ir_result_2.agent_id == "identity-intelligence-commander"
      assert ir_result_2.artifact_type == :analysis

      # Step 7: Verify all 5 IRResults exist
      all_results = Investigations.list_ir_results(run.id)
      assert length(all_results) == 5

      osint_results = Investigations.list_ir_results(run.id, artifact_type: :osint_data)
      assert length(osint_results) == 3

      analysis_results = Investigations.list_ir_results(run.id, artifact_type: :analysis)
      assert length(analysis_results) == 2

      # Step 8: Transition to report synthesis
      {:ok, run} =
        Investigations.update_run_progress(run, :report_synthesis, 80, %{
          agents_active: [],
          artifacts_collected: 5
        })

      assert run.status == :synthesizing
      assert run.progress.completion_pct == 80

      # Step 9: Create synthesized EpistemicReport
      {:ok, report} =
        Investigations.create_report(%{
          case_id: case_record.id,
          run_id: run.id,
          summary: """
          Comprehensive OSINT investigation completed for #{test_email}.
          Found 2 email breaches (LinkedIn 2021, Adobe 2013) with medium risk level.
          Identity verified across 3 sources (LinkedIn, GitHub, Czech Registry).
          Domain registered in Czech Republic with active business registration.
          """,
          sections: [
            %{
              title: "Email Intelligence",
              content:
                "Email found in 2 data breaches. Reputation score: 65%. Verified via HaveIBeenPwned.",
              confidence: 0.87,
              sources: ["haveibeenpwned", "hunter.io", "emailrep.io"]
            },
            %{
              title: "Social & Web Presence",
              content:
                "Active LinkedIn and GitHub profiles found. Professional network in IT/Software Development.",
              confidence: 0.78,
              sources: ["google", "bing", "linkedin", "github"]
            },
            %{
              title: "Czech Business Intelligence",
              content:
                "Domain linked to Czech company Example s.r.o. (IČO: 12345678). Active registration since 2015.",
              confidence: 0.92,
              sources: ["ares", "whois"]
            },
            %{
              title: "Risk Assessment",
              content:
                "Medium risk level (score: 63%). Primary concerns: data breaches, public exposure. Mitigation recommended: MFA, monitoring.",
              confidence: 0.85,
              sources: ["risk-intelligence-commander"]
            },
            %{
              title: "Identity Verification",
              content:
                "Identity verified with 88% confidence. Correlation across multiple sources confirms authenticity.",
              confidence: 0.90,
              sources: ["identity-intelligence-commander"]
            }
          ],
          sources: [
            %{name: "HaveIBeenPwned", url: "https://haveibeenpwned.com"},
            %{name: "Hunter.io", url: "https://hunter.io"},
            %{name: "LinkedIn", url: "https://linkedin.com"},
            %{name: "GitHub", url: "https://github.com"},
            %{name: "ARES (Czech Business Registry)", url: "https://ares.gov.cz"}
          ],
          risk_assessment: %{
            overall_risk: "medium",
            score: 0.63,
            factors: [
              "Email found in 2 data breaches",
              "Domain registered in Czech Republic",
              "Medium reputation score"
            ],
            mitigation: [
              "Enable multi-factor authentication",
              "Monitor for phishing attempts",
              "Consider password reset"
            ]
          },
          evidence: [
            %{
              type: "breach",
              description: "LinkedIn 2021 breach (high severity)",
              confidence: 0.95,
              source: "haveibeenpwned"
            },
            %{
              type: "verification",
              description: "Identity verified via LinkedIn profile",
              confidence: 0.88,
              source: "linkedin"
            },
            %{
              type: "business_registration",
              description: "Active Czech company registration (Example s.r.o.)",
              confidence: 0.92,
              source: "ares"
            }
          ],
          export_formats: [:markdown, :json]
        })

      assert report.summary =~ test_email
      assert length(report.sections) == 5
      assert length(report.sources) == 5
      assert length(report.evidence) == 3
      assert report.risk_assessment.overall_risk == "medium"

      # Step 10: Complete the run
      {:ok, run} = Investigations.complete_run(run)

      assert run.status == :completed
      assert run.completed_at != nil
      assert run.duration_ms != nil
      assert run.duration_ms > 0

      # Step 11: Verify report association
      fetched_report = Investigations.get_report_for_run(run.id)
      assert fetched_report.id == report.id

      # Step 12: Verify markdown export works
      markdown = EpistemicReport.to_markdown(report)

      assert markdown =~ "# Epistemic OSINT Report"
      assert markdown =~ test_email
      assert markdown =~ "## Summary"
      assert markdown =~ "## Findings"
      assert markdown =~ "Email Intelligence"
      assert markdown =~ "## Sources"
      assert markdown =~ "HaveIBeenPwned"
      assert markdown =~ "## Risk Assessment"
      assert markdown =~ "medium"
      assert markdown =~ "## Evidence"
      assert markdown =~ "LinkedIn 2021 breach"

      # Step 13: Verify full data retrieval with associations
      {:ok, run_with_data} = Investigations.get_run_with_results(run.id)

      assert length(run_with_data.ir_results) == 5
      assert run_with_data.epistemic_report.id == report.id
      assert run_with_data.case.id == case_record.id

      # Step 14: Verify case associations
      {:ok, case_with_runs} = Investigations.get_case_with_runs(case_record.id)

      assert length(case_with_runs.epistemic_runs) == 1
      assert hd(case_with_runs.epistemic_runs).id == run.id

      # E2E SUCCESS: Complete pipeline executed successfully
    end

    test "e2e pipeline handles run failure gracefully" do
      # Create case
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "failure-test@example.com",
          identifier_type: :email
        })

      # Start run
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Update to collecting
      {:ok, run} =
        Investigations.update_run_progress(run, :osint_collection, 25, %{
          agents_active: ["osint-1"]
        })

      # Simulate failure
      {:ok, failed_run} =
        Investigations.fail_run(run, "Agent timeout after 300s - network unavailable")

      assert failed_run.status == :failed
      assert failed_run.error_message == "Agent timeout after 300s - network unavailable"
      assert failed_run.completed_at != nil
      assert failed_run.duration_ms != nil

      # Verify no report created for failed run
      assert Investigations.get_report_for_run(failed_run.id) == nil
    end

    test "e2e pipeline supports multiple runs for same case" do
      # Create case
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "multi-run@example.com",
          identifier_type: :email
        })

      # First run (complete)
      {:ok, run1} = Investigations.start_epistemic_run(case_record)
      {:ok, run1} = Investigations.complete_run(run1)

      # Second run (complete)
      {:ok, run2} = Investigations.start_epistemic_run(case_record)
      {:ok, run2} = Investigations.complete_run(run2)

      # Third run (failed)
      {:ok, run3} = Investigations.start_epistemic_run(case_record)
      {:ok, run3} = Investigations.fail_run(run3, "Test failure")

      # Verify all runs associated with case
      runs = Investigations.list_runs_for_case(case_record.id)
      assert length(runs) == 3

      completed_runs = Enum.filter(runs, &(&1.status == :completed))
      assert length(completed_runs) == 2

      failed_runs = Enum.filter(runs, &(&1.status == :failed))
      assert length(failed_runs) == 1
    end
  end

  describe "Epistemic OSINT MVP E2E - IČO Investigation" do
    test "complete IČO investigation pipeline" do
      # Create case for IČO investigation
      test_ico = "12345678"

      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: test_ico,
          identifier_type: :ico,
          priority: :normal,
          title: "E2E Test - IČO Investigation"
        })

      assert case_record.identifier == test_ico
      assert case_record.identifier_type == :ico

      # Start run
      {:ok, run} = Investigations.start_epistemic_run(case_record)

      # Collect OSINT data
      {:ok, osint_result} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "czech-business-intelligence-specialist",
          artifact_type: :osint_data,
          confidence: 0.95,
          data: %{
            ico: test_ico,
            company_name: "Example s.r.o.",
            legal_form: "s.r.o.",
            status: "active",
            registered: "2015-03-15",
            address: "Prague 1, Czech Republic",
            court_cases: [],
            insolvency_records: []
          }
        })

      # Analyze risk
      {:ok, risk_result} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "risk-intelligence-commander",
          artifact_type: :analysis,
          confidence: 0.90,
          data: %{
            risk_level: :low,
            risk_score: 0.15,
            risk_factors: ["Clean business record", "Active registration"],
            mitigation: []
          }
        })

      # Create report
      {:ok, report} =
        Investigations.create_report(%{
          case_id: case_record.id,
          run_id: run.id,
          summary: "Czech business investigation complete. Active company with clean record.",
          sections: [
            %{
              title: "Company Information",
              content: "Example s.r.o. (IČO: #{test_ico}) - Active since 2015",
              confidence: 0.95,
              sources: ["ares"]
            },
            %{
              title: "Risk Assessment",
              content: "Low risk (15%) - Clean business record",
              confidence: 0.90,
              sources: ["risk-analysis"]
            }
          ],
          risk_assessment: %{overall_risk: "low", score: 0.15}
        })

      # Complete run
      {:ok, run} = Investigations.complete_run(run)

      assert run.status == :completed
      assert report.summary =~ test_ico

      # Verify markdown export
      markdown = EpistemicReport.to_markdown(report)
      assert markdown =~ test_ico
      assert markdown =~ "Example s.r.o."
    end
  end
end
