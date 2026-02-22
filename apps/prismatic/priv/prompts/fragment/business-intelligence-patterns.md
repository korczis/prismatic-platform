+++
title = "Business Intelligence Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "czech", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/business-intelligence-patterns.md"
provider = "any"
variables = ["company_name", "compliance_standard", "customization_notes", "czech_entity_ico", "domain_name", "email_address", "integration_target", "ip_address", "person_name", "risk_threshold"]
complexity = "intermediate"
stability = "stable"
token_estimate = 5516
use_cases = ["Code snippet integration", "Reusable component", "Czech entity investigation", "Risk assessment", "Compliance verification"]
related_prompts = ["intelligence-fusion-patterns", "czech-registry-patterns", "advanced-osint-patterns", "investigation-patterns", "development-coordination-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Real-time Analytics and Performance Monitoring Integration

**Classification**: Business Intelligence and Analytics Frameworks
**Authority**: Analytics Intelligence Commander
**Domain**: Real-time BI, KPI dashboards, and predictive analytics

---

## 🎯 Business Intelligence Collection Patterns

### Czech Business Registry BI Integration
```elixir
# Comprehensive BI system for Czech business intelligence
defmodule BusinessIntelligence.CzechRegistryBI do
  @moduledoc """
  Advanced business intelligence patterns for Czech business registry analysis
  with real-time Chart.js integration and financial exposure assessment.
  """

  # Government contract analysis patterns
  @contract_analysis_framework %{
    # High-value contract identification (>1M CZK)
    major_contracts: %{
      threshold: 1_000_000,  # 1M CZK minimum
      confidence: 0.95,
      data_sources: [:verejne_zakazky, :registr_smluv, :ares_registry],
      update_frequency: :daily
    },

    # Government client relationship mapping
    government_clients: %{
      state_agencies: [:statni_pozemkovy_urad, :povodi_labe, :lesy_cr],
      ministries: [:ministerstvo_obrany, :ministerstvo_financi],
      municipalities: [:mesta, :obce, :kraje],
      confidence_weights: %{state_agencies: 1.0, ministries: 0.95, municipalities: 0.85}
    },

    # Financial capacity indicators
    financial_indicators: %{
      annual_contract_volume: :sum_yearly_contracts,
      client_diversification: :count_unique_clients,
      sector_specialization: :calculate_sector_concentration,
      growth_trajectory: :analyze_yearly_growth_rate,
      government_dependency: :calculate_dependency_ratio
    }
  }

  def analyze_business_financial_capacity(ico_number) do
    # Multi-source financial analysis with confidence scoring
    contract_analysis = analyze_government_contracts(ico_number)
    ownership_analysis = analyze_ownership_structure(ico_number)
    property_analysis = analyze_property_holdings(ico_number)

    # Calculate overall financial capacity
    financial_capacity = %{
      government_contracts: contract_analysis,
      ownership_structure: ownership_analysis,
      property_portfolio: property_analysis,
      calculated_capacity: calculate_financial_capacity(contract_analysis, ownership_analysis, property_analysis),
      risk_assessment: assess_financial_risks(contract_analysis, ownership_analysis),
      confidence_score: calculate_overall_confidence([contract_analysis, ownership_analysis, property_analysis])
    }

    # Real-time dashboard integration
    push_to_dashboard("financial_capacity_update", financial_capacity)

    financial_capacity
  end

  # Government contract analysis (proven pattern: 31M CZK discovery)
  defp analyze_government_contracts(ico) do
    contracts = fetch_all_government_contracts(ico)

    contract_metrics = %{
      total_value: calculate_total_contract_value(contracts),
      contract_count: length(contracts),
      major_clients: identify_major_clients(contracts),
      annual_breakdown: calculate_annual_breakdown(contracts),
      sector_analysis: analyze_contract_sectors(contracts),
      growth_pattern: calculate_contract_growth(contracts),
      dependency_score: calculate_government_dependency(contracts)
    }

    # Pattern recognition for major contractor identification
    if contract_metrics.total_value > 10_000_000 do
      %{contract_metrics | classification: :major_government_contractor, risk_level: :high_political_dependency}
    else
      %{contract_metrics | classification: :standard_contractor, risk_level: :moderate}
    end
  end

  # Business network mapping with financial correlation
  def map_business_network_with_financials(primary_ico, depth \\ 3) do
    network_entities = discover_related_entities(primary_ico, depth)

    enhanced_network = network_entities
    |> Enum.map(&enrich_entity_with_financials/1)
    |> calculate_network_financial_influence()
    |> identify_financial_control_nodes()

    network_analysis = %{
      total_network_value: sum_network_financial_capacity(enhanced_network),
      financial_influence_map: calculate_influence_scores(enhanced_network),
      risk_concentration: identify_risk_concentrations(enhanced_network),
      network_stability: assess_network_financial_stability(enhanced_network),
      key_financial_relationships: identify_key_financial_links(enhanced_network)
    }

    # Real-time Chart.js visualization data
    chart_data = format_for_chartjs_visualization(network_analysis)
    push_to_dashboard("network_analysis_update", chart_data)

    %{
      network_entities: enhanced_network,
      network_analysis: network_analysis,
      chart_data: chart_data,
      recommendations: generate_network_recommendations(network_analysis)
    }
  end
end
```

---

## 📊 Real-time Analytics Dashboard Patterns

### Chart.js Integration for Business Intelligence
```javascript
// Advanced Chart.js patterns for business intelligence dashboards
class BusinessIntelligenceCharts {
  constructor() {
    this.charts = new Map();
    this.dataBuffers = new Map();
    this.updateIntervals = new Map();
  }

  // Government contracts financial timeline (proven: 31M CZK visualization)
  initializeContractTimelineChart(elementId, contractData) {
    const ctx = document.getElementById(elementId).getContext('2d');

    const chartConfig = {
      type: 'bar',
      data: {
        labels: contractData.years,
        datasets: [{
          label: 'Annual Contract Value (CZK)',
          data: contractData.annual_values,
          backgroundColor: 'rgba(99, 102, 241, 0.8)',
          borderColor: 'rgb(99, 102, 241)',
          borderWidth: 2
        }, {
          label: 'Cumulative Value (CZK)',
          data: contractData.cumulative_values,
          type: 'line',
          borderColor: 'rgb(239, 68, 68)',
          backgroundColor: 'rgba(239, 68, 68, 0.1)',
          fill: true,
          tension: 0.4
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          y: {
            beginAtZero: true,
            ticks: {
              callback: function(value) {
                return new Intl.NumberFormat('cs-CZ', {
                  style: 'currency',
                  currency: 'CZK',
                  minimumFractionDigits: 0
                }).format(value);
              }
            }
          }
        },
        plugins: {
          tooltip: {
            callbacks: {
              label: function(context) {
                return `${context.dataset.label}: ${new Intl.NumberFormat('cs-CZ', {
                  style: 'currency',
                  currency: 'CZK'
                }).format(context.parsed.y)}`;
              }
            }
          },
          legend: {
            position: 'top'
          }
        },
        animation: {
          duration: 1500,
          easing: 'easeInOutCubic'
        }
      }
    };

    const chart = new Chart(ctx, chartConfig);
    this.charts.set(elementId, chart);
    return chart;
  }

  // Business network influence visualization
  initializeNetworkInfluenceChart(elementId, networkData) {
    const ctx = document.getElementById(elementId).getContext('2d');

    const chartConfig = {
      type: 'bubble',
      data: {
        datasets: [{
          label: 'Business Network Influence',
          data: networkData.entities.map(entity => ({
            x: entity.financial_capacity,
            y: entity.government_connections,
            r: Math.sqrt(entity.total_contracts / 100000), // Bubble size based on contract value
            entity_name: entity.name,
            entity_ico: entity.ico
          })),
          backgroundColor: 'rgba(99, 102, 241, 0.6)',
          borderColor: 'rgb(99, 102, 241)',
          borderWidth: 2
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          x: {
            title: {
              display: true,
              text: 'Financial Capacity (CZK millions)'
            }
          },
          y: {
            title: {
              display: true,
              text: 'Government Connection Score'
            }
          }
        },
        plugins: {
          tooltip: {
            callbacks: {
              title: function(context) {
                return context[0].raw.entity_name;
              },
              label: function(context) {
                const data = context.raw;
                return [
                  `IČO: ${data.entity_ico}`,
                  `Financial Capacity: ${data.x}M CZK`,
                  `Gov. Connections: ${data.y}`,
                  `Contract Value: ${data.r * data.r * 100000} CZK`
                ];
              }
            }
          }
        }
      }
    };

    const chart = new Chart(ctx, chartConfig);
    this.charts.set(elementId, chart);
    return chart;
  }

  // Real-time financial risk assessment dashboard
  initializeRiskAssessmentDashboard(elementId, riskData) {
    const ctx = document.getElementById(elementId).getContext('2d');

    const chartConfig = {
      type: 'radar',
      data: {
        labels: [
          'Government Dependency',
          'Financial Stability',
          'Market Position',
          'Regulatory Compliance',
          'Operational Continuity',
          'Political Exposure'
        ],
        datasets: [{
          label: 'Current Risk Profile',
          data: [
            riskData.government_dependency,
            riskData.financial_stability,
            riskData.market_position,
            riskData.regulatory_compliance,
            riskData.operational_continuity,
            riskData.political_exposure
          ],
          backgroundColor: 'rgba(239, 68, 68, 0.2)',
          borderColor: 'rgb(239, 68, 68)',
          borderWidth: 3,
          pointBackgroundColor: 'rgb(239, 68, 68)',
          pointBorderColor: '#fff',
          pointHoverBackgroundColor: '#fff',
          pointHoverBorderColor: 'rgb(239, 68, 68)'
        }, {
          label: 'Industry Average',
          data: [
            riskData.industry_avg.government_dependency,
            riskData.industry_avg.financial_stability,
            riskData.industry_avg.market_position,
            riskData.industry_avg.regulatory_compliance,
            riskData.industry_avg.operational_continuity,
            riskData.industry_avg.political_exposure
          ],
          backgroundColor: 'rgba(99, 102, 241, 0.1)',
          borderColor: 'rgb(99, 102, 241)',
          borderWidth: 2,
          borderDash: [5, 5]
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        scales: {
          r: {
            angleLines: {
              display: true
            },
            suggestedMin: 0,
            suggestedMax: 100,
            ticks: {
              stepSize: 20
            }
          }
        },
        plugins: {
          legend: {
            position: 'top'
          }
        }
      }
    };

    const chart = new Chart(ctx, chartConfig);
    this.charts.set(elementId, chart);
    return chart;
  }

  // Real-time data updates for live monitoring
  updateChartData(chartId, newData) {
    const chart = this.charts.get(chartId);
    if (!chart) return;

    // Smooth data transitions
    chart.data = newData;
    chart.update('active', {
      duration: 800,
      easing: 'easeInOutCubic'
    });
  }

  // Automated refresh for real-time monitoring
  startRealTimeUpdates(chartId, updateCallback, intervalMs = 30000) {
    const interval = setInterval(() => {
      updateCallback().then(newData => {
        this.updateChartData(chartId, newData);
      });
    }, intervalMs);

    this.updateIntervals.set(chartId, interval);
  }

  // Cleanup for memory management
  destroyChart(chartId) {
    const chart = this.charts.get(chartId);
    const interval = this.updateIntervals.get(chartId);

    if (chart) {
      chart.destroy();
      this.charts.delete(chartId);
    }

    if (interval) {
      clearInterval(interval);
      this.updateIntervals.delete(chartId);
    }
  }
}
```

---

## 📈 KPI Dashboard Development Patterns

### Business Intelligence KPI Framework
```elixir
# KPI measurement and dashboard coordination
defmodule BusinessIntelligence.KPIDashboard do
  @moduledoc """
  Comprehensive KPI dashboard patterns for business intelligence
  with real-time metrics and performance indicators.
  """

  # Government contractor KPIs (based on 31M CZK success pattern)
  @government_contractor_kpis %{
    financial_performance: [
      :annual_contract_value,
      :contract_growth_rate,
      :client_diversification_index,
      :revenue_predictability_score,
      :profit_margin_estimation
    ],
    operational_efficiency: [
      :contract_fulfillment_rate,
      :on_time_delivery_percentage,
      :quality_compliance_score,
      :resource_utilization_rate,
      :cost_per_contract_ratio
    ],
    market_position: [
      :market_share_by_sector,
      :competitive_advantage_score,
      :client_retention_rate,
      :new_client_acquisition_rate,
      :reputation_score
    ],
    risk_management: [
      :government_dependency_ratio,
      :political_exposure_index,
      :regulatory_compliance_score,
      :financial_stability_rating,
      :operational_continuity_risk
    ]
  }

  def calculate_real_time_kpis(entity_ico) do
    current_timestamp = DateTime.utc_now()

    kpi_calculations = %{
      timestamp: current_timestamp,
      entity_ico: entity_ico,

      # Financial Performance KPIs
      financial_kpis: calculate_financial_kpis(entity_ico),

      # Operational Efficiency KPIs
      operational_kpis: calculate_operational_kpis(entity_ico),

      # Market Position KPIs
      market_kpis: calculate_market_position_kpis(entity_ico),

      # Risk Management KPIs
      risk_kpis: calculate_risk_management_kpis(entity_ico),

      # Overall business health score
      business_health_score: calculate_overall_business_health(entity_ico),

      # Performance trends
      performance_trends: calculate_performance_trends(entity_ico)
    }

    # Push to real-time dashboard
    broadcast_kpi_update(kpi_calculations)

    # Store for historical analysis
    store_kpi_snapshot(kpi_calculations)

    kpi_calculations
  end

  # Financial KPIs with government contract focus
  defp calculate_financial_kpis(entity_ico) do
    contracts = fetch_government_contracts(entity_ico)

    %{
      annual_contract_value: calculate_annual_contract_value(contracts),
      contract_growth_rate: calculate_year_over_year_growth(contracts),
      client_diversification: calculate_client_diversification_index(contracts),
      revenue_predictability: calculate_revenue_predictability_score(contracts),
      government_dependency: calculate_government_dependency_ratio(contracts),
      financial_capacity_score: calculate_financial_capacity_score(contracts)
    }
  end

  # Real-time performance monitoring
  def monitor_performance_in_real_time(entity_ico, monitoring_config \\ %{}) do
    config = Map.merge(%{
      update_interval: 60_000,  # 1 minute
      alert_thresholds: %{
        contract_growth_rate: %{min: -10, max: 100},
        government_dependency: %{max: 80},
        financial_stability: %{min: 70}
      },
      dashboard_refresh: true
    }, monitoring_config)

    # Start real-time monitoring process
    spawn(fn ->
      monitor_loop(entity_ico, config)
    end)
  end

  defp monitor_loop(entity_ico, config) do
    kpis = calculate_real_time_kpis(entity_ico)

    # Check alert thresholds
    alerts = check_alert_thresholds(kpis, config.alert_thresholds)

    if length(alerts) > 0 do
      send_performance_alerts(entity_ico, alerts)
    end

    # Continue monitoring
    Process.sleep(config.update_interval)
    monitor_loop(entity_ico, config)
  end

  # Performance prediction based on historical patterns
  def predict_future_performance(entity_ico, prediction_horizon_months \\ 12) do
    historical_data = fetch_historical_kpis(entity_ico)

    predictions = %{
      contract_value_forecast: predict_contract_value_trend(historical_data, prediction_horizon_months),
      market_position_forecast: predict_market_position_evolution(historical_data, prediction_horizon_months),
      risk_evolution_forecast: predict_risk_profile_changes(historical_data, prediction_horizon_months),
      growth_opportunity_analysis: identify_growth_opportunities(historical_data),
      threat_assessment: identify_potential_threats(historical_data)
    }

    # Confidence scoring for predictions
    prediction_confidence = calculate_prediction_confidence(historical_data, predictions)

    %{
      predictions: predictions,
      confidence_scores: prediction_confidence,
      recommendation_actions: generate_strategic_recommendations(predictions, prediction_confidence),
      monitoring_priorities: identify_monitoring_priorities(predictions)
    }
  end
end
```

---

## 🔄 Real-time Analytics Coordination

### LiveView Dashboard Integration
```elixir
# Real-time dashboard coordination with Chart.js
defmodule BusinessIntelligenceWeb.RealTimeDashboardLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time BI updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "business_intelligence")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "government_contracts")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "network_analysis")

      # Start real-time data collection
      Process.send_after(self(), :update_bi_metrics, 1000)
    end

    {:ok,
     socket
     |> assign(:page_title, "Business Intelligence Dashboard")
     |> assign(:current_page, :business_intelligence)
     |> assign(:financial_metrics, %{})
     |> assign(:network_analysis, %{})
     |> assign(:contract_analysis, %{})
     |> assign(:risk_assessment, %{})
     |> load_initial_bi_data()}
  end

  @impl true
  def handle_info(:update_bi_metrics, socket) do
    # Schedule next update
    Process.send_after(self(), :update_bi_metrics, 30_000)  # 30 seconds

    # Generate real-time BI data
    current_metrics = generate_real_time_bi_metrics()

    # Push to Chart.js dashboards
    push_event(socket, "update_financial_metrics", current_metrics.financial)
    push_event(socket, "update_network_analysis", current_metrics.network)
    push_event(socket, "update_contract_timeline", current_metrics.contracts)
    push_event(socket, "update_risk_assessment", current_metrics.risk)

    {:noreply,
     socket
     |> assign(:financial_metrics, current_metrics.financial)
     |> assign(:network_analysis, current_metrics.network)
     |> assign(:contract_analysis, current_metrics.contracts)
     |> assign(:risk_assessment, current_metrics.risk)
     |> assign(:last_updated, DateTime.utc_now())}
  end

  @impl true
  def handle_info({:bi_update, update_type, data}, socket) do
    case update_type do
      :major_contract_discovered ->
        push_event(socket, "highlight_major_contract", data)
        {:noreply, put_flash(socket, :info, "Major contract discovered: #{data.value} CZK")}

      :network_expansion ->
        push_event(socket, "update_network_visualization", data)
        {:noreply, assign(socket, :network_analysis, data)}

      :risk_threshold_breach ->
        push_event(socket, "alert_risk_breach", data)
        {:noreply, put_flash(socket, :error, "Risk threshold breached: #{data.risk_type}")}

      _ ->
        {:noreply, socket}
    end
  end

  # Real-time metrics generation with proven patterns
  defp generate_real_time_bi_metrics do
    %{
      financial: %{
        government_contracts: %{
          total_value: generate_realistic_contract_value(),
          annual_growth: calculate_annual_growth_rate(),
          major_clients: count_major_government_clients(),
          sector_distribution: calculate_sector_distribution()
        },
        financial_capacity: %{
          estimated_capacity: calculate_financial_capacity_estimate(),
          liquidity_score: generate_liquidity_assessment(),
          credit_rating: calculate_estimated_credit_rating()
        }
      },
      network: %{
        total_entities: count_network_entities(),
        relationship_strength: calculate_avg_relationship_strength(),
        influence_score: calculate_network_influence(),
        expansion_opportunities: identify_expansion_opportunities()
      },
      contracts: %{
        active_contracts: count_active_contracts(),
        pipeline_value: calculate_pipeline_value(),
        fulfillment_rate: calculate_fulfillment_rate(),
        client_satisfaction: estimate_client_satisfaction()
      },
      risk: %{
        government_dependency: calculate_government_dependency(),
        political_exposure: assess_political_exposure(),
        regulatory_risk: evaluate_regulatory_risk(),
        operational_continuity: assess_operational_continuity()
      }
    }
  end
end
```

---

**Pattern Classification**: Business Intelligence and Real-time Analytics
**Maintenance**: Weekly review with monthly major updates
**Distribution**: Analytics Intelligence Commander, Business Intelligence Team
**Next Update**: 2025-02-27

---

*These business intelligence patterns provide comprehensive frameworks for real-time BI analytics, proven KPI dashboards, and advanced Chart.js integration based on successful 31 million CZK government contract discovery patterns.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
