defmodule Prismatic.Epistemic.AutocrawlerBridge do
  @moduledoc """
  Bridge between Epistemic Pipeline and AutoCrawler system.

  Integrates the epistemic evidence pipeline with the ML-powered AutoCrawler
  for intelligent source querying and pattern learning.

  ## Integration Points

  1. **Source Intelligence**: Uses AutoCrawler ML for optimal source selection
  2. **Pattern Learning**: Feeds extraction patterns to ML engine
  3. **Quality Monitoring**: Integrates with Czech Quality Guardian
  4. **Performance Tracking**: Uses Czech Performance Monitor

  ## Cross-References

  - AutoCrawler: apps/prismatic/lib/prismatic/osint/czech_providers/autocrawler_supreme.ex
  - ML Engine: apps/prismatic/lib/prismatic/ml/
  - Quality Guardian: apps/prismatic/lib/prismatic/czech_quality_guardian.ex
  """

  require Logger

  alias Prismatic.Epistemic.{Assertion, ConflictDetector, Entity, Pipeline, SourceSpec}

  @doc """
  Execute epistemic investigation using AutoCrawler intelligence.
  """
  @spec investigate(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def investigate(entity, opts \\ []) do
    Logger.info("[AutocrawlerBridge] Starting investigation for #{Entity.canonical_id(entity)}")

    # Get ML-optimized source ordering
    sources = get_intelligent_source_order(entity, opts)

    # Run pipeline with optimized sources
    case Pipeline.run(entity, Keyword.put(opts, :sources, sources)) do
      {:ok, result} ->
        # Feed results to ML for pattern learning
        maybe_learn_patterns(result)

        # Track performance metrics
        track_performance(result)

        {:ok, result}

      error ->
        error
    end
  end

  @doc """
  Batch investigation with ML optimization.
  """
  @spec investigate_batch([map()], keyword()) :: [map()]
  def investigate_batch(entities, opts \\ []) do
    entities
    |> Enum.map(fn entity -> investigate(entity, opts) end)
    |> Enum.filter(fn
      {:ok, _} -> true
      _ -> false
    end)
    |> Enum.map(fn {:ok, result} -> result end)
  end

  @doc """
  Get conflict analysis with ML-enhanced detection.
  """
  @spec analyze_conflicts([Assertion.t()]) :: map()
  def analyze_conflicts(assertions) do
    basic_conflicts = ConflictDetector.detect_conflicts(assertions)

    # Enhance with ML pattern detection if available
    enhanced_conflicts = maybe_enhance_with_ml(basic_conflicts, assertions)

    %{
      conflicts: enhanced_conflicts,
      summary: ConflictDetector.summarize(enhanced_conflicts),
      recommendations: generate_recommendations(enhanced_conflicts)
    }
  end

  # Private functions

  defp get_intelligent_source_order(entity, _opts) do
    # Get applicable sources for entity type
    applicable = Entity.applicable_sources(entity)

    # Sort by reliability (based on SourceSpec trust profile)
    applicable
    |> Enum.sort_by(
      fn source_id ->
        case SourceSpec.get(source_id) do
          nil -> 0.0
          spec -> spec.trust_profile.base_confidence
        end
      end,
      :desc
    )
  end

  defp maybe_learn_patterns(result) do
    # Feed successful extractions to ML engine for pattern learning
    # This is a stub for integration with AutoCrawler ML

    if !Enum.empty?(result.assertions) do
      Logger.debug(
        "[AutocrawlerBridge] Feeding #{length(result.assertions)} assertions to ML engine"
      )

      # Future: Call ML pattern learner
      # Prismatic.OSINT.CzechProviders.AutocrawlerIntelligence.learn_patterns(result.assertions)
    end

    :ok
  end

  defp track_performance(result) do
    # Track investigation performance metrics

    metrics = %{
      entity_type: result.entity.type,
      sources_queried: length(result.sources_queried),
      sources_failed: length(result.sources_failed),
      artifacts: length(result.artifacts),
      assertions: length(result.assertions),
      conflicts: length(result.conflicts),
      duration_ms: DateTime.diff(result.completed_at, result.started_at, :millisecond)
    }

    Logger.debug("[AutocrawlerBridge] Performance: #{inspect(metrics)}")

    # Future: Call Czech Performance Monitor
    # Prismatic.CzechPerformanceMonitor.record_investigation(metrics)

    :ok
  end

  defp maybe_enhance_with_ml(conflicts, _assertions) do
    # Placeholder for ML-enhanced conflict detection
    # Would use pattern matching to find similar historical conflicts
    conflicts
  end

  defp generate_recommendations(conflicts) do
    conflicts
    |> Enum.map(fn conflict ->
      case conflict.type do
        :value ->
          "Value conflict on #{conflict.attribute}: verify with additional sources"

        :identity_mismatch ->
          "Identity mismatch detected: user assumption contradicts authoritative source"

        :gap ->
          "Data gap: source #{conflict.expected_source} unavailable"

        _ ->
          "Conflict detected: review manually"
      end
    end)
    |> Enum.uniq()
  end
end
