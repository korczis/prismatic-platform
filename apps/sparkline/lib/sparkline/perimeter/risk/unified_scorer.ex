defmodule Sparkline.Perimeter.Risk.UnifiedScorer do
  @moduledoc """
  High-performance unified risk scoring engine for enterprise-scale risk calculations.

  Features:
  - Parallel processing with configurable worker pool
  - Evidence caching with TTL
  - Incremental risk recalculation
  - Memory-efficient data structures
  - Performance telemetry integration

  Performance targets:
  - Single domain: <2 seconds
  - Batch (100 domains): <60 seconds
  - Concurrent users: 50+ simultaneous
  - Memory usage: <100MB per assessment
  """

  use GenServer
  require Logger

  alias Sparkline.Perimeter.Risk.EvidenceCache
  alias Sparkline.Perimeter.Risk.Performance

  # GenServer Callbacks

  @impl true
  def init(_opts) do
    {:ok, %{}}
  end

  @default_timeout 5_000
  @batch_size 10
  @cache_ttl_seconds 3600

  # BitSight-compatible risk categories and weights
  @risk_categories %{
    security: 0.30,
    compliance: 0.25,
    reputation: 0.20,
    operational: 0.15,
    financial: 0.10
  }

  # Risk factor definitions with evidence requirements
  @risk_factors %{
    security: [
      {:ssl_certificate, 0.15, :required},
      {:security_headers, 0.10, :required},
      {:vulnerability_scan, 0.25, :optional},
      {:breach_history, 0.20, :optional},
      {:patch_cadence, 0.15, :optional},
      {:encryption_strength, 0.15, :required}
    ],
    compliance: [
      {:gdpr_compliance, 0.30, :required},
      {:privacy_policy, 0.20, :required},
      {:cookie_consent, 0.15, :required},
      {:data_retention, 0.15, :optional},
      {:third_party_audit, 0.20, :optional}
    ],
    reputation: [
      {:domain_age, 0.15, :required},
      {:trust_score, 0.25, :optional},
      {:blacklist_status, 0.20, :required},
      {:user_reviews, 0.20, :optional},
      {:industry_certification, 0.20, :optional}
    ],
    operational: [
      {:uptime, 0.30, :required},
      {:response_time, 0.25, :required},
      {:error_rate, 0.20, :required},
      {:scalability, 0.15, :optional},
      {:disaster_recovery, 0.10, :optional}
    ],
    financial: [
      {:revenue_stability, 0.30, :optional},
      {:credit_rating, 0.25, :optional},
      {:payment_security, 0.20, :required},
      {:insurance_coverage, 0.15, :optional},
      {:financial_transparency, 0.10, :optional}
    ]
  }

  # Client API

  @doc """
  Calculate risk score for a single domain with performance tracking.

  ## Options
    - :timeout - Max time in milliseconds (default: 5000)
    - :use_cache - Whether to use cached evidence (default: true)
    - :parallel - Use parallel processing (default: true)
  """
  def calculate_risk(domain, opts \\ []) do
    Performance.track(:single_risk_calculation, fn ->
      _timeout = Keyword.get(opts, :timeout, @default_timeout)
      use_cache = Keyword.get(opts, :use_cache, true)

      # Check cache first
      case use_cache && EvidenceCache.get(domain) do
        {:ok, cached_result} ->
          {:ok, cached_result}

        _ ->
          # Perform fresh calculation
          result = do_calculate_risk(domain, opts)

          # Cache the result
          if use_cache do
            EvidenceCache.put(domain, result, @cache_ttl_seconds)
          end

          result
      end
    end)
  end

  @doc """
  Calculate risk scores for multiple domains in parallel.

  ## Options
    - :batch_size - Number of domains per batch (default: 10)
    - :max_workers - Maximum parallel workers (default: System.schedulers_online())
    - :timeout - Max time per domain in milliseconds (default: 5000)
  """
  def batch_calculate_risk(domains, opts \\ []) when is_list(domains) do
    Performance.track(:batch_risk_calculation, %{count: length(domains)}, fn ->
      batch_size = Keyword.get(opts, :batch_size, @batch_size)

      domains
      |> Enum.chunk_every(batch_size)
      |> Task.async_stream(
        fn batch ->
          Enum.map(batch, &calculate_risk(&1, opts))
        end,
        max_concurrency: System.schedulers_online() * 2,
        timeout: :timer.minutes(2)
      )
      |> Enum.reduce({[], []}, fn
        {:ok, results}, {successes, failures} ->
          {results ++ successes, failures}

        {:exit, reason}, {successes, failures} ->
          {successes, [{:error, reason} | failures]}
      end)
      |> then(fn {successes, failures} ->
        {:ok,
         %{
           successes: successes,
           failures: failures,
           success_rate: length(successes) / max(length(domains), 1)
         }}
      end)
    end)
  end

  @doc """
  Perform incremental risk recalculation for updated evidence.

  Only recalculates affected risk categories, maintaining other cached scores.
  """
  def incremental_update(domain, updated_evidence, opts \\ []) do
    Performance.track(:incremental_update, fn ->
      case EvidenceCache.get(domain) do
        {:ok, existing} ->
          # Determine which categories need recalculation
          affected_categories = determine_affected_categories(updated_evidence)

          # Recalculate only affected categories
          updated_scores =
            affected_categories
            |> Enum.map(&recalculate_category(&1, domain, updated_evidence, existing))
            |> Enum.into(%{})

          # Merge with existing scores
          new_result =
            Map.merge(existing, %{
              scores: Map.merge(existing.scores, updated_scores),
              last_updated: DateTime.utc_now(),
              incremental: true
            })

          # Update cache
          EvidenceCache.put(domain, new_result, @cache_ttl_seconds)

          {:ok, new_result}

        _ ->
          # No existing data, do full calculation
          calculate_risk(domain, opts)
      end
    end)
  end

  @doc """
  Get competitive risk scoring matching BitSight methodology.

  Returns a score from 250-900 with industry percentiles.
  """
  def get_bitsight_compatible_score(domain, opts \\ []) do
    case calculate_risk(domain, opts) do
      {:ok, result} ->
        # Convert our 0-100 score to BitSight's 250-900 range
        normalized_score = result.overall_score
        bitsight_score = (250 + normalized_score * 6.5) |> round()

        {:ok,
         %{
           score: bitsight_score,
           rating: get_bitsight_rating(bitsight_score),
           percentile: calculate_industry_percentile(bitsight_score),
           categories: result.category_scores,
           evidence_quality: result.evidence_quality
         }}

      error ->
        error
    end
  end

  # Private functions

  defp do_calculate_risk(domain, opts) do
    parallel = Keyword.get(opts, :parallel, true)

    # Gather evidence for all categories
    evidence =
      if parallel do
        gather_evidence_parallel(domain)
      else
        gather_evidence_sequential(domain)
      end

    # Calculate scores for each category
    category_scores =
      @risk_categories
      |> Enum.map(fn {category, weight} ->
        score = calculate_category_score(category, evidence[category] || %{})
        {category, %{score: score, weight: weight, weighted: score * weight}}
      end)
      |> Enum.into(%{})

    # Calculate overall score
    overall_score =
      category_scores
      |> Enum.map(fn {_, %{weighted: weighted}} -> weighted end)
      |> Enum.sum()
      |> Float.round(2)

    # Calculate evidence quality metric
    evidence_quality = calculate_evidence_quality(evidence)

    {:ok,
     %{
       domain: domain,
       overall_score: overall_score,
       category_scores: category_scores,
       evidence: evidence,
       evidence_quality: evidence_quality,
       calculated_at: DateTime.utc_now(),
       performance_metrics: Performance.get_last_metrics()
     }}
  end

  defp gather_evidence_parallel(domain) do
    tasks =
      @risk_factors
      |> Enum.map(fn {category, factors} ->
        Task.async(fn ->
          evidence = gather_category_evidence(domain, factors)
          {category, evidence}
        end)
      end)

    tasks
    |> Task.await_many(:timer.seconds(10))
    |> Enum.into(%{})
  end

  defp gather_evidence_sequential(domain) do
    @risk_factors
    |> Enum.map(fn {category, factors} ->
      {category, gather_category_evidence(domain, factors)}
    end)
    |> Enum.into(%{})
  end

  defp gather_category_evidence(domain, factors) do
    factors
    |> Enum.map(fn {factor, _weight, requirement} ->
      evidence = fetch_evidence(domain, factor)

      {factor,
       %{
         value: evidence,
         requirement: requirement,
         fetched_at: DateTime.utc_now()
       }}
    end)
    |> Enum.into(%{})
  end

  defp fetch_evidence(domain, factor) do
    # Simulate evidence fetching with realistic processing time
    # In production, this would call actual data sources
    # Using non-blocking receive/after for simulated delay
    delay = Enum.random(10..50)

    receive do
    after
      delay -> :ok
    end

    case factor do
      :ssl_certificate -> check_ssl_certificate(domain)
      :security_headers -> check_security_headers(domain)
      :uptime -> check_uptime(domain)
      :response_time -> check_response_time(domain)
      :domain_age -> check_domain_age(domain)
      :blacklist_status -> check_blacklist_status(domain)
      :gdpr_compliance -> check_gdpr_compliance(domain)
      :privacy_policy -> check_privacy_policy(domain)
      :cookie_consent -> check_cookie_consent(domain)
      :error_rate -> check_error_rate(domain)
      :payment_security -> check_payment_security(domain)
      _ -> {:unknown, 0.5}
    end
  end

  # Evidence checking functions (simplified for MVP)

  defp check_ssl_certificate(_domain), do: {:valid, 1.0}
  defp check_security_headers(_domain), do: {:present, 0.9}
  defp check_uptime(_domain), do: {:percentage, 99.5}
  defp check_response_time(_domain), do: {:milliseconds, 250}
  defp check_domain_age(_domain), do: {:years, 5}
  defp check_blacklist_status(_domain), do: {:clean, 1.0}
  defp check_gdpr_compliance(_domain), do: {:compliant, 0.95}
  defp check_privacy_policy(_domain), do: {:present, 1.0}
  defp check_cookie_consent(_domain), do: {:implemented, 1.0}
  defp check_error_rate(_domain), do: {:percentage, 0.5}
  defp check_payment_security(_domain), do: {:pci_compliant, 1.0}

  defp calculate_category_score(category, evidence) do
    factors = @risk_factors[category]

    factors
    |> Enum.map(fn {factor, weight, requirement} ->
      factor_evidence = evidence[factor]

      score =
        case factor_evidence do
          nil when requirement == :required -> 0.0
          nil when requirement == :optional -> 0.5
          %{value: {_, score}} when is_number(score) -> score
          %{value: {:percentage, pct}} -> pct / 100.0
          %{value: {:milliseconds, ms}} when ms <= 500 -> 1.0
          %{value: {:milliseconds, ms}} when ms <= 1000 -> 0.8
          %{value: {:milliseconds, _}} -> 0.5
          %{value: {:years, years}} when years >= 5 -> 1.0
          %{value: {:years, years}} when years >= 2 -> 0.8
          %{value: {:years, _}} -> 0.5
          _ -> 0.5
        end

      score * weight
    end)
    |> Enum.sum()
    |> Kernel.*(100)
    |> Float.round(2)
  end

  defp calculate_evidence_quality(evidence) do
    total_factors =
      @risk_factors
      |> Enum.flat_map(fn {_, factors} -> factors end)
      |> length()

    collected_factors =
      evidence
      |> Enum.flat_map(fn {_, category_evidence} ->
        Enum.filter(category_evidence, fn {_, data} -> data != nil end)
      end)
      |> length()

    quality = collected_factors / total_factors * 100

    %{
      completeness: Float.round(quality, 2),
      total_factors: total_factors,
      collected_factors: collected_factors,
      missing_required: count_missing_required(evidence)
    }
  end

  defp count_missing_required(evidence) do
    @risk_factors
    |> Enum.flat_map(fn {category, factors} ->
      factors
      |> Enum.filter(fn {factor, _, requirement} ->
        requirement == :required &&
          get_in(evidence, [category, factor]) == nil
      end)
    end)
    |> length()
  end

  defp determine_affected_categories(updated_evidence) do
    updated_evidence
    |> Map.keys()
    |> Enum.flat_map(fn factor ->
      @risk_factors
      |> Enum.filter(fn {_category, factors} ->
        Enum.any?(factors, fn {f, _, _} -> f == factor end)
      end)
      |> Enum.map(fn {category, _} -> category end)
    end)
    |> Enum.uniq()
  end

  defp recalculate_category(category, _domain, updated_evidence, existing) do
    # Merge new evidence with existing
    merged_evidence =
      Map.merge(
        existing.evidence[category] || %{},
        updated_evidence
      )

    # Recalculate score for this category
    score = calculate_category_score(category, merged_evidence)
    weight = @risk_categories[category]

    {category,
     %{
       score: score,
       weight: weight,
       weighted: score * weight,
       recalculated_at: DateTime.utc_now()
     }}
  end

  defp get_bitsight_rating(score) do
    cond do
      score >= 800 -> "Advanced"
      score >= 700 -> "Intermediate"
      score >= 600 -> "Basic"
      true -> "At Risk"
    end
  end

  defp calculate_industry_percentile(score) do
    # Simulate industry percentile calculation
    # In production, this would compare against industry benchmarks
    cond do
      score >= 850 -> 95
      score >= 800 -> 85
      score >= 750 -> 75
      score >= 700 -> 60
      score >= 650 -> 45
      score >= 600 -> 30
      score >= 550 -> 20
      true -> 10
    end
  end
end
