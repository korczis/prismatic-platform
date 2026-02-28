defmodule PrismaticOsintBusinessFinancial.Level2.PerformanceTest do
  @moduledoc """
  Level 2 Performance Validation for Business/Financial OSINT Module.

  Validates throughput, latency, and resource usage across all
  business intelligence operations.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintBusinessFinancial.{
    Domain,
    RiskAssessor,
    SanctionsScreener,
    FinancialAnalyzer,
    ProfileBuilder
  }

  @moduletag :level2
  @moduletag :performance

  # =============================================================================
  # LATENCY BENCHMARKS
  # =============================================================================

  describe "latency benchmarks" do
    test "RiskAssessor.calculate completes within 10ms for standard profile" do
      profile = %{
        status: "active",
        filings: [%{}, %{}, %{}],
        persons_with_significant_control: [%{}],
        jurisdiction: "england-wales"
      }

      {time_us, {:ok, _risk}} = :timer.tc(fn -> RiskAssessor.calculate(profile) end)

      # Should complete within 10ms
      assert time_us < 10_000,
             "RiskAssessor.calculate took #{time_us}us, expected < 10,000us"
    end

    test "ProfileBuilder.build_company_profile completes within 5ms" do
      data = %{
        company: %{
          company_number: "12345678",
          company_name: "Test Ltd",
          jurisdiction: "england-wales",
          company_status: "active"
        },
        officers: Enum.map(1..10, fn i -> %{name: "Officer #{i}"} end),
        psc: [%{name: "PSC 1"}],
        filings: Enum.map(1..20, fn i -> %{type: "filing_#{i}"} end)
      }

      {time_us, {:ok, _profile}} = :timer.tc(fn -> ProfileBuilder.build_company_profile(data) end)

      assert time_us < 5_000,
             "ProfileBuilder took #{time_us}us, expected < 5,000us"
    end

    test "FinancialAnalyzer completes within 5ms" do
      profile = %{
        basic_info: %{
          accounts: %{
            last_accounts: ~D[2025-06-30],
            next_due: ~D[2026-03-31],
            overdue: false
          }
        },
        filings: Enum.map(1..10, fn _ -> %{type: "AA"} end)
      }

      {time_us, {:ok, _health}} =
        :timer.tc(fn -> FinancialAnalyzer.analyze_financial_health(profile) end)

      assert time_us < 5_000,
             "FinancialAnalyzer took #{time_us}us, expected < 5,000us"
    end

    test "Domain.health_check completes within 5 seconds" do
      {time_us, _health} = :timer.tc(fn -> Domain.health_check() end)

      # Health check may involve network calls, allow 5 seconds
      assert time_us < 5_000_000,
             "health_check took #{div(time_us, 1_000)}ms, expected < 5,000ms"
    end
  end

  # =============================================================================
  # THROUGHPUT BENCHMARKS
  # =============================================================================

  describe "throughput benchmarks" do
    test "RiskAssessor handles 1000+ assessments per second" do
      profile = %{
        status: "active",
        filings: [%{}, %{}, %{}],
        persons_with_significant_control: [%{}],
        jurisdiction: "england-wales"
      }

      iterations = 1_000

      {time_us, _results} =
        :timer.tc(fn ->
          Enum.each(1..iterations, fn _ ->
            {:ok, _} = RiskAssessor.calculate(profile)
          end)
        end)

      ops_per_second = iterations / (time_us / 1_000_000)

      assert ops_per_second >= 1_000,
             "RiskAssessor throughput: #{round(ops_per_second)} ops/s, expected >= 1,000"
    end

    test "ProfileBuilder handles 5000+ profiles per second" do
      data = %{
        company: %{company_number: "12345678", company_name: "Test", company_status: "active"},
        officers: [%{name: "Officer 1"}],
        psc: [%{name: "PSC 1"}],
        filings: [%{type: "AA"}]
      }

      iterations = 5_000

      {time_us, _results} =
        :timer.tc(fn ->
          Enum.each(1..iterations, fn _ ->
            {:ok, _} = ProfileBuilder.build_company_profile(data)
          end)
        end)

      ops_per_second = iterations / (time_us / 1_000_000)

      assert ops_per_second >= 5_000,
             "ProfileBuilder throughput: #{round(ops_per_second)} ops/s, expected >= 5,000"
    end

    test "SanctionsScreener processes batch screening efficiently" do
      entities =
        Enum.map(1..50, fn i ->
          %{name: "Entity #{i}", country: "US"}
        end)

      {time_us, results} =
        :timer.tc(fn ->
          Enum.map(entities, fn entity ->
            SanctionsScreener.screen_entity(entity)
          end)
        end)

      successful = Enum.count(results, fn r -> match?({:ok, _}, r) end)

      avg_time_ms = time_us / 1_000 / length(entities)

      assert successful == length(entities),
             "Expected all #{length(entities)} screenings to succeed, got #{successful}"

      # Each screening should average under 500ms
      assert avg_time_ms < 500,
             "Average screening time: #{round(avg_time_ms)}ms, expected < 500ms"
    end
  end

  # =============================================================================
  # RISK ASSESSMENT PERFORMANCE PROFILES
  # =============================================================================

  describe "risk assessment performance profiles" do
    test "minimal profile risk assessment" do
      profile = %{status: "active"}

      {time_us, {:ok, risk}} = :timer.tc(fn -> RiskAssessor.calculate(profile) end)

      assert time_us < 5_000
      assert risk.score >= 0.0
    end

    test "complex profile with many filings" do
      profile = %{
        status: "active",
        filings: Enum.map(1..100, fn _ -> %{type: "AA"} end),
        persons_with_significant_control: Enum.map(1..10, fn _ -> %{} end),
        jurisdiction: "england-wales",
        sanctions_screening: %{match: false}
      }

      {time_us, {:ok, risk}} = :timer.tc(fn -> RiskAssessor.calculate(profile) end)

      # Even complex profiles should be fast
      assert time_us < 10_000,
             "Complex risk assessment took #{time_us}us, expected < 10,000us"

      assert risk.level in [:low, :medium, :high, :very_high, :critical]
    end

    test "high-risk profile computation" do
      profile = %{
        status: "dissolved",
        filings: [],
        persons_with_significant_control: [],
        jurisdiction: "cayman islands",
        sanctions_screening: %{match: true}
      }

      {time_us, {:ok, risk}} = :timer.tc(fn -> RiskAssessor.calculate(profile) end)

      assert time_us < 5_000
      assert risk.score == 1.0
      assert risk.level == :critical
    end
  end

  # =============================================================================
  # CONCURRENT PERFORMANCE
  # =============================================================================

  describe "concurrent performance" do
    test "parallel risk assessments maintain correctness" do
      profiles = [
        %{
          status: "active",
          filings: [%{}, %{}, %{}],
          persons_with_significant_control: [%{}],
          jurisdiction: "england-wales"
        },
        %{
          status: "dissolved",
          filings: [],
          persons_with_significant_control: [],
          jurisdiction: "england-wales"
        },
        %{
          status: "active",
          filings: [],
          persons_with_significant_control: [],
          jurisdiction: "cayman islands"
        },
        %{
          status: "active",
          sanctions_screening: %{match: true},
          filings: [%{}],
          persons_with_significant_control: [%{}]
        }
      ]

      tasks =
        Enum.map(profiles, fn profile ->
          Task.async(fn -> RiskAssessor.calculate(profile) end)
        end)

      results = Task.await_many(tasks, 5_000)

      # All should succeed
      assert Enum.all?(results, &match?({:ok, _}, &1))

      # Results should be deterministic
      [{:ok, r1}, {:ok, r2}, {:ok, r3}, {:ok, r4}] = results

      assert r1.level in [:low, :medium]
      assert r2.score >= 0.3
      assert r3.score >= 0.3
      assert r4.score >= 0.8
    end

    test "parallel sanctions screenings do not interfere" do
      entities =
        Enum.map(1..20, fn i ->
          %{name: "Parallel Entity #{i}", country: "US"}
        end)

      tasks =
        Enum.map(entities, fn entity ->
          Task.async(fn -> SanctionsScreener.screen_entity(entity) end)
        end)

      results = Task.await_many(tasks, 30_000)

      assert Enum.all?(results, &match?({:ok, _}, &1)),
             "All parallel screenings should succeed"
    end
  end
end
