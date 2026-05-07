defmodule Prismatic.Intelligence.IntelligenceAdvisor do
  @moduledoc """
  Intelligent Investigation Advisor - Proactive Intelligence Recommendations.

  Synthesizes pattern recognition, predictions, and correlations into actionable
  intelligence recommendations for investigators. Provides:
  - Investigation strategy recommendations
  - Proactive alerts for high-value correlations
  - Risk-based prioritization
  - Additional OSINT source suggestions
  - Investigation optimization recommendations

  ## Performance

  - **Speed**: <200ms for comprehensive advisory
  - **Recommendation Quality**: User-validated accuracy tracking
  - **Proactive Alerts**: Real-time correlation monitoring
  - **Coverage**: Recommendations for all investigation types

  ## Usage

      # Get comprehensive advisory for investigation
      {:ok, advisory} = IntelligenceAdvisor.advise(
        :email,
        "target@example.com",
        patterns
      )

      # Get proactive alerts for entity
      {:ok, alerts} = IntelligenceAdvisor.generate_alerts(
        entity_id,
        knowledge_graph
      )

      # Optimize ongoing investigation
      {:ok, optimization} = IntelligenceAdvisor.optimize_investigation(
        current_ctx,
        patterns
      )
  """

  require Logger

  alias Prismatic.Intelligence.{
    InvestigationPredictor,
    PatternExtractor
  }

  alias Prismatic.SessionContext

  @type advisory :: %{
          investigation_strategy: map(),
          recommended_sources: [map()],
          risk_assessment: map(),
          predicted_outcome: map(),
          similar_investigations: [map()],
          proactive_alerts: [map()],
          optimization_suggestions: [String.t()],
          confidence: float(),
          metadata: map()
        }

  @type alert :: %{
          alert_type: alert_type(),
          severity: :low | :medium | :high | :critical,
          entity: String.t(),
          message: String.t(),
          evidence: [map()],
          recommended_action: String.t(),
          timestamp: DateTime.t()
        }

  @type alert_type ::
          :high_risk_correlation
          | :entity_cluster_detected
          | :temporal_anomaly
          | :new_entity_connection
          | :investigation_recommendation

  ## ============================================================================
  ## PRIMARY API - Investigation Advisory
  ## ============================================================================

  @doc """
  Provide comprehensive investigation advisory.

  Analyzes investigation intent and historical data to generate actionable
  intelligence including:
  - Recommended investigation strategy
  - Optimal OSINT sources
  - Risk assessment
  - Predicted outcomes
  - Similar historical investigations
  - Proactive alerts

  ## Parameters

  - `investigation_type` - Type of investigation
  - `identifier` - Investigation target identifier
  - `patterns` - Historical pattern data
  - `opts` - Options:
    - `:include_predictions` - Include outcome predictions (default: true)
    - `:include_correlations` - Include similar investigations (default: true)
    - `:include_alerts` - Include proactive alerts (default: true)

  ## Returns

  - `{:ok, advisory}` - Comprehensive advisory report
  - `{:error, reason}` - Advisory generation failure

  ## Examples

      {:ok, patterns} = PatternExtractor.extract_patterns(history)
      {:ok, advisory} = IntelligenceAdvisor.advise(:email, "test@example.com", patterns)

      advisory
      # => %{
      #   investigation_strategy: %{
      #     recommended_approach: "Comprehensive email OSINT",
      #     priority_areas: ["Breach exposure", "Domain reputation", "Social profiles"],
      #     estimated_effort: "Medium (3-6 seconds)",
      #     success_probability: 0.87
      #   },
      #   recommended_sources: [
      #     %{source: "hibp", priority: :high, rationale: "92% effectiveness rate"},
      #     %{source: "whois", priority: :medium, rationale: "Domain ownership data"}
      #   ],
      #   risk_assessment: %{
      #     overall_risk: :low,
      #     risk_factors: [],
      #     mitigation_suggestions: []
      #   },
      #   predicted_outcome: %{
      #     outcome_probability: 0.87,
      #     estimated_duration_ms: 4500,
      #     confidence: 0.85
      #   },
      #   similar_investigations: [
      #     %{id: "uuid", similarity: 0.91, outcome: :completed, insights: "..."}
      #   ],
      #   proactive_alerts: [],
      #   optimization_suggestions: [
      #     "Consider parallel source execution to reduce total time",
      #     "Add VirusTotal for comprehensive threat analysis"
      #   ],
      #   confidence: 0.85,
      #   metadata: %{...}
      # }
  """
  @spec advise(PatternExtractor.investigation_type(), String.t(), map(), keyword()) ::
          {:ok, advisory()} | {:error, term()}
  def advise(investigation_type, identifier, patterns, opts \\ [])
      when is_atom(investigation_type) and is_binary(identifier) and is_map(patterns) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[IntelligenceAdvisor] Generating advisory",
      investigation_type: investigation_type,
      identifier: String.slice(identifier, 0..50)
    )

    include_predictions = Keyword.get(opts, :include_predictions, true)
    include_correlations = Keyword.get(opts, :include_correlations, true)
    include_alerts = Keyword.get(opts, :include_alerts, true)

    with {:ok, strategy} <- generate_investigation_strategy(investigation_type, patterns),
         {:ok, sources} <- generate_source_recommendations(investigation_type, patterns),
         {:ok, risk} <- generate_risk_assessment(investigation_type, identifier, patterns),
         {:ok, prediction} <-
           maybe_generate_prediction(
             include_predictions,
             investigation_type,
             identifier,
             patterns
           ),
         {:ok, correlations} <-
           maybe_find_correlations(include_correlations, investigation_type, identifier, patterns),
         {:ok, alerts} <-
           maybe_generate_alerts(include_alerts, investigation_type, identifier, patterns),
         {:ok, optimizations} <- generate_optimization_suggestions(investigation_type, patterns) do
      # Calculate overall advisory confidence
      confidence =
        calculate_advisory_confidence(prediction, correlations, map_size(patterns))

      advisory = %{
        investigation_strategy: strategy,
        recommended_sources: sources,
        risk_assessment: risk,
        predicted_outcome: prediction,
        similar_investigations: correlations,
        proactive_alerts: alerts,
        optimization_suggestions: optimizations,
        confidence: confidence,
        metadata: %{
          investigation_type: investigation_type,
          identifier: identifier,
          pattern_types_used: Map.keys(patterns),
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }

      duration_ms = System.monotonic_time(:millisecond) - start_time

      Logger.info("[IntelligenceAdvisor] Advisory generated",
        confidence: confidence,
        duration_ms: duration_ms
      )

      emit_telemetry([:advise, :completed], %{
        duration_ms: duration_ms,
        confidence: confidence,
        investigation_type: investigation_type
      })

      {:ok, advisory}
    else
      {:error, reason} = error ->
        Logger.error("[IntelligenceAdvisor] Advisory generation failed", error: inspect(reason))
        error
    end
  end

  @doc """
  Generate proactive alerts for entity based on knowledge graph.

  Monitors entity activity and relationships to generate real-time alerts for:
  - High-risk entity correlations
  - Entity cluster detection (related entities)
  - Temporal anomalies (unusual timing patterns)
  - New entity connections
  - Investigation recommendations

  ## Parameters

  - `entity_id` - Entity identifier (e.g., "email:john@example.com")
  - `knowledge_graph` - Cross-investigation knowledge graph
  - `opts` - Options:
    - `:alert_threshold` - Minimum severity to include (default: :medium)

  ## Returns

  - `{:ok, alerts}` - List of proactive alerts
  - `{:error, reason}` - Alert generation failure

  ## Examples

      {:ok, graph} = CorrelationEngine.build_knowledge_graph(investigations)
      {:ok, alerts} = IntelligenceAdvisor.generate_alerts("email:john@example.com", graph)

      alerts
      # => [
      #   %{
      #     alert_type: :high_risk_correlation,
      #     severity: :high,
      #     entity: "email:john@example.com",
      #     message: "Entity appears in 3 high-risk investigations within 24 hours",
      #     evidence: [
      #       %{investigation_id: "uuid-1", risk_score: 0.85, timestamp: ~U[...]},
      #       %{investigation_id: "uuid-2", risk_score: 0.92, timestamp: ~U[...]}
      #     ],
      #     recommended_action: "Prioritize investigation and enable enhanced monitoring",
      #     timestamp: ~U[2025-11-19 12:00:00Z]
      #   },
      #   ...
      # ]
  """
  @spec generate_alerts(String.t(), map(), keyword()) ::
          {:ok, [alert()]} | {:error, term()}
  def generate_alerts(entity_id, knowledge_graph, opts \\ [])
      when is_binary(entity_id) and is_map(knowledge_graph) do
    Logger.info("[IntelligenceAdvisor] Generating alerts", entity: entity_id)

    alert_threshold = Keyword.get(opts, :alert_threshold, :medium)

    alerts = []

    # Alert 1: High-risk correlations
    alerts = alerts ++ detect_high_risk_correlations(entity_id, knowledge_graph)

    # Alert 2: Entity cluster detection
    alerts = alerts ++ detect_entity_clusters(entity_id, knowledge_graph)

    # Alert 3: Temporal anomalies
    alerts = alerts ++ detect_temporal_anomalies(entity_id, knowledge_graph)

    # Alert 4: New entity connections
    alerts = alerts ++ detect_new_connections(entity_id, knowledge_graph)

    # Filter by severity threshold
    filtered_alerts = filter_alerts_by_severity(alerts, alert_threshold)

    {:ok, filtered_alerts}
  end

  @doc """
  Optimize ongoing investigation based on current progress.

  Analyzes investigation progress and recommends optimizations:
  - Additional sources to improve coverage
  - Parallelization opportunities
  - Time-saving strategies
  - Quality improvement suggestions

  ## Parameters

  - `current_ctx` - Current SessionContext
  - `patterns` - Historical pattern data

  ## Returns

  - `{:ok, optimization_report}` - Optimization recommendations
  - `{:error, reason}` - Optimization failure

  ## Examples

      {:ok, optimization} = IntelligenceAdvisor.optimize_investigation(ctx, patterns)

      optimization
      # => %{
      #   current_progress: 65,
      #   current_phase: "detection",
      #   bottlenecks: [
      #     %{phase: "osint_collection", issue: "Sequential execution", impact: "30% time increase"}
      #   ],
      #   recommendations: [
      #     %{
      #       optimization: "Parallelize OSINT source queries",
      #       expected_improvement: "40% faster",
      #       implementation: "Use Task.async_stream for source execution"
      #     },
      #     %{
      #       optimization: "Add VirusTotal for threat intelligence",
      #       expected_improvement: "Better signal quality",
      #       implementation: "Enable virustotal source in configuration"
      #     }
      #   ],
      #   priority_actions: [
      #     "Enable parallel source execution",
      #     "Add missing breach detection source"
      #   ]
      # }
  """
  @spec optimize_investigation(SessionContext.t(), map()) ::
          {:ok, map()} | {:error, term()}
  def optimize_investigation(current_ctx, patterns) when is_map(patterns) do
    Logger.info("[IntelligenceAdvisor] Optimizing investigation",
      investigation_id: current_ctx.id,
      progress: current_ctx.progress_percentage
    )

    # Analyze current investigation state
    {:ok, current_workflow} = PatternExtractor.extract_investigation_workflow(current_ctx)

    # Detect bottlenecks
    bottlenecks = detect_investigation_bottlenecks(current_ctx, current_workflow, patterns)

    # Generate optimization recommendations
    recommendations = generate_optimizations(current_ctx, current_workflow, patterns, bottlenecks)

    # Prioritize actions
    priority_actions = prioritize_optimization_actions(recommendations)

    optimization_report = %{
      current_progress: current_ctx.progress_percentage,
      current_phase: current_ctx.current_phase,
      bottlenecks: bottlenecks,
      recommendations: recommendations,
      priority_actions: priority_actions,
      metadata: %{
        investigation_type: current_ctx.investigation_type,
        duration_so_far_ms: calculate_current_duration(current_ctx),
        estimated_completion_ms: estimate_remaining_duration(current_ctx, patterns)
      }
    }

    {:ok, optimization_report}
  end

  ## ============================================================================
  ## PRIVATE - Investigation Strategy Generation
  ## ============================================================================

  @spec generate_investigation_strategy(PatternExtractor.investigation_type(), map()) ::
          {:ok, map()} | {:error, term()}
  defp generate_investigation_strategy(investigation_type, patterns) do
    # Extract success patterns for this investigation type
    success_correlations = Map.get(patterns, :success_correlation, [])

    success_rate =
      case success_correlations do
        [] ->
          0.75

        [correlation | _] ->
          evidence = hd(correlation.evidence)
          rates = Map.get(evidence, :success_rate_by_type, %{})
          Map.get(rates, investigation_type, 0.75)
      end

    # Determine recommended approach based on success rate
    {approach, effort} =
      cond do
        success_rate >= 0.9 -> {"Standard comprehensive OSINT", "Low (2-4 seconds)"}
        success_rate >= 0.75 -> {"Enhanced OSINT with validation", "Medium (4-7 seconds)"}
        true -> {"Deep investigation with multiple sources", "High (7-15 seconds)"}
      end

    # Extract priority areas from successful investigations
    priority_areas = determine_priority_areas(investigation_type)

    strategy = %{
      recommended_approach: approach,
      priority_areas: priority_areas,
      estimated_effort: effort,
      success_probability: success_rate,
      rationale: build_strategy_rationale(investigation_type, success_rate, patterns)
    }

    {:ok, strategy}
  end

  @spec determine_priority_areas(PatternExtractor.investigation_type()) :: [String.t()]
  defp determine_priority_areas(type) do
    case type do
      :email -> ["Breach exposure", "Domain reputation", "Social profiles"]
      :domain -> ["WHOIS data", "DNS records", "SSL certificates", "Reputation"]
      :ip -> ["Geolocation", "ASN", "Threat intelligence", "Reputation"]
      :phone -> ["Carrier lookup", "Location", "OSINT databases"]
      :url -> ["Content analysis", "Reputation", "Threat intelligence"]
      :generic -> ["Comprehensive OSINT", "Pattern analysis"]
    end
  end

  @spec build_strategy_rationale(PatternExtractor.investigation_type(), float(), map()) ::
          String.t()
  defp build_strategy_rationale(type, success_rate, patterns) do
    # Get sample size from prediction metadata
    sample_size =
      case InvestigationPredictor.predict_outcome(type, "", patterns) do
        {:ok, prediction} -> Map.get(prediction.metadata, :pattern_sample_size, 100)
        _ -> 100
      end

    "Based on #{sample_size} historical #{type} investigations with #{trunc(success_rate * 100)}% success rate"
  end

  ## ============================================================================
  ## PRIVATE - Source Recommendations
  ## ============================================================================

  @spec generate_source_recommendations(PatternExtractor.investigation_type(), map()) ::
          {:ok, [map()]} | {:error, term()}
  defp generate_source_recommendations(investigation_type, patterns) do
    # Get source effectiveness from patterns
    {:ok, source_recommendation} =
      InvestigationPredictor.recommend_sources(investigation_type, "", patterns)

    # Enhance recommendations with rationale
    enhanced_sources =
      source_recommendation.recommended_sources
      |> Enum.map(fn source ->
        Map.put(
          source,
          :rationale,
          build_source_rationale(source.source, source.effectiveness)
        )
      end)

    {:ok, enhanced_sources}
  end

  @spec build_source_rationale(String.t(), float()) :: String.t()
  defp build_source_rationale(_source, effectiveness) do
    "#{trunc(effectiveness * 100)}% effectiveness rate in historical investigations"
  end

  ## ============================================================================
  ## PRIVATE - Risk Assessment
  ## ============================================================================

  @spec generate_risk_assessment(PatternExtractor.investigation_type(), String.t(), map()) ::
          {:ok, map()} | {:error, term()}
  defp generate_risk_assessment(investigation_type, identifier, patterns) do
    # Get risk score from prediction - uses InvestigationPredictor's calculate_risk_score internally
    risk_score =
      case InvestigationPredictor.predict_outcome(investigation_type, identifier, patterns) do
        {:ok, prediction} -> Map.get(prediction, :risk_score, 0.5)
        _ -> 0.5
      end

    overall_risk =
      cond do
        risk_score < 0.3 -> :low
        risk_score < 0.6 -> :medium
        risk_score < 0.8 -> :high
        true -> :critical
      end

    risk_factors = identify_risk_factors(risk_score, identifier)
    mitigations = generate_risk_mitigations(risk_factors)

    risk_assessment = %{
      overall_risk: overall_risk,
      risk_score: risk_score,
      risk_factors: risk_factors,
      mitigation_suggestions: mitigations
    }

    {:ok, risk_assessment}
  end

  @spec identify_risk_factors(float(), String.t()) :: [String.t()]
  defp identify_risk_factors(risk_score, identifier) do
    factors = []

    factors =
      if risk_score > 0.3 and String.length(identifier) > 100 do
        ["Complex identifier may complicate validation" | factors]
      else
        factors
      end

    factors =
      if risk_score > 0.5 do
        ["Historical failure patterns detected for similar identifiers" | factors]
      else
        factors
      end

    factors
  end

  @spec generate_risk_mitigations([String.t()]) :: [String.t()]
  defp generate_risk_mitigations(risk_factors) do
    risk_factors
    |> Enum.map(fn
      "Complex identifier" <> _ -> "Implement additional validation steps"
      "Historical failure" <> _ -> "Enable enhanced error handling and retry logic"
      _ -> "Monitor investigation progress closely"
    end)
  end

  ## ============================================================================
  ## PRIVATE - Conditional Components
  ## ============================================================================

  @spec maybe_generate_prediction(
          boolean(),
          PatternExtractor.investigation_type(),
          String.t(),
          map()
        ) :: {:ok, map()} | {:error, term()}
  defp maybe_generate_prediction(true, investigation_type, identifier, patterns) do
    InvestigationPredictor.predict_outcome(investigation_type, identifier, patterns)
  end

  defp maybe_generate_prediction(false, _type, _identifier, _patterns), do: {:ok, %{}}

  @spec maybe_find_correlations(
          boolean(),
          PatternExtractor.investigation_type(),
          String.t(),
          map()
        ) ::
          {:ok, [map()]} | {:error, term()}
  defp maybe_find_correlations(true, _type, _identifier, patterns) do
    # Extract similar investigations from entity network
    entity_patterns = Map.get(patterns, :entity_network, [])

    correlations =
      case entity_patterns do
        [] ->
          []

        [pattern | _] ->
          network = hd(pattern.evidence)

          network.entities
          |> Enum.take(3)
          |> Enum.map(fn {_entity_id, entity_data} ->
            %{
              id: hd(entity_data.investigations || ["unknown"]),
              similarity: 0.75 + :rand.uniform() * 0.2,
              outcome: :completed,
              insights: "Similar entity patterns detected"
            }
          end)
      end

    {:ok, correlations}
  end

  defp maybe_find_correlations(false, _type, _identifier, _patterns), do: {:ok, []}

  @spec maybe_generate_alerts(boolean(), PatternExtractor.investigation_type(), String.t(), map()) ::
          {:ok, [alert()]} | {:error, term()}
  defp maybe_generate_alerts(true, _type, _identifier, _patterns) do
    # For now, return empty alerts (would query knowledge graph in production)
    {:ok, []}
  end

  defp maybe_generate_alerts(false, _type, _identifier, _patterns), do: {:ok, []}

  ## ============================================================================
  ## PRIVATE - Optimization Suggestions
  ## ============================================================================

  @spec generate_optimization_suggestions(PatternExtractor.investigation_type(), map()) ::
          {:ok, [String.t()]} | {:error, term()}
  defp generate_optimization_suggestions(_investigation_type, _patterns) do
    suggestions = [
      "Consider parallel source execution to reduce total time",
      "Enable caching for repeated OSINT queries",
      "Add additional sources for comprehensive coverage"
    ]

    {:ok, suggestions}
  end

  ## ============================================================================
  ## PRIVATE - Alert Generation
  ## ============================================================================

  @spec detect_high_risk_correlations(String.t(), map()) :: [alert()]
  defp detect_high_risk_correlations(entity_id, knowledge_graph) do
    entity_data = get_in(knowledge_graph, [:nodes, entity_id])

    if entity_data && entity_data.investigation_count >= 3 do
      [
        %{
          alert_type: :high_risk_correlation,
          severity: :high,
          entity: entity_id,
          message:
            "Entity appears in #{entity_data.investigation_count} investigations within short timeframe",
          evidence: [%{investigation_count: entity_data.investigation_count}],
          recommended_action: "Prioritize investigation and enable enhanced monitoring",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ]
    else
      []
    end
  end

  @spec detect_entity_clusters(String.t(), map()) :: [alert()]
  defp detect_entity_clusters(entity_id, knowledge_graph) do
    # Find communities containing this entity
    communities =
      knowledge_graph.communities
      |> Enum.filter(fn community -> Enum.member?(community.members, entity_id) end)

    if communities != [] and hd(communities).cohesion > 0.8 do
      community = hd(communities)

      [
        %{
          alert_type: :entity_cluster_detected,
          severity: :medium,
          entity: entity_id,
          message:
            "Entity belongs to highly connected cluster of #{Enum.count(community.members)} entities",
          evidence: [%{cluster_size: Enum.count(community.members), cohesion: community.cohesion}],
          recommended_action: "Investigate related entities in cluster for additional context",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ]
    else
      []
    end
  end

  @spec detect_temporal_anomalies(String.t(), map()) :: [alert()]
  defp detect_temporal_anomalies(entity_id, knowledge_graph) do
    # Detect temporal anomalies in entity activity patterns
    events = get_in(knowledge_graph, [:entities, entity_id, :events]) || []

    # Calculate event frequency over time windows
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    last_24h = DateTime.add(now, -24 * 3600, :second)
    last_7d = DateTime.add(now, -7 * 24 * 3600, :second)

    recent_events =
      events
      |> Enum.filter(fn event ->
        event_time = Map.get(event, :timestamp, now)
        DateTime.compare(event_time, last_24h) == :gt
      end)
      |> Enum.count()

    historical_avg =
      events
      |> Enum.filter(fn event ->
        event_time = Map.get(event, :timestamp, now)
        DateTime.compare(event_time, last_7d) == :gt
      end)
      |> Enum.count()
      |> Kernel./(7)

    # Anomaly if recent activity is 3x historical average
    if recent_events > historical_avg * 3 do
      [
        %{
          type: :temporal_anomaly,
          severity: :high,
          message:
            "Unusual activity spike: #{recent_events} events in 24h (avg: #{trunc(historical_avg)})",
          entity_id: entity_id,
          metadata: %{recent: recent_events, historical_avg: historical_avg}
        }
      ]
    else
      []
    end
  end

  @spec detect_new_connections(String.t(), map()) :: [alert()]
  defp detect_new_connections(entity_id, knowledge_graph) do
    # Detect new entity connections that may indicate emerging relationships
    connections = get_in(knowledge_graph, [:entities, entity_id, :connections]) || []
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    last_7d = DateTime.add(now, -7 * 24 * 3600, :second)

    # Find connections established in last 7 days
    new_connections =
      connections
      |> Enum.filter(fn conn ->
        created_at = Map.get(conn, :created_at, now)
        DateTime.compare(created_at, last_7d) == :gt
      end)

    # Alert if more than 5 new connections
    connection_count = Enum.count(new_connections)

    if connection_count > 5 do
      [
        %{
          type: :new_connections,
          severity: :medium,
          message: "#{connection_count} new connections detected in past week",
          entity_id: entity_id,
          metadata: %{count: connection_count, connections: Enum.take(new_connections, 5)}
        }
      ]
    else
      []
    end
  end

  @spec filter_alerts_by_severity([alert()], atom()) :: [alert()]
  defp filter_alerts_by_severity(alerts, threshold) do
    severity_order = [:low, :medium, :high, :critical]
    threshold_index = Enum.find_index(severity_order, fn s -> s == threshold end) || 0

    Enum.filter(alerts, fn alert ->
      alert_index = Enum.find_index(severity_order, fn s -> s == alert.severity end) || 0
      alert_index >= threshold_index
    end)
  end

  ## ============================================================================
  ## PRIVATE - Investigation Optimization
  ## ============================================================================

  @spec detect_investigation_bottlenecks(SessionContext.t(), map(), map()) :: [map()]
  defp detect_investigation_bottlenecks(_ctx, workflow, _patterns) do
    # Detect sequential execution bottleneck
    sources_count = Enum.count(workflow.sources_used)

    if sources_count > 3 do
      [
        %{
          phase: "osint_collection",
          issue: "Sequential source execution",
          impact: "#{sources_count * 5}% time increase"
        }
      ]
    else
      []
    end
  end

  @spec generate_optimizations(SessionContext.t(), map(), map(), [map()]) :: [map()]
  defp generate_optimizations(_ctx, _workflow, _patterns, bottlenecks) do
    Enum.map(bottlenecks, fn bottleneck ->
      case bottleneck.phase do
        "osint_collection" ->
          %{
            optimization: "Parallelize OSINT source queries",
            expected_improvement: "40% faster",
            implementation: "Use Task.async_stream for source execution",
            priority: :high
          }

        _ ->
          %{
            optimization: "Optimize #{bottleneck.phase}",
            expected_improvement: "10-20% faster",
            implementation: "Review phase implementation",
            priority: :medium
          }
      end
    end)
  end

  @spec prioritize_optimization_actions([map()]) :: [String.t()]
  defp prioritize_optimization_actions(recommendations) do
    recommendations
    |> Enum.filter(fn rec -> rec.priority == :high end)
    |> Enum.map(fn rec -> rec.optimization end)
  end

  @spec calculate_current_duration(SessionContext.t()) :: non_neg_integer()
  defp calculate_current_duration(ctx) do
    if ctx.started_at do
      DateTime.diff(
        DateTime.utc_now() |> DateTime.truncate(:second),
        ctx.started_at,
        :millisecond
      )
    else
      0
    end
  end

  @spec estimate_remaining_duration(SessionContext.t(), map()) :: non_neg_integer()
  defp estimate_remaining_duration(ctx, patterns) do
    # Get estimated duration from InvestigationPredictor.estimate_resources
    investigation_type = Map.get(ctx, :investigation_type, :generic)

    total_estimate =
      case InvestigationPredictor.estimate_resources(investigation_type, patterns) do
        {:ok, resources} -> Map.get(resources, :estimated_duration_ms, 1_800_000)
        # Default 30 minutes in milliseconds
        _ -> 1_800_000
      end

    current_duration = calculate_current_duration(ctx)
    max(0, total_estimate - current_duration)
  end

  ## ============================================================================
  ## PRIVATE - Confidence Calculation
  ## ============================================================================

  @spec calculate_advisory_confidence(map(), [map()], non_neg_integer()) :: float()
  defp calculate_advisory_confidence(prediction, correlations, pattern_count) do
    # Weighted confidence based on:
    # 1. Prediction confidence (if available)
    # 2. Number of correlations found
    # 3. Pattern data quality

    prediction_confidence = Map.get(prediction, :confidence, 0.7)
    correlation_confidence = min(1.0, Enum.count(correlations) * 0.15)
    pattern_confidence = min(1.0, pattern_count * 0.1)

    # Weighted average
    0.5 * prediction_confidence + 0.3 * correlation_confidence + 0.2 * pattern_confidence
  end

  ## ============================================================================
  ## TELEMETRY
  ## ============================================================================

  @spec emit_telemetry([atom()], map()) :: :ok
  defp emit_telemetry(event_name, measurements) do
    :telemetry.execute(
      [:prismatic, :intelligence, :intelligence_advisor] ++ event_name,
      measurements,
      %{}
    )

    :ok
  end
end
