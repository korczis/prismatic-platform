defmodule PrismaticWeb.Contexts.LegalCaseManagement do
  @moduledoc """
  Context module for legal case performance analytics with Prismatic Storage integration.

  Provides comprehensive legal case data management with multi-tier caching:
  - ETS cache for fast access to performance metrics
  - Database persistence for case data and historical analysis
  - Real-time metric calculations and benchmarking

  ## Storage Strategy

  - Case data: `:legal_cases` table (persistent)
  - Performance metrics: `:ets` cache (fast access)
  - Benchmark data: `:ets` cache with database fallback
  - Analysis results: `:ets` cache with TTL

  ## Examples

      # Get case data with caching
      {:ok, case_data} = LegalCaseManagement.get_case("SAMPLE_CASE_2024")

      # Calculate and cache performance metrics
      {:ok, metrics} = LegalCaseManagement.calculate_performance_metrics(case_id)

      # Get benchmark data
      {:ok, benchmarks} = LegalCaseManagement.get_benchmark_cases(case_type)
  """

  require Logger

  @ets_table :legal_case_cache
  @cache_ttl to_timeout(hour: 1)

  ## Public API

  @doc """
  Gets case data from storage with caching.

  First checks ETS cache, then falls back to database if not found.
  Caches the result for subsequent requests.

  ## Examples

      iex> LegalCaseManagement.get_case("SAMPLE_CASE_2024")
      {:ok, %{case_id: "SAMPLE_CASE_2024", ...}}

      iex> LegalCaseManagement.get_case("NONEXISTENT")
      {:error, :not_found}
  """
  @spec get_case(String.t()) :: {:ok, map()} | {:error, atom()}
  def get_case(case_id) do
    cache_key = "legal_case:#{case_id}"

    case get_from_cache(cache_key) do
      {:ok, case_data} ->
        Logger.debug("Legal case #{case_id} retrieved from cache")
        {:ok, case_data}

      {:error, :not_found} ->
        # For now, return sample data (Phase 2 will add database lookup)
        case_data = initialize_sample_case(case_id)
        store_in_cache(cache_key, case_data, @cache_ttl)
        {:ok, case_data}
    end
  end

  @doc """
  Calculates performance metrics for a case with caching.

  Metrics are cached for 1 hour to improve performance.
  Recalculated on cache miss or explicit refresh.

  ## Examples

      iex> LegalCaseManagement.calculate_performance_metrics("SAMPLE_CASE_2024")
      {:ok, %{case_strength_score: 0.82, time_efficiency: 1.12, ...}}
  """
  @spec calculate_performance_metrics(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def calculate_performance_metrics(case_id, opts \\ []) do
    refresh = Keyword.get(opts, :refresh, false)
    cache_key = "legal_metrics:#{case_id}"

    if refresh do
      do_calculate_metrics(case_id, cache_key)
    else
      case get_from_cache(cache_key) do
        {:ok, metrics} ->
          Logger.debug("Performance metrics for #{case_id} retrieved from cache")
          {:ok, metrics}

        {:error, :not_found} ->
          do_calculate_metrics(case_id, cache_key)
      end
    end
  end

  @doc """
  Gets benchmark cases for comparison.

  Benchmark data is cached and refreshed daily.
  Filters by case type for relevant comparisons.

  ## Examples

      iex> LegalCaseManagement.get_benchmark_cases("damage_claims")
      {:ok, %{similar_cases: [...], court_statistics: %{...}}}
  """
  @spec get_benchmark_cases(String.t()) :: {:ok, map()}
  def get_benchmark_cases(case_type) do
    cache_key = "legal_benchmarks:#{case_type}"

    case get_from_cache(cache_key) do
      {:ok, benchmarks} ->
        {:ok, benchmarks}

      {:error, :not_found} ->
        benchmarks = load_benchmark_data()
        store_in_cache(cache_key, benchmarks, to_timeout(day: 1))
        {:ok, benchmarks}
    end
  end

  @doc """
  Analyzes legal strategies for a case.

  Returns recommended strategies based on case type, complexity,
  and historical success rates.
  """
  @spec analyze_strategies(String.t()) :: {:ok, map()}
  def analyze_strategies(case_id) do
    cache_key = "legal_strategies:#{case_id}"

    case get_from_cache(cache_key) do
      {:ok, strategies} ->
        {:ok, strategies}

      {:error, :not_found} ->
        strategies = generate_strategy_analysis()
        store_in_cache(cache_key, strategies, @cache_ttl)
        {:ok, strategies}
    end
  end

  @doc """
  Calculates ROI analysis for a legal case.
  """
  @spec calculate_roi(String.t()) :: {:ok, map()}
  def calculate_roi(case_id) do
    cache_key = "legal_roi:#{case_id}"

    case get_from_cache(cache_key) do
      {:ok, roi} ->
        {:ok, roi}

      {:error, :not_found} ->
        roi = generate_roi_analysis()
        store_in_cache(cache_key, roi, @cache_ttl)
        {:ok, roi}
    end
  end

  @doc """
  Clears all cached data for a specific case.

  Useful when case data is updated and cache needs invalidation.
  """
  @spec clear_case_cache(String.t()) :: :ok
  def clear_case_cache(case_id) do
    keys = [
      "legal_case:#{case_id}",
      "legal_metrics:#{case_id}",
      "legal_strategies:#{case_id}",
      "legal_roi:#{case_id}"
    ]

    Enum.each(keys, &delete_from_cache/1)
    :ok
  end

  ## Private Functions - Storage Layer

  defp get_from_cache(key) do
    case PrismaticStorage.get(:ets, key) do
      {:ok, value} ->
        {:ok, value}

      :ok ->
        # Some adapters return :ok instead of {:ok, value}
        {:error, :not_found}

      {:error, _reason} ->
        # Try direct ETS as fallback
        ensure_ets_table()

        case :ets.lookup(@ets_table, key) do
          [{^key, value, expiry}] ->
            # Check if expired
            if :erlang.system_time(:millisecond) < expiry do
              {:ok, value}
            else
              :ets.delete(@ets_table, key)
              {:error, :not_found}
            end

          [] ->
            {:error, :not_found}
        end
    end
  end

  defp store_in_cache(key, value, ttl) do
    expiry = :erlang.system_time(:millisecond) + ttl

    case PrismaticStorage.put(:ets, key, value) do
      :ok ->
        :ok

      {:ok, _} ->
        :ok

      {:error, :adapter_not_found} ->
        # Fallback to direct ETS
        ensure_ets_table()
        :ets.insert(@ets_table, {key, value, expiry})
        :ok

      {:error, reason} ->
        Logger.warning("Failed to store in cache: #{inspect(reason)}, using ETS fallback")
        ensure_ets_table()
        :ets.insert(@ets_table, {key, value, expiry})
        :ok
    end
  end

  defp delete_from_cache(key) do
    case PrismaticStorage.delete(:ets, key) do
      :ok ->
        :ok

      {:ok, _} ->
        :ok

      {:error, _} ->
        ensure_ets_table()
        :ets.delete(@ets_table, key)
        :ok
    end
  end

  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:set, :public, :named_table])

      _ref ->
        :ok
    end
  end

  ## Private Functions - Data Generation (Temporary - Phase 2 will replace with DB)

  defp do_calculate_metrics(case_id, cache_key) do
    with {:ok, case_data} <- get_case(case_id) do
      metrics = %{
        case_strength_score: calculate_case_strength(case_data),
        time_efficiency: calculate_time_efficiency(case_data),
        cost_effectiveness: calculate_cost_effectiveness(case_data),
        evidence_quality: assess_evidence_quality(case_data),
        strategic_positioning: analyze_strategic_position(case_data),
        settlement_probability: calculate_settlement_probability(case_data),
        litigation_risk: assess_litigation_risk(case_data),
        resource_utilization: measure_resource_efficiency(case_data)
      }

      store_in_cache(cache_key, metrics, @cache_ttl)
      {:ok, metrics}
    end
  end

  defp initialize_sample_case(case_id) do
    %{
      case_id: case_id,
      case_type: "Civilní spor - náhrada škody",
      court: "Krajský soud v Brně",
      case_number: "15 C 234/2024",
      filing_date: ~D[2024-03-15],
      status: "Probíhající řízení",
      parties: %{
        plaintiff: %{
          name: "Plaintiff A",
          legal_representation: "Legal Counsel A",
          claim_amount: "2_450_000 CZK",
          strategy: "Comprehensive damage claim with expert testimony"
        },
        defendant: %{
          name: "Defendant B",
          legal_representation: "Legal Counsel B & Partners",
          defense_strategy: "Dispute liability and damages quantum",
          counterclaim_amount: "0 CZK"
        }
      },
      case_complexity: "High - multiple expert witnesses required",
      estimated_duration: "18-24 months",
      success_probability: %{
        plaintiff: 0.72,
        defendant: 0.28
      },
      key_issues: [
        "Causation between defendant's actions and claimed damages",
        "Quantum of economic losses",
        "Mitigation of damages by plaintiff",
        "Expert testimony on industry standards"
      ],
      timeline_benchmarks: %{
        similar_cases_avg_duration: "22 months",
        court_efficiency_rating: 0.78,
        judge_track_record: "85% settlement rate in similar disputes"
      }
    }
  end

  defp calculate_case_strength(_case_data) do
    # Simulated calculation - Phase 2 will use actual algorithms
    base_score = 0.75
    evidence_boost = :rand.uniform() * 0.15
    min(base_score + evidence_boost, 1.0)
  end

  defp calculate_time_efficiency(_case_data) do
    # Ratio of actual vs expected duration
    expected_months = 23.5
    actual_months = 21.0
    expected_months / actual_months
  end

  defp calculate_cost_effectiveness(_case_data) do
    # Ratio of expected recovery to legal costs
    expected_recovery = 1_764_000
    legal_costs = 650_000
    expected_recovery / legal_costs
  end

  defp assess_evidence_quality(_case_data) do
    %{
      documentation_completeness: 0.87,
      witness_credibility: 0.83,
      expert_opinion_strength: 0.91,
      physical_evidence: 0.76,
      overall_score: 0.84
    }
  end

  defp analyze_strategic_position(_case_data) do
    %{
      legal_precedent_support: 0.79,
      procedural_advantages: 0.82,
      negotiation_leverage: 0.74,
      public_relations_impact: 0.68,
      overall_position: 0.76
    }
  end

  defp calculate_settlement_probability(_case_data) do
    # Based on case strength and historical data
    base_probability = 0.75
    complexity_factor = 0.05
    base_probability + complexity_factor
  end

  defp assess_litigation_risk(_case_data) do
    %{
      adverse_cost_risk: 0.25,
      appeal_risk: 0.15,
      time_overrun_risk: 0.30,
      reputation_risk: 0.12,
      overall_risk_score: 0.28
    }
  end

  defp measure_resource_efficiency(_case_data) do
    %{
      attorney_utilization: 0.85,
      paralegal_efficiency: 0.91,
      expert_witness_coordination: 0.78,
      technology_leverage: 0.73,
      overall_efficiency: 0.82
    }
  end

  defp load_benchmark_data do
    %{
      similar_damage_claims: [
        %{
          case_ref: "12 C 156/2023",
          outcome: "Plaintiff victory",
          duration_months: 19,
          settlement_amount: "1_850_000 CZK",
          success_factors: [
            "Strong expert testimony",
            "Clear documentation",
            "Defendant cooperation"
          ],
          challenges: [],
          failure_factors: []
        },
        %{
          case_ref: "8 C 089/2023",
          outcome: "Partial plaintiff victory",
          duration_months: 26,
          settlement_amount: "950_000 CZK",
          success_factors: [],
          challenges: [
            "Complex causation",
            "Multiple defendants",
            "Insurance disputes"
          ],
          failure_factors: []
        },
        %{
          case_ref: "22 C 378/2022",
          outcome: "Defendant victory",
          duration_months: 31,
          settlement_amount: "0 CZK",
          success_factors: [],
          challenges: [],
          failure_factors: [
            "Insufficient evidence",
            "Statute of limitations",
            "Procedural errors"
          ]
        }
      ],
      court_statistics: %{
        avg_case_duration: "23.5 months",
        plaintiff_success_rate: 0.68,
        settlement_rate: 0.82,
        cost_recovery_rate: 0.74,
        appeal_rate: 0.15
      },
      judge_performance: %{
        efficiency_rating: 0.85,
        settlement_encouragement: 0.78,
        decision_consistency: 0.91,
        case_management_quality: 0.82
      }
    }
  end

  defp generate_strategy_analysis do
    %{
      plaintiff_strategies: [
        %{
          strategy: "Comprehensive Documentation Approach",
          description: "Thorough evidence collection with expert witness testimony",
          success_rate: 0.84,
          avg_cost: "450_000 CZK",
          time_to_resolution: "18 months",
          risk_level: "Low",
          recommended: true
        },
        %{
          strategy: "Quick Settlement Push",
          description: "Early aggressive settlement negotiations",
          success_rate: 0.67,
          avg_cost: "180_000 CZK",
          time_to_resolution: "8 months",
          risk_level: "Medium",
          recommended: false
        }
      ],
      defendant_strategies: [
        %{
          strategy: "Liability Dispute with Evidence Challenge",
          description: "Challenge causation and evidence quality",
          success_rate: 0.71,
          avg_cost: "320_000 CZK",
          time_to_resolution: "20 months",
          risk_level: "Medium"
        }
      ]
    }
  end

  defp generate_roi_analysis do
    %{
      investment_analysis: %{
        claimed_damages: "2_450_000 CZK",
        estimated_legal_costs: "650_000 CZK",
        expected_recovery: "1_764_000 CZK",
        net_roi: 1.71,
        break_even_recovery: "650_000 CZK"
      },
      scenario_analysis: [
        %{
          scenario: "Best Case (85% recovery)",
          recovery_amount: "2_082_500 CZK",
          total_costs: "650_000 CZK",
          net_benefit: "1_432_500 CZK",
          roi: 2.2,
          probability: 0.25
        },
        %{
          scenario: "Expected Case (72% recovery)",
          recovery_amount: "1_764_000 CZK",
          total_costs: "650_000 CZK",
          net_benefit: "1_114_000 CZK",
          roi: 1.71,
          probability: 0.45
        }
      ],
      risk_adjusted_roi: 1.32,
      recommended_action: "Proceed with litigation - positive expected value"
    }
  end
end
