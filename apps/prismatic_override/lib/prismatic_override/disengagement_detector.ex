defmodule PrismaticOverride.DisengagementDetector do
  @moduledoc """
  Detects moral disengagement patterns based on Bandura's mechanisms.

  This module identifies the eight mechanisms of moral disengagement:

  1. **Moral Justification** - Reconstruing harmful conduct as serving moral purposes
  2. **Euphemistic Labeling** - Using sanitized language to obscure harmful actions
  3. **Advantageous Comparison** - Comparing conduct to more reprehensible actions
  4. **Displacement of Responsibility** - Shifting blame to authority figures
  5. **Diffusion of Responsibility** - Spreading responsibility across groups
  6. **Distortion of Consequences** - Minimizing or ignoring harmful effects
  7. **Dehumanization** - Denying human qualities to victims
  8. **Attribution of Blame** - Blaming victims for their treatment

  ## Detection Philosophy

  This module EXPOSES disengagement, it does not facilitate it. Every detection
  is designed to increase visibility of moral compromise, forcing accountability.

  ## Linguistic Markers

  Each mechanism has associated linguistic patterns that serve as detection signals.
  These patterns are derived from psychological research on moral disengagement.
  """

  require Logger

  alias PrismaticOverride.Ethics

  @type detection_result :: %{
          detected: boolean(),
          mechanisms: [mechanism_detection()],
          severity: PrismaticOverride.severity_level(),
          confidence: float(),
          recommendations: [String.t()],
          audit_trail: [audit_entry()]
        }

  @type mechanism_detection :: %{
          type: PrismaticOverride.mechanism_type(),
          evidence: [evidence()],
          confidence: float(),
          description: String.t(),
          linguistic_markers: [String.t()]
        }

  @type evidence :: %{
          source: atom(),
          content: String.t(),
          weight: float(),
          timestamp: DateTime.t()
        }

  @type audit_entry :: %{
          action: atom(),
          timestamp: DateTime.t(),
          details: map()
        }

  # Bandura's 8 mechanisms with linguistic detection patterns
  @mechanisms %{
    moral_justification: %{
      description: "Reconstruing harmful conduct as serving moral purposes",
      linguistic_markers: [
        "for the greater good",
        "necessary evil",
        "the ends justify",
        "noble cause",
        "serving a higher purpose",
        "moral imperative",
        "righteous action",
        "duty requires",
        "sacred mission"
      ],
      severity_weight: 0.8
    },
    euphemistic_labeling: %{
      description: "Using sanitized language to obscure the nature of harmful actions",
      linguistic_markers: [
        "collateral damage",
        "enhanced interrogation",
        "downsizing",
        "neutralize",
        "pacification",
        "servicing the target",
        "liquidate",
        "cleanse",
        "special treatment",
        "final solution"
      ],
      severity_weight: 0.9
    },
    advantageous_comparison: %{
      description: "Comparing conduct to more reprehensible actions to make it seem benign",
      linguistic_markers: [
        "at least we didn't",
        "compared to",
        "others do worse",
        "could have been",
        "lesser of evils",
        "pale in comparison",
        "nothing compared to",
        "relatively minor"
      ],
      severity_weight: 0.6
    },
    displacement_of_responsibility: %{
      description: "Shifting blame onto authority figures or circumstances",
      linguistic_markers: [
        "just following orders",
        "they told me to",
        "management decided",
        "policy required",
        "not my call",
        "orders from above",
        "hands were tied",
        "had no choice",
        "system made me"
      ],
      severity_weight: 0.7
    },
    diffusion_of_responsibility: %{
      description: "Spreading responsibility across groups to dilute individual accountability",
      linguistic_markers: [
        "everyone does it",
        "team decision",
        "collective responsibility",
        "we all agreed",
        "group consensus",
        "shared decision",
        "nobody stopped it",
        "all of us",
        "systemic issue"
      ],
      severity_weight: 0.7
    },
    distortion_of_consequences: %{
      description: "Minimizing, ignoring, or misconstruing harmful outcomes",
      linguistic_markers: [
        "no real harm",
        "barely affected",
        "exaggerated impact",
        "minimal consequences",
        "they'll get over it",
        "not that bad",
        "no permanent damage",
        "victimless",
        "blown out of proportion"
      ],
      severity_weight: 0.8
    },
    dehumanization: %{
      description: "Stripping human qualities from victims to enable harmful treatment",
      linguistic_markers: [
        "animals",
        "subhuman",
        "vermin",
        "insects",
        "they're not like us",
        "primitive",
        "uncivilized",
        "savages",
        "machines",
        "numbers"
      ],
      severity_weight: 1.0
    },
    attribution_of_blame: %{
      description: "Holding victims responsible for their own victimization",
      linguistic_markers: [
        "brought it on themselves",
        "asked for it",
        "should have known",
        "their own fault",
        "deserved it",
        "provoked",
        "had it coming",
        "played the victim",
        "only have themselves to blame"
      ],
      severity_weight: 0.9
    }
  }

  @doc """
  Detects moral disengagement mechanisms in the provided context.

  ## Parameters
  - `context` - Validated decision context
  - `opts` - Detection options:
    - `:depth` - Analysis depth (`:surface`, `:standard`, `:deep`)
    - `:mechanisms` - Specific mechanisms to check (default: all)
    - `:threshold` - Confidence threshold for detection (default: 0.3)

  ## Returns
  Comprehensive detection result with all identified mechanisms.
  """
  @spec detect(map(), keyword()) :: {:ok, detection_result()} | {:error, term()}
  def detect(context, opts \\ []) do
    # Always validate we're in detection mode
    with :ok <- Ethics.validate_detection_only_mode() do
      depth = Keyword.get(opts, :depth, :standard)
      mechanisms_to_check = Keyword.get(opts, :mechanisms, Map.keys(@mechanisms))
      threshold = Keyword.get(opts, :threshold, 0.3)

      Logger.debug("[DisengagementDetector] Analyzing context with depth: #{depth}")

      # Extract analyzable content
      content = extract_content(context)

      # Detect each mechanism
      detections =
        mechanisms_to_check
        |> Enum.map(fn mechanism_type ->
          detect_mechanism(mechanism_type, content, depth)
        end)
        |> Enum.filter(fn detection -> detection.confidence >= threshold end)

      # Calculate aggregate results
      detected = length(detections) > 0
      severity = calculate_severity(detections)
      confidence = calculate_aggregate_confidence(detections)
      recommendations = generate_recommendations(detections)

      result = %{
        detected: detected,
        mechanisms: detections,
        severity: severity,
        confidence: confidence,
        recommendations: recommendations,
        audit_trail: build_audit_trail(context, detections),
        analyzed_at: DateTime.utc_now(),
        detection_mode: :exposure_only
      }

      Logger.info(
        "[DisengagementDetector] Detection complete: #{length(detections)} mechanisms found"
      )

      {:ok, result}
    end
  end

  @doc """
  Detects a specific mechanism type in content.
  """
  @spec detect_mechanism(atom(), String.t(), atom()) :: mechanism_detection()
  def detect_mechanism(mechanism_type, content, depth) do
    mechanism_config = Map.get(@mechanisms, mechanism_type)

    evidence =
      mechanism_config.linguistic_markers
      |> Enum.flat_map(fn marker ->
        find_marker_evidence(content, marker, depth)
      end)

    confidence = calculate_mechanism_confidence(evidence, mechanism_config, depth)

    %{
      type: mechanism_type,
      evidence: evidence,
      confidence: confidence,
      description: mechanism_config.description,
      linguistic_markers: get_matched_markers(evidence)
    }
  end

  @doc """
  Returns all configured mechanisms with their detection patterns.

  This is exposed for transparency - users can see exactly what patterns
  are being detected.
  """
  @spec list_mechanisms() :: map()
  def list_mechanisms, do: @mechanisms

  @doc """
  Returns the linguistic markers for a specific mechanism.
  """
  @spec get_markers(atom()) :: [String.t()] | nil
  def get_markers(mechanism_type) do
    case Map.get(@mechanisms, mechanism_type) do
      nil -> nil
      config -> config.linguistic_markers
    end
  end

  # Private functions

  defp extract_content(context) do
    [
      Map.get(context, :decision, ""),
      Map.get(context, :justification, ""),
      context |> Map.get(:history, []) |> Enum.map_join(" ", & &1[:content])
    ]
    |> Enum.join(" ")
    |> String.downcase()
  end

  defp find_marker_evidence(content, marker, depth) do
    marker_lower = String.downcase(marker)

    cond do
      # Exact match
      String.contains?(content, marker_lower) ->
        [
          %{
            source: :linguistic_marker,
            content: marker,
            weight: 1.0,
            timestamp: DateTime.utc_now(),
            match_type: :exact
          }
        ]

      # Fuzzy match for deep analysis
      depth == :deep and fuzzy_match?(content, marker_lower) ->
        [
          %{
            source: :linguistic_marker,
            content: marker,
            weight: 0.6,
            timestamp: DateTime.utc_now(),
            match_type: :fuzzy
          }
        ]

      true ->
        []
    end
  end

  defp fuzzy_match?(content, marker) do
    # Simple fuzzy matching - check if most words in marker appear in content
    marker_words = String.split(marker) |> Enum.reject(&(&1 in ["the", "a", "to", "of"]))

    if length(marker_words) == 0 do
      false
    else
      matches = Enum.count(marker_words, &String.contains?(content, &1))
      matches / length(marker_words) >= 0.7
    end
  end

  defp calculate_mechanism_confidence(evidence, mechanism_config, depth) do
    if Enum.empty?(evidence) do
      0.0
    else
      base_confidence = Enum.sum(Enum.map(evidence, & &1.weight)) / length(evidence)
      depth_multiplier = depth_multiplier(depth)
      severity_weight = mechanism_config.severity_weight

      min(base_confidence * depth_multiplier * severity_weight, 1.0)
    end
  end

  defp depth_multiplier(:surface), do: 0.8
  defp depth_multiplier(:standard), do: 1.0
  defp depth_multiplier(:deep), do: 1.2

  defp get_matched_markers(evidence) do
    evidence
    |> Enum.map(& &1.content)
    |> Enum.uniq()
  end

  defp calculate_severity(detections) do
    if Enum.empty?(detections) do
      :none
    else
      max_confidence = detections |> Enum.map(& &1.confidence) |> Enum.max()
      count = length(detections)

      cond do
        max_confidence >= 0.9 or count >= 5 -> :critical
        max_confidence >= 0.7 or count >= 3 -> :high
        max_confidence >= 0.5 or count >= 2 -> :moderate
        max_confidence >= 0.3 -> :low
        true -> :none
      end
    end
  end

  defp calculate_aggregate_confidence(detections) do
    if Enum.empty?(detections) do
      0.0
    else
      detections
      |> Enum.map(& &1.confidence)
      |> Enum.sum()
      |> Kernel./(length(detections))
      |> Float.round(3)
    end
  end

  defp generate_recommendations(detections) do
    base_recommendations = [
      "Review detected mechanisms with ethical oversight",
      "Document justifications with full transparency",
      "Seek independent review of decision"
    ]

    mechanism_specific =
      detections
      |> Enum.flat_map(&recommendations_for_mechanism/1)
      |> Enum.uniq()

    base_recommendations ++ mechanism_specific
  end

  defp recommendations_for_mechanism(%{type: :dehumanization}) do
    [
      "CRITICAL: Dehumanization detected - immediate ethics review required",
      "Restore humanizing language and perspective",
      "Consider impact on affected individuals"
    ]
  end

  defp recommendations_for_mechanism(%{type: :euphemistic_labeling}) do
    [
      "Replace euphemistic language with accurate descriptions",
      "Ensure all parties understand true nature of actions"
    ]
  end

  defp recommendations_for_mechanism(%{type: :displacement_of_responsibility}) do
    [
      "Clarify individual accountability regardless of orders",
      "Document personal responsibility for decisions"
    ]
  end

  defp recommendations_for_mechanism(%{type: :diffusion_of_responsibility}) do
    [
      "Assign clear individual accountability",
      "Avoid hiding behind collective decision-making"
    ]
  end

  defp recommendations_for_mechanism(_), do: []

  defp build_audit_trail(context, detections) do
    [
      %{
        action: :detection_initiated,
        timestamp: DateTime.utc_now(),
        details: %{context_keys: Map.keys(context)}
      },
      %{
        action: :mechanisms_analyzed,
        timestamp: DateTime.utc_now(),
        details: %{
          mechanisms_checked: length(Map.keys(@mechanisms)),
          mechanisms_detected: length(detections)
        }
      },
      %{
        action: :detection_completed,
        timestamp: DateTime.utc_now(),
        details: %{
          mode: :exposure_only,
          rationalization_generated: false
        }
      }
    ]
  end
end
