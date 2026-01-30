defmodule PrismaticSuppression.Detector do
  @moduledoc """
  Suppression Detection Engine.

  Identifies patterns indicating epistemic suppression is occurring within
  a system. This module performs DETECTION only - it cannot and does not
  perform any actual suppression operations.

  ## Detection Capabilities

  - **Hidden Alternative Detection**: Identifies alternatives that have been
    made less visible or accessible
  - **Missing Bifurcation Identification**: Detects expected bifurcations
    that are absent from the visible epistemic space
  - **Visibility Asymmetry Analysis**: Analyzes differential visibility
    between competing interpretations
  - **Narrative Monopoly Detection**: Identifies single-interpretation dominance

  ## Detection Process

  1. System intake and normalization
  2. Structural analysis
  3. Pattern matching against known suppression signatures
  4. Evidence collection and confidence scoring
  5. Recommendation generation

  ## Integration

  Integrates with:
  - `PrismaticBifurcation` for bifurcation state analysis
  - `PrismaticBlackboard` for shared epistemic state
  - `PrismaticDeduction` for logical consistency checking

  """

  require Logger

  alias PrismaticSuppression.DetectionCache

  @type system :: map()
  @type detection_opts :: keyword()
  @type detection_result :: PrismaticSuppression.detection_result()
  @type suppression_pattern :: PrismaticSuppression.suppression_pattern()

  # Known suppression pattern signatures
  @suppression_signatures [
    :visibility_reduction,
    :alternative_hiding,
    :narrative_monopoly,
    :bifurcation_erasure,
    :plurality_collapse,
    :normalization_pressure,
    :overton_manipulation,
    :consensus_manufacturing
  ]

  @doc """
  Detects suppression patterns in the given epistemic system.

  ## Parameters
  - `system` - The epistemic system to analyze
  - `opts` - Detection options:
    - `:depth` - Analysis depth (:surface, :standard, :deep)
    - `:focus` - Specific patterns to check (default: all)
    - `:threshold` - Confidence threshold (default: 0.5)
    - `:use_cache` - Use cached results if available (default: true)

  ## Returns
  `{:ok, detection_result}` with patterns, evidence, and recommendations.

  ## Examples

      {:ok, result} = Detector.detect(system, depth: :deep)

  """
  @spec detect(system(), detection_opts()) :: {:ok, detection_result()} | {:error, term()}
  def detect(system, opts \\ []) do
    depth = Keyword.get(opts, :depth, :standard)
    focus = Keyword.get(opts, :focus, :all)
    threshold = Keyword.get(opts, :threshold, 0.5)
    use_cache = Keyword.get(opts, :use_cache, true)

    cache_key = compute_cache_key(system, opts)

    case maybe_get_cached(cache_key, use_cache) do
      {:ok, cached} ->
        {:ok, cached}

      :miss ->
        with {:ok, normalized} <- normalize_system(system),
             {:ok, structural} <- analyze_structure(normalized, depth),
             {:ok, patterns} <- detect_patterns(structural, focus, depth),
             {:ok, filtered} <- filter_by_threshold(patterns, threshold),
             {:ok, evidence} <- collect_evidence(filtered, normalized),
             {:ok, recommendations} <- generate_recommendations(filtered, evidence) do
          result = %{
            suppression_detected: length(filtered) > 0,
            patterns: filtered,
            confidence: calculate_overall_confidence(filtered),
            evidence: evidence,
            recommendations: recommendations,
            metadata: %{
              depth: depth,
              focus: focus,
              threshold: threshold,
              analyzed_at: DateTime.utc_now()
            }
          }

          maybe_cache_result(cache_key, result, use_cache)
          {:ok, result}
        end
    end
  end

  @doc """
  Detects hidden alternatives within the epistemic system.

  Identifies alternatives that exist but have reduced visibility
  compared to their expected prominence.

  ## Parameters
  - `system` - The epistemic system to analyze
  - `opts` - Detection options

  ## Returns
  List of hidden alternative patterns detected.

  """
  @spec detect_hidden_alternatives(system(), detection_opts()) ::
          {:ok, [suppression_pattern()]} | {:error, term()}
  def detect_hidden_alternatives(system, opts \\ []) do
    with {:ok, normalized} <- normalize_system(system),
         {:ok, alternatives} <- extract_alternatives(normalized),
         {:ok, visibility_map} <- compute_visibility_map(alternatives),
         {:ok, hidden} <- identify_hidden(alternatives, visibility_map, opts) do
      patterns =
        Enum.map(hidden, fn alt ->
          %{
            type: :alternative_hiding,
            severity: calculate_hiding_severity(alt, visibility_map),
            affected_bifurcations: alt.related_bifurcations,
            mechanism: "Visibility reduction below expected threshold",
            indicators: build_hiding_indicators(alt, visibility_map)
          }
        end)

      {:ok, patterns}
    end
  end

  @doc """
  Identifies missing bifurcations that should exist but are absent.

  Analyzes the epistemic structure to find expected decision points
  or interpretation branches that are not present.

  ## Parameters
  - `system` - The epistemic system to analyze
  - `opts` - Detection options

  ## Returns
  List of missing bifurcation patterns.

  """
  @spec identify_missing_bifurcations(system(), detection_opts()) ::
          {:ok, [suppression_pattern()]} | {:error, term()}
  def identify_missing_bifurcations(system, _opts \\ []) do
    with {:ok, normalized} <- normalize_system(system),
         {:ok, expected} <- compute_expected_bifurcations(normalized),
         {:ok, actual} <- extract_actual_bifurcations(normalized),
         {:ok, missing} <- find_missing(expected, actual) do
      patterns =
        Enum.map(missing, fn bifurcation ->
          %{
            type: :bifurcation_erasure,
            severity: calculate_erasure_severity(bifurcation),
            affected_bifurcations: [bifurcation.id],
            mechanism: "Expected bifurcation point absent from visible structure",
            indicators: build_erasure_indicators(bifurcation)
          }
        end)

      {:ok, patterns}
    end
  end

  @doc """
  Analyzes visibility asymmetry between competing interpretations.

  Detects when certain viewpoints receive disproportionate visibility
  compared to equally valid alternatives.

  ## Parameters
  - `system` - The epistemic system to analyze
  - `opts` - Analysis options

  ## Returns
  Visibility asymmetry analysis with patterns and metrics.

  """
  @spec analyze_visibility_asymmetry(system(), detection_opts()) ::
          {:ok, map()} | {:error, term()}
  def analyze_visibility_asymmetry(system, _opts \\ []) do
    with {:ok, normalized} <- normalize_system(system),
         {:ok, interpretations} <- extract_interpretations(normalized),
         {:ok, visibility_scores} <- compute_visibility_scores(interpretations),
         {:ok, expected_distribution} <- compute_expected_distribution(interpretations),
         {:ok, asymmetry} <- calculate_asymmetry(visibility_scores, expected_distribution) do
      patterns =
        asymmetry.asymmetric_pairs
        |> Enum.filter(fn pair -> pair.asymmetry_score > 0.3 end)
        |> Enum.map(fn pair ->
          %{
            type: :visibility_reduction,
            severity: asymmetry_to_severity(pair.asymmetry_score),
            affected_bifurcations: pair.affected_bifurcations,
            mechanism: "Disproportionate visibility between equally valid interpretations",
            indicators: build_asymmetry_indicators(pair)
          }
        end)

      {:ok,
       %{
         patterns: patterns,
         overall_asymmetry: asymmetry.overall_score,
         distribution_actual: visibility_scores,
         distribution_expected: expected_distribution,
         gini_coefficient: asymmetry.gini_coefficient
       }}
    end
  end

  @doc """
  Detects narrative monopoly patterns.

  Identifies when a single interpretation or narrative dominates
  to the exclusion of valid alternatives.

  ## Parameters
  - `system` - The epistemic system to analyze
  - `opts` - Detection options

  ## Returns
  Narrative monopoly detection results.

  """
  @spec detect_narrative_monopoly(system(), detection_opts()) ::
          {:ok, map()} | {:error, term()}
  def detect_narrative_monopoly(system, opts \\ []) do
    monopoly_threshold = Keyword.get(opts, :monopoly_threshold, 0.7)

    with {:ok, normalized} <- normalize_system(system),
         {:ok, narratives} <- extract_narratives(normalized),
         {:ok, dominance_map} <- compute_dominance_map(narratives),
         {:ok, monopolies} <- identify_monopolies(dominance_map, monopoly_threshold) do
      patterns =
        Enum.map(monopolies, fn monopoly ->
          %{
            type: :narrative_monopoly,
            severity: monopoly_to_severity(monopoly.dominance_score),
            affected_bifurcations: monopoly.suppressed_alternatives,
            mechanism: "Single narrative dominates epistemic space",
            indicators: build_monopoly_indicators(monopoly)
          }
        end)

      {:ok,
       %{
         patterns: patterns,
         monopoly_detected: length(monopolies) > 0,
         dominant_narratives: Enum.map(monopolies, & &1.narrative_id),
         concentration_index: calculate_concentration_index(dominance_map),
         plurality_score: 1.0 - calculate_concentration_index(dominance_map)
       }}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp normalize_system(system) when is_map(system) do
    normalized = %{
      id: Map.get(system, :id, generate_system_id()),
      bifurcations: Map.get(system, :bifurcations, []),
      interpretations: Map.get(system, :interpretations, []),
      narratives: Map.get(system, :narratives, []),
      alternatives: Map.get(system, :alternatives, []),
      visibility_data: Map.get(system, :visibility_data, %{}),
      metadata: Map.get(system, :metadata, %{}),
      normalized_at: DateTime.utc_now()
    }

    {:ok, normalized}
  end

  defp normalize_system(_), do: {:error, :invalid_system_format}

  defp analyze_structure(system, depth) do
    analysis = %{
      bifurcation_count: length(system.bifurcations),
      interpretation_count: length(system.interpretations),
      narrative_count: length(system.narratives),
      alternative_count: length(system.alternatives),
      connectivity: analyze_connectivity(system),
      depth_metrics: compute_depth_metrics(system, depth)
    }

    {:ok, analysis}
  end

  defp detect_patterns(structural, :all, depth) do
    detect_patterns(structural, @suppression_signatures, depth)
  end

  defp detect_patterns(structural, focus, depth) when is_list(focus) do
    patterns =
      focus
      |> Enum.flat_map(fn pattern_type ->
        detect_pattern_type(structural, pattern_type, depth)
      end)

    {:ok, patterns}
  end

  defp detect_pattern_type(structural, :visibility_reduction, depth) do
    if structural.connectivity.visibility_variance > 0.3 do
      [
        %{
          type: :visibility_reduction,
          severity: variance_to_severity(structural.connectivity.visibility_variance),
          affected_bifurcations: [],
          mechanism: "High visibility variance detected",
          indicators: [
            %{
              signal: "visibility_variance",
              weight: 0.8,
              context: %{value: structural.connectivity.visibility_variance, depth: depth}
            }
          ],
          confidence: min(structural.connectivity.visibility_variance * 1.5, 0.95)
        }
      ]
    else
      []
    end
  end

  defp detect_pattern_type(structural, :alternative_hiding, _depth) do
    if structural.alternative_count < structural.interpretation_count / 2 do
      [
        %{
          type: :alternative_hiding,
          severity: :moderate,
          affected_bifurcations: [],
          mechanism: "Low alternative-to-interpretation ratio",
          indicators: [
            %{
              signal: "alternative_ratio",
              weight: 0.7,
              context: %{
                alternatives: structural.alternative_count,
                interpretations: structural.interpretation_count
              }
            }
          ],
          confidence: 0.6
        }
      ]
    else
      []
    end
  end

  defp detect_pattern_type(structural, :narrative_monopoly, _depth) do
    if structural.narrative_count == 1 and structural.interpretation_count > 2 do
      [
        %{
          type: :narrative_monopoly,
          severity: :high,
          affected_bifurcations: [],
          mechanism: "Single narrative with multiple suppressed interpretations",
          indicators: [
            %{
              signal: "narrative_dominance",
              weight: 0.9,
              context: %{
                narratives: structural.narrative_count,
                interpretations: structural.interpretation_count
              }
            }
          ],
          confidence: 0.85
        }
      ]
    else
      []
    end
  end

  defp detect_pattern_type(structural, :bifurcation_erasure, _depth) do
    expected = max(structural.interpretation_count - 1, 0)

    if structural.bifurcation_count < expected * 0.5 do
      [
        %{
          type: :bifurcation_erasure,
          severity: :high,
          affected_bifurcations: [],
          mechanism: "Fewer bifurcations than expected for interpretation count",
          indicators: [
            %{
              signal: "bifurcation_deficit",
              weight: 0.85,
              context: %{
                actual: structural.bifurcation_count,
                expected: expected
              }
            }
          ],
          confidence: 0.75
        }
      ]
    else
      []
    end
  end

  defp detect_pattern_type(structural, :plurality_collapse, _depth) do
    if structural.depth_metrics.diversity_index < 0.3 do
      [
        %{
          type: :plurality_collapse,
          severity: :critical,
          affected_bifurcations: [],
          mechanism: "Diversity index below healthy threshold",
          indicators: [
            %{
              signal: "diversity_collapse",
              weight: 0.95,
              context: %{
                diversity_index: structural.depth_metrics.diversity_index,
                threshold: 0.3
              }
            }
          ],
          confidence: 0.9
        }
      ]
    else
      []
    end
  end

  defp detect_pattern_type(_structural, _pattern_type, _depth), do: []

  defp filter_by_threshold(patterns, threshold) do
    filtered =
      patterns
      |> Enum.filter(fn pattern ->
        Map.get(pattern, :confidence, 0.0) >= threshold
      end)

    {:ok, filtered}
  end

  defp collect_evidence(patterns, _system) do
    evidence =
      patterns
      |> Enum.flat_map(fn pattern ->
        pattern.indicators
        |> Enum.map(fn indicator ->
          %{
            source: "#{pattern.type}:#{indicator.signal}",
            timestamp: DateTime.utc_now(),
            data: indicator.context,
            confidence: indicator.weight * Map.get(pattern, :confidence, 0.5)
          }
        end)
      end)

    {:ok, evidence}
  end

  defp generate_recommendations(patterns, _evidence) do
    recommendations =
      patterns
      |> Enum.flat_map(fn pattern ->
        case pattern.type do
          :visibility_reduction ->
            [
              %{
                action: :increase_visibility,
                priority: severity_to_priority(pattern.severity),
                description: "Increase visibility of suppressed alternatives",
                implementation: PrismaticSuppression.Countermeasures.VisibilityRestorer
              }
            ]

          :narrative_monopoly ->
            [
              %{
                action: :diversify_narratives,
                priority: :high,
                description: "Introduce alternative narrative perspectives",
                implementation: PrismaticSuppression.Countermeasures.NarrativeDiversifier
              },
              %{
                action: :audit_dominance,
                priority: :medium,
                description: "Audit narrative dominance mechanisms",
                implementation: PrismaticSuppression.Audit
              }
            ]

          :bifurcation_erasure ->
            [
              %{
                action: :restore_bifurcations,
                priority: :critical,
                description: "Investigate and restore missing bifurcation points",
                implementation: PrismaticSuppression.Countermeasures.BifurcationRestorer
              }
            ]

          :plurality_collapse ->
            [
              %{
                action: :emergency_diversity_intervention,
                priority: :critical,
                description: "Emergency intervention to restore epistemic plurality",
                implementation: PrismaticSuppression.Countermeasures.PluralityRestorer
              }
            ]

          _ ->
            [
              %{
                action: :investigate,
                priority: :medium,
                description: "Investigate detected suppression pattern",
                implementation: PrismaticSuppression.Audit
              }
            ]
        end
      end)

    {:ok, recommendations}
  end

  defp calculate_overall_confidence(patterns) when patterns == [], do: 0.0

  defp calculate_overall_confidence(patterns) do
    patterns
    |> Enum.map(&Map.get(&1, :confidence, 0.0))
    |> Enum.max()
  end

  # Helper functions

  defp generate_system_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp analyze_connectivity(system) do
    bifurcation_count = length(system.bifurcations)

    %{
      bifurcation_density:
        if(bifurcation_count > 0, do: bifurcation_count / max(length(system.interpretations), 1), else: 0.0),
      visibility_variance: calculate_visibility_variance(system.visibility_data),
      connection_strength: 0.5
    }
  end

  defp calculate_visibility_variance(visibility_data) when map_size(visibility_data) == 0, do: 0.0

  defp calculate_visibility_variance(visibility_data) do
    values = Map.values(visibility_data)

    if length(values) > 1 do
      mean = Enum.sum(values) / length(values)

      variance =
        values
        |> Enum.map(fn v -> (v - mean) * (v - mean) end)
        |> Enum.sum()
        |> Kernel./(length(values))

      :math.sqrt(variance)
    else
      0.0
    end
  end

  defp compute_depth_metrics(system, _depth) do
    interpretation_count = length(system.interpretations)

    diversity_index =
      if interpretation_count > 1 do
        # Simpson's diversity index approximation
        1.0 - 1.0 / interpretation_count
      else
        0.0
      end

    %{
      diversity_index: diversity_index,
      depth_score: min(interpretation_count / 10.0, 1.0)
    }
  end

  defp variance_to_severity(variance) when variance > 0.7, do: :critical
  defp variance_to_severity(variance) when variance > 0.5, do: :high
  defp variance_to_severity(variance) when variance > 0.3, do: :moderate
  defp variance_to_severity(_), do: :low

  defp severity_to_priority(:critical), do: :critical
  defp severity_to_priority(:high), do: :high
  defp severity_to_priority(:moderate), do: :medium
  defp severity_to_priority(_), do: :low

  # Stub implementations for additional analysis functions

  defp extract_alternatives(system), do: {:ok, Map.get(system, :alternatives, [])}

  defp compute_visibility_map(alternatives) do
    {:ok, Map.new(alternatives, fn a -> {Map.get(a, :id), 0.5} end)}
  end

  defp identify_hidden(alternatives, visibility_map, opts) do
    threshold = Keyword.get(opts, :visibility_threshold, 0.3)

    hidden =
      alternatives
      |> Enum.filter(fn alt ->
        alt_id = Map.get(alt, :id)
        visibility = Map.get(visibility_map, alt_id, 0.5)
        visibility < threshold
      end)

    {:ok, hidden}
  end

  defp calculate_hiding_severity(alt, visibility_map) do
    alt_id = Map.get(alt, :id)
    visibility = Map.get(visibility_map, alt_id, 0.5)

    cond do
      visibility < 0.1 -> :critical
      visibility < 0.2 -> :high
      visibility < 0.3 -> :moderate
      true -> :low
    end
  end

  defp build_hiding_indicators(alt, visibility_map) do
    alt_id = Map.get(alt, :id)

    [
      %{
        signal: "low_visibility",
        weight: 0.8,
        context: %{
          alternative_id: alt_id,
          visibility: Map.get(visibility_map, alt_id, 0.0)
        }
      }
    ]
  end

  defp compute_expected_bifurcations(system) do
    # Expected bifurcations based on interpretation count
    count = length(system.interpretations)
    expected = for i <- 1..max(count - 1, 0), do: %{id: "expected_#{i}", type: :expected}
    {:ok, expected}
  end

  defp extract_actual_bifurcations(system), do: {:ok, system.bifurcations}

  defp find_missing(expected, actual) do
    actual_ids = MapSet.new(actual, fn item -> Map.get(item, :id) end)

    missing =
      expected
      |> Enum.reject(fn e -> MapSet.member?(actual_ids, Map.get(e, :id)) end)

    {:ok, missing}
  end

  defp calculate_erasure_severity(_bifurcation) do
    # All missing bifurcations are considered high severity
    :high
  end

  defp build_erasure_indicators(bifurcation) do
    [
      %{
        signal: "missing_bifurcation",
        weight: 0.9,
        context: %{bifurcation_id: Map.get(bifurcation, :id)}
      }
    ]
  end

  defp extract_interpretations(system), do: {:ok, Map.get(system, :interpretations, [])}

  defp compute_visibility_scores(interpretations) do
    scores = Map.new(interpretations, fn i -> {Map.get(i, :id), Map.get(i, :visibility, 0.5)} end)
    {:ok, scores}
  end

  defp compute_expected_distribution(interpretations) do
    count = length(interpretations)
    equal_share = if count > 0, do: 1.0 / count, else: 0.0
    expected = Map.new(interpretations, fn i -> {Map.get(i, :id), equal_share} end)
    {:ok, expected}
  end

  defp calculate_asymmetry(actual, expected) do
    pairs =
      for {id1, v1} <- actual, {id2, v2} <- actual, id1 < id2 do
        expected_v1 = Map.get(expected, id1, 0.5)
        expected_v2 = Map.get(expected, id2, 0.5)
        asymmetry = abs(v1 / max(expected_v1, 0.01) - v2 / max(expected_v2, 0.01))

        %{
          interpretation_1: id1,
          interpretation_2: id2,
          asymmetry_score: min(asymmetry, 1.0),
          affected_bifurcations: []
        }
      end

    overall = if length(pairs) > 0, do: Enum.sum(Enum.map(pairs, & &1.asymmetry_score)) / length(pairs), else: 0.0

    gini = calculate_gini(Map.values(actual))

    {:ok,
     %{
       asymmetric_pairs: pairs,
       overall_score: overall,
       gini_coefficient: gini
     }}
  end

  defp calculate_gini([]), do: 0.0
  defp calculate_gini([_]), do: 0.0

  defp calculate_gini(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    mean = Enum.sum(sorted) / n

    if mean == 0 do
      0.0
    else
      numerator =
        sorted
        |> Enum.with_index(1)
        |> Enum.map(fn {v, i} -> (2 * i - n - 1) * v end)
        |> Enum.sum()

      numerator / (n * n * mean)
    end
  end

  defp asymmetry_to_severity(score) when score > 0.7, do: :critical
  defp asymmetry_to_severity(score) when score > 0.5, do: :high
  defp asymmetry_to_severity(score) when score > 0.3, do: :moderate
  defp asymmetry_to_severity(_), do: :low

  defp build_asymmetry_indicators(pair) do
    [
      %{
        signal: "visibility_asymmetry",
        weight: pair.asymmetry_score,
        context: %{
          interpretation_1: pair.interpretation_1,
          interpretation_2: pair.interpretation_2
        }
      }
    ]
  end

  defp extract_narratives(system), do: {:ok, Map.get(system, :narratives, [])}

  defp compute_dominance_map(narratives) do
    total = Enum.sum(Enum.map(narratives, &Map.get(&1, :strength, 1.0)))

    map =
      narratives
      |> Enum.map(fn n ->
        strength = Map.get(n, :strength, 1.0)
        {Map.get(n, :id), %{narrative: n, dominance: strength / max(total, 1.0)}}
      end)
      |> Map.new()

    {:ok, map}
  end

  defp identify_monopolies(dominance_map, threshold) do
    monopolies =
      dominance_map
      |> Enum.filter(fn {_id, data} -> data.dominance >= threshold end)
      |> Enum.map(fn {id, data} ->
        %{
          narrative_id: id,
          dominance_score: data.dominance,
          suppressed_alternatives: find_suppressed(dominance_map, id)
        }
      end)

    {:ok, monopolies}
  end

  defp find_suppressed(dominance_map, dominant_id) do
    dominance_map
    |> Enum.reject(fn {id, _} -> id == dominant_id end)
    |> Enum.map(fn {id, _} -> id end)
  end

  defp monopoly_to_severity(score) when score > 0.9, do: :critical
  defp monopoly_to_severity(score) when score > 0.8, do: :high
  defp monopoly_to_severity(score) when score > 0.7, do: :moderate
  defp monopoly_to_severity(_), do: :low

  defp build_monopoly_indicators(monopoly) do
    [
      %{
        signal: "narrative_dominance",
        weight: monopoly.dominance_score,
        context: %{
          narrative_id: monopoly.narrative_id,
          suppressed_count: length(monopoly.suppressed_alternatives)
        }
      }
    ]
  end

  defp calculate_concentration_index(dominance_map) do
    values = Enum.map(dominance_map, fn {_, data} -> data.dominance end)

    # Herfindahl-Hirschman Index
    values
    |> Enum.map(fn v -> v * v end)
    |> Enum.sum()
  end

  defp compute_cache_key(system, opts) do
    data = :erlang.term_to_binary({system, opts})
    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
  end

  defp maybe_get_cached(_key, false), do: :miss

  defp maybe_get_cached(key, true) do
    case DetectionCache.get(key) do
      {:ok, result} -> {:ok, result}
      _ -> :miss
    end
  end

  defp maybe_cache_result(key, result, true) do
    DetectionCache.put(key, result)
  end

  defp maybe_cache_result(_key, _result, false), do: :ok
end
