defmodule PrismaticTrinityNexus.AgentOrchestrator.DomainBridge do
  @moduledoc """
  Cross-domain communication bridge for multi-agent coordination.

  Facilitates:
  - Inter-domain agent communication
  - Knowledge sharing between domains
  - Cross-domain task coordination
  - Result synthesis and correlation
  - Domain expertise aggregation
  """

  use GenServer
  require Logger

  defstruct [
    :domain_channels,
    :active_bridges,
    :message_queue,
    :correlation_cache,
    :synthesis_rules
  ]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Establishes communication bridge between domains.
  """
  @spec establish_bridge(atom(), atom(), String.t()) :: :ok | {:error, term()}
  def establish_bridge(source_domain, target_domain, investigation_id) do
    GenServer.call(__MODULE__, {:establish_bridge, source_domain, target_domain, investigation_id})
  end

  @doc """
  Sends message from one domain to another.
  """
  @spec send_cross_domain_message(atom(), atom(), String.t(), map()) :: :ok | {:error, term()}
  def send_cross_domain_message(from_domain, to_domain, investigation_id, message) do
    GenServer.call(__MODULE__, {:send_message, from_domain, to_domain, investigation_id, message})
  end

  @doc """
  Synthesizes results from multiple domains.
  """
  @spec synthesize_domain_results(String.t(), [map()]) :: {:ok, map()} | {:error, term()}
  def synthesize_domain_results(investigation_id, domain_results) do
    GenServer.call(__MODULE__, {:synthesize_results, investigation_id, domain_results})
  end

  @doc """
  Gets current bridge status.
  """
  @spec get_bridge_status() :: map()
  def get_bridge_status do
    GenServer.call(__MODULE__, :get_bridge_status)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      domain_channels: %{},
      active_bridges: %{},
      message_queue: :queue.new(),
      correlation_cache: %{},
      synthesis_rules: initialize_synthesis_rules()
    }

    Logger.info("Domain Bridge initialized")
    {:ok, state}
  end

  @impl true
  def handle_call({:establish_bridge, source_domain, target_domain, investigation_id}, _from, state) do
    bridge_id = generate_bridge_id(source_domain, target_domain, investigation_id)

    bridge_config = %{
      id: bridge_id,
      source: source_domain,
      target: target_domain,
      investigation_id: investigation_id,
      established_at: DateTime.utc_now() |> DateTime.truncate(:second),
      message_count: 0,
      status: :active
    }

    new_active_bridges = Map.put(state.active_bridges, bridge_id, bridge_config)
    new_state = %{state | active_bridges: new_active_bridges}

    Logger.debug("Established bridge #{bridge_id}: #{source_domain} <-> #{target_domain}")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:send_message, from_domain, to_domain, investigation_id, message}, _from, state) do
    case route_cross_domain_message(from_domain, to_domain, investigation_id, message, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:synthesize_results, investigation_id, domain_results}, _from, state) do
    case perform_cross_domain_synthesis(investigation_id, domain_results, state) do
      {:ok, synthesized_result, new_state} ->
        {:reply, {:ok, synthesized_result}, new_state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_bridge_status, _from, state) do
    status = build_bridge_status_report(state)
    {:reply, status, state}
  end

  # Private Implementation

  @spec route_cross_domain_message(atom(), atom(), String.t(), map(), map()) ::
          {:ok, map()} | {:error, term()}
  defp route_cross_domain_message(from_domain, to_domain, investigation_id, message, state) do
    if from_domain == to_domain do
      {:error, :same_domain_routing}
    else
      bridge_id = find_bridge(from_domain, to_domain, investigation_id, state)

      case bridge_id do
        nil ->
          # No existing bridge, create one
          case establish_bridge_impl(from_domain, to_domain, investigation_id, state) do
            {:ok, new_state} ->
              send_message_impl(from_domain, to_domain, investigation_id, message, new_state)
            error ->
              error
          end

        _bridge_id ->
          send_message_impl(from_domain, to_domain, investigation_id, message, state)
      end
    end
  end

  defp find_bridge(from_domain, to_domain, investigation_id, state) do
    state.active_bridges
    |> Enum.find_value(fn {bridge_id, bridge} ->
      if bridge.investigation_id == investigation_id and
         ((bridge.source == from_domain and bridge.target == to_domain) or
          (bridge.source == to_domain and bridge.target == from_domain)) do
        bridge_id
      else
        nil
      end
    end)
  end

  defp establish_bridge_impl(source_domain, target_domain, investigation_id, state) do
    bridge_id = generate_bridge_id(source_domain, target_domain, investigation_id)

    bridge_config = %{
      id: bridge_id,
      source: source_domain,
      target: target_domain,
      investigation_id: investigation_id,
      established_at: DateTime.utc_now() |> DateTime.truncate(:second),
      message_count: 0,
      status: :active
    }

    new_active_bridges = Map.put(state.active_bridges, bridge_id, bridge_config)
    new_state = %{state | active_bridges: new_active_bridges}

    {:ok, new_state}
  end

  defp send_message_impl(from_domain, to_domain, investigation_id, message, state) do
    enriched_message = %{
      id: generate_message_id(),
      from: from_domain,
      to: to_domain,
      investigation_id: investigation_id,
      payload: message,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      correlation_id: generate_correlation_id(investigation_id)
    }

    # Process message based on content
    processed_message = process_cross_domain_message(enriched_message, state)

    # Store in correlation cache for synthesis
    new_cache = update_correlation_cache(processed_message, state.correlation_cache)

    # Deliver message (in production, this would route to actual agents)
    deliver_message(processed_message)

    Logger.debug("Cross-domain message: #{from_domain} -> #{to_domain} (#{investigation_id})")

    new_state = %{state | correlation_cache: new_cache}
    {:ok, new_state}
  end

  defp process_cross_domain_message(message, _state) do
    # Apply domain-specific processing
    processed_payload = case {message.from, message.to} do
      {:intelligence_ops, :security_ops} ->
        process_intel_to_security(message.payload)

      {:security_ops, :domain_expertise} ->
        process_security_to_expertise(message.payload)

      {:domain_expertise, :supreme_command} ->
        process_expertise_to_command(message.payload)

      _ ->
        process_generic_cross_domain(message.payload)
    end

    %{message | payload: processed_payload}
  end

  defp process_intel_to_security(payload) do
    # Process intelligence data for security consumption
    Map.merge(payload, %{
      processed_for: :security_analysis,
      threat_indicators_highlighted: extract_threat_indicators(payload),
      risk_context: add_risk_context(payload)
    })
  end

  defp process_security_to_expertise(payload) do
    # Process security findings for expert analysis
    Map.merge(payload, %{
      processed_for: :expert_analysis,
      technical_details: extract_technical_details(payload),
      expertise_requirements: determine_expertise_needs(payload)
    })
  end

  defp process_expertise_to_command(payload) do
    # Process expert findings for strategic command
    Map.merge(payload, %{
      processed_for: :strategic_decision,
      strategic_implications: extract_strategic_implications(payload),
      command_recommendations: generate_command_recommendations(payload)
    })
  end

  defp process_generic_cross_domain(payload) do
    # Generic cross-domain processing
    Map.merge(payload, %{
      processed_for: :cross_domain_sharing,
      shared_context: extract_shareable_context(payload)
    })
  end

  defp deliver_message(message) do
    # In production, this would deliver to actual domain agents
    # For now, we simulate delivery
    Logger.debug("Delivered message #{message.id} to #{message.to}")
    :ok
  end

  @spec perform_cross_domain_synthesis(String.t(), map(), map()) ::
          {:ok, map(), map()} | {:error, term()}
  defp perform_cross_domain_synthesis(investigation_id, domain_results, state) do
    if map_size(domain_results) == 0 do
      {:error, :no_domain_results}
    else
      perform_cross_domain_synthesis_impl(investigation_id, domain_results, state)
    end
  end

  defp perform_cross_domain_synthesis_impl(investigation_id, domain_results, state) do
    # Retrieve correlation context
    correlation_context = get_correlation_context(investigation_id, state.correlation_cache)

    # Apply synthesis rules
    synthesis_result = apply_synthesis_rules(domain_results, correlation_context, state.synthesis_rules)

    # Generate comprehensive synthesis
    synthesized_result = %{
      investigation_id: investigation_id,
      synthesis_type: :cross_domain_analysis,
      input_domains: extract_domains_from_results(domain_results),
      correlation_strength: calculate_correlation_strength(domain_results, correlation_context),
      synthesized_findings: synthesis_result.findings,
      confidence_score: synthesis_result.confidence,
      strategic_assessment: generate_strategic_assessment(synthesis_result),
      next_phase_recommendations: generate_next_phase_recommendations(synthesis_result),
      synthesis_metadata: %{
        domains_involved: length(extract_domains_from_results(domain_results)),
        correlation_points: length(correlation_context),
        synthesis_confidence: synthesis_result.confidence,
        processing_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    # Update correlation cache with synthesis
    new_cache = store_synthesis_result(investigation_id, synthesized_result, state.correlation_cache)
    new_state = %{state | correlation_cache: new_cache}

    {:ok, synthesized_result, new_state}
  end

  defp get_correlation_context(investigation_id, correlation_cache) do
    correlation_cache
    |> Map.get(investigation_id, [])
    |> Enum.filter(fn entry -> entry.type == :cross_domain_message end)
  end

  defp apply_synthesis_rules(domain_results, correlation_context, synthesis_rules) do
    # Apply domain-specific synthesis rules
    base_findings = extract_all_findings(domain_results)
    correlated_findings = correlate_findings_with_context(base_findings, correlation_context)

    # Calculate synthesis confidence
    confidence = calculate_synthesis_confidence(domain_results, correlation_context)

    # Generate synthesized insights
    synthesized_findings = generate_synthesized_insights(correlated_findings, synthesis_rules)

    %{
      findings: synthesized_findings,
      confidence: confidence,
      correlation_count: length(correlation_context),
      domain_coverage: extract_domains_from_results(domain_results)
    }
  end

  defp extract_all_findings(domain_results) do
    Enum.flat_map(domain_results, fn result ->
      case result do
        %{findings: findings} when is_list(findings) -> findings
        %{insights: insights} when is_list(insights) -> insights
        %{result: %{findings: findings}} when is_list(findings) -> findings
        _ -> ["Finding from #{inspect(result)}"]
      end
    end)
  end

  defp correlate_findings_with_context(findings, correlation_context) do
    # Simple correlation - in production, this would use sophisticated correlation algorithms
    context_messages = Enum.map(correlation_context, & &1.payload)

    findings
    |> Enum.map(fn finding ->
      correlations = find_correlations(finding, context_messages)
      %{finding: finding, correlations: correlations}
    end)
  end

  defp find_correlations(finding, context_messages) do
    # Simplified correlation detection
    context_messages
    |> Enum.filter(fn message ->
      has_correlation?(finding, message)
    end)
    |> Enum.take(3) # Limit correlations
  end

  defp has_correlation?(finding, message) do
    # Simple keyword matching for correlation
    finding_words = String.downcase(to_string(finding)) |> String.split()
    message_text = inspect(message) |> String.downcase()

    Enum.any?(finding_words, fn word ->
      String.length(word) > 3 and String.contains?(message_text, word)
    end)
  end

  defp generate_synthesized_insights(correlated_findings, _synthesis_rules) do
    # Generate insights from correlated findings
    high_correlation_findings = Enum.filter(correlated_findings, fn item ->
      length(item.correlations) > 0
    end)

    base_insights = [
      "Cross-domain analysis completed across multiple intelligence domains",
      "Correlation analysis identified #{length(high_correlation_findings)} high-correlation findings",
      "Multi-domain evidence synthesis provides enhanced investigation depth"
    ]

    domain_specific_insights = generate_domain_specific_insights(correlated_findings)

    base_insights ++ domain_specific_insights
  end

  defp generate_domain_specific_insights(correlated_findings) do
    correlation_count = Enum.reduce(correlated_findings, 0, fn item, acc ->
      acc + length(item.correlations)
    end)

    cond do
      correlation_count >= 5 ->
        ["High correlation density suggests strong evidence convergence",
         "Multiple domains reporting consistent indicators"]

      correlation_count >= 2 ->
        ["Moderate cross-domain correlation identified",
         "Evidence synthesis shows consistent patterns"]

      true ->
        ["Limited cross-domain correlation detected",
         "Independent domain findings predominant"]
    end
  end

  defp calculate_synthesis_confidence(domain_results, correlation_context) do
    domain_count = length(extract_domains_from_results(domain_results))
    correlation_count = length(correlation_context)

    # Base confidence from domain diversity
    domain_confidence = min(1.0, domain_count / 5.0)

    # Correlation confidence
    correlation_confidence = min(1.0, correlation_count / 10.0)

    # Result confidence (average of domain result confidences)
    result_confidence = calculate_average_result_confidence(domain_results)

    # Weighted average
    (domain_confidence * 0.3) + (correlation_confidence * 0.2) + (result_confidence * 0.5)
  end

  defp calculate_average_result_confidence(domain_results) do
    confidences = Enum.map(domain_results, fn result ->
      cond do
        Map.has_key?(result, :confidence) -> result.confidence
        Map.has_key?(result, :confidence_score) -> result.confidence_score
        true -> 0.75 # Default confidence
      end
    end)

    if length(confidences) > 0 do
      Enum.sum(confidences) / length(confidences)
    else
      0.5
    end
  end

  defp generate_strategic_assessment(synthesis_result) do
    confidence = synthesis_result.confidence
    finding_count = length(synthesis_result.findings)

    cond do
      confidence >= 0.8 and finding_count >= 5 ->
        %{
          priority: :high,
          assessment: "High-confidence multi-domain synthesis with strong evidence base",
          strategic_value: :critical
        }

      confidence >= 0.6 and finding_count >= 3 ->
        %{
          priority: :medium,
          assessment: "Moderate-confidence synthesis with adequate evidence coverage",
          strategic_value: :significant
        }

      true ->
        %{
          priority: :low,
          assessment: "Initial synthesis with limited cross-domain correlation",
          strategic_value: :informational
        }
    end
  end

  defp generate_next_phase_recommendations(synthesis_result) do
    confidence = synthesis_result.confidence
    domain_count = length(synthesis_result.domain_coverage)

    base_recommendations = [
      "Review synthesized findings for strategic implications",
      "Validate cross-domain correlations through additional analysis"
    ]

    additional_recommendations = cond do
      confidence < 0.6 ->
        ["Expand investigation scope to increase confidence",
         "Deploy additional domain expertise"]

      domain_count < 3 ->
        ["Engage additional domain specialists",
         "Broaden cross-domain analysis scope"]

      confidence >= 0.8 ->
        ["Proceed to tactical implementation phase",
         "Prepare strategic briefing document"]

      true ->
        ["Continue evidence synthesis",
         "Monitor for additional correlation opportunities"]
    end

    base_recommendations ++ additional_recommendations
  end

  defp extract_domains_from_results(domain_results) do
    domain_results
    |> Enum.map(fn result ->
      cond do
        Map.has_key?(result, :domain) -> result.domain
        Map.has_key?(result, :source_domain) -> result.source_domain
        Map.has_key?(result, :agent_domain) -> result.agent_domain
        true -> :unknown
      end
    end)
    |> Enum.uniq()
    |> Enum.reject(& &1 == :unknown)
  end

  defp calculate_correlation_strength(domain_results, correlation_context) do
    result_count = length(domain_results)
    correlation_count = length(correlation_context)

    if result_count > 0 do
      correlation_density = correlation_count / result_count
      min(1.0, correlation_density)
    else
      0.0
    end
  end

  defp update_correlation_cache(message, correlation_cache) do
    investigation_id = message.investigation_id
    current_entries = Map.get(correlation_cache, investigation_id, [])

    cache_entry = %{
      id: message.id,
      type: :cross_domain_message,
      from: message.from,
      to: message.to,
      payload: message.payload,
      timestamp: message.timestamp,
      correlation_id: message.correlation_id
    }

    # Keep last 50 entries per investigation
    new_entries = [cache_entry | current_entries] |> Enum.take(50)
    Map.put(correlation_cache, investigation_id, new_entries)
  end

  defp store_synthesis_result(investigation_id, synthesis_result, correlation_cache) do
    current_entries = Map.get(correlation_cache, investigation_id, [])

    cache_entry = %{
      id: generate_message_id(),
      type: :synthesis_result,
      synthesis: synthesis_result,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_entries = [cache_entry | current_entries] |> Enum.take(50)
    Map.put(correlation_cache, investigation_id, new_entries)
  end

  defp build_bridge_status_report(state) do
    %{
      active_bridges: map_size(state.active_bridges),
      bridge_details: state.active_bridges,
      message_queue_size: :queue.len(state.message_queue),
      correlation_cache_size: map_size(state.correlation_cache),
      synthesis_rules_count: map_size(state.synthesis_rules),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp initialize_synthesis_rules do
    %{
      intelligence_security: %{
        correlation_threshold: 0.7,
        confidence_boost: 0.1
      },
      security_expertise: %{
        correlation_threshold: 0.6,
        confidence_boost: 0.15
      },
      expertise_command: %{
        correlation_threshold: 0.8,
        confidence_boost: 0.2
      }
    }
  end

  # Helper functions for message processing

  defp extract_threat_indicators(payload) do
    # Extract threat indicators from intelligence payload
    case payload do
      %{threats: threats} when is_list(threats) -> threats
      %{risk_indicators: indicators} when is_list(indicators) -> indicators
      _ -> []
    end
  end

  defp add_risk_context(payload) do
    # Add risk context to payload
    %{
      risk_level: determine_risk_level(payload),
      impact_assessment: assess_impact(payload),
      mitigation_priority: determine_mitigation_priority(payload)
    }
  end

  defp determine_risk_level(payload) do
    # Simple risk level determination
    case payload do
      %{risk_score: score} when score >= 8 -> :high
      %{risk_score: score} when score >= 5 -> :medium
      _ -> :low
    end
  end

  defp assess_impact(payload) do
    # Simple impact assessment
    %{
      scope: determine_impact_scope(payload),
      severity: determine_impact_severity(payload)
    }
  end

  defp determine_impact_scope(_payload), do: :localized
  defp determine_impact_severity(_payload), do: :moderate
  defp determine_mitigation_priority(_payload), do: :standard

  defp extract_technical_details(payload) do
    # Extract technical details for expert analysis
    Map.take(payload, [:technical_findings, :system_details, :configuration_data])
  end

  defp determine_expertise_needs(payload) do
    # Determine what expertise is needed
    case payload do
      %{domain: domain} -> [domain, :cross_domain_analysis]
      _ -> [:general_expertise]
    end
  end

  defp extract_strategic_implications(payload) do
    # Extract strategic implications
    %{
      business_impact: assess_business_impact(payload),
      operational_impact: assess_operational_impact(payload),
      strategic_recommendations: generate_strategic_recommendations(payload)
    }
  end

  defp assess_business_impact(_payload), do: :moderate
  defp assess_operational_impact(_payload), do: :low

  defp generate_strategic_recommendations(payload) do
    # Generate strategic recommendations
    case payload do
      %{priority: :high} -> ["Immediate attention required", "Escalate to leadership"]
      %{priority: :medium} -> ["Schedule for review", "Monitor closely"]
      _ -> ["Continue monitoring", "Routine assessment"]
    end
  end

  defp generate_command_recommendations(payload) do
    # Generate recommendations for strategic command
    case payload do
      %{urgency: :high} -> ["Deploy additional resources", "Activate response protocols"]
      %{urgency: :medium} -> ["Increase monitoring", "Prepare contingency plans"]
      _ -> ["Maintain current posture", "Continue assessment"]
    end
  end

  defp extract_shareable_context(payload) do
    # Extract context that can be shared across domains
    Map.take(payload, [:shared_findings, :correlation_data, :metadata])
  end

  # ID generation functions

  defp generate_bridge_id(source, target, investigation_id) do
    base = "#{source}-#{target}-#{investigation_id}"
    hash = :crypto.hash(:sha256, base) |> Base.encode16() |> String.slice(0, 8)
    "bridge-#{hash}"
  end

  defp generate_message_id do
    "msg-" <> (:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false))
  end

  defp generate_correlation_id(investigation_id) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    "corr-#{investigation_id}-#{timestamp}"
  end
end
