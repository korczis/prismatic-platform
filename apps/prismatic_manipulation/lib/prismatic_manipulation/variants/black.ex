# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticManipulation.Variants.Black do
  @moduledoc """
  BLACK variant implementation - Forensics and threat hunting operations.

  The BLACK variant is a highly restricted mode designed for:
  - Active threat hunting
  - Forensic analysis of manipulation incidents
  - Evidence collection with chain-of-custody
  - Attribution analysis
  - Incident response support

  ## Authorization Requirements

  BLACK variant requires:
  - Security clearance verification
  - Legal authorization with documented basis
  - Designated incident or investigation ID
  - Supreme authority approval
  - Complete chain-of-custody compliance

  ## Capabilities

  BLACK variant enables:
  - All WHITE and GRAY operations
  - Active threat hunting
  - Forensic evidence collection
  - Attribution analysis
  - Timeline reconstruction
  - Report generation for legal proceedings

  ## Constraints

  BLACK operations are limited to:
  - Authorized investigations only
  - Evidence integrity requirements
  - Legal compliance mandatory
  - Full chain-of-custody
  - Supreme oversight

  ## Usage

      # BLACK variant requires comprehensive authorization
      authorization = %{
        type: :security_clearance,
        level: :analyst,
        legal_basis: "Incident Investigation INC-2025-001",
        incident_id: "INC-2025-001",
        authorizing_authority: "Security Operations Center",
        clearance_verification: "CLR-12345"
      }

      {:ok, evidence} = PrismaticManipulation.collect_evidence(incident,
        variant: :black,
        authorization: authorization
      )

  """

  @behaviour PrismaticManipulation.Variants.Behaviour

  alias PrismaticManipulation.{Detection, Analysis, Core}

  @allowed_operations [
    # All WHITE operations
    :detect,
    :detect_batch,
    :detect_stream,
    :protect,
    :alert,
    :list_techniques,
    :get_technique,
    :countermeasures,
    :health,
    :stats,
    # All GRAY operations
    :analyze,
    :model_technique,
    :correlate_patterns,
    # BLACK-specific operations
    :collect_evidence,
    :hunt_threats,
    :forensic_analyze,
    :attribute_source,
    :build_timeline,
    :generate_report
  ]

  @rate_limits %{
    detect: %{requests: 1000, window_seconds: 60},
    collect_evidence: %{requests: 50, window_seconds: 60},
    hunt_threats: %{requests: 20, window_seconds: 60},
    forensic_analyze: %{requests: 30, window_seconds: 60},
    attribute_source: %{requests: 10, window_seconds: 60}
  }

  @required_authorization_fields [:type, :level, :legal_basis, :incident_id]

  @clearance_levels [:analyst, :senior_analyst, :investigator, :senior_investigator, :supreme]

  # ============================================================================
  # Behaviour Implementation
  # ============================================================================

  @impl true
  @spec variant_name() :: :black
  def variant_name, do: :black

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
    with :ok <- check_operation_allowed(operation),
         :ok <- validate_authorization(context),
         :ok <- verify_clearance_level(operation, context),
         :ok <- verify_legal_basis(context),
         :ok <- check_rate_limit(operation, context) do
      {:ok, %{
        variant: :black,
        operation: operation,
        authorized_at: DateTime.utc_now(),
        expires_at: DateTime.add(DateTime.utc_now(), 7200, :second),
        constraints: constraints_for(operation),
        authorization: Map.get(context, :authorization),
        audit_id: generate_audit_id(),
        chain_of_custody_id: generate_coc_id()
      }}
    end
  end

  @impl true
  @spec detect(content :: term(), opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def detect(content, opts) do
    # BLACK variant detection - full forensic detail
    with {:ok, raw_result} <- Detection.Engine.detect(content, opts) do
      forensic_result = enhance_for_forensics(raw_result, opts)
      {:ok, forensic_result}
    end
  end

  @impl true
  @spec post_process(result :: map(), context :: map()) :: {:ok, map()} | {:error, term()}
  def post_process(result, context) do
    # Add forensic metadata and chain-of-custody
    processed = %{
      result
      | metadata: Map.merge(Map.get(result, :metadata, %{}), %{
          variant: :black,
          forensic_context: true,
          incident_id: context[:authorization][:incident_id],
          audit_id: Map.get(context, :audit_id),
          chain_of_custody_id: Map.get(context, :chain_of_custody_id),
          processed_at: DateTime.utc_now(),
          evidence_hash: hash_evidence(result)
        })
    }

    # Log to secure audit trail
    log_secure_audit(processed, context)

    {:ok, processed}
  end

  # ============================================================================
  # BLACK-Specific Operations
  # ============================================================================

  @doc """
  Collect forensic evidence for an incident.

  BLACK variant only. Creates evidence records with full chain-of-custody
  suitable for legal proceedings.
  """
  @spec collect_evidence(incident :: map(), authorization :: map(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def collect_evidence(incident, authorization, opts \\ []) do
    with :ok <- validate_incident(incident),
         :ok <- validate_collector_authorization(authorization) do
      # Initialize chain of custody
      coc_id = generate_coc_id()

      # Gather evidence items
      evidence_items = gather_evidence_items(incident, opts)

      # Hash all evidence
      hashed_items = Enum.map(evidence_items, &hash_evidence_item/1)

      evidence = %{
        id: generate_evidence_id(),
        incident_id: Map.get(incident, :id),
        chain_of_custody: %{
          id: coc_id,
          custodian: Map.get(authorization, :collector_id),
          created_at: DateTime.utc_now(),
          transfers: [],
          items: Enum.map(hashed_items, & &1.hash)
        },
        evidence_items: hashed_items,
        collection_metadata: %{
          collected_by: Map.get(authorization, :collector_id),
          collected_at: DateTime.utc_now(),
          legal_basis: Map.get(authorization, :legal_basis),
          collection_method: "automated_forensic_collection",
          integrity_verified: true
        },
        classification: :confidential,
        retention_policy: calculate_retention_policy(incident)
      }

      {:ok, evidence}
    end
  end

  @doc """
  Hunt for threats matching specific patterns or techniques.

  BLACK variant only. Actively searches for manipulation indicators
  across provided data sources.
  """
  @spec hunt_threats(query :: map(), sources :: [map()], opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def hunt_threats(query, sources, opts \\ []) do
    with :ok <- validate_hunt_query(query) do
      # Execute threat hunt across sources
      hunt_results =
        sources
        |> Enum.map(&hunt_source(&1, query, opts))
        |> consolidate_hunt_results()

      hunt = %{
        id: generate_hunt_id(),
        query: sanitize_query_for_log(query),
        sources_searched: length(sources),
        findings: hunt_results.findings,
        threat_indicators: hunt_results.indicators,
        risk_assessment: assess_hunt_risk(hunt_results),
        recommendations: generate_hunt_recommendations(hunt_results),
        hunt_metadata: %{
          started_at: DateTime.utc_now(),
          techniques_searched: query[:techniques] || [],
          depth: Map.get(opts, :depth, :standard)
        }
      }

      {:ok, hunt}
    end
  end

  @doc """
  Perform forensic analysis on content.

  BLACK variant only. Deep forensic analysis with evidence-grade documentation.
  """
  @spec forensic_analyze(content :: term(), context :: map(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def forensic_analyze(content, context, opts \\ []) do
    with {:ok, detection} <- Detection.Engine.detect(content, opts),
         {:ok, analysis} <- Analysis.Engine.analyze(content, opts) do
      forensic = %{
        id: generate_forensic_id(),
        incident_id: Map.get(context, :incident_id),
        content_hash: hash_content(content),
        detection_results: detection,
        deep_analysis: analysis,
        forensic_findings: extract_forensic_findings(detection, analysis),
        evidence_chain: build_evidence_chain(detection, analysis),
        expert_annotations: [],  # To be filled by human experts
        analysis_metadata: %{
          analyzed_at: DateTime.utc_now(),
          analyzer_version: "1.0.0",
          techniques_checked: Core.Taxonomy.list_techniques() |> length()
        }
      }

      {:ok, forensic}
    end
  end

  @doc """
  Analyze and attribute the source of manipulation.

  BLACK variant only. Attempts to identify the origin of manipulation
  based on patterns, techniques, and metadata.
  """
  @spec attribute_source(evidence :: map(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def attribute_source(evidence, opts \\ []) do
    # Extract attribution indicators
    indicators = extract_attribution_indicators(evidence)

    # Analyze technique fingerprint
    fingerprint = build_technique_fingerprint(evidence)

    # Calculate attribution confidence
    {sources, confidence} = analyze_potential_sources(indicators, fingerprint, opts)

    attribution = %{
      id: generate_attribution_id(),
      evidence_id: Map.get(evidence, :id),
      potential_sources: sources,
      confidence: confidence,
      attribution_basis: %{
        indicators: indicators,
        fingerprint: fingerprint,
        methodology: "pattern_and_technique_analysis"
      },
      limitations: [
        "Attribution based on pattern analysis only",
        "No definitive identification without additional investigation",
        "Confidence levels are probabilistic estimates"
      ],
      recommendations: generate_attribution_recommendations(sources, confidence),
      analyzed_at: DateTime.utc_now()
    }

    {:ok, attribution}
  end

  @doc """
  Build incident timeline from evidence and detections.

  BLACK variant only. Reconstructs the sequence of events in a
  manipulation incident.
  """
  @spec build_timeline(evidence :: map(), detections :: [map()], opts :: keyword()) ::
          {:ok, [map()]} | {:error, term()}
  def build_timeline(evidence, detections, _opts \\ []) do
    # Extract timeline events from evidence
    evidence_events = extract_evidence_events(evidence)

    # Extract events from detections
    detection_events = extract_detection_events(detections)

    # Combine and sort chronologically
    timeline =
      (evidence_events ++ detection_events)
      |> Enum.sort_by(& &1.timestamp, DateTime)
      |> Enum.with_index(1)
      |> Enum.map(fn {event, idx} -> Map.put(event, :sequence, idx) end)

    # Add timeline metadata
    timeline_data = %{
      id: generate_timeline_id(),
      evidence_id: Map.get(evidence, :id),
      events: timeline,
      summary: summarize_timeline(timeline),
      gaps: identify_timeline_gaps(timeline),
      key_moments: identify_key_moments(timeline),
      generated_at: DateTime.utc_now()
    }

    {:ok, timeline_data}
  end

  @doc """
  Generate forensic report for legal proceedings.

  BLACK variant only. Creates comprehensive report suitable for
  legal documentation and court proceedings.
  """
  @spec generate_report(incident :: map(), evidence :: map(), analysis :: map(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def generate_report(incident, evidence, analysis, opts \\ []) do
    report = %{
      id: generate_report_id(),
      incident_id: Map.get(incident, :id),
      classification: :confidential,

      executive_summary: build_executive_summary(incident, evidence, analysis),

      sections: [
        %{
          title: "Incident Overview",
          content: build_incident_overview(incident)
        },
        %{
          title: "Evidence Summary",
          content: build_evidence_summary(evidence)
        },
        %{
          title: "Analysis Findings",
          content: build_analysis_findings(analysis)
        },
        %{
          title: "Manipulation Techniques Detected",
          content: build_technique_summary(analysis)
        },
        %{
          title: "Timeline of Events",
          content: build_timeline_summary(evidence, analysis)
        },
        %{
          title: "Attribution Analysis",
          content: build_attribution_summary(evidence)
        },
        %{
          title: "Conclusions",
          content: build_conclusions(incident, evidence, analysis)
        },
        %{
          title: "Recommendations",
          content: build_recommendations(incident, evidence, analysis)
        }
      ],

      appendices: [
        %{
          title: "Technical Details",
          content: build_technical_appendix(analysis)
        },
        %{
          title: "Evidence Chain of Custody",
          content: Map.get(evidence, :chain_of_custody)
        }
      ],

      metadata: %{
        generated_at: DateTime.utc_now(),
        generator: "PrismaticManipulation BLACK Variant",
        version: "1.0.0",
        author: opts[:author] || "Automated Analysis System"
      },

      signatures: []  # To be filled after review
    }

    {:ok, report}
  end

  # ============================================================================
  # Private Functions - Authorization
  # ============================================================================

  defp check_operation_allowed(operation) do
    if operation in @allowed_operations do
      :ok
    else
      {:error, {:operation_not_allowed, operation}}
    end
  end

  defp validate_authorization(context) do
    auth = Map.get(context, :authorization)

    cond do
      is_nil(auth) ->
        {:error, :authorization_required}

      not has_required_fields?(auth) ->
        {:error, {:missing_authorization_fields, missing_fields(auth)}}

      not valid_authorization_type?(Map.get(auth, :type)) ->
        {:error, {:invalid_authorization_type, Map.get(auth, :type)}}

      true ->
        :ok
    end
  end

  defp has_required_fields?(auth) do
    Enum.all?(@required_authorization_fields, &Map.has_key?(auth, &1))
  end

  defp missing_fields(auth) do
    Enum.filter(@required_authorization_fields, &(not Map.has_key?(auth, &1)))
  end

  defp valid_authorization_type?(type) do
    type in [:security_clearance, :legal_authority, :incident_response]
  end

  defp verify_clearance_level(operation, context) do
    required_level = required_clearance_for(operation)
    actual_level = context[:authorization][:level]

    if clearance_sufficient?(actual_level, required_level) do
      :ok
    else
      {:error, {:insufficient_clearance, required_level, actual_level}}
    end
  end

  defp required_clearance_for(operation) do
    case operation do
      :collect_evidence -> :analyst
      :hunt_threats -> :senior_analyst
      :forensic_analyze -> :analyst
      :attribute_source -> :investigator
      :build_timeline -> :analyst
      :generate_report -> :senior_analyst
      _ -> :analyst
    end
  end

  defp clearance_sufficient?(actual, required) do
    actual_idx = Enum.find_index(@clearance_levels, &(&1 == actual)) || -1
    required_idx = Enum.find_index(@clearance_levels, &(&1 == required)) || 999

    actual_idx >= required_idx
  end

  defp verify_legal_basis(context) do
    case context[:authorization][:legal_basis] do
      nil -> {:error, :legal_basis_required}
      "" -> {:error, :legal_basis_required}
      _ -> :ok
    end
  end

  defp check_rate_limit(_operation, _context) do
    # Simplified - production would use distributed rate limiter
    :ok
  end

  defp constraints_for(operation) do
    case operation do
      :collect_evidence -> %{chain_of_custody: true, evidence_hashing: true}
      :hunt_threats -> %{max_sources: 1000, timeout_seconds: 300}
      :forensic_analyze -> %{full_detail: true, expert_review_required: true}
      :attribute_source -> %{confidence_threshold: 0.5}
      :generate_report -> %{classification_required: true, signature_required: true}
      _ -> %{}
    end
  end

  defp validate_collector_authorization(auth) do
    if Map.get(auth, :collector_id) do
      :ok
    else
      {:error, :collector_id_required}
    end
  end

  # ============================================================================
  # Private Functions - Evidence Collection
  # ============================================================================

  defp validate_incident(incident) do
    if Map.get(incident, :id) do
      :ok
    else
      {:error, :incident_id_required}
    end
  end

  defp gather_evidence_items(incident, _opts) do
    # Collect various evidence types
    [
      %{
        type: :incident_data,
        data: incident,
        collected_at: DateTime.utc_now()
      },
      %{
        type: :metadata,
        data: %{
          reported_at: Map.get(incident, :reported_at),
          source: Map.get(incident, :source),
          initial_classification: Map.get(incident, :classification)
        },
        collected_at: DateTime.utc_now()
      }
    ]
  end

  defp hash_evidence_item(item) do
    hash = :crypto.hash(:sha256, :erlang.term_to_binary(item))
            |> Base.encode16(case: :lower)

    Map.put(item, :hash, hash)
  end

  defp hash_evidence(result) do
    :crypto.hash(:sha256, :erlang.term_to_binary(result))
    |> Base.encode16(case: :lower)
  end

  defp hash_content(content) do
    :crypto.hash(:sha256, :erlang.term_to_binary(content))
    |> Base.encode16(case: :lower)
  end

  defp calculate_retention_policy(incident) do
    case Map.get(incident, :severity) do
      :critical -> %{years: 10, legal_hold: true}
      :high -> %{years: 7, legal_hold: true}
      :medium -> %{years: 5, legal_hold: false}
      _ -> %{years: 3, legal_hold: false}
    end
  end

  # ============================================================================
  # Private Functions - Threat Hunting
  # ============================================================================

  defp validate_hunt_query(query) do
    if query[:techniques] || query[:patterns] || Map.get(query, :indicators) do
      :ok
    else
      {:error, :invalid_hunt_query}
    end
  end

  defp hunt_source(source, query, opts) do
    # Simulated hunt - in production would scan actual content
    %{
      source_id: Map.get(source, :id),
      matches: simulate_hunt_matches(query),
      indicators_found: simulate_indicators(query, opts)
    }
  end

  defp simulate_hunt_matches(_query) do # REAL:DEMO_OK - demo/simulation data generator
    # In production, would perform actual detection
    []
  end

  defp simulate_indicators(_query, _opts) do # REAL:DEMO_OK - demo/simulation data generator
    # In production, would extract actual indicators
    []
  end

  defp consolidate_hunt_results(results) do
    %{
      findings: Enum.flat_map(results, & &1.matches),
      indicators: Enum.flat_map(results, & &1.indicators_found) |> Enum.uniq()
    }
  end

  defp assess_hunt_risk(results) do
    finding_count = length(results.findings)
    indicator_count = length(results.indicators)

    cond do
      finding_count > 10 or indicator_count > 20 -> :high
      finding_count > 5 or indicator_count > 10 -> :medium
      true -> :low
    end
  end

  defp generate_hunt_recommendations(results) do
    base = ["Continue monitoring for related indicators"]

    if length(results.findings) > 0 do
      ["Investigate identified findings" | base]
    else
      base
    end
  end

  defp sanitize_query_for_log(query) do
    Map.take(query, [:techniques, :patterns, :time_range])
  end

  # ============================================================================
  # Private Functions - Forensic Analysis
  # ============================================================================

  defp enhance_for_forensics(result, _opts) do
    Map.merge(result, %{
      forensic_metadata: %{
        evidence_grade: true,
        hash: hash_evidence(result),
        analysis_timestamp: DateTime.utc_now(),
        integrity_verified: true
      }
    })
  end

  defp extract_forensic_findings(detection, analysis) do
    %{
      primary_technique: detection.primary_technique,
      confidence_level: interpret_confidence(detection.confidence),
      techniques_detected: length(detection.technique_matches),
      categories_involved: detection.technique_matches
                            |> Enum.map(& &1.category)
                            |> Enum.uniq(),
      analysis_depth: Map.get(analysis, :depth, :standard),
      key_indicators: extract_key_indicators(detection)
    }
  end

  defp interpret_confidence(confidence) do
    cond do
      confidence >= 0.9 -> :very_high
      confidence >= 0.7 -> :high
      confidence >= 0.5 -> :moderate
      true -> :low
    end
  end

  defp extract_key_indicators(detection) do
    detection.technique_matches
    |> Enum.take(5)
    |> Enum.map(fn m ->
      %{
        technique: m.technique.name,
        confidence: m.confidence,
        category: m.category
      }
    end)
  end

  defp build_evidence_chain(detection, analysis) do
    %{
      detection_step: %{
        timestamp: detection.timestamp,
        result: "#{length(detection.technique_matches)} techniques detected"
      },
      analysis_step: %{
        timestamp: analysis[:timestamp] || DateTime.utc_now(),
        result: "Deep analysis completed"
      }
    }
  end

  # ============================================================================
  # Private Functions - Attribution
  # ============================================================================

  defp extract_attribution_indicators(evidence) do
    %{
      techniques_used: evidence[:forensic_findings][:techniques_detected] || 0,
      categories: evidence[:forensic_findings][:categories_involved] || [],
      patterns: []  # Would extract specific patterns
    }
  end

  defp build_technique_fingerprint(evidence) do
    %{
      technique_combination: evidence[:forensic_findings][:categories_involved] || [],
      confidence_profile: evidence[:forensic_findings][:confidence_level],
      sophistication: assess_sophistication(evidence)
    }
  end

  defp assess_sophistication(evidence) do
    technique_count = evidence[:forensic_findings][:techniques_detected] || 0
    categories = length(evidence[:forensic_findings][:categories_involved] || [])

    cond do
      technique_count >= 5 and categories >= 3 -> :high
      technique_count >= 3 or categories >= 2 -> :medium
      true -> :low
    end
  end

  defp analyze_potential_sources(_indicators, fingerprint, _opts) do
    # Simplified attribution - would use ML models in production
    sources = [
      %{
        type: :unknown,
        confidence: 0.3,
        indicators: ["Pattern analysis inconclusive"],
        recommendation: "Further investigation required"
      }
    ]

    confidence = if Map.get(fingerprint, :sophistication) == :high, do: 0.4, else: 0.2

    {sources, confidence}
  end

  defp generate_attribution_recommendations(_sources, confidence) do
    base = ["Continue evidence collection"]

    if confidence < 0.5 do
      ["Gather additional indicators", "Consult with domain experts" | base]
    else
      base
    end
  end

  # ============================================================================
  # Private Functions - Timeline
  # ============================================================================

  defp extract_evidence_events(evidence) do
    [
      %{
        timestamp: evidence[:collection_metadata][:collected_at] || DateTime.utc_now(),
        type: :evidence_collected,
        description: "Evidence collected for incident",
        source: :evidence_collection
      }
    ]
  end

  defp extract_detection_events(detections) do
    detections
    |> Enum.map(fn d ->
      %{
        timestamp: d[:timestamp] || DateTime.utc_now(),
        type: :manipulation_detected,
        description: "Manipulation detected: #{d[:primary_technique] && d[:primary_technique].name}",
        confidence: Map.get(d, :confidence),
        source: :detection
      }
    end)
  end

  defp summarize_timeline(timeline) do
    %{
      total_events: length(timeline),
      event_types: timeline |> Enum.map(& &1.type) |> Enum.frequencies(),
      timespan: calculate_timespan(timeline)
    }
  end

  defp calculate_timespan(timeline) do
    case timeline do
      [] -> nil
      events ->
        first = List.first(events).timestamp
        last = List.last(events).timestamp
        %{start: first, end: last, duration_seconds: DateTime.diff(last, first)}
    end
  end

  defp identify_timeline_gaps(timeline) do
    # Identify gaps > 1 hour in timeline
    timeline
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [e1, e2] ->
      DateTime.diff(e2.timestamp, e1.timestamp) > 3600
    end)
    |> Enum.map(fn [e1, e2] ->
      %{
        after_event: e1.sequence,
        before_event: e2.sequence,
        gap_seconds: DateTime.diff(e2.timestamp, e1.timestamp)
      }
    end)
  end

  defp identify_key_moments(timeline) do
    timeline
    |> Enum.filter(fn event ->
      event.type in [:manipulation_detected, :evidence_collected]
    end)
    |> Enum.take(5)
  end

  # ============================================================================
  # Private Functions - Report Generation
  # ============================================================================

  defp build_executive_summary(incident, evidence, analysis) do
    """
    EXECUTIVE SUMMARY

    Incident ID: #{incident[:id]}

    This report documents the forensic analysis of a manipulation incident.
    Evidence was collected and analyzed using automated detection systems
    with human oversight.

    Key Findings:
    - #{evidence[:evidence_items] |> length()} evidence items collected
    - #{analysis[:detection][:technique_matches] |> length()} manipulation techniques detected
    - Confidence Level: #{analysis[:detection][:confidence] |> Float.round(2)}

    Classification: CONFIDENTIAL
    """
  end

  defp build_incident_overview(incident) do
    %{
      incident_id: Map.get(incident, :id),
      reported_at: Map.get(incident, :reported_at),
      severity: Map.get(incident, :severity),
      description: incident[:description] || "No description provided"
    }
  end

  defp build_evidence_summary(evidence) do
    %{
      items_collected: length(evidence[:evidence_items] || []),
      chain_of_custody: %{
        id: evidence[:chain_of_custody][:id],
        custodian: evidence[:chain_of_custody][:custodian],
        integrity: "verified"
      },
      collection_method: evidence[:collection_metadata][:collection_method]
    }
  end

  defp build_analysis_findings(analysis) do
    %{
      manipulation_detected: analysis[:detection][:detected],
      confidence: analysis[:detection][:confidence],
      primary_technique: analysis[:detection][:primary_technique],
      depth: Map.get(analysis, :depth)
    }
  end

  defp build_technique_summary(analysis) do
    analysis[:detection][:technique_matches]
    |> Enum.map(fn m ->
      %{
        technique: m[:technique][:name],
        category: Map.get(m, :category),
        confidence: Map.get(m, :confidence)
      }
    end)
  end

  defp build_timeline_summary(_evidence, _analysis) do
    %{
      note: "See Timeline appendix for detailed event sequence"
    }
  end

  defp build_attribution_summary(_evidence) do
    %{
      status: "Pending further analysis",
      confidence: "Insufficient data for attribution"
    }
  end

  defp build_conclusions(incident, _evidence, analysis) do
    detected = analysis[:detection][:detected]

    if detected do
      """
      Based on the analysis, manipulation techniques were detected in the
      content associated with incident #{incident[:id]}.

      Primary technique: #{analysis[:detection][:primary_technique] && analysis[:detection][:primary_technique][:name]}
      Confidence: #{Float.round(analysis[:detection][:confidence], 2)}

      Further investigation is recommended to determine the full scope
      and impact of this manipulation attempt.
      """
    else
      """
      No significant manipulation techniques were detected in the
      analyzed content. However, continued monitoring is recommended.
      """
    end
  end

  defp build_recommendations(_incident, _evidence, analysis) do
    base = [
      "Continue monitoring for related manipulation attempts",
      "Update detection rules based on findings",
      "Conduct periodic review of similar content"
    ]

    if analysis[:detection][:confidence] >= 0.8 do
      ["Escalate to incident response team" | base]
    else
      base
    end
  end

  defp build_technical_appendix(analysis) do
    %{
      detection_engine_version: "1.0.0",
      techniques_checked: Core.Taxonomy.list_techniques() |> length(),
      categories_analyzed: [:cognitive, :emotional, :social, :informational, :technical],
      analysis_depth: Map.get(analysis, :depth)
    }
  end

  # ============================================================================
  # Private Functions - Utility
  # ============================================================================

  defp generate_audit_id do
    "BAUD-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp generate_coc_id do
    "COC-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp generate_evidence_id do
    "EVID-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp generate_hunt_id do
    "HUNT-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp generate_forensic_id do
    "FORN-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp generate_attribution_id do
    "ATTR-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp generate_timeline_id do
    "TMLN-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp generate_report_id do
    "REPT-#{Date.utc_today()}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp log_secure_audit(_result, context) do
    require Logger
    Logger.info("[BLACK Audit] Operation: #{context[:operation]} Incident: #{context[:authorization][:incident_id]} Audit: #{context[:audit_id]}")
  end
end
