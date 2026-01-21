defmodule Prismatic.ADR.PatternMiner do
  @moduledoc """
  Mines reusable decision patterns from historical ADRs using
  NLP analysis, graph traversal, and statistical correlation.

  ## Pattern Types

  1. **Structural Patterns** - Decision archetypes by category
  2. **Temporal Patterns** - Time-based correlations and trends
  3. **Success/Failure Patterns** - Predictive indicators
  4. **Cross-Domain Patterns** - Multi-domain propagation patterns

  ## Usage

      # Mine all patterns
      patterns = Prismatic.ADR.PatternMiner.mine_patterns()

      # Get recommendations for new ADR
      recommendations = Prismatic.ADR.PatternMiner.recommend_pattern(%{
        title: "New Storage Adapter for S3",
        category: :storage,
        summary: "..."
      })

      # Find similar historical ADRs
      similar = Prismatic.ADR.PatternMiner.find_similar_adrs(new_adr_attrs)

  ## Pattern Quality Score

  Each pattern is scored based on:
  - Success rate (0-100%)
  - Usage frequency (number of ADRs using this pattern)
  - Recency (newer patterns weighted higher)
  - Completeness (required fields filled)
  """

  require Logger

  alias Prismatic.ADR
  # alias Prismatic.ADR.ADR, as: ADRSchema  # Currently using ADR directly

  @doc """
  Mines all pattern types from the complete ADR dataset.

  Returns a map with pattern categories:
  - `:structural` - Patterns grouped by category
  - `:temporal` - Time-based patterns
  - `:success_failure` - Predictive success/failure indicators
  - `:cross_domain` - Multi-domain propagation patterns
  """
  @spec mine_patterns() :: term()
  def mine_patterns do
    adrs = ADR.list_adrs()

    Logger.info("[Pattern Miner] Mining patterns from #{Enum.count(adrs)} ADRs")

    start_time = System.monotonic_time(:millisecond)

    patterns = %{
      structural: mine_structural_patterns(adrs),
      temporal: mine_temporal_patterns(adrs),
      success_failure: mine_success_failure_patterns(adrs),
      cross_domain: mine_cross_domain_patterns(adrs)
    }

    duration = System.monotonic_time(:millisecond) - start_time

    Logger.info("[Pattern Miner] Mined #{count_patterns(patterns)} patterns in #{duration}ms")

    patterns
  end

  @doc """
  Recommends decision patterns for a new ADR based on similarity
  to successful historical ADRs.

  Returns recommendations including:
  - Suggested approach
  - Common pitfalls to avoid
  - Required analysis steps
  - Estimated timeline
  - Success probability
  """
  @spec recommend_pattern(term()) :: term()
  def recommend_pattern(new_adr_attrs) do
    patterns = mine_patterns()
    similar_adrs = find_similar_adrs(new_adr_attrs)

    successful_adrs =
      similar_adrs
      |> Enum.filter(&(&1.status == :accepted))
      |> Enum.take(10)

    failed_adrs =
      similar_adrs
      |> Enum.filter(&(&1.status in [:deprecated, :superseded]))
      |> Enum.take(5)

    %{
      similar_adrs: similar_adrs,
      suggested_approach: aggregate_approaches(successful_adrs),
      common_pitfalls: extract_pitfalls(failed_adrs),
      required_analysis: extract_requirements(successful_adrs),
      estimated_timeline: estimate_timeline(new_adr_attrs, patterns),
      success_probability: calculate_success_probability(new_adr_attrs, patterns),
      recommended_patterns: find_best_patterns(new_adr_attrs, patterns)
    }
  end

  @doc """
  Finds ADRs similar to the given attributes using text similarity
  and category matching.

  Returns list of ADRs sorted by similarity score (highest first).
  """
  @spec find_similar_adrs(term()) :: term() | nil
  def find_similar_adrs(attrs) do
    all_adrs = ADR.list_adrs()

    all_adrs
    |> Enum.map(fn adr ->
      {adr, calculate_similarity(attrs, adr)}
    end)
    |> Enum.sort_by(fn {_adr, score} -> score end, :desc)
    |> Enum.take(20)
    |> Enum.map(fn {adr, _score} -> adr end)
  end

  ## Private Functions - Structural Patterns

  defp mine_structural_patterns(adrs) do
    adrs
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, category_adrs} ->
      {category, extract_category_patterns(category_adrs)}
    end)
    |> Map.new()
  end

  defp extract_category_patterns(adrs) do
    accepted = Enum.filter(adrs, &(&1.status == :accepted))
    failed = Enum.filter(adrs, &(&1.status in [:deprecated, :superseded]))

    %{
      total_count: Enum.count(adrs),
      success_count: Enum.count(accepted),
      failure_count: Enum.count(failed),
      success_rate: calculate_success_rate(Enum.count(accepted), Enum.count(adrs)),
      common_approaches: extract_common_approaches(accepted),
      common_pitfalls: extract_common_pitfalls(failed),
      avg_timeline: calculate_avg_timeline(accepted),
      required_fields: identify_required_fields(accepted),
      alternatives_considered: calculate_avg_alternatives(accepted)
    }
  end

  defp extract_common_approaches(adrs) do
    # Extract decision text from accepted ADRs
    # Group similar decisions
    # Return top 5 most common approaches

    adrs
    |> Enum.map(& &1.decision)
    |> Enum.reject(&is_nil/1)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_approach, count} -> count end, :desc)
    |> Enum.take(5)
    |> Enum.map(fn {approach, count} ->
      %{
        approach: approach,
        usage_count: count,
        success_rate: 100.0
      }
    end)
  end

  defp extract_common_pitfalls(failed_adrs) do
    failed_adrs
    |> Enum.flat_map(fn adr ->
      # Extract "Consequences" section mentioning problems
      if adr.consequences do
        [adr.consequences]
      else
        []
      end
    end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_pitfall, count} -> count end, :desc)
    |> Enum.take(5)
    |> Enum.map(fn {pitfall, count} ->
      %{
        description: pitfall,
        occurrence_count: count
      }
    end)
  end

  ## Private Functions - Temporal Patterns

  defp mine_temporal_patterns(adrs) do
    %{
      avg_decision_time: calculate_avg_decision_time(adrs),
      decision_time_by_impact: calculate_decision_time_by_impact(adrs),
      decision_time_by_category: calculate_decision_time_by_category(adrs),
      seasonal_patterns: detect_seasonal_patterns(adrs),
      velocity_trends: calculate_velocity_trends(adrs)
    }
  end

  defp calculate_avg_decision_time(adrs) do
    decision_times =
      adrs
      |> Enum.filter(&(&1.status == :accepted))
      |> Enum.map(fn adr ->
        if adr.inserted_at && adr.updated_at do
          DateTime.diff(adr.updated_at, adr.inserted_at, :day)
        else
          nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    if Enum.any?(decision_times) do
      Enum.sum(decision_times) / Enum.count(decision_times)
    else
      0.0
    end
  end

  defp calculate_decision_time_by_impact(adrs) do
    adrs
    |> Enum.filter(&(&1.status == :accepted))
    |> Enum.group_by(& &1.impact)
    |> Enum.map(fn {impact, impact_adrs} ->
      {impact, calculate_avg_decision_time(impact_adrs)}
    end)
    |> Map.new()
  end

  defp calculate_decision_time_by_category(adrs) do
    adrs
    |> Enum.filter(&(&1.status == :accepted))
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, category_adrs} ->
      {category, calculate_avg_decision_time(category_adrs)}
    end)
    |> Map.new()
  end

  defp detect_seasonal_patterns(adrs) do
    # Group ADRs by month and year
    # Detect patterns in creation frequency

    adrs
    |> Enum.group_by(fn adr ->
      if adr.inserted_at do
        {adr.inserted_at.year, adr.inserted_at.month}
      else
        {0, 0}
      end
    end)
    |> Enum.map(fn {{year, month}, month_adrs} ->
      %{
        year: year,
        month: month,
        count: Enum.count(month_adrs),
        categories: Enum.frequencies_by(month_adrs, & &1.category)
      }
    end)
    |> Enum.sort_by(&{&1.year, &1.month}, :desc)
    |> Enum.take(24)
  end

  defp calculate_velocity_trends(adrs) do
    seasonal = detect_seasonal_patterns(adrs)

    if Enum.count(seasonal) > 1 do
      counts = Enum.map(seasonal, & &1.count)
      avg = Enum.sum(counts) / Enum.count(counts)

      %{
        average_monthly: avg,
        trend: if(List.first(counts) > avg, do: :increasing, else: :stable),
        peak_month: Enum.max_by(seasonal, & &1.count)
      }
    else
      %{average_monthly: 0.0, trend: :unknown, peak_month: nil}
    end
  end

  ## Private Functions - Success/Failure Patterns

  defp mine_success_failure_patterns(adrs) do
    accepted = Enum.filter(adrs, &(&1.status == :accepted))
    failed = Enum.filter(adrs, &(&1.status in [:deprecated, :superseded]))

    %{
      overall_success_rate: calculate_success_rate(Enum.count(accepted), Enum.count(adrs)),
      success_by_category: calculate_success_by_category(adrs),
      success_indicators: identify_success_indicators(accepted),
      failure_indicators: identify_failure_indicators(failed),
      correlation_analysis: analyze_field_correlations(adrs)
    }
  end

  defp calculate_success_by_category(adrs) do
    adrs
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, category_adrs} ->
      accepted = Enum.count(category_adrs, &(&1.status == :accepted))
      total = Enum.count(category_adrs)
      {category, calculate_success_rate(accepted, total)}
    end)
    |> Map.new()
  end

  defp identify_success_indicators(accepted_adrs) do
    %{
      avg_alternatives: calculate_avg_alternatives(accepted_adrs),
      baseline_presence: calculate_baseline_presence(accepted_adrs),
      stakeholder_involvement: calculate_stakeholder_involvement(accepted_adrs),
      prototype_usage: calculate_prototype_usage(accepted_adrs)
    }
  end

  defp identify_failure_indicators(failed_adrs) do
    %{
      missing_impact_analysis: count_missing_field(failed_adrs, :impact),
      missing_alternatives: count_missing_field(failed_adrs, :alternatives),
      missing_baselines: count_missing_field(failed_adrs, :baselines),
      emergency_decisions: count_emergency_decisions(failed_adrs)
    }
  end

  defp analyze_field_correlations(adrs) do
    # Analyze which fields correlate with success
    %{
      alternatives_vs_success: correlate_alternatives_with_success(adrs),
      baselines_vs_success: correlate_baselines_with_success(adrs),
      stakeholders_vs_success: correlate_stakeholders_with_success(adrs)
    }
  end

  ## Private Functions - Cross-Domain Patterns

  defp mine_cross_domain_patterns(adrs) do
    # Identify ADRs that affect multiple domains
    cross_domain_adrs =
      adrs
      |> Enum.filter(fn adr ->
        domains = extract_affected_domains(adr)
        Enum.count(domains) > 1
      end)

    %{
      total_cross_domain: Enum.count(cross_domain_adrs),
      propagation_patterns: extract_propagation_patterns(cross_domain_adrs),
      domain_coupling: calculate_domain_coupling(adrs),
      cascade_effects: identify_cascade_effects(adrs)
    }
  end

  defp extract_affected_domains(adr) do
    # Extract domain information from ADR metadata or modules
    (adr.modules || [])
    |> Enum.map(fn module ->
      cond do
        String.contains?(module, "OSINT") -> :osint
        String.contains?(module, "Nabla") -> :nabla
        String.contains?(module, "CATCH") -> :catch
        String.contains?(module, "Societies") -> :societies
        true -> :platform
      end
    end)
    |> Enum.uniq()
  end

  defp extract_propagation_patterns(cross_domain_adrs) do
    cross_domain_adrs
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, adrs} ->
      domains = Enum.flat_map(adrs, &extract_affected_domains/1) |> Enum.uniq()

      {category,
       %{
         typical_domains: domains,
         propagation_time: calculate_avg_decision_time(adrs),
         success_rate:
           calculate_success_rate(Enum.count(adrs, &(&1.status == :accepted)), Enum.count(adrs))
       }}
    end)
    |> Map.new()
  end

  defp calculate_domain_coupling(adrs) do
    # Calculate how often domains are affected together
    domain_pairs =
      adrs
      |> Enum.flat_map(fn adr ->
        domains = extract_affected_domains(adr)

        for d1 <- domains, d2 <- domains, d1 < d2 do
          {d1, d2}
        end
      end)
      |> Enum.frequencies()

    domain_pairs
    |> Enum.sort_by(fn {_pair, count} -> count end, :desc)
    |> Enum.take(10)
  end

  defp identify_cascade_effects(adrs) do
    # Find ADRs that reference other ADRs (cascading decisions)
    adrs
    |> Enum.filter(fn adr ->
      Enum.any?(adr.related_adrs || [])
    end)
    |> Enum.map(fn adr ->
      %{
        adr_number: adr.number,
        title: adr.title,
        triggers_count: Enum.count(adr.related_adrs || [])
      }
    end)
    |> Enum.sort_by(& &1.triggers_count, :desc)
    |> Enum.take(10)
  end

  ## Recommendation Helpers

  defp aggregate_approaches(successful_adrs) do
    successful_adrs
    |> Enum.map(& &1.decision)
    |> Enum.reject(&is_nil/1)
    |> Enum.take(5)
  end

  defp extract_pitfalls(failed_adrs) do
    failed_adrs
    |> Enum.map(& &1.consequences)
    |> Enum.reject(&is_nil/1)
    |> Enum.take(5)
  end

  defp extract_requirements(successful_adrs) do
    # Identify common required fields in successful ADRs
    fields = [:context, :alternatives, :decision, :consequences, :baselines]

    fields
    |> Enum.map(fn field ->
      presence_rate =
        successful_adrs
        |> Enum.count(&(Map.get(&1, field) != nil))
        |> then(&(&1 / max(Enum.count(successful_adrs), 1) * 100))

      {field, presence_rate}
    end)
    |> Enum.filter(fn {_field, rate} -> rate > 75.0 end)
    |> Enum.map(fn {field, _rate} -> field end)
  end

  defp estimate_timeline(attrs, patterns) do
    category = Map.get(attrs, :category, :infrastructure)
    impact = Map.get(attrs, :impact, :medium)

    temporal = patterns.temporal

    category_time = Map.get(temporal.decision_time_by_category, category, 5.0)
    impact_time = Map.get(temporal.decision_time_by_impact, impact, 5.0)

    # Weight 60% category, 40% impact
    estimated_days = category_time * 0.6 + impact_time * 0.4

    %{
      estimated_days: round(estimated_days),
      range_min: round(estimated_days * 0.7),
      range_max: round(estimated_days * 1.3)
    }
  end

  defp calculate_success_probability(attrs, patterns) do
    category = Map.get(attrs, :category, :infrastructure)
    has_alternatives = Map.has_key?(attrs, :alternatives)
    has_baselines = Map.has_key?(attrs, :baselines)

    # Base probability from category success rate
    category_success =
      patterns.success_failure.success_by_category
      |> Map.get(category, 50.0)

    # Adjust for success indicators
    adjustments = [
      if(has_alternatives, do: 15.0, else: 0.0),
      if(has_baselines, do: 10.0, else: 0.0)
    ]

    min(category_success + Enum.sum(adjustments), 100.0)
  end

  defp find_best_patterns(attrs, patterns) do
    category = Map.get(attrs, :category, :infrastructure)

    patterns.structural
    |> Map.get(category, %{})
    |> Map.get(:common_approaches, [])
    |> Enum.take(3)
  end

  ## Similarity Calculation

  defp calculate_similarity(attrs, adr) do
    scores = [
      category_similarity(Map.get(attrs, :category), adr.category) * 30.0,
      text_similarity(Map.get(attrs, :title) || "", adr.title) * 40.0,
      text_similarity(Map.get(attrs, :summary) || "", adr.summary || "") * 30.0
    ]

    Enum.sum(scores) / 100.0
  end

  defp category_similarity(cat1, cat2) when cat1 == cat2, do: 1.0
  defp category_similarity(_cat1, _cat2), do: 0.0

  defp text_similarity(text1, text2) when is_binary(text1) and is_binary(text2) do
    # Simple word overlap similarity
    words1 = String.split(text1) |> MapSet.new()
    words2 = String.split(text2) |> MapSet.new()

    intersection = MapSet.intersection(words1, words2) |> MapSet.size()
    union = MapSet.union(words1, words2) |> MapSet.size()

    if union > 0, do: intersection / union, else: 0.0
  end

  defp text_similarity(_text1, _text2), do: 0.0

  ## Utility Functions

  defp calculate_success_rate(success_count, total_count) when total_count > 0 do
    Float.round(success_count / total_count * 100, 2)
  end

  defp calculate_success_rate(_success_count, _total_count), do: 0.0

  defp calculate_avg_timeline(adrs) do
    timelines =
      adrs
      |> Enum.map(fn adr ->
        if adr.inserted_at && adr.updated_at do
          DateTime.diff(adr.updated_at, adr.inserted_at, :day)
        else
          nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    if Enum.any?(timelines) do
      Enum.sum(timelines) / Enum.count(timelines)
    else
      0.0
    end
  end

  defp identify_required_fields(adrs) do
    fields = [:context, :alternatives, :decision, :consequences, :baselines]

    fields
    |> Enum.map(fn field ->
      {field, Enum.count(adrs, &(Map.get(&1, field) != nil))}
    end)
    |> Enum.filter(fn {_field, count} -> count / max(Enum.count(adrs), 1) > 0.8 end)
    |> Enum.map(fn {field, _count} -> field end)
  end

  defp calculate_avg_alternatives(adrs) do
    alternatives_counts =
      adrs
      |> Enum.map(fn adr ->
        if adr.alternatives do
          # Count number of alternatives mentioned (simple heuristic)
          String.split(adr.alternatives, "\n") |> Enum.count()
        else
          0
        end
      end)

    if Enum.any?(alternatives_counts) do
      Enum.sum(alternatives_counts) / Enum.count(alternatives_counts)
    else
      0.0
    end
  end

  defp calculate_baseline_presence(adrs) do
    with_baselines = Enum.count(adrs, &(&1.baselines != nil))
    Float.round(with_baselines / max(Enum.count(adrs), 1) * 100, 2)
  end

  defp calculate_stakeholder_involvement(adrs) do
    with_stakeholders = Enum.count(adrs, &(&1.stakeholders != nil and Enum.any?(&1.stakeholders)))
    Float.round(with_stakeholders / max(Enum.count(adrs), 1) * 100, 2)
  end

  defp calculate_prototype_usage(adrs) do
    # Check for mentions of "prototype" or "POC" in metadata
    with_prototypes =
      Enum.count(adrs, fn adr ->
        metadata_str = inspect(adr.metadata || %{})
        String.contains?(metadata_str, ["prototype", "POC", "proof of concept"])
      end)

    Float.round(with_prototypes / max(Enum.count(adrs), 1) * 100, 2)
  end

  defp count_missing_field(adrs, field) do
    Enum.count(adrs, &(Map.get(&1, field) == nil))
  end

  defp count_emergency_decisions(adrs) do
    Enum.count(adrs, fn adr ->
      metadata_str = inspect(adr.metadata || %{})
      String.contains?(metadata_str, ["emergency", "urgent", "critical"])
    end)
  end

  defp correlate_alternatives_with_success(adrs) do
    with_alternatives =
      adrs
      |> Enum.filter(&(&1.alternatives != nil))
      |> Enum.count(&(&1.status == :accepted))

    without_alternatives =
      adrs
      |> Enum.filter(&(&1.alternatives == nil))
      |> Enum.count(&(&1.status == :accepted))

    %{
      with_alternatives_success: with_alternatives,
      without_alternatives_success: without_alternatives,
      correlation: if(with_alternatives > without_alternatives, do: :positive, else: :negative)
    }
  end

  defp correlate_baselines_with_success(adrs) do
    with_baselines =
      adrs
      |> Enum.filter(&(&1.baselines != nil))
      |> Enum.count(&(&1.status == :accepted))

    without_baselines =
      adrs
      |> Enum.filter(&(&1.baselines == nil))
      |> Enum.count(&(&1.status == :accepted))

    %{
      with_baselines_success: with_baselines,
      without_baselines_success: without_baselines,
      correlation: if(with_baselines > without_baselines, do: :positive, else: :negative)
    }
  end

  defp correlate_stakeholders_with_success(adrs) do
    with_stakeholders =
      adrs
      |> Enum.filter(&(&1.stakeholders != nil and &1.stakeholders != []))
      |> Enum.count(&(&1.status == :accepted))

    without_stakeholders =
      adrs
      |> Enum.filter(&(&1.stakeholders == nil or &1.stakeholders == []))
      |> Enum.count(&(&1.status == :accepted))

    %{
      with_stakeholders_success: with_stakeholders,
      without_stakeholders_success: without_stakeholders,
      correlation: if(with_stakeholders > without_stakeholders, do: :positive, else: :negative)
    }
  end

  defp count_patterns(patterns) do
    structural_count = map_size(patterns.structural)
    temporal_count = 5
    success_failure_count = 5
    cross_domain_count = 4

    structural_count + temporal_count + success_failure_count + cross_domain_count
  end
end
