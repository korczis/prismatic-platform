defmodule PrismaticManipulation.Variants.White do
  @moduledoc """
  WHITE variant implementation - Defensive operations.

  The WHITE variant is the default, publicly available mode that focuses on:
  - Detection of manipulation patterns
  - User protection and alerting
  - Educational content generation
  - Basic countermeasure recommendations

  ## Authorization

  WHITE variant requires no special authorization and is suitable for:
  - General public use
  - Content moderation
  - Personal protection tools
  - Educational applications

  ## Constraints

  WHITE variant operations are limited to:
  - Read-only analysis
  - Non-identifying results
  - Rate-limited access
  - No technique modeling

  ## Usage

      # All operations default to WHITE
      {:ok, result} = PrismaticManipulation.detect(content)

      # Explicit WHITE variant
      {:ok, result} = PrismaticManipulation.detect(content, variant: :white)

  """

  @behaviour PrismaticManipulation.Variants.Behaviour

  alias PrismaticManipulation.{Detection, Core}

  @allowed_operations [
    :detect,
    :detect_batch,
    :detect_stream,
    :protect,
    :alert,
    :list_techniques,
    :get_technique,
    :countermeasures,
    :health,
    :stats
  ]

  @rate_limits %{
    detect: %{requests: 100, window_seconds: 60},
    detect_batch: %{requests: 20, window_seconds: 60},
    protect: %{requests: 50, window_seconds: 60},
    alert: %{requests: 30, window_seconds: 60}
  }

  # ============================================================================
  # Behaviour Implementation
  # ============================================================================

  @impl true
  @spec variant_name() :: :white
  def variant_name, do: :white

  @impl true
  @spec allowed_operations() :: [atom()]
  def allowed_operations, do: @allowed_operations

  @impl true
  @spec rate_limits() :: map()
  def rate_limits, do: @rate_limits

  @impl true
  @spec authorize(operation :: atom(), context :: map()) ::
          {:ok, authorization :: map()} | {:error, term()}
  def authorize(operation, context) do
    cond do
      operation not in @allowed_operations ->
        {:error, {:operation_not_allowed, operation}}

      rate_limited?(operation, context) ->
        {:error, :rate_limited}

      true ->
        {:ok, %{
          variant: :white,
          operation: operation,
          authorized_at: DateTime.utc_now(),
          expires_at: DateTime.add(DateTime.utc_now(), 300, :second),
          constraints: constraints_for(operation)
        }}
    end
  end

  @impl true
  @spec detect(content :: term(), opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def detect(content, opts) do
    # WHITE variant detection - standard detection with result sanitization
    with {:ok, raw_result} <- Detection.Engine.detect(content, opts) do
      # Sanitize result for WHITE variant (remove sensitive details)
      sanitized = sanitize_result(raw_result, opts)
      {:ok, sanitized}
    end
  end

  @impl true
  @spec post_process(result :: map(), context :: map()) :: {:ok, map()} | {:error, term()}
  def post_process(result, _context) do
    # Add educational content and recommendations for WHITE variant
    recommendations = Map.get(result, :recommendations, [])
    education = generate_education(result)

    enhanced = result
               |> Map.put(:recommendations, enhance_recommendations(recommendations))
               |> Map.put(:education, education)

    {:ok, enhanced}
  end

  # ============================================================================
  # WHITE-Specific Operations
  # ============================================================================

  @doc """
  Protect content with manipulation awareness annotations.
  """
  @spec protect(content :: term(), detection :: map(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def protect(content, detection, opts) do
    protection_level = Keyword.get(opts, :protection_level, :standard)

    annotations =
      detection.technique_matches
      |> Enum.map(&build_annotation(&1, protection_level))

    warnings =
      if detection.detected do
        build_warnings(detection)
      else
        []
      end

    {:ok, %{
      original_content: content,
      protection_level: protection_level,
      manipulation_detected: detection.detected,
      confidence: detection.confidence,
      annotations: annotations,
      warnings: warnings,
      education: generate_protection_education(detection),
      timestamp: DateTime.utc_now()
    }}
  end

  @doc """
  Generate an alert for detected manipulation.
  """
  @spec alert(detection :: map(), opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def alert(detection, _opts) do
    severity = calculate_severity(detection)

    alert = %{
      id: generate_alert_id(),
      type: :manipulation_detected,
      severity: severity,
      variant: :white,
      summary: build_alert_summary(detection),
      detected_techniques: Enum.map(detection.technique_matches, & &1.technique.name),
      confidence: detection.confidence,
      recommendations: detection.recommendations,
      countermeasures: get_countermeasures(detection),
      educational_links: get_educational_links(detection),
      timestamp: DateTime.utc_now()
    }

    {:ok, alert}
  end

  @doc """
  List techniques available in WHITE variant.
  """
  @spec list_techniques(opts :: keyword()) :: [Core.Technique.t()]
  def list_techniques(opts) do
    Core.Taxonomy.list_techniques(opts)
    |> Enum.filter(&Core.Technique.authorized_for?(&1, :white))
    |> Enum.map(&sanitize_technique/1)
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp rate_limited?(_operation, _context) do
    # Simplified rate limiting - in production would use distributed rate limiter
    false
  end

  defp constraints_for(operation) do
    case operation do
      :detect -> %{max_content_size: 100_000, include_raw_evidence: false}
      :detect_batch -> %{max_batch_size: 100, max_concurrency: 10}
      :protect -> %{max_content_size: 100_000}
      :alert -> %{max_recipients: 10}
      _ -> %{}
    end
  end

  defp sanitize_result(result, _opts) do
    # Remove sensitive information from WHITE variant results
    %{
      detected: result.detected,
      confidence: result.confidence,
      uncertainty: result.uncertainty,
      primary_technique: sanitize_technique(result.primary_technique),
      technique_matches: Enum.map(result.technique_matches, &sanitize_match/1),
      pattern_matches: [],  # Don't expose raw pattern matches in WHITE
      evidence: %{
        techniques_detected: length(result.technique_matches),
        categories: result.technique_matches |> Enum.map(& &1.category) |> Enum.uniq()
      },
      recommendations: result.recommendations,
      education: nil,
      timestamp: result.timestamp
    }
  end

  defp sanitize_technique(nil), do: nil
  defp sanitize_technique(%Core.Technique{} = t) do
    %{
      id: t.id,
      name: t.name,
      category: t.category,
      description: t.description,
      severity: t.severity
    }
  end
  defp sanitize_technique(t) when is_map(t) do
    Map.take(t, [:id, :name, :category, :description, :severity])
  end

  defp sanitize_match(match) do
    %{
      technique: sanitize_technique(match.technique),
      confidence: match.confidence,
      category: match.category
    }
  end

  defp enhance_recommendations(recommendations) do
    base_recommendations = [
      "Take time before making decisions, especially under pressure",
      "Verify claims through multiple independent sources",
      "Question emotional appeals and urgency tactics"
    ]

    (recommendations ++ base_recommendations)
    |> Enum.uniq()
    |> Enum.take(7)
  end

  defp generate_education(result) do
    detected = Map.get(result, :detected, false)
    technique_matches = Map.get(result, :technique_matches, [])

    if detected do
      %{
        what_is_manipulation: """
        Manipulation involves techniques designed to influence your thoughts,
        feelings, or behaviors without transparent reasoning. These techniques
        exploit psychological biases and emotional responses.
        """,
        detected_categories: technique_matches
                             |> Enum.map(& &1.category)
                             |> Enum.uniq()
                             |> Enum.map(&explain_category/1),
        how_to_protect: [
          "Recognize emotional triggers and pause before reacting",
          "Ask 'Who benefits from me believing this?'",
          "Seek out diverse perspectives and opposing viewpoints",
          "Verify claims with trusted, independent sources"
        ],
        resources: [
          %{name: "Critical Thinking Foundation", type: :external},
          %{name: "Media Literacy Guide", type: :internal}
        ]
      }
    else
      nil
    end
  end

  defp explain_category(:cognitive) do
    %{
      category: :cognitive,
      name: "Cognitive Manipulation",
      description: "Techniques that exploit how your brain processes information and makes decisions"
    }
  end

  defp explain_category(:emotional) do
    %{
      category: :emotional,
      name: "Emotional Manipulation",
      description: "Techniques that target your emotions to bypass rational decision-making"
    }
  end

  defp explain_category(:social) do
    %{
      category: :social,
      name: "Social Manipulation",
      description: "Techniques that exploit social dynamics and group behavior"
    }
  end

  defp explain_category(:informational) do
    %{
      category: :informational,
      name: "Information Manipulation",
      description: "Techniques that distort or control the information you receive"
    }
  end

  defp explain_category(:technical) do
    %{
      category: :technical,
      name: "Technical Manipulation",
      description: "Techniques that use technology and design to influence behavior"
    }
  end

  defp explain_category(_), do: nil

  defp build_annotation(match, level) do
    base = %{
      technique: match.technique.name,
      category: match.category,
      confidence: match.confidence,
      description: match.technique.description
    }

    case level do
      :minimal ->
        Map.take(base, [:technique, :confidence])

      :standard ->
        base

      :comprehensive ->
        Map.merge(base, %{
          indicators: "Multiple manipulation indicators detected",
          countermeasures: Core.Countermeasures.for_technique(match.technique.id)
                           |> Enum.map(& &1.name)
        })
    end
  end

  defp build_warnings(detection) do
    detection.technique_matches
    |> Enum.filter(fn m -> m.confidence >= 0.7 end)
    |> Enum.map(fn m ->
      %{
        level: if(m.confidence >= 0.85, do: :high, else: :medium),
        message: "#{m.technique.name} detected with #{trunc(m.confidence * 100)}% confidence",
        technique: m.technique.id
      }
    end)
  end

  defp generate_protection_education(detection) do
    if detection.detected do
      %{
        summary: "This content contains manipulation techniques. Here's how to protect yourself:",
        tips: [
          "Question the urgency - legitimate offers don't require immediate decisions",
          "Verify claims independently before acting",
          "Recognize when emotions are being targeted",
          "Consider what the source might gain from your action"
        ]
      }
    else
      %{
        summary: "No significant manipulation detected, but always stay vigilant",
        tips: [
          "Continue to evaluate content critically",
          "Be aware of subtle influence techniques"
        ]
      }
    end
  end

  defp calculate_severity(detection) do
    cond do
      detection.confidence >= 0.9 -> :critical
      detection.confidence >= 0.7 -> :high
      detection.confidence >= 0.5 -> :medium
      true -> :low
    end
  end

  defp build_alert_summary(detection) do
    if detection.detected do
      techniques = detection.technique_matches |> Enum.map(& &1.technique.name) |> Enum.join(", ")
      "Manipulation detected: #{techniques}"
    else
      "No manipulation detected"
    end
  end

  defp get_countermeasures(detection) do
    detection.technique_matches
    |> Enum.flat_map(fn m ->
      Core.Countermeasures.for_technique(m.technique.id)
    end)
    |> Enum.uniq_by(& &1.id)
    |> Enum.take(5)
    |> Enum.map(fn cm ->
      %{
        name: cm.name,
        description: cm.description,
        effectiveness: cm.effectiveness
      }
    end)
  end

  defp get_educational_links(_detection) do
    [
      %{title: "Understanding Manipulation Techniques", url: "/education/manipulation"},
      %{title: "Critical Thinking Skills", url: "/education/critical-thinking"},
      %{title: "Media Literacy Guide", url: "/education/media-literacy"}
    ]
  end

  defp generate_alert_id do
    "WALRT-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end
end
