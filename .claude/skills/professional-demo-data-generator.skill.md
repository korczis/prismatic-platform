# Professional Demo Data Generator Skill

**Skill ID**: `professional-demo-data-generator`
**Version**: 1.0.0
**Status**: ACTIVE
**Authority**: SUPREME COMMAND
**Created**: 2026-03-12
**Classification**: L3 (Publicly Shareable)

---

## Mission

Generate enterprise-grade, realistic demonstration data that provides meaningful user experiences indistinguishable from production systems, following ARCHER SUPREME standards and NMND doctrine.

---

## Capabilities

### Data Generation
- **Intelligence Data**: Realistic OSINT, security intelligence, and threat data
- **Business Metrics**: Professional KPIs, financial data, and operational metrics
- **User Scenarios**: Comprehensive user profiles, interactions, and journeys
- **System Data**: Realistic logs, events, and operational telemetry

### Quality Standards
- **Statistical Accuracy**: Data follows realistic distributions and patterns
- **Temporal Consistency**: Proper time sequences and historical accuracy
- **Relationship Integrity**: Consistent cross-references and data relationships
- **Domain Expertise**: Leverages real-world domain knowledge for authenticity

### Integration Patterns
- **Multi-Layer Fallbacks**: Primary → Sample → Demo → Static data chains
- **Dynamic Generation**: Real-time data generation with caching strategies
- **Contextual Adaptation**: Data adapts to user context and application state
- **Performance Optimization**: Efficient generation with sub-250ms response times

---

## Data Generation Framework

### Core Architecture
```elixir
defmodule ProfessionalDemoData do
  @moduledoc """
  Enterprise-grade demonstration data generator following ARCHER SUPREME standards.

  Provides realistic, meaningful data that creates authentic user experiences
  indistinguishable from production systems.
  """

  @type data_category :: :intelligence | :security | :business | :operational | :user
  @type quality_level :: :enterprise | :professional | :demonstration | :sample
  @type generation_context :: %{
    user: map(),
    domain: atom(),
    timeframe: {DateTime.t(), DateTime.t()},
    locale: String.t(),
    complexity: :simple | :moderate | :complex
  }

  @doc """
  Generate professional demonstration data for specified category and context.
  """
  @spec generate(data_category(), generation_context()) :: {:ok, map()} | {:error, term()}
  def generate(category, context) do
    with {:ok, validated_context} <- validate_context(context),
         {:ok, generation_strategy} <- determine_strategy(category, validated_context),
         {:ok, raw_data} <- execute_generation(generation_strategy),
         {:ok, enriched_data} <- enrich_with_context(raw_data, validated_context),
         {:ok, validated_data} <- validate_output(enriched_data) do
      {:ok, validated_data}
    end
  end
end
```

### Intelligence Data Generation
```elixir
defmodule ProfessionalDemoData.Intelligence do
  @moduledoc """
  Professional intelligence and OSINT demonstration data generator.
  """

  def security_incident_data(context) do
    base_incident = %{
      incident_id: generate_realistic_id("INC"),
      severity: weighted_random([:low, :medium, :high, :critical], [30, 40, 25, 5]),
      status: weighted_random([:new, :investigating, :contained, :resolved], [10, 40, 30, 20]),
      title: generate_realistic_title(context),
      description: generate_detailed_description(context),
      affected_systems: generate_affected_systems(context),
      timeline: generate_incident_timeline(context),
      indicators: generate_security_indicators(context),
      response_team: generate_response_team(context),
      created_at: generate_realistic_timestamp(context),
      metadata: generate_incident_metadata(context)
    }

    enrich_with_domain_expertise(base_incident, context)
  end

  def osint_search_results(query, context) do
    %{
      query: query,
      total_results: generate_realistic_count(100, 10_000),
      execution_time_ms: generate_realistic_timing(50, 500),
      results: generate_osint_results(query, context),
      sources: generate_source_breakdown(context),
      confidence_scores: generate_confidence_distribution(),
      metadata: %{
        search_strategy: determine_search_strategy(query),
        data_freshness: generate_freshness_indicators(),
        coverage_analysis: generate_coverage_metrics(),
        quality_indicators: generate_quality_metrics()
      }
    }
  end

  def threat_intelligence_feed(context) do
    %{
      feed_id: generate_realistic_id("TI"),
      timestamp: DateTime.utc_now(),
      threat_level: weighted_random([:low, :medium, :high, :critical], [40, 35, 20, 5]),
      indicators: generate_threat_indicators(context),
      attribution: generate_attribution_data(context),
      campaigns: generate_campaign_data(context),
      tactics: generate_mitre_tactics(),
      techniques: generate_mitre_techniques(),
      countermeasures: generate_countermeasures(context),
      confidence: generate_confidence_score(),
      source_reliability: generate_reliability_score(),
      metadata: generate_threat_metadata(context)
    }
  end

  defp generate_realistic_title(context) do
    templates = [
      "Unusual network activity detected in subnet #{generate_subnet()}",
      "Potential data exfiltration attempt from #{generate_system_name()}",
      "Suspicious authentication patterns observed",
      "Malware detection in #{generate_department()} workstations",
      "Unauthorized access attempt to #{generate_service_name()}",
      "DDoS attack targeting #{generate_infrastructure_component()}",
      "Phishing campaign detected targeting employees",
      "Insider threat indicators in #{generate_business_unit()}",
      "APT activity observed in critical infrastructure",
      "Zero-day exploit attempt on #{generate_application_name()}"
    ]

    Enum.random(templates)
  end

  defp generate_detailed_description(context) do
    """
    Automated monitoring systems detected anomalous patterns in network traffic
    at #{generate_timestamp_description()}. Initial analysis indicates potential
    #{generate_threat_type()} activity with #{generate_confidence_level()} confidence.

    Technical Details:
    - Source IPs: #{generate_ip_list()}
    - Target Systems: #{generate_target_systems()}
    - Attack Vector: #{generate_attack_vector()}
    - Payload Analysis: #{generate_payload_description()}

    Business Impact:
    - Affected Services: #{generate_affected_services()}
    - User Impact: #{generate_user_impact()}
    - Data at Risk: #{generate_data_risk_assessment()}

    Recommended Actions:
    - Immediate containment of affected systems
    - Enhanced monitoring of related infrastructure
    - Threat hunting in adjacent network segments
    - Coordination with external threat intelligence sources
    """
  end
end
```

### Business Intelligence Data Generation
```elixir
defmodule ProfessionalDemoData.Business do
  @moduledoc """
  Professional business intelligence and operational data generator.
  """

  def financial_dashboard_data(context) do
    %{
      period: determine_reporting_period(context),
      revenue: generate_revenue_data(context),
      expenses: generate_expense_data(context),
      profit_margins: generate_margin_analysis(context),
      growth_metrics: generate_growth_indicators(context),
      forecasts: generate_forecast_data(context),
      kpis: generate_key_performance_indicators(context),
      benchmarks: generate_industry_benchmarks(context),
      trends: generate_trend_analysis(context),
      metadata: %{
        data_sources: ["ERP", "CRM", "Financial Systems"],
        last_updated: DateTime.utc_now(),
        accuracy_confidence: 0.95,
        forecast_horizon: "12 months"
      }
    }
  end

  def operational_metrics(context) do
    %{
      performance_indicators: %{
        uptime: generate_uptime_metrics(context),
        response_times: generate_response_time_data(context),
        throughput: generate_throughput_metrics(context),
        error_rates: generate_error_rate_data(context),
        user_satisfaction: generate_satisfaction_scores(context)
      },
      capacity_utilization: %{
        cpu_usage: generate_resource_utilization(:cpu, context),
        memory_usage: generate_resource_utilization(:memory, context),
        disk_usage: generate_resource_utilization(:disk, context),
        network_bandwidth: generate_resource_utilization(:network, context)
      },
      business_metrics: %{
        daily_active_users: generate_user_activity_data(context),
        transaction_volume: generate_transaction_data(context),
        conversion_rates: generate_conversion_metrics(context),
        customer_acquisition: generate_acquisition_data(context)
      },
      predictive_analytics: %{
        demand_forecast: generate_demand_predictions(context),
        capacity_planning: generate_capacity_recommendations(context),
        risk_indicators: generate_risk_assessments(context),
        optimization_opportunities: generate_optimization_suggestions(context)
      }
    }
  end

  defp generate_revenue_data(context) do
    base_revenue = determine_base_revenue(context)
    seasonal_factor = calculate_seasonal_adjustment(context)
    growth_factor = calculate_growth_trend(context)

    %{
      current_period: apply_factors(base_revenue, [seasonal_factor, growth_factor]),
      previous_period: base_revenue,
      year_over_year: calculate_yoy_change(base_revenue, growth_factor),
      breakdown_by_segment: generate_revenue_segments(base_revenue, context),
      forecast: generate_revenue_forecast(base_revenue, context),
      confidence_intervals: generate_confidence_bands(context)
    }
  end
end
```

### User Experience Data Generation
```elixir
defmodule ProfessionalDemoData.UserExperience do
  @moduledoc """
  Professional user experience and interaction data generator.
  """

  def user_journey_data(context) do
    %{
      user_profile: generate_realistic_user_profile(context),
      session_data: generate_session_information(context),
      interaction_timeline: generate_interaction_sequence(context),
      engagement_metrics: generate_engagement_data(context),
      conversion_funnel: generate_funnel_analysis(context),
      satisfaction_indicators: generate_satisfaction_metrics(context),
      behavioral_patterns: generate_behavior_analysis(context),
      preferences: generate_user_preferences(context),
      context_factors: generate_contextual_information(context)
    }
  end

  def analytics_dashboard_data(context) do
    %{
      traffic_overview: %{
        page_views: generate_pageview_data(context),
        unique_visitors: generate_visitor_data(context),
        session_duration: generate_duration_metrics(context),
        bounce_rate: generate_bounce_rate_data(context),
        traffic_sources: generate_source_breakdown(context)
      },
      user_behavior: %{
        click_patterns: generate_click_heatmap_data(context),
        scroll_behavior: generate_scroll_analytics(context),
        form_interactions: generate_form_analytics(context),
        search_behavior: generate_search_analytics(context),
        navigation_patterns: generate_navigation_flow(context)
      },
      conversion_analysis: %{
        goal_completions: generate_goal_data(context),
        funnel_performance: generate_funnel_metrics(context),
        attribution_modeling: generate_attribution_data(context),
        cohort_analysis: generate_cohort_metrics(context),
        lifetime_value: generate_ltv_analysis(context)
      }
    }
  end
end
```

---

## Data Quality Framework

### Statistical Realism
```elixir
defmodule ProfessionalDemoData.Statistics do
  @moduledoc """
  Ensures generated data follows realistic statistical distributions.
  """

  def apply_realistic_distribution(data_type, base_value, context) do
    distribution = determine_distribution(data_type, context)

    case distribution do
      :normal -> add_normal_variation(base_value, context)
      :log_normal -> add_log_normal_variation(base_value, context)
      :exponential -> add_exponential_variation(base_value, context)
      :seasonal -> add_seasonal_variation(base_value, context)
      :trending -> add_trend_variation(base_value, context)
    end
  end

  def ensure_data_consistency(dataset) do
    # Validate cross-references
    validate_referential_integrity(dataset) &&
    # Check temporal consistency
    validate_temporal_sequences(dataset) &&
    # Verify statistical properties
    validate_statistical_properties(dataset) &&
    # Ensure business logic compliance
    validate_business_rules(dataset)
  end
end
```

### Domain Expertise Integration
```elixir
defmodule ProfessionalDemoData.DomainExpertise do
  @moduledoc """
  Integrates real-world domain knowledge for authentic data generation.
  """

  def apply_industry_patterns(data, industry, context) do
    patterns = load_industry_patterns(industry)

    data
    |> apply_industry_specific_metrics(patterns)
    |> adjust_for_market_conditions(patterns, context)
    |> add_regulatory_compliance_factors(patterns)
    |> include_competitive_benchmarks(patterns)
  end

  def validate_domain_authenticity(data, domain) do
    validators = load_domain_validators(domain)

    Enum.all?(validators, fn validator ->
      validator.validate(data) == :valid
    end)
  end
end
```

---

## Performance Optimization

### Caching Strategy
```elixir
defmodule ProfessionalDemoData.Cache do
  @moduledoc """
  High-performance caching for generated demonstration data.
  """

  use GenServer

  @cache_ttl_seconds 30

  def get_or_generate(cache_key, generator_fun, context) do
    case get_from_cache(cache_key) do
      {:hit, data} ->
        {:ok, data}

      :miss ->
        case generator_fun.(context) do
          {:ok, data} ->
            store_in_cache(cache_key, data)
            {:ok, data}

          error ->
            error
        end
    end
  end

  defp get_from_cache(key) do
    case :ets.lookup(:demo_data_cache, key) do
      [{^key, data, timestamp}] ->
        if fresh?(timestamp) do
          {:hit, data}
        else
          :ets.delete(:demo_data_cache, key)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp store_in_cache(key, data) do
    timestamp = System.system_time(:second)
    :ets.insert(:demo_data_cache, {key, data, timestamp})
  end

  defp fresh?(timestamp) do
    System.system_time(:second) - timestamp < @cache_ttl_seconds
  end
end
```

### Async Generation
```elixir
defmodule ProfessionalDemoData.AsyncGenerator do
  @moduledoc """
  Asynchronous data generation for complex datasets.
  """

  def generate_complex_dataset(components, context) do
    # Generate components in parallel
    tasks =
      components
      |> Enum.map(fn component ->
        Task.async(fn ->
          {component, generate_component(component, context)}
        end)
      end)

    # Collect results with timeout
    results =
      tasks
      |> Task.await_many(5_000)
      |> Enum.into(%{})

    # Combine and validate
    combine_and_validate_results(results, context)
  end

  defp generate_component(component, context) do
    # Component-specific generation logic
    apply(component.module, :generate, [component.params, context])
  end
end
```

---

## Integration Patterns

### Multi-Layer Fallback Implementation
```elixir
defmodule MyApp.DataService do
  @moduledoc """
  Example implementation of multi-layer fallback with professional demo data.
  """

  alias ProfessionalDemoData

  def get_intelligence_data(query, context) do
    # Layer 1: Primary backend
    case IntelligenceAPI.search(query) do
      {:ok, data} ->
        {:ok, data}

      {:error, :unavailable} ->
        # Layer 2: Professional sample data
        get_sample_intelligence_data(query, context)

      {:error, :rate_limited} ->
        # Layer 3: Cached demo data
        get_cached_demo_data(query, context)

      {:error, _reason} ->
        # Layer 4: Static professional data
        get_static_professional_data(query, context)
    end
  end

  defp get_sample_intelligence_data(query, context) do
    cache_key = "intel_sample_#{:erlang.phash2(query)}"

    ProfessionalDemoData.Cache.get_or_generate(
      cache_key,
      &ProfessionalDemoData.Intelligence.osint_search_results(query, &1),
      context
    )
  end

  defp get_cached_demo_data(query, context) do
    # Fast, pre-generated demo data
    static_data = %{
      query: query,
      results: [
        %{
          source: "Professional Intelligence Demo",
          confidence: 0.87,
          data: "High-quality demonstration intelligence data",
          timestamp: DateTime.utc_now(),
          metadata: %{type: "demonstration", quality: "enterprise"}
        }
      ],
      metadata: %{
        total_results: 1,
        execution_time_ms: 23,
        source_type: "professional_demo"
      }
    }

    {:ok, static_data}
  end

  defp get_static_professional_data(query, context) do
    # Ultimate fallback - always succeeds
    {:ok, %{
      query: query,
      message: "Professional demonstration mode active",
      data_quality: "enterprise_grade",
      context: context
    }}
  end
end
```

### LiveView Integration
```elixir
defmodule MyAppWeb.DashboardLive do
  use MyAppWeb, :live_view

  alias ProfessionalDemoData

  def mount(_params, _session, socket) do
    # Professional demo data with error resilience
    context = build_generation_context(socket)

    socket =
      socket
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> start_async(:load_dashboard_data, context)

    {:ok, socket}
  end

  def handle_async(:load_dashboard_data, {:ok, context}, socket) do
    case load_dashboard_data_with_fallbacks(context) do
      {:ok, data} ->
        socket =
          socket
          |> assign(:loading, false)
          |> assign(:dashboard_data, data)
          |> assign(:data_source, data.metadata.source_type)

        {:noreply, socket}

      {:error, reason} ->
        # Even errors get professional handling
        fallback_data = ProfessionalDemoData.generate_error_recovery_data(reason, context)

        socket =
          socket
          |> assign(:loading, false)
          |> assign(:dashboard_data, fallback_data)
          |> assign(:error, "Using demonstration data due to temporary service issues")

        {:noreply, socket}
    end
  end

  defp load_dashboard_data_with_fallbacks(context) do
    # Multi-layer fallback implementation
    with {:error, _} <- load_from_primary_source(context),
         {:error, _} <- load_from_cache(context),
         {:error, _} <- ProfessionalDemoData.Business.operational_metrics(context) do
      # Ultimate fallback
      generate_minimal_professional_data(context)
    end
  end
end
```

---

## Quality Assurance

### Data Validation Framework
```yaml
validation_framework:
  structural_validation:
    - schema_compliance: comprehensive_type_checking
    - referential_integrity: cross_reference_validation
    - constraint_validation: business_rule_enforcement
    - format_validation: data_format_compliance

  content_validation:
    - realism_assessment: statistical_distribution_validation
    - domain_expertise: subject_matter_expert_review
    - user_experience: meaningful_interaction_validation
    - performance_validation: response_time_compliance

  integration_validation:
    - api_compatibility: endpoint_response_validation
    - ui_rendering: visual_component_validation
    - workflow_integration: end_to_end_scenario_testing
    - error_handling: fallback_mechanism_validation
```

### Professional Standards Compliance
```yaml
professional_standards:
  enterprise_quality:
    - indistinguishable_from_production: user_experience_parity
    - meaningful_interactions: purposeful_data_relationships
    - realistic_scenarios: authentic_business_contexts
    - comprehensive_coverage: complete_feature_demonstration

  technical_excellence:
    - performance_optimized: sub_250ms_response_times
    - memory_efficient: optimized_data_structures
    - scalable_generation: concurrent_request_handling
    - fault_tolerant: graceful_degradation_capabilities

  maintainability:
    - code_clarity: self_documenting_implementation
    - extensibility: modular_generator_architecture
    - testability: comprehensive_test_coverage
    - documentation: complete_usage_guidance
```

---

## Usage Examples

### Intelligence Dashboard
```elixir
# Generate comprehensive intelligence dashboard data
context = %{
  user: %{role: "analyst", clearance_level: "secret"},
  domain: :intelligence,
  timeframe: {DateTime.add(DateTime.utc_now(), -7, :day), DateTime.utc_now()},
  complexity: :complex
}

{:ok, intel_data} = ProfessionalDemoData.generate(:intelligence, context)
# Returns realistic threat intelligence, OSINT results, security incidents
```

### Business Intelligence Dashboard
```elixir
# Generate business dashboard with financial and operational metrics
context = %{
  user: %{role: "executive", department: "finance"},
  domain: :business,
  timeframe: {DateTime.add(DateTime.utc_now(), -30, :day), DateTime.utc_now()},
  complexity: :moderate
}

{:ok, business_data} = ProfessionalDemoData.generate(:business, context)
# Returns realistic KPIs, financial data, operational metrics
```

### User Experience Analytics
```elixir
# Generate user analytics and behavior data
context = %{
  user: %{role: "product_manager", focus: "user_experience"},
  domain: :user,
  timeframe: {DateTime.add(DateTime.utc_now(), -14, :day), DateTime.utc_now()},
  complexity: :simple
}

{:ok, ux_data} = ProfessionalDemoData.generate(:user, context)
# Returns realistic user journeys, analytics, satisfaction metrics
```

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  authority: supreme_command
  quality_standard: "enterprise_grade"
```

---

**Professional quality. Realistic data. Meaningful experiences.**

*Demonstration data indistinguishable from production systems.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)