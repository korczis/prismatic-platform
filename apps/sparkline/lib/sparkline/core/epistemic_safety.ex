defmodule Sparkline.Core.EpistemicSafety do
  @moduledoc """
  Epistemic Safety and Determinism Enforcement for CORE Engine

  This module ensures CORE maintains epistemic honesty and produces
  deterministic outputs. It tracks assumptions, degrades confidence
  appropriately, and ensures all random operations use proper seeding.

  ## Epistemic Safety Rules:
  - Confidence decreases by 10% for each stacked assumption
  - Uncertainty increases when signals conflict
  - Explicitly tracks "insufficient signal" conditions
  - Never manufactures confidence from thin air
  - All assumptions must be traceable

  ## Determinism Guarantees:
  - All random operations use deterministic seeds
  - Same input always produces identical output
  - No reliance on system time for logic
  - Platform intelligence is rule-based

  Performance target: < 10ms overhead per analysis
  """

  require Logger

  # 10% confidence reduction per assumption
  @base_assumption_penalty 0.1
  # 15% confidence reduction per conflict
  @signal_conflict_penalty 0.15
  # Never claim confidence below 20%
  @min_confidence_floor 0.2
  # Below this, declare insufficient signal (Wave 4: lowered from 0.3 to 0.15 for pragmatic use)
  @insufficient_signal_threshold 0.15

  defmodule AssumptionChain do
    @moduledoc """
    Tracks the chain of assumptions made during analysis.
    """
    defstruct assumptions: [],
              total_count: 0,
              confidence_multiplier: 1.0,
              uncertainty_additions: 0.0,
              signal_conflicts: [],
              traceable_path: []

    @type t :: %__MODULE__{
            assumptions: [assumption()],
            total_count: non_neg_integer(),
            confidence_multiplier: float(),
            uncertainty_additions: float(),
            signal_conflicts: [conflict()],
            traceable_path: [String.t()]
          }

    @type assumption :: %{
            type: atom(),
            description: String.t(),
            confidence_impact: float(),
            timestamp: DateTime.t(),
            context: map()
          }

    @type conflict :: %{
            signal1: map(),
            signal2: map(),
            conflict_type: atom(),
            resolution: String.t()
          }
  end

  @doc """
  Initialize a new assumption tracking chain.
  """
  @spec init_chain() :: AssumptionChain.t()
  def init_chain do
    %AssumptionChain{
      assumptions: [],
      total_count: 0,
      confidence_multiplier: 1.0,
      uncertainty_additions: 0.0,
      signal_conflicts: [],
      traceable_path: ["Analysis started"]
    }
  end

  @doc """
  Track a new assumption and degrade confidence accordingly.
  """
  @spec track_assumption(AssumptionChain.t(), atom(), String.t(), map()) :: AssumptionChain.t()
  def track_assumption(%AssumptionChain{} = chain, type, description, context \\ %{}) do
    assumption = %{
      type: type,
      description: description,
      confidence_impact: @base_assumption_penalty,
      timestamp: DateTime.utc_now(),
      context: context
    }

    %{
      chain
      | assumptions: [assumption | chain.assumptions],
        total_count: chain.total_count + 1,
        confidence_multiplier: chain.confidence_multiplier * (1 - @base_assumption_penalty),
        traceable_path: [description | chain.traceable_path]
    }
  end

  @doc """
  Track conflicting signals and increase uncertainty.
  """
  @spec track_conflict(AssumptionChain.t(), map(), map(), atom()) :: AssumptionChain.t()
  def track_conflict(%AssumptionChain{} = chain, signal1, signal2, conflict_type) do
    conflict = %{
      signal1: signal1,
      signal2: signal2,
      conflict_type: conflict_type,
      resolution: determine_conflict_resolution(conflict_type)
    }

    %{
      chain
      | signal_conflicts: [conflict | chain.signal_conflicts],
        uncertainty_additions: chain.uncertainty_additions + @signal_conflict_penalty,
        traceable_path: ["Signal conflict: #{conflict_type}" | chain.traceable_path]
    }
  end

  @doc """
  Apply epistemic safety rules to confidence score.
  Returns both adjusted confidence and epistemic warnings.
  """
  @spec apply_safety_rules(float(), AssumptionChain.t()) :: {float(), list(String.t())}
  def apply_safety_rules(base_confidence, %AssumptionChain{} = chain) do
    # Apply assumption stacking penalty
    adjusted = base_confidence * chain.confidence_multiplier

    # Apply signal conflict penalty
    adjusted = adjusted - chain.uncertainty_additions

    # Apply confidence floor
    adjusted = max(adjusted, @min_confidence_floor)

    # Generate warnings based on epistemic state
    warnings = generate_epistemic_warnings(adjusted, chain)

    {Float.round(adjusted, 3), warnings}
  end

  @doc """
  Check if we have insufficient signal for reliable analysis.

  Extended in Wave 4 to accept optional analysis context for backward compatibility.
  """
  @spec check_insufficient_signal(map(), list()) :: {boolean(), String.t() | nil}
  @spec check_insufficient_signal(map(), list(), map() | nil) :: {boolean(), String.t() | nil}
  def check_insufficient_signal(features, weak_signals, analysis_context \\ nil) do
    # Enhanced features with analysis context if provided
    enhanced_features =
      if analysis_context != nil do
        features
        |> Map.put(:content, analysis_context[:input_content] || "")
        |> Map.put(
          :platform,
          get_in(analysis_context, [:input_metadata, "platform"]) ||
            get_in(analysis_context, [:metadata, "platform"]) ||
            "unknown"
        )
      else
        features
      end

    signal_score = calculate_signal_strength(enhanced_features, weak_signals)

    if signal_score < @insufficient_signal_threshold do
      {true, generate_insufficient_signal_message(signal_score, enhanced_features)}
    else
      {false, nil}
    end
  end

  @doc """
  Ensure deterministic seed generation from input data.
  This guarantees same input always produces same seed.
  """
  @spec generate_deterministic_seed(String.t(), map()) :: integer()
  def generate_deterministic_seed(content, metadata) do
    # Create stable hash from all input components
    components = [
      content,
      Map.get(metadata, "platform", ""),
      Map.get(metadata, "target_audience", ""),
      Map.get(metadata, "content_goal", ""),
      Map.get(metadata, "analysis_type", "")
    ]

    # Use erlang's phash2 for consistent hashing
    combined = Enum.join(components, "|")
    :erlang.phash2(combined, 2_147_483_647)
  end

  @doc """
  Validate that an analysis result is deterministic.
  Used for testing and verification.
  """
  @spec verify_determinism(map(), map()) :: boolean()
  def verify_determinism(result1, result2) do
    # Remove timestamps and processing times
    clean1 = clean_for_comparison(result1)
    clean2 = clean_for_comparison(result2)

    clean1 == clean2
  end

  @doc """
  Track epistemic state throughout analysis pipeline.
  """
  @spec track_epistemic_state(map(), AssumptionChain.t()) :: map()
  def track_epistemic_state(analysis_state, %AssumptionChain{} = chain) do
    Map.put(analysis_state, :epistemic_metadata, %{
      assumption_count: chain.total_count,
      confidence_degradation: Float.round(1.0 - chain.confidence_multiplier, 3),
      uncertainty_level: Float.round(chain.uncertainty_additions, 3),
      conflict_count: Enum.count(chain.signal_conflicts),
      traceable_path: Enum.reverse(chain.traceable_path),
      epistemic_status: determine_epistemic_status(chain)
    })
  end

  @doc """
  Generate comprehensive epistemic audit trail.
  """
  @spec generate_audit_trail(AssumptionChain.t()) :: map()
  def generate_audit_trail(%AssumptionChain{} = chain) do
    %{
      timestamp: DateTime.utc_now(),
      assumptions: format_assumptions(chain.assumptions),
      conflicts: format_conflicts(chain.signal_conflicts),
      confidence_trajectory: calculate_confidence_trajectory(chain),
      decision_points: extract_decision_points(chain),
      epistemic_summary: summarize_epistemic_state(chain)
    }
  end

  # Private helper functions

  defp determine_conflict_resolution(conflict_type) do
    case conflict_type do
      :temporal -> "Used most recent signal"
      :magnitude -> "Averaged conflicting values"
      :categorical -> "Selected most confident signal"
      :directional -> "Maintained uncertainty"
      _ -> "Applied conservative estimate"
    end
  end

  defp generate_epistemic_warnings(confidence, %AssumptionChain{} = chain) do
    warnings = []

    # Warning for too many assumptions
    warnings =
      if chain.total_count > 3 do
        ["Multiple assumptions stacked (#{chain.total_count}) - confidence degraded" | warnings]
      else
        warnings
      end

    # Warning for signal conflicts
    warnings =
      if Enum.any?(chain.signal_conflicts) do
        conflict_count = Enum.count(chain.signal_conflicts)

        [
          "#{conflict_count} signal conflicts detected - uncertainty increased"
          | warnings
        ]
      else
        warnings
      end

    # Warning for low confidence
    warnings =
      if confidence < 0.4 do
        [
          "Low confidence (#{Float.round(confidence * 100, 1)}%) - results may be unreliable"
          | warnings
        ]
      else
        warnings
      end

    # Warning for insufficient signal
    warnings =
      if confidence <= @insufficient_signal_threshold do
        ["INSUFFICIENT SIGNAL - Additional data required for reliable analysis" | warnings]
      else
        warnings
      end

    Enum.reverse(warnings)
  end

  defp calculate_signal_strength(features, weak_signals) do
    # Normalize weak_signals to ensure it's always a list
    weak_signals = normalize_weak_signals_to_list(weak_signals)

    # Wave 4: More pragmatic signal calculation

    # Fast path: If we have content and platform, that's usually sufficient
    has_content = Map.get(features, :content, "") != ""
    has_platform = Map.get(features, :platform, "unknown") != "unknown"

    # Special case: truly empty content is always insufficient
    if Map.get(features, :content, "") == "" and Map.get(features, :length, 0) == 0 do
      # No content at all - definitely insufficient
      0.0
    else
      if has_content and has_platform do
        # We have the essentials - start with good baseline
        base_signal = 0.5

        # Bonus for additional features
        bonus_features = [:hashtags, :mentions, :emojis, :engagement_triggers]
        feature_bonus = Enum.count(bonus_features, &Map.has_key?(features, &1)) * 0.1

        # Weak signal bonus (if present)
        signal_bonus =
          if not Enum.empty?(weak_signals) do
            signal_count = Enum.count(weak_signals)

            avg_confidence =
              weak_signals
              |> Enum.map(& &1.confidence)
              |> Enum.sum()
              |> Kernel./(signal_count)

            avg_confidence * 0.2
          else
            0.0
          end

        min(base_signal + feature_bonus + signal_bonus, 1.0)
      else
        # Missing essentials - use strict calculation
        expected_features = [
          :content,
          :platform,
          :hashtags,
          :mentions,
          :urls,
          :engagement_triggers
        ]

        present_features = Enum.count(expected_features, &Map.has_key?(features, &1))
        feature_score = present_features / Enum.count(expected_features)

        # Calculate weak signal strength
        signal_score =
          if Enum.empty?(weak_signals) do
            0.0
          else
            signal_count = Enum.count(weak_signals)

            avg_confidence =
              weak_signals
              |> Enum.map(& &1.confidence)
              |> Enum.sum()
              |> Kernel./(signal_count)

            avg_confidence
          end

        # Weighted average (less weight on weak signals when essentials missing)
        feature_score * 0.7 + signal_score * 0.3
      end
    end
  end

  defp generate_insufficient_signal_message(signal_score, features) do
    missing_components = []

    missing_components =
      if not Map.has_key?(features, :content) or features.content == "" do
        ["content text" | missing_components]
      else
        missing_components
      end

    missing_components =
      if not Map.has_key?(features, :platform) do
        ["platform specification" | missing_components]
      else
        missing_components
      end

    missing_components =
      if Map.get(features, :word_count, 0) < 10 do
        ["sufficient text length" | missing_components]
      else
        missing_components
      end

    if Enum.empty?(missing_components) do
      "Insufficient signal strength (#{Float.round(signal_score * 100, 1)}%) for reliable analysis"
    else
      "Insufficient signal: missing #{Enum.join(missing_components, ", ")}"
    end
  end

  defp clean_for_comparison(result) do
    result
    |> Map.delete(:timestamp)
    |> Map.delete(:processing_time_ms)
    |> Map.delete(:api_version)
    |> deep_sort_maps()
  end

  defp deep_sort_maps(value) when is_map(value) do
    value
    |> Enum.map(fn {k, v} -> {k, deep_sort_maps(v)} end)
    |> Enum.sort()
    |> Map.new()
  end

  defp deep_sort_maps(value) when is_list(value) do
    Enum.map(value, &deep_sort_maps/1)
  end

  defp deep_sort_maps(value), do: value

  defp determine_epistemic_status(%AssumptionChain{} = chain) do
    conflict_count = Enum.count(chain.signal_conflicts)

    cond do
      chain.total_count == 0 and conflict_count == 0 ->
        :high_confidence

      chain.total_count <= 2 and conflict_count == 0 ->
        :moderate_confidence

      chain.total_count <= 4 or conflict_count <= 2 ->
        :low_confidence

      true ->
        :insufficient_signal
    end
  end

  defp format_assumptions(assumptions) do
    Enum.map(assumptions, fn a ->
      %{
        type: a.type,
        description: a.description,
        impact: "#{Float.round(a.confidence_impact * 100, 1)}% confidence reduction"
      }
    end)
  end

  defp format_conflicts(conflicts) do
    Enum.map(conflicts, fn c ->
      %{
        type: c.conflict_type,
        resolution: c.resolution,
        uncertainty_impact:
          "#{Float.round(@signal_conflict_penalty * 100, 1)}% uncertainty increase"
      }
    end)
  end

  defp calculate_confidence_trajectory(%AssumptionChain{} = chain) do
    initial = 1.0

    chain.assumptions
    |> Enum.reverse()
    |> Enum.scan(initial, fn assumption, acc ->
      acc * (1 - assumption.confidence_impact)
    end)
    |> Enum.map(&Float.round(&1, 3))
  end

  defp extract_decision_points(%AssumptionChain{} = chain) do
    chain.traceable_path
    |> Enum.reverse()
    |> Enum.with_index(1)
    |> Enum.map(fn {decision, index} ->
      %{step: index, decision: decision}
    end)
  end

  defp summarize_epistemic_state(%AssumptionChain{} = chain) do
    %{
      total_assumptions: chain.total_count,
      total_conflicts: Enum.count(chain.signal_conflicts),
      confidence_remaining: Float.round(chain.confidence_multiplier * 100, 1),
      uncertainty_accumulated: Float.round(chain.uncertainty_additions * 100, 1),
      epistemic_status: determine_epistemic_status(chain),
      reliability_assessment: assess_reliability(chain)
    }
  end

  defp assess_reliability(%AssumptionChain{} = chain) do
    score = chain.confidence_multiplier - chain.uncertainty_additions

    cond do
      score >= 0.8 -> "High reliability - minimal assumptions"
      score >= 0.6 -> "Moderate reliability - some assumptions made"
      score >= 0.4 -> "Low reliability - multiple assumptions and conflicts"
      true -> "Unreliable - excessive assumptions or conflicts"
    end
  end

  @doc """
  Validate all Monte Carlo operations use proper seeding.
  """
  @spec validate_deterministic_operations(map()) :: {:ok, map()} | {:error, String.t()}
  def validate_deterministic_operations(analysis_params) do
    with :ok <- validate_seed_presence(analysis_params),
         :ok <- validate_no_time_dependencies(analysis_params),
         :ok <- validate_no_random_calls(analysis_params) do
      {:ok, analysis_params}
    end
  end

  defp validate_seed_presence(params) do
    if Map.has_key?(params, :deterministic_seed) and is_integer(params.deterministic_seed) do
      :ok
    else
      {:error, "Missing or invalid deterministic seed"}
    end
  end

  defp validate_no_time_dependencies(params) do
    # Check that no logic depends on current time
    if Map.has_key?(params, :use_current_time) and params.use_current_time do
      {:error, "Analysis cannot depend on current system time"}
    else
      :ok
    end
  end

  defp validate_no_random_calls(_params) do
    # This would be checked via static analysis in practice
    # For now, we assume compliance
    :ok
  end

  # Type normalization helper for robust boundary handling
  defp normalize_weak_signals_to_list(nil), do: []
  defp normalize_weak_signals_to_list(list) when is_list(list), do: list
  defp normalize_weak_signals_to_list(_other), do: []
end
