defmodule Sparkline.Analysis.ViralityScorerVersioned do
  @moduledoc """
  Version-aware virality scorer that routes to the appropriate implementation.

  This module provides:
  - Transparent version routing
  - Shadow mode operation (dual scoring)
  - Monitoring integration
  - Backwards compatibility

  Usage:
    # Uses configured version (v1 by default)
    ViralityScorerVersioned.score(modality_expressions)

    # Force specific version
    ViralityScorerVersioned.score(modality_expressions, version: :v2)

    # Shadow mode (scores with both, returns configured version)
    ViralityScorerVersioned.score(modality_expressions, shadow: true)
  """

  require Logger

  alias Sparkline.Analysis.{ViralityScorer, ViralityScorerConfig, ViralityScorerV2}

  @doc """
  Scores viral potential using the configured version.

  Options:
    - version: :v1 | :v2 - Force specific version
    - shadow: boolean - Run both versions, log difference, return configured version
    - log_monitoring: boolean - Enable monitoring logs (V2 only)
  """
  @spec score(map() | list() | nil, keyword()) :: map()
  def score(modality_expressions, opts \\ []) do
    version = Keyword.get(opts, :version, ViralityScorerConfig.get_version())
    shadow = Keyword.get(opts, :shadow, false)

    if shadow do
      score_shadow_mode(modality_expressions, version, opts)
    else
      score_single_version(modality_expressions, version, opts)
    end
  end

  @doc """
  Scores viral potential from trait profile using configured version.
  """
  @spec score_from_traits(map(), keyword()) :: map()
  def score_from_traits(trait_profile, opts \\ []) do
    version = Keyword.get(opts, :version, ViralityScorerConfig.get_version())
    shadow = Keyword.get(opts, :shadow, false)

    if shadow do
      score_from_traits_shadow_mode(trait_profile, version, opts)
    else
      case version do
        :v1 -> ViralityScorer.score_from_traits(trait_profile)
        :v2 -> ViralityScorerV2.score_from_traits(trait_profile, opts)
        _ -> ViralityScorer.score_from_traits(trait_profile)
      end
    end
  end

  @doc """
  Generates insights using the appropriate version's logic.
  """
  @spec generate_insights(map() | nil, keyword()) :: list(String.t())
  def generate_insights(virality_result, _opts \\ []) do
    # Check which version generated this result
    version = Map.get(virality_result, :version)

    case version do
      "viral_potential_v2" -> ViralityScorerV2.generate_insights(virality_result)
      _ -> ViralityScorer.generate_insights(virality_result)
    end
  end

  @doc """
  Gets the current configuration and version info.
  """
  @spec get_info() :: map()
  def get_info do
    config = ViralityScorerConfig.get_config()

    Map.merge(config, %{
      module: __MODULE__,
      v1_module: ViralityScorer,
      v2_module: ViralityScorerV2,
      shadow_mode_available: true
    })
  end

  # Private functions

  defp score_single_version(modality_expressions, version, opts) do
    case version do
      :v1 ->
        ViralityScorer.score(modality_expressions)

      :v2 ->
        ViralityScorerV2.score(modality_expressions, opts)

      _ ->
        Logger.warning(
          "[ViralityScorerVersioned] Unknown version #{inspect(version)}, falling back to v1"
        )

        ViralityScorer.score(modality_expressions)
    end
  end

  defp score_shadow_mode(modality_expressions, primary_version, opts) do
    # Score with both versions
    v1_result = ViralityScorer.score(modality_expressions)
    v2_result = ViralityScorerV2.score(modality_expressions, opts)

    # Calculate differences
    viral_diff = abs(v1_result.viral_potential - v2_result.viral_potential)
    percentage_diff = Float.round(viral_diff / max(v1_result.viral_potential, 0.001) * 100, 1)

    # Log comparison
    log_shadow_comparison(v1_result, v2_result, viral_diff, percentage_diff)

    # Check for excessive divergence
    if viral_diff > 0.2 do
      Logger.warning("[ViralityScorerVersioned] Large divergence in shadow mode: #{viral_diff}")
    end

    # Return the primary version's result with shadow metadata
    primary_result =
      case primary_version do
        :v1 -> v1_result
        :v2 -> v2_result
        _ -> v1_result
      end

    Map.put(primary_result, :_shadow_mode, %{
      primary_version: primary_version,
      v1_score: v1_result.viral_potential,
      v2_score: v2_result.viral_potential,
      difference: Float.round(viral_diff, 3),
      percentage_diff: percentage_diff
    })
  end

  defp score_from_traits_shadow_mode(trait_profile, primary_version, opts) do
    # Score with both versions
    v1_result = ViralityScorer.score_from_traits(trait_profile)
    v2_result = ViralityScorerV2.score_from_traits(trait_profile, opts)

    # Calculate differences
    viral_diff = abs(v1_result.viral_potential - v2_result.viral_potential)
    percentage_diff = Float.round(viral_diff / max(v1_result.viral_potential, 0.001) * 100, 1)

    # Log comparison
    log_shadow_comparison(v1_result, v2_result, viral_diff, percentage_diff)

    # Return the primary version's result with shadow metadata
    primary_result =
      case primary_version do
        :v1 -> v1_result
        :v2 -> v2_result
        _ -> v1_result
      end

    Map.put(primary_result, :_shadow_mode, %{
      primary_version: primary_version,
      v1_score: v1_result.viral_potential,
      v2_score: v2_result.viral_potential,
      difference: Float.round(viral_diff, 3),
      percentage_diff: percentage_diff
    })
  end

  defp log_shadow_comparison(v1_result, v2_result, viral_diff, percentage_diff) do
    Logger.debug("""
    [ViralityScorerVersioned] Shadow mode comparison:
      V1 score: #{v1_result.viral_potential}
      V2 score: #{v2_result.viral_potential}
      Difference: #{viral_diff} (#{percentage_diff}%)
      V2 metrics: density=#{Map.get(v2_result, :signal_density, "N/A")},
                  coherence=#{Map.get(v2_result, :coherence_factor, "N/A")},
                  confidence=#{Map.get(v2_result, :confidence_multiplier, "N/A")}
    """)
  end
end
