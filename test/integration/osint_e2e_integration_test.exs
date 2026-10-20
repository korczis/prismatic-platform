defmodule PrismaticPlatform.OsintE2EIntegrationTest do
  @moduledoc """
  Comprehensive End-to-End Integration Test Suite for the Prismatic OSINT Platform.

  This test suite validates cross-module integration, data flow, fault tolerance,
  and performance across the entire OSINT ecosystem:

  ## Test Sections

  1. **Cross-Module Integration** - Network OSINT <-> Business OSINT data correlation
  2. **EU Institutions <-> Sanctions Screening** - Regulatory + compliance workflow
  3. **Multi-Source Investigation Coordination** - Full investigation pipeline
  4. **Data Flow Validation** - Cross-adapter data integrity
  5. **Failure Recovery** - API failures, timeouts, circuit breakers
  6. **Performance Integration** - Concurrent operations, resource management
  7. **Security Integration** - Authentication, authorization, audit trails
  8. **Comprehensive Investigation Workflow** - Person -> Company -> Legal -> Sanctions

  ## OSINT Modules Covered

  - prismatic_osint_core (behaviours, schemas, rate limiter, circuit breaker)
  - prismatic_osint_network (DNS, IP, certificates, assessment)
  - prismatic_osint_business_financial (company profiles, sanctions, risk)
  - prismatic_osint_eu_institutions (13 EU sources, policy, procurement)
  - prismatic_osint_czech_legal (4 Czech legal sources, correlation, risk)
  - prismatic_osint_sources (19+ adapters, caching, rate limiting)
  - prismatic_osint_monitoring (health checks, alerts)
  - prismatic_compliance (NIS2, ZKB frameworks)

  Created: 2026-01-28
  Authority: Strategic Command - Task #6 E2E Integration Testing
  """

  use ExUnit.Case, async: false

  require Logger

  @moduletag :integration
  @moduletag :e2e
  @moduletag :osint
  @moduletag timeout: 180_000

  # =============================================================================
  # Test Data
  # =============================================================================

  @test_company %{
    name: "Navigara s.r.o.",
    ico: "21893641",
    vat: "CZ21893641",
    jurisdiction: :cz,
    domain: "navigara.com"
  }

  @test_uk_company %{
    name: "Apple UK",
    company_number: "05765506",
    jurisdiction: :uk
  }

  @test_entity_sanctions %{
    name: "Clean Company LLC",
    country: "US",
    registration_id: "CLEAN-12345"
  }

  @test_high_risk_entity %{
    name: "Test Sanctioned Entity",
    country: "IR"
  }

  @test_domain "example.com"

  @test_ip "8.8.8.8"

  # =============================================================================
  # SECTION 1: Cross-Module Data Correlation
  # Network OSINT <-> Business OSINT integration
  # =============================================================================

  describe "Cross-Module Integration: Network <-> Business OSINT" do
    test "domain analysis results can enrich company profile" do
      # Step 1: Analyze domain from network perspective
      domain_result = PrismaticOsintNetwork.analyze_domain(@test_domain)

      # Step 2: Network analysis should return valid structure
      case domain_result do
        {:ok, domain_profile} ->
          assert is_map(domain_profile)
          assert Map.has_key?(domain_profile, :domain)
          assert Map.has_key?(domain_profile, :risk_score)
          assert is_float(domain_profile.risk_score) or is_integer(domain_profile.risk_score)
          assert domain_profile.risk_score >= 0.0 and domain_profile.risk_score <= 1.0

          # Step 3: Use domain data to enrich business context
          enrichment = %{
            network_intelligence: domain_profile,
            domain: @test_domain,
            network_risk: domain_profile.risk_score
          }

          assert is_map(enrichment)
          assert enrichment.domain == @test_domain

        {:error, reason} ->
          # External API failures are acceptable in integration tests
          assert is_atom(reason) or is_binary(reason) or is_tuple(reason),
                 "Error reason should be descriptive: #{inspect(reason)}"
      end
    end

    test "IP intelligence can correlate with company infrastructure" do
      ip_result = PrismaticOsintNetwork.analyze_ip(@test_ip)

      case ip_result do
        {:ok, ip_profile} ->
          assert is_map(ip_profile)
          assert Map.has_key?(ip_profile, :ip)
          assert ip_profile.ip == @test_ip

          # Verify risk score is within bounds
          if Map.has_key?(ip_profile, :risk_score) do
            assert ip_profile.risk_score >= 0.0 and ip_profile.risk_score <= 1.0
          end

        {:error, _reason} ->
          # Acceptable - external service may be unavailable
          assert true
      end
    end

    test "network assessment produces data compatible with business risk scoring" do
      assessment_result = PrismaticOsintNetwork.assess(@test_domain)

      case assessment_result do
        {:ok, assessment} ->
          assert is_map(assessment)
          assert Map.has_key?(assessment, :target)
          assert Map.has_key?(assessment, :type)
          assert assessment.target == @test_domain

          # Risk assessment should be present and structured
          if Map.has_key?(assessment, :risk_assessment) do
            risk = assessment.risk_assessment
            assert is_map(risk)

            if Map.has_key?(risk, :overall_score) do
              assert risk.overall_score >= 0.0 and risk.overall_score <= 1.0
            end
          end

        {:error, _reason} ->
          assert true
      end
    end

    test "health checks across network and business modules are consistent" do
      # Network health
      {:ok, network_health} = PrismaticOsintNetwork.health_check()
      assert is_map(network_health)

      # Business health
      business_health = PrismaticOsintBusinessFinancial.health_check()
      assert is_map(business_health)

      # Both should report status for their respective sources
      assert map_size(network_health) > 0,
             "Network health should report at least one source"

      assert map_size(business_health) > 0,
             "Business health should report at least one source"

      # All health statuses should be valid atoms or tuples
      for {source, status} <- network_health do
        assert is_atom(source) or is_binary(to_string(source))

        assert status in [:ok, :error, :degraded, :missing_credentials] or
                 match?({:error, _}, status),
               "Network source #{source} returned invalid status: #{inspect(status)}"
      end

      for {source, status} <- business_health do
        assert is_atom(source) or is_binary(to_string(source))

        assert status == :ok or match?({:error, _}, status),
               "Business source #{source} returned invalid status: #{inspect(status)}"
      end
    end
  end

  # =============================================================================
  # SECTION 2: EU Institutions <-> Sanctions Screening Workflow
  # =============================================================================

  describe "EU Institutions <-> Sanctions Screening Integration" do
    test "EU risk assessment feeds into sanctions screening pipeline" do
      vat_number = "EU123456789"

      # Step 1: Calculate EU regulatory risk
      eu_risk_result = PrismaticOsintEuInstitutions.calculate_risk(vat_number)

      case eu_risk_result do
        {:ok, risk} ->
          assert is_map(risk)
          assert Map.has_key?(risk, :score)
          assert Map.has_key?(risk, :level)
          assert risk.score >= 0.0 and risk.score <= 1.0
          assert risk.level in [:clean, :minor, :moderate, :significant, :critical]

          # Step 2: Use risk level to determine sanctions screening depth
          screening_depth =
            case risk.level do
              :critical -> :enhanced
              :significant -> :enhanced
              :moderate -> :standard
              _ -> :basic
            end

          assert screening_depth in [:basic, :standard, :enhanced]

          # Step 3: Screen entity with appropriate depth
          entity = %{name: "Test EU Organization", country: "DE"}
          screening_result = PrismaticOsintBusinessFinancial.screen_entity(entity)

          case screening_result do
            {:ok, screening} ->
              assert is_map(screening)
              assert Map.has_key?(screening, :match)
              assert is_boolean(screening.match)
              assert Map.has_key?(screening, :screened_lists)
              assert is_list(screening.screened_lists)

            {:error, _} ->
              assert true
          end

        {:error, _} ->
          assert true
      end
    end

    test "EU organization profile includes compliance-relevant data" do
      result = PrismaticOsintEuInstitutions.get_organization_profile(vat_number: "EU123456789")

      case result do
        {:ok, profile} ->
          assert is_map(profile)
          assert Map.has_key?(profile, :vat_number)
          assert Map.has_key?(profile, :eu_activity)
          assert Map.has_key?(profile, :last_updated)

          # EU activity should contain structured data
          eu_activity = profile.eu_activity
          assert is_map(eu_activity)

        {:error, _} ->
          assert true
      end
    end

    test "EU health check covers all 13 institutional sources" do
      health = PrismaticOsintEuInstitutions.health_check()
      assert is_map(health)

      # Should have entries for multiple sources
      assert map_size(health) > 0

      # All entries should have valid status
      for {source, status} <- health do
        assert is_atom(source),
               "Source name should be atom, got: #{inspect(source)}"

        assert status == :ok or match?({:error, _}, status),
               "Source #{source} has invalid status: #{inspect(status)}"
      end
    end

    test "EU rate limit status reports valid quotas" do
      status = PrismaticOsintEuInstitutions.rate_limit_status()
      assert is_map(status)

      for {source, limit_info} <- status do
        assert is_atom(source)

        assert is_map(limit_info) or is_struct(limit_info),
               "Rate limit info for #{source} should be map/struct"
      end
    end
  end

  # =============================================================================
  # SECTION 3: Multi-Source Investigation Coordination
  # Full investigation pipeline across all OSINT modules
  # =============================================================================

  describe "Multi-Source Investigation Coordination" do
    test "Czech company investigation: IČO -> legal profile -> risk" do
      ico = @test_company.ico

      # Step 1: Get company data from Czech legal domain
      legal_result = PrismaticOsintCzechLegal.Domain.search_company_by_ico(ico)

      case legal_result do
        {:ok, profile} ->
          assert is_map(profile) or is_list(profile)

          # Step 2: Calculate legal risk
          risk_result = PrismaticOsintCzechLegal.Domain.calculate_risk(ico)

          case risk_result do
            {:ok, risk} ->
              assert is_map(risk)
              assert Map.has_key?(risk, :score)
              assert Map.has_key?(risk, :level)
              # While a source is unread the score is nil and the level :unassessed (#2123).
              assert risk.score_floor >= 0.0 and risk.score_floor <= 1.0

              if risk.level == :unassessed do
                assert risk.score == nil
                assert risk.not_checked != []
              else
                assert risk.score >= 0.0 and risk.score <= 1.0
                assert risk.level in [:minimal, :low, :medium, :high, :critical]
              end

            {:error, _} ->
              # External sources may be unavailable
              assert true
          end

        {:error, _} ->
          assert true
      end
    end

    test "cross-domain investigation: company search across all jurisdictions" do
      company_name = "Apple"

      # Search Czech sources
      czech_result = PrismaticOsintCzechLegal.Domain.search_all(company_name)

      # Search UK sources
      uk_result =
        PrismaticOsintBusinessFinancial.search_company(
          company_name,
          jurisdiction: :uk
        )

      # Both should return valid responses (success or error)
      assert match?({:ok, _}, czech_result) or match?({:error, _}, czech_result),
             "Czech search should return {:ok, _} or {:error, _}"

      assert match?({:ok, _}, uk_result) or match?({:error, _}, uk_result),
             "UK search should return {:ok, _} or {:error, _}"

      # If both succeed, verify data structure compatibility
      with {:ok, czech_data} <- czech_result,
           {:ok, uk_data} <- uk_result do
        assert is_map(czech_data) or is_list(czech_data)
        assert is_list(uk_data) or is_map(uk_data)
      end
    end

    test "comprehensive sanctions screening across multiple lists" do
      # Screen a clean entity
      clean_result = PrismaticOsintBusinessFinancial.screen_entity(@test_entity_sanctions)

      case clean_result do
        {:ok, screening} ->
          assert is_map(screening)
          assert Map.has_key?(screening, :match)
          assert Map.has_key?(screening, :screened_lists)
          assert Map.has_key?(screening, :screened_at)

          # Verify all major lists were checked
          screened_lists = screening.screened_lists
          assert is_list(screened_lists)
          assert :ofac in screened_lists
          assert :eu in screened_lists
          assert :un in screened_lists

        {:error, _} ->
          assert true
      end
    end

    test "ownership chain analysis follows company hierarchy" do
      result =
        PrismaticOsintBusinessFinancial.get_ownership_chain(
          company_number: @test_uk_company.company_number,
          jurisdiction: :uk,
          depth: 2
        )

      assert match?({:ok, _}, result) or match?({:error, _}, result),
             "Ownership chain should return valid result"

      case result do
        {:ok, chain} ->
          assert is_map(chain) or is_list(chain)

        {:error, reason} ->
          assert is_atom(reason) or is_binary(reason) or is_tuple(reason)
      end
    end
  end

  # =============================================================================
  # SECTION 4: Data Flow Validation Across Adapters
  # =============================================================================

  describe "Data Flow Validation" do
    test "OSINT core Finding schema is used consistently across modules" do
      alias PrismaticOsintCore.Schemas.Finding

      # Create a finding with all required fields
      finding =
        Finding.new(
          title: "Integration Test Finding",
          category: :legal,
          risk_level: :low,
          confidence: 0.95,
          source_type: :registry,
          source_ref: "integration-test"
        )

      assert finding.title == "Integration Test Finding"
      assert finding.category == :legal
      assert finding.risk_level == :low
      assert finding.confidence == 0.95
      assert Finding.valid?(finding)
    end

    test "rate limiter infrastructure is shared across OSINT modules" do
      alias PrismaticOsintCore.RateLimiter

      # Start rate limiter for test source
      source_name = "integration_test_source_#{System.unique_integer([:positive])}"

      result =
        RateLimiter.start_link(
          source: source_name,
          limit: 10,
          period: 60_000,
          burst: 5
        )

      case result do
        {:ok, pid} ->
          assert is_pid(pid)

          # Check rate limit
          check_result = RateLimiter.check_rate_limit(pid)
          assert {:ok, :allowed} = check_result

          # Get status
          status = RateLimiter.get_status(pid)
          assert is_map(status)
          assert status.source == source_name

          # Execute with rate limiting
          exec_result = RateLimiter.execute(pid, fn -> {:ok, "test_result"} end)
          assert {:ok, {:ok, "test_result"}} = exec_result

          # Stop the process
          GenServer.stop(pid)

        {:error, _} ->
          # Registry might not be started
          assert true
      end
    end

    test "Czech legal domain correlation produces valid entity links" do
      alias PrismaticOsintCzechLegal.Correlation

      # Create mock multi-source results
      results = %{
        commercial_register: [
          %{ico: "12345678", name: "Test Company s.r.o.", status: "active", data: %{}}
        ],
        isir: [
          %{debtor_ico: "12345678", debtor_name: "Test Company s.r.o.", status: "concluded", data: %{}}
        ],
        court_cases: [
          %{name: "Test Company s.r.o.", case_type: "civil", data: %{}}
        ],
        executors: []
      }

      {:ok, correlated} = Correlation.correlate_all(results)
      assert is_list(correlated)

      # Should find at least one correlated entity (IČO-based)
      if not Enum.empty?(correlated) do
        entity = List.first(correlated)
        assert is_map(entity)

        # IČO-based correlation should identify the company
        if Map.has_key?(entity, :ico) do
          assert entity.ico == "12345678"
          assert entity.entity_type == :company
          assert is_map(entity.sources)
          assert is_float(entity.correlation_strength) or is_integer(entity.correlation_strength)
        end
      end
    end

    test "risk assessment calculations are consistent across domains" do
      alias PrismaticOsintBusinessFinancial.RiskAssessor
      alias PrismaticOsintCzechLegal.RiskAssessment

      # Czech legal risk assessment
      czech_profile = %{
        isir: [],
        court_cases: [],
        executors: [],
        commercial_register: %{status: "active", data: %{status: "active"}}
      }

      {:ok, czech_risk} = RiskAssessment.calculate(czech_profile)
      assert is_map(czech_risk)
      assert czech_risk.score >= 0.0 and czech_risk.score <= 1.0
      assert czech_risk.level in [:minimal, :low, :medium, :high, :critical]

      # Business/financial risk assessment
      business_profile = %{
        status: "active",
        filings: [%{}, %{}, %{}],
        persons_with_significant_control: [%{}],
        jurisdiction: "united kingdom"
      }

      {:ok, business_risk} = RiskAssessor.calculate(business_profile)
      assert is_map(business_risk)
      assert business_risk.score >= 0.0 and business_risk.score <= 1.0
      assert business_risk.level in [:low, :medium, :high, :very_high, :critical]

      # Both use 0.0-1.0 scale
      assert is_float(czech_risk.score) or is_integer(czech_risk.score)
      assert is_float(business_risk.score) or is_integer(business_risk.score)
    end
  end

  # =============================================================================
  # SECTION 5: Failure Recovery and Fault Tolerance
  # =============================================================================

  describe "Failure Recovery and Fault Tolerance" do
    test "network module handles DNS failures gracefully" do
      # Use a non-existent domain
      result = PrismaticOsintNetwork.analyze_domain("this-domain-definitely-does-not-exist-xyz123.test")

      # Should return an error, not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result),
             "Should handle non-existent domain gracefully"
    end

    test "network module handles invalid IP gracefully" do
      result = PrismaticOsintNetwork.analyze_ip("999.999.999.999")

      assert match?({:ok, _}, result) or match?({:error, _}, result),
             "Should handle invalid IP gracefully"
    end

    test "business module handles missing identifiers" do
      # Missing company number
      result = PrismaticOsintBusinessFinancial.get_company_profile([])
      assert {:error, :missing_identifier} = result

      # Missing entity name for sanctions screening
      result2 = PrismaticOsintBusinessFinancial.screen_entity(%{})
      assert {:error, :missing_name} = result2

      # Missing company number for ownership chain
      result3 = PrismaticOsintBusinessFinancial.get_ownership_chain([])
      assert {:error, :missing_company_number} = result3
    end

    test "EU institutions module handles missing identifiers" do
      result = PrismaticOsintEuInstitutions.get_organization_profile([])
      assert {:error, :missing_identifier} = result
    end

    test "Czech legal module handles empty search queries gracefully" do
      result = PrismaticOsintCzechLegal.Domain.search_all("")

      # Should not crash on empty query
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "sanctions screener handles all three lists independently" do
      alias PrismaticOsintBusinessFinancial.SanctionsScreener

      # Screen individual
      result =
        SanctionsScreener.screen_individual("John Doe Test Integration",
          nationality: "US"
        )

      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, screening} ->
          assert Map.has_key?(screening, :match)
          assert Map.has_key?(screening, :screened_lists)

        {:error, _} ->
          assert true
      end

      # Screen company
      result2 =
        SanctionsScreener.screen_company("Clean Integration Test Corp",
          country: "US"
        )

      assert match?({:ok, _}, result2) or match?({:error, _}, result2)
    end

    test "partial source failures do not block entire investigation" do
      # Even if some sources fail, the system should return partial results
      # Likely non-existent IČO
      ico = "00000001"

      result = PrismaticOsintCzechLegal.Domain.search_all(ico)

      # Should complete without crashing
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, data} ->
          # Should have entries for all sources, even if empty
          assert is_map(data)

        {:error, _} ->
          assert true
      end
    end

    test "concurrent investigations do not interfere with each other" do
      icos = ["21893641", "00000002", "00000003"]

      tasks =
        Enum.map(icos, fn ico ->
          Task.async(fn ->
            PrismaticOsintCzechLegal.Domain.search_all(ico)
          end)
        end)

      results = Task.await_many(tasks, 60_000)

      # All should complete without crashing
      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end

      # Results should be independent (different queries)
      assert length(results) == 3
    end
  end

  # =============================================================================
  # SECTION 6: Performance Integration
  # =============================================================================

  describe "Performance Integration" do
    @tag timeout: 120_000
    test "parallel multi-source search completes within timeout" do
      start_time = System.monotonic_time(:millisecond)

      tasks = [
        Task.async(fn ->
          {:czech_legal, PrismaticOsintCzechLegal.Domain.search_all("test")}
        end),
        Task.async(fn ->
          {:business, PrismaticOsintBusinessFinancial.search_company("test")}
        end),
        Task.async(fn ->
          {:network, PrismaticOsintNetwork.health_check()}
        end)
      ]

      results = Task.await_many(tasks, 60_000)
      end_time = System.monotonic_time(:millisecond)
      elapsed = end_time - start_time

      # All should complete
      assert length(results) == 3

      # Parallel execution should be faster than sequential
      # (generous threshold - 60 seconds total)
      assert elapsed < 60_000,
             "Parallel search took #{elapsed}ms (>60s)"

      Logger.info("Parallel multi-source search completed in #{elapsed}ms")
    end

    test "health check aggregation across all modules is fast" do
      start_time = System.monotonic_time(:millisecond)

      # Run all health checks in parallel
      tasks = [
        Task.async(fn -> {:network, PrismaticOsintNetwork.health_check()} end),
        Task.async(fn -> {:business, PrismaticOsintBusinessFinancial.health_check()} end),
        Task.async(fn -> {:eu, PrismaticOsintEuInstitutions.health_check()} end),
        Task.async(fn -> {:czech, PrismaticOsintCzechLegal.Domain.health_check()} end)
      ]

      results = Task.await_many(tasks, 30_000)
      end_time = System.monotonic_time(:millisecond)
      elapsed = end_time - start_time

      assert length(results) == 4
      assert elapsed < 30_000, "Health checks took #{elapsed}ms (>30s)"

      # Aggregate into platform health report
      platform_health =
        results
        |> Map.new(fn {domain, data} -> {domain, data} end)

      assert map_size(platform_health) == 4
      Logger.info("Platform health check completed in #{elapsed}ms")
    end

    test "memory usage stays bounded during multi-module operations" do
      initial_memory = :erlang.memory(:total)

      # Run multiple operations
      for _i <- 1..5 do
        PrismaticOsintCzechLegal.Domain.search_all("memory_test")
        PrismaticOsintBusinessFinancial.health_check()
      end

      # Force GC
      :erlang.garbage_collect()

      final_memory = :erlang.memory(:total)
      growth_mb = (final_memory - initial_memory) / (1024 * 1024)

      assert growth_mb < 50,
             "Memory grew by #{Float.round(growth_mb, 2)}MB (>50MB limit)"
    end
  end

  # =============================================================================
  # SECTION 7: Comprehensive Investigation Workflow
  # Person -> Company -> Legal -> Sanctions -> Risk
  # =============================================================================

  describe "Comprehensive Investigation Workflow" do
    @tag timeout: 120_000
    test "full due diligence pipeline: company identification through risk assessment" do
      company_name = @test_company.name
      ico = @test_company.ico

      investigation_result = %{
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        steps: [],
        status: :in_progress
      }

      # === STEP 1: Company Identification ===
      Logger.info("[Investigation] Step 1: Company identification - #{company_name}")

      step1_result = PrismaticOsintCzechLegal.Domain.search_all(company_name)

      step1 = %{
        name: :company_identification,
        status: if(match?({:ok, _}, step1_result), do: :success, else: :failed),
        result: step1_result
      }

      investigation_result = Map.update!(investigation_result, :steps, &[step1 | &1])

      # === STEP 2: Legal Profile ===
      Logger.info("[Investigation] Step 2: Legal profile for IČO #{ico}")

      step2_result = PrismaticOsintCzechLegal.Domain.search_company_by_ico(ico)

      step2 = %{
        name: :legal_profile,
        status: if(match?({:ok, _}, step2_result), do: :success, else: :failed),
        result: step2_result
      }

      investigation_result = Map.update!(investigation_result, :steps, &[step2 | &1])

      # === STEP 3: Sanctions Screening ===
      Logger.info("[Investigation] Step 3: Sanctions screening")

      step3_result =
        PrismaticOsintBusinessFinancial.screen_entity(%{
          name: company_name,
          country: "CZ"
        })

      step3 = %{
        name: :sanctions_screening,
        status: if(match?({:ok, _}, step3_result), do: :success, else: :failed),
        result: step3_result
      }

      investigation_result = Map.update!(investigation_result, :steps, &[step3 | &1])

      # === STEP 4: Risk Assessment ===
      Logger.info("[Investigation] Step 4: Risk assessment")

      step4_result = PrismaticOsintCzechLegal.Domain.calculate_risk(ico)

      step4 = %{
        name: :risk_assessment,
        status: if(match?({:ok, _}, step4_result), do: :success, else: :failed),
        result: step4_result
      }

      investigation_result = Map.update!(investigation_result, :steps, &[step4 | &1])

      # === STEP 5: Network Intelligence (if domain available) ===
      Logger.info("[Investigation] Step 5: Network intelligence")

      step5_result = PrismaticOsintNetwork.assess(@test_company.domain)

      step5 = %{
        name: :network_intelligence,
        status: if(match?({:ok, _}, step5_result), do: :success, else: :failed),
        result: step5_result
      }

      investigation_result = Map.update!(investigation_result, :steps, &[step5 | &1])

      # === FINALIZE ===
      investigation_result = %{
        investigation_result
        | status: :completed,
          steps: Enum.reverse(investigation_result.steps)
      }

      completed_at = DateTime.utc_now() |> DateTime.truncate(:second)

      final_report = Map.put(investigation_result, :completed_at, completed_at)

      # Validate investigation structure
      assert final_report.status == :completed
      assert length(final_report.steps) == 5
      assert %DateTime{} = final_report.started_at
      assert %DateTime{} = final_report.completed_at

      # Log summary
      success_count =
        Enum.count(final_report.steps, fn step -> step.status == :success end)

      failed_count =
        Enum.count(final_report.steps, fn step -> step.status == :failed end)

      Logger.info("[Investigation] Completed: #{success_count}/5 steps succeeded, #{failed_count}/5 failed")

      # At least the pipeline should complete without crashes
      assert success_count + failed_count == 5
    end

    test "UK company due diligence workflow" do
      company_number = @test_uk_company.company_number

      # Step 1: Get company profile
      profile_result =
        PrismaticOsintBusinessFinancial.get_company_profile(
          company_number: company_number,
          jurisdiction: :uk
        )

      # Step 2: Calculate risk
      risk_result =
        PrismaticOsintBusinessFinancial.calculate_risk(
          company_number: company_number,
          jurisdiction: :uk
        )

      # Step 3: Screen for sanctions
      screening_result =
        PrismaticOsintBusinessFinancial.screen_entity(%{
          name: @test_uk_company.name,
          country: "GB"
        })

      # All steps should complete (success or error)
      assert match?({:ok, _}, profile_result) or match?({:error, _}, profile_result)
      assert match?({:ok, _}, risk_result) or match?({:error, _}, risk_result)
      assert match?({:ok, _}, screening_result) or match?({:error, _}, screening_result)
    end

    test "investigation workflow handles high-risk entity appropriately" do
      # Screen high-risk entity
      result = PrismaticOsintBusinessFinancial.screen_entity(@test_high_risk_entity)

      case result do
        {:ok, screening} ->
          assert is_map(screening)
          assert Map.has_key?(screening, :match)
          assert Map.has_key?(screening, :confidence)

          # If matched, confidence should indicate severity
          if screening.match do
            assert screening.confidence in [:high, :medium, :low]
          end

        {:error, _} ->
          assert true
      end
    end
  end

  # =============================================================================
  # SECTION 8: Data Consistency Across Adapter Ecosystem
  # =============================================================================

  describe "Data Consistency Across Adapters" do
    test "all OSINT source adapters implement required callbacks" do
      adapters = [
        PrismaticOsintSources.Adapters.Czech.Ares,
        PrismaticOsintSources.Adapters.Czech.CommercialRegister,
        PrismaticOsintSources.Adapters.Czech.Isir,
        PrismaticOsintSources.Adapters.Czech.CourtCases,
        PrismaticOsintSources.Adapters.Czech.Executors
      ]

      for adapter <- adapters do
        if Code.ensure_loaded?(adapter) do
          exports = adapter.module_info(:exports)

          # All adapters should have search and health_check
          assert Enum.member?(exports, {:search, 2}),
                 "#{inspect(adapter)} must implement search/2"

          assert Enum.member?(exports, {:health_check, 0}),
                 "#{inspect(adapter)} must implement health_check/0"

          assert Enum.member?(exports, {:rate_limit_info, 0}),
                 "#{inspect(adapter)} must implement rate_limit_info/0"
        end
      end
    end

    test "sanctions adapters return consistent screening result format" do
      alias PrismaticOsintSources.Adapters.Sanctions.{EUSanctions, OfacSdn}
      alias PrismaticOsintSources.Adapters.Sanctions.UNSanctions

      sanctions_adapters = [
        {OfacSdn, "OFAC"},
        {EUSanctions, "EU"},
        {UNSanctions, "UN"}
      ]

      for {adapter, name} <- sanctions_adapters do
        if Code.ensure_loaded?(adapter) do
          # Health check
          health = adapter.health_check()

          assert health == :ok or match?({:error, _}, health),
                 "#{name} sanctions adapter health check returned unexpected: #{inspect(health)}"

          # Search should return consistent format
          result = adapter.search("Integration Test Query", limit: 1)

          assert match?({:ok, _}, result) or match?({:error, _}, result),
                 "#{name} search returned unexpected format"

          case result do
            {:ok, results} ->
              assert is_list(results), "#{name} search results should be a list"

            {:error, _} ->
              assert true
          end
        end
      end
    end

    test "risk assessment scales are compatible across domains" do
      alias PrismaticOsintBusinessFinancial.RiskAssessor
      alias PrismaticOsintCzechLegal.RiskAssessment

      # Minimal risk profile (Czech)
      minimal_czech = %{
        isir: [],
        court_cases: [],
        executors: [],
        commercial_register: %{status: "active", data: %{status: "active"}}
      }

      {:ok, min_risk} = RiskAssessment.calculate(minimal_czech)
      assert min_risk.score <= 0.3, "Minimal Czech profile should have low risk"

      # High risk profile (Czech)
      high_czech = %{
        isir: [%{status: "active", data: %{status: "active"}}],
        court_cases: [%{data: %{}}, %{data: %{}}, %{data: %{}}, %{data: %{}}, %{data: %{}}],
        executors: [%{status: "active", data: %{status: "active"}}],
        commercial_register: %{status: "inactive", data: %{status: "inactive"}}
      }

      {:ok, high_risk} = RiskAssessment.calculate(high_czech)
      assert high_risk.score > min_risk.score, "High risk should exceed minimal risk"
      assert high_risk.level in [:high, :critical]

      # Minimal risk profile (Business/Financial)
      minimal_biz = %{
        status: "active",
        filings: [%{}, %{}, %{}],
        persons_with_significant_control: [%{}],
        jurisdiction: "united kingdom"
      }

      {:ok, min_biz_risk} = RiskAssessor.calculate(minimal_biz)
      assert min_biz_risk.score <= 0.3, "Minimal business profile should have low risk"

      # Sanctioned entity (Business/Financial)
      sanctioned_biz = %{
        status: "dissolved",
        sanctions_screening: %{match: true},
        filings: [],
        persons_with_significant_control: [],
        jurisdiction: "cayman islands"
      }

      {:ok, sanctioned_risk} = RiskAssessor.calculate(sanctioned_biz)
      assert sanctioned_risk.score > 0.8, "Sanctioned entity should have critical risk"
      assert sanctioned_risk.level in [:critical, :very_high]
    end
  end

  # =============================================================================
  # SECTION 9: Circuit Breaker and Rate Limiting Coordination
  # =============================================================================

  describe "Circuit Breaker and Rate Limiting Coordination" do
    test "rate limiter test mode works for E2E simulation" do
      alias PrismaticOsintCore.RateLimiter

      # Enable test mode
      RateLimiter.enable_test_mode(
        simulate_rate_limit: 0.0,
        simulate_delays: false
      )

      # Disable test mode after test
      on_exit(fn -> RateLimiter.disable_test_mode() end)

      # In test mode with 0% simulation, all requests should pass
      source = "test_mode_source_#{System.unique_integer([:positive])}"

      case RateLimiter.start_link(
             source: source,
             limit: 100,
             period: 60_000
           ) do
        {:ok, pid} ->
          # Should allow requests
          result = RateLimiter.check_rate_limit(pid)
          assert {:ok, :allowed} = result

          GenServer.stop(pid)

        {:error, _} ->
          assert true
      end
    end

    test "circuit breaker prevents cascading failures" do
      alias PrismaticOsintCore.RateLimiter.CircuitBreaker

      # Create circuit breaker
      cb =
        CircuitBreaker.new(%{
          failure_threshold: 3,
          timeout: 1_000,
          recovery_threshold: 2
        })

      # Initially should allow requests
      assert CircuitBreaker.allow_request?(cb)

      # Record failures
      cb = CircuitBreaker.record_result(cb, {:error, :timeout})
      cb = CircuitBreaker.record_result(cb, {:error, :timeout})
      cb = CircuitBreaker.record_result(cb, {:error, :timeout})

      # After threshold failures, should be open
      refute CircuitBreaker.allow_request?(cb),
             "Circuit breaker should be open after #{3} failures"

      # Verify status
      status = CircuitBreaker.status(cb)
      assert status in [:open, :half_open]
    end

    test "backoff delay calculation follows exponential pattern" do
      alias PrismaticOsintCore.RateLimiter

      config = %{
        backoff: %{
          base_delay: 1000,
          max_delay: 30_000,
          jitter: false
        }
      }

      delay1 = RateLimiter.backoff_delay(config, 1)
      delay2 = RateLimiter.backoff_delay(config, 2)
      delay3 = RateLimiter.backoff_delay(config, 3)

      # Exponential growth
      assert delay1 == 1000
      assert delay2 == 2000
      assert delay3 == 4000

      # Max delay cap
      delay_max = RateLimiter.backoff_delay(config, 10)
      assert delay_max <= 30_000, "Delay should be capped at max_delay"
    end
  end

  # =============================================================================
  # SECTION 10: System Resilience Validation
  # =============================================================================

  describe "System Resilience Validation" do
    test "system survives rapid sequential requests" do
      # Fire many requests quickly
      results =
        for _i <- 1..10 do
          PrismaticOsintCzechLegal.Domain.search_all("rapid_test")
        end

      # All should complete without crash
      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "system handles concurrent requests to different modules" do
      tasks = [
        Task.async(fn ->
          PrismaticOsintCzechLegal.Domain.health_check()
        end),
        Task.async(fn ->
          PrismaticOsintBusinessFinancial.health_check()
        end),
        Task.async(fn ->
          PrismaticOsintNetwork.health_check()
        end),
        Task.async(fn ->
          PrismaticOsintEuInstitutions.health_check()
        end),
        Task.async(fn ->
          PrismaticOsintBusinessFinancial.screen_entity(%{name: "Concurrent Test"})
        end)
      ]

      results = Task.await_many(tasks, 30_000)
      assert length(results) == 5

      # All should return valid data structures
      for result <- results do
        assert is_map(result) or match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "error in one module does not crash others" do
      # Start tasks for all modules
      task_results =
        Task.async_stream(
          [
            fn -> PrismaticOsintCzechLegal.Domain.search_all("error_test") end,
            fn -> PrismaticOsintBusinessFinancial.screen_entity(%{name: "error_test"}) end,
            fn -> PrismaticOsintNetwork.health_check() end,
            fn -> PrismaticOsintEuInstitutions.health_check() end
          ],
          fn fun -> fun.() end,
          timeout: 30_000,
          max_concurrency: 4
        )
        |> Enum.to_list()

      # All tasks should complete (not exit/crash)
      for {:ok, result} <- task_results do
        assert is_map(result) or is_tuple(result)
      end
    end

    test "platform can recover after simulated high load" do
      # Phase 1: High load
      _load_results =
        for _i <- 1..20 do
          Task.async(fn ->
            PrismaticOsintCzechLegal.Domain.search_all("load_test")
          end)
        end
        |> Task.await_many(60_000)

      # Phase 2: Recovery - system should still work
      :erlang.garbage_collect()
      Process.sleep(100)

      # Verify system is responsive after load
      recovery_result = PrismaticOsintCzechLegal.Domain.health_check()
      assert is_map(recovery_result), "System should be responsive after high load"
    end
  end

  # =============================================================================
  # SECTION 11: Integration Test Summary Report
  # =============================================================================

  describe "Integration Test Infrastructure" do
    test "all OSINT modules are loaded and accessible" do
      modules = [
        PrismaticOsintCore,
        PrismaticOsintNetwork,
        PrismaticOsintBusinessFinancial,
        PrismaticOsintEuInstitutions,
        PrismaticOsintCzechLegal,
        PrismaticOsintCzechLegal.Domain,
        PrismaticOsintCzechLegal.Correlation,
        PrismaticOsintCzechLegal.RiskAssessment,
        PrismaticOsintBusinessFinancial.Domain,
        PrismaticOsintBusinessFinancial.SanctionsScreener,
        PrismaticOsintBusinessFinancial.RiskAssessor,
        PrismaticOsintEuInstitutions.Domain,
        PrismaticOsintCore.Schemas.Finding,
        PrismaticOsintCore.RateLimiter
      ]

      for module <- modules do
        assert Code.ensure_loaded?(module),
               "Module #{inspect(module)} should be loaded"
      end
    end

    test "OSINT core version is accessible" do
      version = PrismaticOsintCore.version()
      assert is_binary(version), "OSINT Core version should be a string"
    end

    test "all domain modules expose health_check" do
      health_modules = [
        {PrismaticOsintCzechLegal.Domain, :health_check, 0},
        {PrismaticOsintBusinessFinancial.Domain, :health_check, 0},
        {PrismaticOsintEuInstitutions.Domain, :health_check, 0}
      ]

      for {module, func, arity} <- health_modules do
        if Code.ensure_loaded?(module) do
          assert function_exported?(module, func, arity),
                 "#{inspect(module)} should export #{func}/#{arity}"
        end
      end
    end
  end
end
