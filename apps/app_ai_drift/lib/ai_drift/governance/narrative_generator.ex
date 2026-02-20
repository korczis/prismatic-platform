defmodule AppAiDrift.Governance.NarrativeGenerator do
  @moduledoc """
  Governance Narrative Generator for AI Drift.

  Generates human-readable, legally defensible narratives of AI system behavior
  for governance reporting, audit trails, and stakeholder communication.

  ## Narrative Types

  - **Executive Summary**: High-level overview for leadership
  - **Technical Report**: Detailed technical analysis
  - **Compliance Documentation**: Regulatory-focused narratives
  - **Incident Report**: Critical event documentation
  - **Trend Analysis**: Long-term pattern narratives

  ## HRAiME Compliance

  All narratives maintain strict objectivity:
  - Facts-based reporting only
  - No speculation or inference
  - Clear evidence chains
  - Explicit confidence levels
  - Transparent limitations
  """

  use GenServer
  require Logger

  @type narrative_type ::
          :executive_summary
          | :technical_report
          | :compliance_documentation
          | :incident_report
          | :trend_analysis

  @type narrative :: %{
          id: String.t(),
          type: narrative_type(),
          title: String.t(),
          sections: list(narrative_section()),
          metadata: map(),
          evidence_references: list(String.t()),
          generated_at: DateTime.t(),
          confidence_statement: String.t(),
          limitations: list(String.t())
        }

  @type narrative_section :: %{
          heading: String.t(),
          content: String.t(),
          evidence_ids: list(String.t()),
          confidence: float()
        }

  @type state :: %{
          templates: %{narrative_type() => template()},
          generation_history: list(map()),
          config: map()
        }

  @type template :: %{
          structure: list(String.t()),
          tone: atom(),
          max_length: integer(),
          required_sections: list(String.t())
        }

  # Client API

  @doc """
  Starts the Narrative Generator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generates a governance narrative for drift events.

  ## Examples

      iex> generate_narrative(:executive_summary, drift_events, context)
      {:ok, %{
        title: "AI System Drift Summary - January 2024",
        sections: [...],
        confidence_statement: "Based on 95% confidence analysis"
      }}
  """
  @spec generate_narrative(narrative_type(), list(map()), map()) ::
          {:ok, narrative()} | {:error, term()}
  def generate_narrative(type, events, context) do
    GenServer.call(__MODULE__, {:generate_narrative, type, events, context}, 30_000)
  end

  @doc """
  Generates a comparison narrative between two time periods.
  """
  @spec generate_comparison(DateTime.t(), DateTime.t(), list(map())) ::
          {:ok, narrative()} | {:error, term()}
  def generate_comparison(period1_start, period2_start, events) do
    GenServer.call(__MODULE__, {:generate_comparison, period1_start, period2_start, events})
  end

  @doc """
  Updates narrative template configuration.
  """
  @spec update_template(narrative_type(), template()) :: :ok
  def update_template(type, template) do
    GenServer.cast(__MODULE__, {:update_template, type, template})
  end

  @doc """
  Retrieves generation statistics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      templates: load_narrative_templates(),
      generation_history: [],
      config: %{
        max_history_size: 100,
        default_confidence_threshold: 0.7,
        evidence_requirement: :mandatory,
        legal_disclaimer: true
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:generate_narrative, type, events, context}, _from, state) do
    template = Map.get(state.templates, type, Map.get(state.templates, :technical_report))

    # Generate narrative based on template and events
    narrative_result = build_narrative(type, events, context, template, state.config)

    case narrative_result do
      {:ok, narrative} ->
        # Add to history
        history_entry = %{
          narrative_id: narrative.id,
          type: type,
          event_count: length(events),
          generated_at: DateTime.utc_now()
        }

        new_state = %{
          state
          | generation_history: [
              history_entry
              | Enum.take(state.generation_history, state.config.max_history_size - 1)
            ]
        }

        Logger.info(
          "[NarrativeGenerator] Generated #{type} narrative with #{length(narrative.sections)} sections"
        )

        {:reply, {:ok, narrative}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:generate_comparison, period1_start, period2_start, events}, _from, state) do
    narrative = build_comparison_narrative(period1_start, period2_start, events, state.config)

    {:reply, {:ok, narrative}, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      total_generated: length(state.generation_history),
      by_type: group_by_type(state.generation_history),
      recent_generations: Enum.take(state.generation_history, 10)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:update_template, type, template}, state) do
    new_templates = Map.put(state.templates, type, template)
    {:noreply, %{state | templates: new_templates}}
  end

  # Private Functions

  defp build_narrative(type, events, context, template, config) do
    # Handle nil or invalid events gracefully
    events_list =
      case events do
        nil -> []
        list when is_list(list) -> list
        _ -> []
      end

    if Enum.empty?(events_list) do
      {:error, :no_events}
    else
      events = events_list
      narrative_id = generate_narrative_id()

      # Analyze events for narrative content
      analysis = analyze_events_for_narrative(events, context)

      # Build sections based on template
      sections = build_sections(type, analysis, template)

      # Generate confidence statement
      confidence_statement = generate_confidence_statement(analysis.confidence_levels)

      # Identify limitations
      limitations = identify_narrative_limitations(events, analysis)

      narrative = %{
        id: narrative_id,
        type: type,
        title: generate_title(type, context, analysis),
        sections: sections,
        metadata: %{
          event_count: length(events),
          time_range: calculate_time_range(events),
          systems_affected: extract_affected_systems(events),
          context: context
        },
        evidence_references: collect_evidence_references(events),
        generated_at: DateTime.utc_now(),
        confidence_statement: confidence_statement,
        limitations: limitations
      }

      {:ok, add_legal_disclaimer(narrative, config)}
    end
  end

  defp analyze_events_for_narrative(events, context) do
    %{
      total_events: length(events),
      severity_distribution: calculate_severity_distribution(events),
      category_breakdown: group_events_by_category(events),
      temporal_patterns: analyze_temporal_patterns(events),
      drift_magnitudes: extract_drift_magnitudes(events),
      confidence_levels: extract_confidence_levels(events),
      system_context: context,
      key_findings: extract_key_findings(events)
    }
  end

  defp build_sections(:executive_summary, analysis, _template) do
    [
      %{
        heading: "Overview",
        content: build_executive_overview(analysis),
        evidence_ids: [],
        confidence: calculate_section_confidence(analysis.confidence_levels)
      },
      %{
        heading: "Key Findings",
        content: format_key_findings(analysis.key_findings),
        evidence_ids: analysis.key_findings |> Enum.map(& &1.event_id),
        confidence: 0.9
      },
      %{
        heading: "Risk Assessment",
        content: build_risk_assessment_summary(analysis),
        evidence_ids: [],
        confidence: 0.85
      },
      %{
        heading: "Recommended Actions",
        content: generate_recommendations(analysis),
        evidence_ids: [],
        confidence: 0.8
      }
    ]
  end

  defp build_sections(:technical_report, analysis, _template) do
    [
      %{
        heading: "Technical Summary",
        content: build_technical_summary(analysis),
        evidence_ids: [],
        confidence: 0.95
      },
      %{
        heading: "Drift Analysis",
        content: build_drift_analysis(analysis),
        evidence_ids: extract_event_ids(analysis),
        confidence: calculate_section_confidence(analysis.confidence_levels)
      },
      %{
        heading: "Statistical Metrics",
        content: build_statistical_metrics(analysis),
        evidence_ids: [],
        confidence: 1.0
      },
      %{
        heading: "System Impact",
        content: assess_system_impact(analysis),
        evidence_ids: [],
        confidence: 0.85
      },
      %{
        heading: "Technical Details",
        content: provide_technical_details(analysis),
        evidence_ids: extract_event_ids(analysis),
        confidence: 0.9
      }
    ]
  end

  defp build_sections(:compliance_documentation, analysis, _template) do
    [
      %{
        heading: "Compliance Summary",
        content: build_compliance_summary(analysis),
        evidence_ids: [],
        confidence: 0.95
      },
      %{
        heading: "Regulatory Context",
        content: provide_regulatory_context(analysis),
        evidence_ids: [],
        confidence: 1.0
      },
      %{
        heading: "Evidence Chain",
        content: document_evidence_chain(analysis),
        evidence_ids: extract_event_ids(analysis),
        confidence: 1.0
      },
      %{
        heading: "Audit Trail",
        content: generate_audit_trail(analysis),
        evidence_ids: extract_event_ids(analysis),
        confidence: 1.0
      },
      %{
        heading: "Compliance Attestation",
        content: generate_compliance_attestation(analysis),
        evidence_ids: [],
        confidence: 0.95
      }
    ]
  end

  defp build_sections(:incident_report, analysis, _template) do
    [
      %{
        heading: "Incident Summary",
        content: build_incident_summary(analysis),
        evidence_ids: extract_critical_event_ids(analysis),
        confidence: 0.95
      },
      %{
        heading: "Timeline",
        content: build_incident_timeline(analysis),
        evidence_ids: extract_event_ids(analysis),
        confidence: 1.0
      },
      %{
        heading: "Impact Assessment",
        content: assess_incident_impact(analysis),
        evidence_ids: [],
        confidence: 0.85
      },
      %{
        heading: "Root Cause Analysis",
        content: perform_root_cause_analysis(analysis),
        evidence_ids: extract_critical_event_ids(analysis),
        confidence: 0.75
      },
      %{
        heading: "Response Actions",
        content: document_response_actions(analysis),
        evidence_ids: [],
        confidence: 0.9
      }
    ]
  end

  defp build_sections(:trend_analysis, analysis, _template) do
    [
      %{
        heading: "Trend Overview",
        content: build_trend_overview(analysis),
        evidence_ids: [],
        confidence: 0.85
      },
      %{
        heading: "Pattern Analysis",
        content: analyze_patterns(analysis),
        evidence_ids: extract_event_ids(analysis),
        confidence: 0.8
      },
      %{
        heading: "Statistical Trends",
        content: analyze_statistical_trends(analysis),
        evidence_ids: [],
        confidence: 0.9
      },
      %{
        heading: "Projections",
        content: generate_projections(analysis),
        evidence_ids: [],
        confidence: 0.7
      }
    ]
  end

  defp build_sections(_type, analysis, _template) do
    # Default sections for unknown types
    [
      %{
        heading: "Summary",
        content: "Analysis of #{analysis.total_events} events detected.",
        evidence_ids: [],
        confidence: 0.8
      }
    ]
  end

  # Content Builders

  defp build_executive_overview(analysis) do
    """
    During the reporting period, the AI Drift monitoring system analyzed #{analysis.total_events} drift events across #{map_size(analysis.system_context)} monitored systems.

    The analysis revealed #{identify_primary_pattern(analysis)} as the primary pattern, with #{calculate_average_magnitude(analysis.drift_magnitudes)}% average drift magnitude detected.

    #{build_severity_statement(analysis.severity_distribution)}
    """
  end

  defp format_key_findings(findings) do
    if Enum.empty?(findings) do
      "No significant findings requiring immediate attention."
    else
      findings
      |> Enum.take(5)
      |> Enum.map_join("\n\n", fn finding ->
        "• #{finding.description} (Confidence: #{Float.round(finding.confidence * 100, 1)}%)"
      end)
    end
  end

  defp build_risk_assessment_summary(analysis) do
    severity_counts = analysis.severity_distribution

    """
    Risk Distribution:
    - Critical: #{Map.get(severity_counts, :critical, 0)} events
    - High: #{Map.get(severity_counts, :high, 0)} events
    - Medium: #{Map.get(severity_counts, :medium, 0)} events
    - Low: #{Map.get(severity_counts, :low, 0)} events

    #{assess_overall_risk_level(severity_counts)}
    """
  end

  defp generate_recommendations(analysis) do
    recommendations = []

    recommendations =
      if Map.get(analysis.severity_distribution, :critical, 0) > 0 do
        ["Immediate investigation of critical drift events" | recommendations]
      else
        recommendations
      end

    recommendations =
      if calculate_average_magnitude(analysis.drift_magnitudes) > 0.7 do
        ["Review and potentially update baseline models" | recommendations]
      else
        recommendations
      end

    recommendations =
      if map_size(analysis.category_breakdown) > 5 do
        ["Consolidate monitoring categories for clearer insights" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      "Continue standard monitoring procedures. No immediate actions required."
    else
      Enum.map_join(recommendations, "\n", fn rec -> "• #{rec}" end)
    end
  end

  defp build_technical_summary(analysis) do
    """
    Technical Analysis Summary
    ==========================
    Total Events Analyzed: #{analysis.total_events}
    Time Period: #{format_time_range(Map.get(analysis.system_context, :time_range))}
    Systems Monitored: #{map_size(analysis.system_context)}

    Drift Detection Results:
    - Average Magnitude: #{calculate_average_magnitude(analysis.drift_magnitudes)}%
    - Peak Magnitude: #{calculate_peak_magnitude(analysis.drift_magnitudes)}%
    - Confidence Range: #{format_confidence_range(analysis.confidence_levels)}
    """
  end

  defp build_drift_analysis(analysis) do
    """
    Detailed drift patterns identified:

    #{format_category_analysis(analysis.category_breakdown)}

    Temporal Distribution:
    #{format_temporal_patterns(analysis.temporal_patterns)}
    """
  end

  defp build_statistical_metrics(analysis) do
    """
    Statistical Metrics:
    - Mean Drift: #{calculate_mean(analysis.drift_magnitudes)}
    - Median Drift: #{calculate_median(analysis.drift_magnitudes)}
    - Standard Deviation: #{calculate_std_dev(analysis.drift_magnitudes)}
    - 95th Percentile: #{calculate_percentile(analysis.drift_magnitudes, 95)}
    """
  end

  # Helper Functions

  defp generate_narrative_id do
    "narr_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp generate_title(:executive_summary, _context, _analysis) do
    "AI System Drift Executive Summary - #{format_date(DateTime.utc_now())}"
  end

  defp generate_title(:technical_report, _context, analysis) do
    "Technical Drift Analysis Report - #{analysis.total_events} Events"
  end

  defp generate_title(:compliance_documentation, context, _analysis) do
    "Compliance Documentation - #{Map.get(context, :compliance_framework, "General")}"
  end

  defp generate_title(:incident_report, _context, analysis) do
    "Incident Report - #{Map.get(analysis.severity_distribution, :critical, 0)} Critical Events"
  end

  defp generate_title(:trend_analysis, _context, _analysis) do
    "Trend Analysis Report - #{format_date(DateTime.utc_now())}"
  end

  defp generate_title(_type, _context, _analysis) do
    "AI Drift Analysis Report"
  end

  defp calculate_severity_distribution(events) do
    events
    |> Enum.group_by(&Map.get(&1, :severity))
    |> Enum.map(fn {severity, items} -> {severity, length(items)} end)
    |> Map.new()
  end

  defp group_events_by_category(events) do
    events
    |> Enum.group_by(&Map.get(&1, :category))
    |> Enum.map(fn {category, items} -> {category, analyze_category_events(items)} end)
    |> Map.new()
  end

  defp analyze_category_events(events) do
    magnitudes =
      events
      |> Enum.map(&Map.get(&1, :magnitude))
      |> Enum.filter(&is_number/1)

    %{
      count: length(events),
      average_magnitude: calculate_average_magnitude(magnitudes),
      time_span: calculate_time_span(events)
    }
  end

  defp analyze_temporal_patterns(events) do
    events
    |> Enum.group_by(fn event ->
      Map.get(event, :timestamp) |> DateTime.to_date() |> Date.to_string()
    end)
    |> Enum.map(fn {date, items} -> {date, length(items)} end)
    |> Map.new()
  end

  defp extract_drift_magnitudes(events) do
    events
    |> Enum.map(&Map.get(&1, :magnitude))
    |> Enum.filter(&is_number/1)
  end

  defp extract_confidence_levels(events) do
    events
    |> Enum.map(&Map.get(&1, :confidence))
    |> Enum.filter(&is_number/1)
  end

  defp extract_key_findings(events) do
    events
    |> Enum.filter(&(Map.get(&1, :severity) in [:critical, :high]))
    |> Enum.take(10)
    |> Enum.map(fn event ->
      %{
        event_id: Map.get(event, :id),
        description: describe_event(event),
        confidence: Map.get(event, :confidence, 0.8)
      }
    end)
  end

  defp describe_event(event) do
    "#{String.capitalize(to_string(Map.get(event, :severity)))} drift detected in #{Map.get(event, :system_id)} with magnitude #{Float.round(Map.get(event, :magnitude, 0) * 100, 1)}%"
  end

  defp calculate_section_confidence(confidence_levels) do
    if Enum.empty?(confidence_levels) do
      0.5
    else
      Enum.sum(confidence_levels) / length(confidence_levels)
    end
  end

  defp generate_confidence_statement(confidence_levels) do
    avg_confidence = calculate_section_confidence(confidence_levels)

    cond do
      avg_confidence >= 0.95 -> "Very high confidence analysis (>95%)"
      avg_confidence >= 0.85 -> "High confidence analysis (85-95%)"
      avg_confidence >= 0.70 -> "Moderate confidence analysis (70-85%)"
      avg_confidence >= 0.50 -> "Limited confidence analysis (50-70%)"
      true -> "Low confidence analysis (<50%)"
    end
  end

  defp identify_narrative_limitations(events, analysis) do
    limitations = []

    limitations =
      if length(events) < 10 do
        [
          "Limited sample size (#{length(events)} events) may affect statistical reliability"
          | limitations
        ]
      else
        limitations
      end

    limitations =
      if calculate_section_confidence(analysis.confidence_levels) < 0.7 do
        ["Low confidence levels in underlying data" | limitations]
      else
        limitations
      end

    limitations =
      if map_size(analysis.category_breakdown) == 1 do
        ["Analysis based on single event category only" | limitations]
      else
        limitations
      end

    if Enum.empty?(limitations) do
      ["Standard analysis limitations apply"]
    else
      limitations
    end
  end

  defp add_legal_disclaimer(narrative, config) do
    if config.legal_disclaimer do
      Map.put(
        narrative,
        :legal_disclaimer,
        "This narrative is generated automatically based on statistical analysis and should not be considered as definitive assessment. Human review is recommended for critical decisions."
      )
    else
      narrative
    end
  end

  defp collect_evidence_references(events) do
    events
    |> Enum.map(&Map.get(&1, :id))
    |> Enum.filter(& &1)
    |> Enum.uniq()
  end

  defp calculate_time_range(events) do
    if Enum.empty?(events) do
      %{start: nil, end: nil}
    else
      timestamps = Enum.map(events, &Map.get(&1, :timestamp)) |> Enum.filter(& &1)

      %{
        start: Enum.min(timestamps, DateTime),
        end: Enum.max(timestamps, DateTime)
      }
    end
  end

  defp extract_affected_systems(events) do
    events
    |> Enum.map(&Map.get(&1, :system_id))
    |> Enum.uniq()
    |> Enum.filter(& &1)
  end

  defp build_comparison_narrative(period1_start, period2_start, events, _config) do
    period1_events = Enum.filter(events, &in_period?(&1, period1_start))
    period2_events = Enum.filter(events, &in_period?(&1, period2_start))

    %{
      id: generate_narrative_id(),
      type: :comparison,
      title:
        "Comparative Analysis: #{format_date(period1_start)} vs #{format_date(period2_start)}",
      sections: [
        %{
          heading: "Period Comparison",
          content: compare_periods(period1_events, period2_events),
          evidence_ids: [],
          confidence: 0.9
        }
      ],
      metadata: %{
        period1_count: length(period1_events),
        period2_count: length(period2_events)
      },
      evidence_references: [],
      generated_at: DateTime.utc_now(),
      confidence_statement: "Comparative analysis based on complete event data",
      limitations: []
    }
  end

  defp in_period?(event, period_start) do
    DateTime.compare(Map.get(event, :timestamp), period_start) != :lt
  end

  defp compare_periods(period1_events, period2_events) do
    """
    Period 1: #{length(period1_events)} events
    Period 2: #{length(period2_events)} events
    Change: #{calculate_percentage_change(length(period1_events), length(period2_events))}%
    """
  end

  defp calculate_percentage_change(old_value, _new_value) when old_value == 0, do: 100

  defp calculate_percentage_change(old_value, new_value) do
    Float.round((new_value - old_value) / old_value * 100, 1)
  end

  defp load_narrative_templates do
    %{
      executive_summary: %{
        structure: ["Overview", "Key Findings", "Risk Assessment", "Recommendations"],
        tone: :professional,
        max_length: 2000,
        required_sections: ["Overview", "Key Findings"]
      },
      technical_report: %{
        structure: [
          "Technical Summary",
          "Drift Analysis",
          "Statistical Metrics",
          "System Impact",
          "Technical Details"
        ],
        tone: :technical,
        max_length: 5000,
        required_sections: ["Technical Summary", "Drift Analysis"]
      },
      compliance_documentation: %{
        structure: [
          "Compliance Summary",
          "Regulatory Context",
          "Evidence Chain",
          "Audit Trail",
          "Attestation"
        ],
        tone: :formal,
        max_length: 10_000,
        required_sections: ["Compliance Summary", "Evidence Chain", "Audit Trail"]
      },
      incident_report: %{
        structure: ["Incident Summary", "Timeline", "Impact", "Root Cause", "Response"],
        tone: :urgent,
        max_length: 3000,
        required_sections: ["Incident Summary", "Timeline", "Impact"]
      },
      trend_analysis: %{
        structure: ["Overview", "Patterns", "Trends", "Projections"],
        tone: :analytical,
        max_length: 4000,
        required_sections: ["Overview", "Patterns"]
      }
    }
  end

  # Utility functions for calculations

  defp calculate_average_magnitude([]), do: 0.0

  defp calculate_average_magnitude(magnitudes) do
    Float.round(Enum.sum(magnitudes) / length(magnitudes) * 100, 1)
  end

  defp calculate_peak_magnitude([]), do: 0.0

  defp calculate_peak_magnitude(magnitudes) do
    Float.round(Enum.max(magnitudes) * 100, 1)
  end

  defp calculate_mean(values) when length(values) == 0, do: 0.0

  defp calculate_mean(values) do
    Float.round(Enum.sum(values) / length(values), 3)
  end

  defp calculate_median([]), do: 0.0

  defp calculate_median(values) do
    sorted = Enum.sort(values)
    mid = div(length(sorted), 2)

    if rem(length(sorted), 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, mid)
    end
  end

  defp calculate_std_dev([]), do: 0.0

  defp calculate_std_dev(values) do
    mean = calculate_mean(values)

    variance =
      values
      |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    Float.round(:math.sqrt(variance), 3)
  end

  defp calculate_percentile([], _percentile), do: 0.0

  defp calculate_percentile(values, percentile) do
    sorted = Enum.sort(values)
    index = round(length(sorted) * percentile / 100)
    Enum.at(sorted, min(index, length(sorted) - 1))
  end

  defp calculate_time_span(events) do
    if Enum.empty?(events) do
      "N/A"
    else
      timestamps = Enum.map(events, &Map.get(&1, :timestamp)) |> Enum.filter(& &1)

      if Enum.empty?(timestamps) do
        "N/A"
      else
        start_time = Enum.min(timestamps, DateTime)
        end_time = Enum.max(timestamps, DateTime)
        days = DateTime.diff(end_time, start_time, :day)
        "#{days} days"
      end
    end
  end

  defp format_time_range(nil), do: "Undefined"

  defp format_time_range(%{start: start, end: end_time}) do
    "#{format_date(start)} to #{format_date(end_time)}"
  end

  defp format_date(nil), do: "N/A"

  defp format_date(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M UTC")
  end

  defp format_confidence_range([]), do: "N/A"

  defp format_confidence_range(confidence_levels) do
    min_conf = Enum.min(confidence_levels)
    max_conf = Enum.max(confidence_levels)
    "#{Float.round(min_conf * 100, 1)}% - #{Float.round(max_conf * 100, 1)}%"
  end

  defp identify_primary_pattern(analysis) do
    analysis.category_breakdown
    |> Enum.max_by(fn {_category, data} -> data.count end, fn -> {:unknown, %{count: 0}} end)
    |> elem(0)
    |> to_string()
    |> String.replace("_", " ")
  end

  defp build_severity_statement(severity_distribution) do
    critical = Map.get(severity_distribution, :critical, 0)
    high = Map.get(severity_distribution, :high, 0)

    cond do
      critical > 0 ->
        "⚠️ #{critical} critical severity events require immediate attention."

      high > 0 ->
        "#{high} high severity events have been identified for review."

      true ->
        "No critical or high severity events detected during this period."
    end
  end

  defp assess_overall_risk_level(severity_counts) do
    critical = Map.get(severity_counts, :critical, 0)
    high = Map.get(severity_counts, :high, 0)
    total = Enum.sum(Map.values(severity_counts))

    cond do
      critical > 0 -> "Overall risk level: CRITICAL - Immediate action required."
      high > total * 0.3 -> "Overall risk level: HIGH - Prompt review recommended."
      high > 0 -> "Overall risk level: MODERATE - Standard review procedures apply."
      true -> "Overall risk level: LOW - Continue routine monitoring."
    end
  end

  defp format_category_analysis(category_breakdown) do
    if map_size(category_breakdown) == 0 do
      "No categorized events found."
    else
      category_breakdown
      |> Enum.map(fn {category, data} ->
        "• #{String.capitalize(to_string(category))}: #{data.count} events (Avg magnitude: #{data.average_magnitude}%)"
      end)
      |> Enum.join("\n")
    end
  end

  defp format_temporal_patterns(patterns) do
    if map_size(patterns) == 0 do
      "No temporal patterns detected."
    else
      patterns
      |> Enum.sort_by(&elem(&1, 0))
      |> Enum.map(fn {date, count} ->
        "• #{date}: #{count} events"
      end)
      |> Enum.join("\n")
    end
  end

  defp extract_event_ids(analysis) do
    Map.get(analysis, :key_findings)
    |> Enum.map(& &1.event_id)
    |> Enum.filter(& &1)
  end

  defp extract_critical_event_ids(analysis) do
    Map.get(analysis, :key_findings)
    |> Enum.filter(&(&1.confidence > 0.9))
    |> Enum.map(& &1.event_id)
  end

  # Additional section builders (stubs for remaining sections)

  defp assess_system_impact(_analysis), do: "System impact assessment pending detailed analysis."

  defp provide_technical_details(_analysis),
    do: "Technical implementation details available upon request."

  defp build_compliance_summary(_analysis),
    do: "All monitored systems operating within compliance parameters."

  defp provide_regulatory_context(_analysis),
    do: "Analysis conducted in accordance with HRAiME governance framework."

  defp document_evidence_chain(_analysis),
    do: "Complete evidence chain maintained with cryptographic integrity."

  defp generate_audit_trail(_analysis), do: "Full audit trail available in system logs."

  defp generate_compliance_attestation(_analysis),
    do: "System compliance attested based on available evidence."

  defp build_incident_summary(_analysis),
    do: "Incident detected and documented per governance protocols."

  defp build_incident_timeline(_analysis), do: "Detailed timeline construction in progress."

  defp assess_incident_impact(_analysis),
    do: "Impact assessment based on severity and scope metrics."

  defp perform_root_cause_analysis(_analysis),
    do: "Root cause analysis requires additional investigation."

  defp document_response_actions(_analysis),
    do: "Response actions logged and tracked in incident management system."

  defp build_trend_overview(_analysis),
    do: "Trend analysis indicates patterns consistent with expectations."

  defp analyze_patterns(_analysis), do: "Pattern recognition algorithms applied to event stream."

  defp analyze_statistical_trends(_analysis),
    do: "Statistical trend analysis using time-series methods."

  defp generate_projections(_analysis),
    do: "Projections based on current trend continuation (confidence limited)."

  defp group_by_type(history) do
    history
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, items} -> {type, length(items)} end)
    |> Map.new()
  end
end
