+++
title = "OSINT Intelligence Development Prompt"
description = "Platform prompt from .claude/prompts"
weight = 100

[extra]
category = "osint"
prompt_type = "system"
tags = ["czech", "investigation", "elixir", "security"]
source = ".claude/prompts"
source_file = ".claude/prompts/osint-intelligence-development.md"
provider = "any"
variables = ["company_name", "czech_entity_ico", "domain_name", "email_address", "geographic_focus", "ip_address", "output_format", "person_name", "risk_threshold", "search_scope"]
complexity = "advanced"
stability = "stable"
token_estimate = 4544
use_cases = ["OSINT intelligence collection", "Threat analysis", "Czech entity investigation", "Email intelligence gathering", "Risk assessment"]
related_prompts = ["systematic-global-osint-collection", "comprehensive-european-osint-prompts-library", "ultimate-claude-code-prompt", "osint-prompts-library", "real-time-dashboard-development"]
output_type = "object"
output_properties = {"confidence_score": "number", "findings": "array", "risk_assessment": "object", "sources_used": "array"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Context

You are developing OSINT (Open Source Intelligence) capabilities for the Prismatic Storage platform.
This system features sophisticated multi-source intelligence gathering, business network analysis,
and real-time intelligence fusion with proven operational success (including 32M CZK contract
discoveries in Czech business networks).

## Intelligence Architecture

### Core Components

- **Multi-Engine OSINT**: Shodan, Censys, VirusTotal integration
- **Registry Intelligence**: Czech legal/business registry correlation
- **Email Intelligence**: Breach correlation and profile construction
- **Network Analysis**: Relationship mapping and pattern recognition
- **Threat Intelligence**: Automated threat assessment and scoring

### Data Flow Architecture

```
Intelligence Sources → Correlation Engine → Analysis Pipeline → Real-Time Dashboard → Action Items
```

## Development Guidelines

### 1. OSINT Engine Integration

#### Multi-Source Intelligence Pattern

```elixir
defmodule PrismaticOsint.IntelligenceGathering do
  @moduledoc """
  Coordinates multi-source intelligence gathering operations.
  """

  def comprehensive_investigation(target) do
    # Parallel intelligence gathering
    tasks = [
      Task.async(fn -> gather_shodan_intelligence(target) end),
      Task.async(fn -> gather_censys_intelligence(target) end),
      Task.async(fn -> gather_virustotal_intelligence(target) end),
      Task.async(fn -> gather_registry_intelligence(target) end),
      Task.async(fn -> gather_email_intelligence(target) end)
    ]

    # Collect results with timeout
    results = tasks
    |> Task.yield_many(30_000)
    |> Enum.map(&extract_result/1)
    |> filter_successful_results()

    # Fuse intelligence data
    IntelligenceFusion.correlate_sources(results)
  end

  defp gather_shodan_intelligence(target) do
    with {:ok, ip_data} <- ShodanEngine.search_ip(target.ip),
         {:ok, domain_data} <- ShodanEngine.search_domain(target.domain) do
      %{
        source: :shodan,
        ip_intelligence: ip_data,
        domain_intelligence: domain_data,
        confidence: calculate_confidence(ip_data, domain_data)
      }
    end
  end
end
```

#### Registry Intelligence Correlation

```elixir
defmodule PrismaticOsint.RegistryIntelligence do
  @moduledoc """
  Czech legal and business registry intelligence gathering.
  """

  def investigate_business_network(company_name) do
    # Multi-registry investigation
    with {:ok, ares_data} <- fetch_ares_data(company_name),
         {:ok, justice_data} <- fetch_justice_data(company_name),
         {:ok, contracts} <- fetch_government_contracts(company_name) do

      # Correlate findings
      network_analysis = %{
        company_profile: build_company_profile(ares_data),
        legal_relationships: analyze_legal_connections(justice_data),
        government_contracts: analyze_contracts(contracts),
        risk_assessment: calculate_risk_score(ares_data, justice_data, contracts),
        financial_exposure: calculate_financial_exposure(contracts)
      }

      # Real-time dashboard update
      broadcast_intelligence_update(network_analysis)

      {:ok, network_analysis}
    end
  end

  defp calculate_financial_exposure(contracts) do
    total_value = contracts
    |> Enum.map(& &1.value_czk)
    |> Enum.sum()

    %{
      total_contracts: length(contracts),
      total_value_czk: total_value,
      total_value_eur: total_value / 25.0,  # Approximate conversion
      risk_level: classify_financial_risk(total_value)
    }
  end
end
```

### 2. Intelligence Fusion Engine

#### Pattern Recognition System

```elixir
defmodule PrismaticOsint.IntelligenceFusion do
  @moduledoc """
  Correlates intelligence from multiple sources for comprehensive analysis.
  """

  def correlate_sources(intelligence_data) do
    # Extract common identifiers
    identifiers = extract_common_identifiers(intelligence_data)

    # Cross-reference patterns
    patterns = identify_correlation_patterns(intelligence_data, identifiers)

    # Generate confidence scores
    confidence_analysis = calculate_correlation_confidence(patterns)

    # Build comprehensive intelligence picture
    %{
      sources: intelligence_data,
      correlations: patterns,
      confidence: confidence_analysis,
      threat_level: assess_threat_level(patterns),
      recommendations: generate_recommendations(patterns),
      next_actions: suggest_investigation_steps(patterns)
    }
  end

  defp identify_correlation_patterns(data, identifiers) do
    data
    |> Enum.flat_map(&extract_indicators/1)
    |> group_by_correlation_type()
    |> Enum.map(&analyze_correlation_strength/1)
    |> filter_significant_correlations()
  end

  defp assess_threat_level(patterns) do
    threat_indicators = [
      count_malicious_indicators(patterns),
      assess_network_exposure(patterns),
      evaluate_vulnerability_severity(patterns)
    ]

    case Enum.max(threat_indicators) do
      level when level >= 8 -> :critical
      level when level >= 6 -> :high
      level when level >= 4 -> :medium
      level when level >= 2 -> :low
      _ -> :minimal
    end
  end
end
```

### 3. Real-Time Intelligence Dashboard

#### LiveView Intelligence Interface

```elixir
defmodule PrismaticWeb.OsintIntelligenceLive do
  use PrismaticWeb, :live_view

  def mount(_params, _session, socket) do
    # Subscribe to intelligence updates
    PubSub.subscribe(PrismaticOsint.PubSub, "intelligence:updates")
    PubSub.subscribe(PrismaticOsint.PubSub, "threats:alerts")

    socket =
      socket
      |> assign(:page_title, "Intelligence Operations Center")
      |> assign(:active_investigations, [])
      |> assign(:threat_level, :minimal)
      |> assign_async(:recent_intelligence, fn ->
        {:ok, load_recent_intelligence()}
      end)

    {:ok, socket}
  end

  def handle_event("start_investigation", %{"target" => target}, socket) do
    # Launch comprehensive investigation
    investigation_id = start_async_investigation(target)

    socket =
      socket
      |> update(:active_investigations, &[investigation_id | &1])
      |> put_flash(:info, "Investigation started for #{target}")

    {:noreply, socket}
  end

  def handle_info({:intelligence_update, data}, socket) do
    # Update real-time intelligence display
    socket =
      socket
      |> push_event("update-intelligence-chart", data)
      |> update_threat_assessment(data)

    {:noreply, socket}
  end

  defp update_threat_assessment(socket, intelligence_data) do
    new_threat_level = calculate_current_threat_level(intelligence_data)

    if new_threat_level != socket.assigns.threat_level do
      # Broadcast threat level change
      broadcast_threat_alert(new_threat_level)
    end

    assign(socket, :threat_level, new_threat_level)
  end
end
```

#### Intelligence Visualization

```elixir
def intelligence_dashboard(assigns) do
  ~H"""
  <div class="p-6 space-y-6">
    <!-- Threat Level Indicator -->
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="p-6">
        <div class="flex items-center justify-between">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">
            Current Threat Level
          </h2>
          <.threat_level_badge level={@threat_level} />
        </div>

        <div class="mt-4">
          <.threat_gauge level={@threat_level} />
        </div>
      </div>
    </div>

    <!-- Active Investigations Grid -->
    <div class="grid grid-cols-1 lg:grid-cols-2 xl:grid-cols-3 gap-6">
      <%= for investigation <- @active_investigations do %>
        <.investigation_card investigation={investigation} />
      <% end %>
    </div>

    <!-- Intelligence Correlation Network -->
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Network Correlation Analysis
        </h3>
        <div class="h-96">
          <canvas
            id="network-visualization"
            phx-hook="NetworkVisualization"
            class="w-full h-full">
          </canvas>
        </div>
      </div>
    </div>

    <!-- Intelligence Sources Status -->
    <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
      <.source_status_card source="Shodan" status={@sources.shodan} />
      <.source_status_card source="Censys" status={@sources.censys} />
      <.source_status_card source="VirusTotal" status={@sources.virustotal} />
      <.source_status_card source="Czech Registries" status={@sources.czech_registries} />
    </div>
  </div>
  """
end
```

### 4. Email Intelligence System

#### Breach Correlation Engine

```elixir
defmodule PrismaticOsint.EmailIntelligence do
  @moduledoc """
  Email-based intelligence gathering with breach correlation.
  """

  def investigate_email(email) do
    with {:ok, profile} <- build_base_profile(email),
         {:ok, breaches} <- check_breach_databases(email),
         {:ok, social_presence} <- investigate_social_presence(email),
         {:ok, business_connections} <- investigate_business_connections(email) do

      comprehensive_profile = %{
        email: email,
        base_profile: profile,
        security_status: %{
          known_breaches: breaches,
          breach_count: length(breaches),
          risk_score: calculate_email_risk_score(breaches)
        },
        social_intelligence: social_presence,
        business_intelligence: business_connections,
        investigation_metadata: %{
          timestamp: DateTime.utc_now(),
          confidence: calculate_profile_confidence(profile, breaches, social_presence)
        }
      }

      # Store for correlation with future investigations
      store_intelligence(comprehensive_profile)

      {:ok, comprehensive_profile}
    end
  end

  defp check_breach_databases(email) do
    # Check multiple breach databases
    breach_sources = [
      check_haveibeenpwned(email),
      check_dehashed(email),
      check_leaked_source(email)
    ]

    breaches = breach_sources
    |> Enum.map(&Task.async/1)
    |> Task.yield_many(10_000)
    |> Enum.flat_map(&extract_breach_data/1)
    |> deduplicate_breaches()

    {:ok, breaches}
  end
end
```

### 5. Czech Legal Registry Specialization

#### Advanced Registry Correlation

```elixir
defmodule PrismaticOsint.CzechRegistryIntelligence do
  @moduledoc """
  Specialized Czech legal and business registry intelligence.
  """

  def comprehensive_czech_investigation(company_name) do
    # Multi-registry parallel investigation
    investigation_tasks = [
      Task.async(fn -> investigate_ares_registry(company_name) end),
      Task.async(fn -> investigate_justice_registry(company_name) end),
      Task.async(fn -> investigate_government_contracts(company_name) end),
      Task.async(fn -> investigate_financial_registry(company_name) end),
      Task.async(fn -> investigate_property_registry(company_name) end)
    ]

    results = investigation_tasks
    |> Task.yield_many(30_000)
    |> process_registry_results()

    # Advanced correlation analysis
    network_analysis = analyze_business_network(results)

    # Financial impact assessment
    financial_analysis = calculate_financial_exposure(results)

    # Risk assessment
    risk_analysis = assess_business_risk(results, network_analysis)

    comprehensive_report = %{
      target: company_name,
      registry_data: results,
      network_analysis: network_analysis,
      financial_analysis: financial_analysis,
      risk_assessment: risk_analysis,
      investigation_metadata: build_investigation_metadata()
    }

    # Store and broadcast results
    store_czech_intelligence(comprehensive_report)
    broadcast_czech_investigation_complete(comprehensive_report)

    {:ok, comprehensive_report}
  end

  defp analyze_business_network(registry_results) do
    # Extract all business relationships
    relationships = extract_business_relationships(registry_results)

    # Build network graph
    network_graph = build_relationship_graph(relationships)

    # Identify key nodes and influence patterns
    key_entities = identify_influential_entities(network_graph)

    # Calculate network metrics
    %{
      total_entities: count_entities(network_graph),
      relationship_types: categorize_relationships(relationships),
      influence_centers: key_entities,
      network_density: calculate_network_density(network_graph),
      potential_conflicts: identify_potential_conflicts(relationships)
    }
  end
end
```

### 6. Automated Threat Intelligence

#### Threat Assessment Engine

```elixir
defmodule PrismaticOsint.ThreatIntelligence do
  @moduledoc """
  Automated threat intelligence and risk assessment.
  """

  def assess_threat_profile(intelligence_data) do
    # Multi-dimensional threat analysis
    threat_vectors = [
      assess_technical_threats(intelligence_data),
      assess_business_threats(intelligence_data),
      assess_legal_threats(intelligence_data),
      assess_financial_threats(intelligence_data)
    ]

    # Calculate composite threat score
    composite_score = calculate_composite_threat_score(threat_vectors)

    # Generate specific recommendations
    recommendations = generate_threat_recommendations(threat_vectors, composite_score)

    # Identify immediate actions
    immediate_actions = identify_immediate_actions(threat_vectors)

    %{
      overall_threat_level: classify_threat_level(composite_score),
      threat_vectors: threat_vectors,
      composite_score: composite_score,
      recommendations: recommendations,
      immediate_actions: immediate_actions,
      assessment_metadata: %{
        timestamp: DateTime.utc_now(),
        confidence: calculate_assessment_confidence(threat_vectors)
      }
    }
  end

  defp assess_technical_threats(data) do
    technical_indicators = [
      count_known_vulnerabilities(data),
      assess_exposure_level(data),
      evaluate_security_posture(data),
      check_malicious_associations(data)
    ]

    %{
      category: :technical,
      score: Enum.sum(technical_indicators) / length(technical_indicators),
      indicators: technical_indicators,
      high_risk_items: filter_high_risk_technical(data)
    }
  end
end
```

## Testing Strategies

### Intelligence Testing Framework

```elixir
defmodule PrismaticOsintTest do
  use ExUnit.Case, async: true

  describe "intelligence gathering" do
    test "comprehensive investigation returns correlated results" do
      target = %{
        ip: "192.168.1.1",
        domain: "example.com",
        email: "test@example.com"
      }

      assert {:ok, intelligence} = IntelligenceGathering.comprehensive_investigation(target)

      # Verify all sources attempted
      assert Map.has_key?(intelligence.sources, :shodan)
      assert Map.has_key?(intelligence.sources, :censys)
      assert Map.has_key?(intelligence.sources, :virustotal)

      # Verify correlation analysis
      assert intelligence.correlations != []
      assert is_number(intelligence.confidence)
      assert intelligence.threat_level in [:minimal, :low, :medium, :high, :critical]
    end
  end

  describe "threat assessment" do
    test "calculates accurate threat levels" do
      high_risk_data = build_high_risk_intelligence_data()

      assessment = ThreatIntelligence.assess_threat_profile(high_risk_data)

      assert assessment.overall_threat_level in [:high, :critical]
      assert length(assessment.immediate_actions) > 0
    end
  end
end
```

## Performance Optimization

### Concurrent Intelligence Gathering

```elixir
defmodule IntelligencePerformance do
  @moduledoc """
  Performance optimization for intelligence operations.
  """

  def parallel_investigation(targets) when length(targets) > 10 do
    # Use Flow for large-scale parallel processing
    targets
    |> Flow.from_enumerable(stages: 8)
    |> Flow.map(&gather_intelligence/1)
    |> Flow.partition(key: &extract_priority/1)
    |> Flow.reduce(fn -> [] end, &[&1 | &2])
    |> Flow.emit(:state)
    |> Enum.to_list()
  end

  def parallel_investigation(targets) do
    # Use Task.async_stream for smaller batches
    targets
    |> Task.async_stream(&gather_intelligence/1,
        max_concurrency: 4,
        timeout: 30_000)
    |> Enum.map(&extract_result/1)
  end

  defp extract_priority(intelligence) do
    case intelligence.threat_level do
      :critical -> 0
      :high -> 1
      :medium -> 2
      _ -> 3
    end
  end
end
```

## Success Criteria

### Operational Excellence

- [ ] Multi-source intelligence fusion with >90% accuracy
- [ ] Real-time threat assessment with <5 second latency
- [ ] Comprehensive registry correlation for Czech entities
- [ ] Automated threat scoring with validated confidence metrics

### Business Intelligence

- [ ] Financial exposure calculation with currency conversion
- [ ] Network relationship mapping with influence analysis
- [ ] Government contract correlation with risk assessment
- [ ] Business network visualization with interactive exploration

### Technical Performance

- [ ] Concurrent intelligence gathering across multiple sources
- [ ] Efficient data storage and retrieval for correlation
- [ ] Real-time dashboard updates with Chart.js integration
- [ ] Scalable architecture supporting high-volume investigations

This prompt provides comprehensive guidance for developing world-class OSINT intelligence
capabilities that successfully combine multi-source intelligence gathering, advanced correlation
analysis, and real-time threat assessment with proven operational effectiveness.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
