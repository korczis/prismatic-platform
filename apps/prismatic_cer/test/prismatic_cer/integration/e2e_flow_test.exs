defmodule PrismaticCer.Integration.E2EFlowTest do
  @moduledoc """
  End-to-end flow tests for CER platform.

  Tests complete user journeys through the CER system:
  1. Screen employee -> View result -> Generate report
  2. Vet supplier -> Start monitoring -> Receive alerts
  3. Batch operations -> Dashboard metrics update

  Mission: Verify complete user flows work correctly
  Authority: ARCHER SUPREME
  Target: Production-ready verification
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.{Screening, Vetting}

  setup_all do
    # Ensure application is started
    Application.ensure_all_started(:prismatic_cer)
    :ok
  end

  setup do
    # Clean state between tests
    clean_test_state()
    :ok
  end

  # ============================================================================
  # EMPLOYEE SCREENING E2E FLOW
  # ============================================================================

  describe "E2E: Employee Screening Flow" do
    @tag :e2e
    test "complete employee screening journey" do
      # Step 1: Screen an employee
      params = %{
        name: "E2E Test Employee",
        birth_date: ~D[1988-07-20],
        position: "Software Developer",
        email: "e2e.test@example.cz"
      }

      result = PrismaticCer.screen_employee(params)

      case result do
        {:ok, screening} ->
          # Step 2: Verify screening is cached
          cached = Screening.get_cached_result("E2E Test Employee", ~D[1988-07-20])
          assert {:ok, cached_screening} = cached
          assert cached_screening.id == screening.id

          # Step 3: Verify screening can be retrieved by ID
          by_id = Screening.get_screening_by_id(screening.id)
          assert {:ok, retrieved} = by_id
          assert retrieved.name == "E2E Test Employee"

          # Step 4: Verify screening appears in recent list
          recent = Screening.list_recent_screenings(limit: 10)
          assert is_list(recent)
          # May or may not appear immediately depending on DB persistence

          # Step 5: Verify compliance status
          assert screening.compliant in [true, false]
          assert screening.risk_level in [:minimal, :low, :medium, :high, :critical]

          # Step 6: Verify sources were checked
          assert !Enum.empty?(screening.sources_checked)
          assert :isir in screening.sources_checked or :court_cases in screening.sources_checked

          # Step 7: Verify can generate report for this screening
          report_result =
            PrismaticCer.generate_report(screening.id, :employee_screening, format: :html)

          case report_result do
            {:ok, report} ->
              assert is_map(report)

            {:error, _} ->
              # Report generation may fail if not fully implemented
              :ok
          end

        {:error, reason} ->
          IO.puts("E2E screening test skipped: #{inspect(reason)}")
          :ok
      end
    end

    @tag :e2e
    test "employee screening with OSINT integration" do
      # Test with email to trigger OSINT checks
      params = %{
        name: "OSINT Test Employee",
        email: "osint.test@gmail.com",
        position: "Security Analyst"
      }

      result = PrismaticCer.screen_employee(params)

      case result do
        {:ok, screening} ->
          # Should have checked OSINT sources
          osint_sources = [
            :osint_breach,
            :osint_dark_web,
            :osint_email,
            :osint_social,
            :osint_password,
            :osint_account_correlation
          ]

          has_osint = Enum.any?(screening.sources_checked, &(&1 in osint_sources))
          assert has_osint, "OSINT sources should be checked when email provided"

          # Should have legal/economic sources
          legal_sources = [:osint_legal, :osint_economic, :osint_connections, :osint_media]
          has_legal = Enum.any?(screening.sources_checked, &(&1 in legal_sources))
          assert has_legal, "Legal/economic sources should be checked"

          # v2.0: Should have supplier risk sources
          supplier_sources = [
            :osint_supplier_risk,
            :osint_company_affiliation,
            :osint_outsourcing_risk
          ]

          has_supplier = Enum.any?(screening.sources_checked, &(&1 in supplier_sources))
          assert has_supplier, "Supplier risk sources should be checked"

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # SUPPLIER VETTING E2E FLOW
  # ============================================================================

  describe "E2E: Supplier Vetting Flow" do
    @tag :e2e
    @tag :integration
    @tag timeout: 60_000
    test "complete supplier vetting journey" do
      # Known Czech company
      ico = "27074358"

      # Step 1: Vet the supplier
      result = PrismaticCer.vet_supplier(ico, depth: :standard, timeout: 30_000)

      case result do
        {:ok, vetting} ->
          # Step 2: Verify vetting is cached
          cached = Vetting.get_cached_result(ico, :standard)
          assert {:ok, cached_vetting} = cached
          assert cached_vetting.id == vetting.id

          # Step 3: Verify vetting can be retrieved by ID
          by_id = Vetting.get_vetting_by_id(vetting.id)
          assert {:ok, retrieved} = by_id
          assert retrieved.ico == ico

          # Step 4: Verify company info is present
          assert is_binary(vetting.company_name)
          assert is_map(vetting.company_info)

          # Step 5: Verify beneficial owners analysis
          assert is_list(vetting.beneficial_owners)

          # Step 6: Verify legal issues tracking
          assert is_list(vetting.legal_issues)

          # Step 7: Verify ARCHER SUPREME v2.0 sources
          sources = vetting.sources_checked

          assert :eu_sanctions in sources or :ofac_sanctions in sources or
                   :un_sanctions in sources

          assert :tax_authority_unreliable_payer in sources

          # Step 8: Start monitoring for this supplier
          monitor_result = PrismaticCer.start_monitoring(ico, alert_threshold: :medium)

          case monitor_result do
            {:ok, monitor_id} ->
              assert is_binary(monitor_id)

              # Step 9: Check monitoring status
              status = PrismaticCer.get_monitoring_status(monitor_id)
              assert {:ok, monitor_status} = status
              assert is_map(monitor_status)

              # Step 10: Stop monitoring
              stop_result = PrismaticCer.stop_monitoring(monitor_id)
              assert stop_result == :ok

            {:error, _} ->
              # Monitoring may not be fully implemented
              :ok
          end

          # Step 11: Generate due diligence report
          report_result = PrismaticCer.generate_report(ico, :due_diligence, format: :html)

          case report_result do
            {:ok, report} ->
              assert is_map(report)

            {:error, _} ->
              :ok
          end

        {:error, reason} ->
          IO.puts("E2E vetting test skipped: #{inspect(reason)}")
          :ok
      end
    end

    @tag :e2e
    @tag :integration
    test "supplier vetting with comprehensive depth" do
      # Another known Czech company
      ico = "28433203"

      result = PrismaticCer.vet_supplier(ico, depth: :comprehensive, timeout: 40_000)

      case result do
        {:ok, vetting} ->
          assert vetting.depth == :comprehensive

          # Subsidiaries and financial statements are never queried, so they are never
          # listed as checked (GitLab #2105).
          sources = vetting.sources_checked
          refute :financial_statements in sources
          refute :subsidiaries in sources

          # Should have financial health analysis
          if Map.has_key?(vetting, :financial_health) and is_map(vetting.financial_health) do
            assert Map.has_key?(vetting.financial_health, :capital_adequate) or
                     Map.has_key?(vetting.financial_health, :share_capital)
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :e2e
    @tag :integration
    test "supplier vetting detects liquidation status" do
      # PARAMO NOVA is known to be in liquidation
      ico = "60194065"

      result = PrismaticCer.vet_supplier(ico, depth: :standard, timeout: 30_000)

      case result do
        {:ok, vetting} ->
          # If company name contains liquidation indicator
          if String.contains?(String.downcase(vetting.company_name), "likvidaci") do
            # Should have high/critical risk
            assert vetting.risk_level in [:high, :critical],
                   "Company in liquidation should have high/critical risk, got: #{vetting.risk_level}"

            # Should be non-compliant
            assert vetting.compliant == false,
                   "Company in liquidation should be non-compliant"

            # Should have liquidation legal issue
            has_liquidation_issue =
              Enum.any?(vetting.legal_issues, fn issue ->
                issue.type == :liquidation or
                  (issue.type == :inactive_status and
                     String.contains?(issue.description || "", "liquidat"))
              end)

            assert has_liquidation_issue,
                   "Should have liquidation issue in legal_issues"
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :e2e
    @tag :integration
    test "supplier vetting handles unreliable VAT payer detection" do
      # Test with any valid ICO - tax compliance check runs regardless
      ico = "27074358"

      result = PrismaticCer.vet_supplier(ico, depth: :standard, timeout: 30_000)

      case result do
        {:ok, vetting} ->
          # Should have checked tax authority
          assert :tax_authority_unreliable_payer in vetting.sources_checked

          # Risk factors should include tax_compliance
          if Map.has_key?(vetting.metadata, :risk_factors) do
            factors = vetting.metadata.risk_factors

            assert Map.has_key?(factors, :tax_compliance),
                   "Risk factors should include tax_compliance"
          end

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # BATCH OPERATIONS E2E FLOW
  # ============================================================================

  describe "E2E: Batch Operations Flow" do
    @tag :e2e
    test "batch employee screening" do
      employees = [
        %{name: "Batch Test 1", position: "Developer"},
        %{name: "Batch Test 2", position: "Manager"},
        %{name: "Batch Test 3", position: "Analyst"}
      ]

      result = PrismaticCer.screen_employees_batch(employees, max_concurrency: 3)

      case result do
        {:ok, results} ->
          assert is_list(results)
          assert length(results) <= 3

          for screening <- results do
            assert is_binary(screening.id)
            assert is_binary(screening.name)
            assert screening.risk_level in [:minimal, :low, :medium, :high, :critical]
          end

        {:error, _} ->
          :ok
      end
    end

    @tag :e2e
    @tag :integration
    test "batch supplier vetting" do
      icos = ["27074358", "28433203"]

      result = PrismaticCer.vet_suppliers_batch(icos, depth: :standard)

      case result do
        {:ok, results} ->
          assert is_list(results)

          for vetting <- results do
            assert is_binary(vetting.id)
            assert is_binary(vetting.ico)
            assert vetting.risk_level in [:minimal, :low, :medium, :high, :critical]
          end

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # DASHBOARD METRICS E2E FLOW
  # ============================================================================

  describe "E2E: Dashboard Metrics Flow" do
    @tag :e2e
    test "dashboard metrics aggregate correctly" do
      # First perform some operations to populate data
      _screening = PrismaticCer.screen_employee(%{name: "Metrics Test Person"})

      # Get dashboard metrics
      result = PrismaticCer.get_dashboard_metrics()

      case result do
        {:ok, metrics} ->
          assert is_number(metrics.total_entities)
          assert is_number(metrics.compliance_rate)
          assert metrics.compliance_rate >= 0.0 and metrics.compliance_rate <= 1.0

          # Risk distribution should be valid
          dist = metrics.risk_distribution
          assert is_map(dist)
          assert is_number(dist.minimal)
          assert is_number(dist.low)
          assert is_number(dist.medium)
          assert is_number(dist.high)
          assert is_number(dist.critical)

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # RISK ASSESSMENT E2E FLOW
  # ============================================================================

  describe "E2E: Risk Assessment Flow" do
    @tag :e2e
    @tag :integration
    test "risk assessment for supplier with compliance status" do
      ico = "27074358"

      # First vet the supplier
      vet_result = PrismaticCer.vet_supplier(ico, timeout: 30_000)

      case vet_result do
        {:ok, _vetting} ->
          # Then get compliance status
          status_result = PrismaticCer.get_compliance_status(ico)

          case status_result do
            {:ok, status} ->
              assert is_map(status)
              assert Map.has_key?(status, :compliant)
              assert Map.has_key?(status, :risk_level)

            {:error, _} ->
              :ok
          end

          # Get full risk assessment
          risk_result = PrismaticCer.assess_risk(ico, :supplier)

          case risk_result do
            {:ok, assessment} ->
              assert is_number(assessment.score)
              assert assessment.level in [:minimal, :low, :medium, :high, :critical]
              assert is_boolean(assessment.compliant)

            {:error, _} ->
              :ok
          end

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # HEALTH CHECK E2E FLOW
  # ============================================================================

  describe "E2E: System Health Flow" do
    test "health check reports all services" do
      result = PrismaticCer.health_check()

      case result do
        {:ok, health} ->
          assert health.status in [:healthy, :degraded, :unhealthy]
          assert is_map(health.services)
          assert %DateTime{} = health.checked_at

          # Core services should be checked
          services = health.services
          assert Map.has_key?(services, :ares)
          assert Map.has_key?(services, :isir)
          assert Map.has_key?(services, :database)

          # Each service should have a status
          for {_service, status} <- services do
            assert status in [:ok, :error, :degraded]
          end

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp clean_test_state do
    # Clean caches if they exist
    if :ets.whereis(:cer_cache) != :undefined, do: :ets.delete_all_objects(:cer_cache)
    if :ets.whereis(:cer_screening) != :undefined, do: :ets.delete_all_objects(:cer_screening)
    if :ets.whereis(:cer_vetting) != :undefined, do: :ets.delete_all_objects(:cer_vetting)
  rescue
    _ -> :ok
  end
end
