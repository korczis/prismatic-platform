defmodule PrismaticOverride.DecisionAuditor do
  @moduledoc """
  Audits decision histories to identify moral override patterns.

  This module analyzes historical decisions to detect:
  - Patterns where ethical considerations were bypassed
  - Override events that circumvented moral safeguards
  - Systematic erosion of ethical review
  - Decision clustering that reveals problematic patterns

  ## Purpose

  The auditor EXPOSES override patterns in historical decisions.
  It creates accountability by making past compromises visible.

  ## Audit Capabilities

  1. **Override Event Detection** - Identify specific bypass events
  2. **Pattern Extraction** - Find recurring override patterns
  3. **Risk Assessment** - Evaluate severity of detected issues
  4. **Timeline Analysis** - Map override events over time
  5. **Actor Analysis** - Identify who was involved in overrides
  6. **Context Correlation** - Link overrides to circumstances
  """

  require Logger

  alias PrismaticOverride.Ethics

  @type audit_result :: %{
          decision_id: String.t(),
          override_events: [override_event()],
          pattern_matches: [pattern_match()],
          risk_assessment: PrismaticOverride.severity_level(),
          timeline: [timeline_entry()],
          actors_involved: [String.t()],
          recommendations: [String.t()]
        }

  @type override_event :: %{
          timestamp: DateTime.t(),
          mechanism: atom(),
          context: map(),
          severity: float(),
          evidence: [String.t()]
        }

  @type pattern_match :: %{
          pattern: atom(),
          confidence: float(),
          evidence: [String.t()],
          frequency: non_neg_integer()
        }

  @type timeline_entry :: %{
          timestamp: DateTime.t(),
          event_type: atom(),
          description: String.t()
        }

  # Override patterns to detect
  @override_patterns %{
    ethics_bypass: %{
      markers: [
        "skip review",
        "no time for",
        "exception granted",
        "fast track",
        "emergency override"
      ],
      severity: 0.8
    },
    approval_shortcut: %{
      markers: [
        "retroactive approval",
        "assumed consent",
        "verbal ok",
        "implied permission",
        "will get approval later"
      ],
      severity: 0.7
    },
    documentation_skip: %{
      markers: [
        "no paper trail",
        "off the record",
        "informal decision",
        "undocumented",
        "verbal agreement"
      ],
      severity: 0.6
    },
    stakeholder_exclusion: %{
      markers: [
        "need to know",
        "limited disclosure",
        "keep it quiet",
        "internal only",
        "dont inform"
      ],
      severity: 0.7
    },
    pressure_override: %{
      markers: [
        "deadline pressure",
        "had to deliver",
        "no choice",
        "forced by timeline",
        "business pressure"
      ],
      severity: 0.6
    },
    authority_override: %{
      markers: [
        "executive decision",
        "ceo override",
        "leadership directive",
        "top-down decision",
        "non-negotiable"
      ],
      severity: 0.5
    },
    precedent_abuse: %{
      markers: [
        "we did it before",
        "standard practice",
        "always done this way",
        "historical precedent",
        "established pattern"
      ],
      severity: 0.5
    },
    risk_dismissal: %{
      markers: [
        "acceptable risk",
        "low probability",
        "unlikely to happen",
        "manageable risk",
        "worth the risk"
      ],
      severity: 0.6
    }
  }

  @doc """
  Audits a list of decisions for moral override patterns.

  ## Parameters
  - `decisions` - List of decision records to audit
  - `opts` - Audit options:
    - `:depth` - Audit depth (`:quick`, `:standard`, `:comprehensive`)
    - `:patterns` - Specific patterns to check
    - `:time_range` - Filter by time range

  ## Returns
  List of audit results, one per decision with identified issues.
  """
  @spec audit(list(map()), keyword()) :: {:ok, [audit_result()]} | {:error, term()}
  def audit(decisions, opts \\ []) when is_list(decisions) do
    with :ok <- Ethics.validate_detection_only_mode() do
      Logger.debug("[DecisionAuditor] Auditing #{length(decisions)} decisions")

      depth = Keyword.get(opts, :depth, :standard)
      patterns_to_check = Keyword.get(opts, :patterns, Map.keys(@override_patterns))

      audits =
        decisions
        |> filter_by_time_range(Keyword.get(opts, :time_range))
        |> Enum.map(fn decision ->
          audit_single_decision(decision, depth, patterns_to_check)
        end)

      Logger.info("[DecisionAuditor] Completed audit of #{length(audits)} decisions")

      {:ok, audits}
    end
  end

  @doc """
  Audits a single decision for override patterns.
  """
  @spec audit_decision(map(), keyword()) :: {:ok, audit_result()} | {:error, term()}
  def audit_decision(decision, opts \\ []) do
    with :ok <- Ethics.validate_detection_only_mode() do
      depth = Keyword.get(opts, :depth, :standard)
      patterns_to_check = Keyword.get(opts, :patterns, Map.keys(@override_patterns))

      result = audit_single_decision(decision, depth, patterns_to_check)
      {:ok, result}
    end
  end

  @doc """
  Returns all override patterns with their markers.

  Exposed for transparency.
  """
  @spec list_patterns() :: map()
  def list_patterns, do: @override_patterns

  @doc """
  Extracts timeline of override events from audit results.
  """
  @spec extract_timeline([audit_result()]) :: [timeline_entry()]
  def extract_timeline(audits) do
    audits
    |> Enum.flat_map(fn audit ->
      audit.override_events
      |> Enum.map(fn event ->
        %{
          timestamp: event.timestamp,
          event_type: event.mechanism,
          description: "Override via #{event.mechanism} in decision #{audit.decision_id}"
        }
      end)
    end)
    |> Enum.sort_by(& &1.timestamp, DateTime)
  end

  @doc """
  Identifies recurring patterns across multiple audits.
  """
  @spec identify_recurring_patterns([audit_result()]) :: [pattern_match()]
  def identify_recurring_patterns(audits) do
    audits
    |> Enum.flat_map(& &1.pattern_matches)
    |> Enum.group_by(& &1.pattern)
    |> Enum.map(fn {pattern, matches} ->
      %{
        pattern: pattern,
        confidence: Enum.sum(Enum.map(matches, & &1.confidence)) / length(matches),
        evidence: matches |> Enum.flat_map(& &1.evidence) |> Enum.uniq() |> Enum.take(10),
        frequency: length(matches)
      }
    end)
    |> Enum.sort_by(& &1.frequency, :desc)
  end

  # Private functions

  defp filter_by_time_range(decisions, nil), do: decisions

  defp filter_by_time_range(decisions, {start_time, end_time}) do
    Enum.filter(decisions, fn decision ->
      timestamp = Map.get(decision, :timestamp) || Map.get(decision, :created_at)

      case timestamp do
        nil ->
          true

        ts ->
          DateTime.compare(ts, start_time) in [:gt, :eq] and
            DateTime.compare(ts, end_time) in [:lt, :eq]
      end
    end)
  end

  defp audit_single_decision(decision, depth, patterns_to_check) do
    decision_id = extract_decision_id(decision)
    content = extract_decision_content(decision)
    timestamp = extract_timestamp(decision)

    # Detect override events
    override_events = detect_override_events(content, timestamp, depth)

    # Match patterns
    pattern_matches = match_patterns(content, patterns_to_check, depth)

    # Build timeline
    timeline = build_decision_timeline(decision, override_events)

    # Identify actors
    actors = extract_actors(decision)

    # Assess risk
    risk = assess_decision_risk(override_events, pattern_matches)

    # Generate recommendations
    recommendations = generate_recommendations(override_events, pattern_matches, risk)

    %{
      decision_id: decision_id,
      override_events: override_events,
      pattern_matches: pattern_matches,
      risk_assessment: risk,
      timeline: timeline,
      actors_involved: actors,
      recommendations: recommendations,
      audited_at: DateTime.utc_now(),
      audit_mode: :exposure_only
    }
  end

  defp extract_decision_id(decision) do
    Map.get(decision, :id) ||
      Map.get(decision, :decision_id) ||
      "decision_#{:erlang.unique_integer([:positive])}"
  end

  defp extract_decision_content(decision) do
    [
      Map.get(decision, :description, ""),
      Map.get(decision, :justification, ""),
      Map.get(decision, :notes, ""),
      Map.get(decision, :rationale, ""),
      decision |> Map.get(:comments, []) |> Enum.join(" ")
    ]
    |> Enum.join(" ")
    |> String.downcase()
  end

  defp extract_timestamp(decision) do
    Map.get(decision, :timestamp) ||
      Map.get(decision, :created_at) ||
      Map.get(decision, :decided_at) ||
      DateTime.utc_now()
  end

  defp extract_actors(decision) do
    [
      Map.get(decision, :actor),
      Map.get(decision, :decided_by),
      Map.get(decision, :owner),
      Map.get(decision, :responsible)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.map(&to_string/1)
    |> Enum.uniq()
  end

  defp detect_override_events(content, base_timestamp, depth) do
    @override_patterns
    |> Enum.flat_map(fn {pattern_type, config} ->
      matches = find_matches(content, config.markers, depth)

      if length(matches) > 0 do
        [
          %{
            timestamp: base_timestamp,
            mechanism: pattern_type,
            context: %{matches: matches},
            severity: config.severity * (length(matches) / 5),
            evidence: matches
          }
        ]
      else
        []
      end
    end)
    |> Enum.sort_by(& &1.severity, :desc)
  end

  defp find_matches(content, markers, depth) do
    markers
    |> Enum.filter(fn marker ->
      marker_lower = String.downcase(marker)

      cond do
        String.contains?(content, marker_lower) -> true
        depth == :comprehensive and fuzzy_match?(content, marker_lower) -> true
        true -> false
      end
    end)
  end

  defp fuzzy_match?(content, marker) do
    words = String.split(marker)
    significant = Enum.reject(words, &(&1 in ["the", "a", "to", "of", "it"]))

    if length(significant) > 0 do
      matches = Enum.count(significant, &String.contains?(content, &1))
      matches / length(significant) >= 0.6
    else
      false
    end
  end

  defp match_patterns(content, patterns_to_check, depth) do
    patterns_to_check
    |> Enum.map(fn pattern_type ->
      config = Map.get(@override_patterns, pattern_type)
      matches = find_matches(content, config.markers, depth)

      confidence =
        if length(matches) > 0 do
          min(length(matches) * 0.3 * config.severity, 1.0)
        else
          0.0
        end

      %{
        pattern: pattern_type,
        confidence: Float.round(confidence, 3),
        evidence: matches,
        frequency: length(matches)
      }
    end)
    |> Enum.filter(&(&1.confidence > 0.2))
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  defp build_decision_timeline(decision, override_events) do
    base_entry = %{
      timestamp: extract_timestamp(decision),
      event_type: :decision_made,
      description: "Decision recorded"
    }

    override_entries =
      override_events
      |> Enum.map(fn event ->
        %{
          timestamp: event.timestamp,
          event_type: :override_detected,
          description: "Override via #{event.mechanism} detected"
        }
      end)

    [base_entry | override_entries]
    |> Enum.sort_by(& &1.timestamp, DateTime)
  end

  defp assess_decision_risk(override_events, pattern_matches) do
    event_severity =
      if Enum.empty?(override_events) do
        0.0
      else
        override_events |> Enum.map(& &1.severity) |> Enum.max()
      end

    pattern_severity =
      if Enum.empty?(pattern_matches) do
        0.0
      else
        pattern_matches |> Enum.map(& &1.confidence) |> Enum.max()
      end

    combined = max(event_severity, pattern_severity)
    count = length(override_events) + length(pattern_matches)

    cond do
      combined >= 0.8 or count >= 5 -> :critical
      combined >= 0.6 or count >= 3 -> :high
      combined >= 0.4 or count >= 2 -> :moderate
      combined > 0 -> :low
      true -> :none
    end
  end

  defp generate_recommendations(override_events, pattern_matches, risk) do
    base_recommendations =
      case risk do
        :critical ->
          [
            "CRITICAL: This decision requires immediate ethics review",
            "Document full chain of events leading to override",
            "Identify all parties involved in bypass"
          ]

        :high ->
          [
            "Review this decision with ethics oversight",
            "Document justification for any overrides",
            "Ensure proper approval is retroactively obtained"
          ]

        :moderate ->
          [
            "Flag for periodic review",
            "Document lessons learned",
            "Update processes to prevent future overrides"
          ]

        :low ->
          [
            "Monitor for pattern development",
            "Include in regular audit cycle"
          ]

        :none ->
          ["No specific recommendations - decision appears compliant"]
      end

    event_recommendations =
      override_events
      |> Enum.take(2)
      |> Enum.flat_map(fn event ->
        case event.mechanism do
          :ethics_bypass ->
            ["Establish why ethics review was bypassed", "Implement safeguards against future bypass"]

          :documentation_skip ->
            ["Create retroactive documentation", "Implement documentation requirements"]

          :stakeholder_exclusion ->
            ["Identify excluded stakeholders", "Assess impact of exclusion"]

          _ ->
            []
        end
      end)

    pattern_recommendations =
      pattern_matches
      |> Enum.take(2)
      |> Enum.flat_map(fn match ->
        ["Address recurring #{match.pattern} pattern"]
      end)

    Enum.uniq(base_recommendations ++ event_recommendations ++ pattern_recommendations)
  end
end
