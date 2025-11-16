defmodule PrismaticWeb.EnterpriseMarketLive do
  @moduledoc """
  Enterprise Market Intelligence Dashboard

  Advanced market analysis, competitive intelligence, and positioning
  for strategic business decision making.
  """
  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Enterprise

  alias PrismaticWeb.Contexts.EnterpriseAgents

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(params, _session, socket) do
    # Load real agent market intelligence data
    market_intelligence = EnterpriseAgents.get_market_intelligence()

    socket =
      socket
      |> assign(:page_title, "Enterprise Market Intelligence")
      |> assign(:active_tab, "overview")
      |> assign(:market_data, extract_market_data(market_intelligence))
      |> assign(:competitive_analysis, extract_competitive_analysis(market_intelligence))
      |> assign(:market_trends, extract_market_trends(market_intelligence))
      |> assign(:analysis_running, false)
      |> assign(:current_params, params)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, uri, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params, uri)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_market_data", _params, socket) do
    # Reload real agent market intelligence data
    market_intelligence = EnterpriseAgents.get_market_intelligence()

    socket =
      socket
      |> assign(:market_data, extract_market_data(market_intelligence))
      |> assign(:competitive_analysis, extract_competitive_analysis(market_intelligence))
      |> assign(:market_trends, extract_market_trends(market_intelligence))

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_market_report", _params, socket) do
    # Implement export functionality
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_market_analysis", %{"type" => analysis_type}, socket) do
    socket = assign(socket, :analysis_running, true)

    # Simulate analysis execution
    Process.send_after(self(), {:analysis_complete, analysis_type}, 5000)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("navigate_to_segment", %{"segment" => segment}, socket) do
    segment_slug = segment |> String.downcase() |> String.replace(" ", "-")
    {:noreply, push_navigate(socket, to: ~p"/enterprise/market/segments/#{segment_slug}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("navigate_to_competitor", %{"competitor" => competitor}, socket) do
    competitor_slug =
      competitor |> String.downcase() |> String.replace(" ", "-") |> String.replace(".", "")

    {:noreply, push_navigate(socket, to: ~p"/enterprise/market/competitors/#{competitor_slug}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("navigate_to_trend", %{"trend" => trend}, socket) do
    trend_slug = trend |> String.downcase() |> String.replace(" ", "-")
    {:noreply, push_navigate(socket, to: ~p"/enterprise/market/trends/#{trend_slug}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("navigate_to_region", %{"region" => region}, socket) do
    region_slug = region |> String.downcase() |> String.replace(" ", "-")
    {:noreply, push_navigate(socket, to: ~p"/enterprise/market/regions/#{region_slug}")}
  end

  @impl true
  def handle_info({:analysis_complete, _analysis_type}, socket) do
    # Reload analysis with fresh agent data
    market_intelligence = EnterpriseAgents.get_market_intelligence()

    socket =
      socket
      |> assign(:analysis_running, false)
      |> assign(:competitive_analysis, extract_competitive_analysis(market_intelligence))

    {:noreply, socket}
  end

  # Live action handlers
  defp apply_action(socket, :index, _params, _uri) do
    socket
    |> assign(:page_title, "Enterprise Market Intelligence")
    |> assign(:active_tab, "overview")
    |> assign(:detail_view, nil)
  end

  defp apply_action(socket, :segment_detail, %{"segment" => segment_slug}, _uri) do
    segment_data = get_segment_detail(segment_slug)

    socket
    |> assign(:page_title, "Market Segment: #{segment_data.name}")
    |> assign(:detail_view, :segment)
    |> assign(:current_detail, segment_data)
    |> assign(:active_tab, "segments")
  end

  defp apply_action(socket, :competitor_detail, %{"competitor" => competitor_slug}, _uri) do
    competitor_data = get_competitor_detail(competitor_slug)

    socket
    |> assign(:page_title, "Competitor Analysis: #{competitor_data.name}")
    |> assign(:detail_view, :competitor)
    |> assign(:current_detail, competitor_data)
    |> assign(:active_tab, "competitive")
  end

  defp apply_action(socket, :trend_detail, %{"trend" => trend_slug}, _uri) do
    trend_data = get_trend_detail(trend_slug)

    socket
    |> assign(:page_title, "Market Trend: #{trend_data.trend}")
    |> assign(:detail_view, :trend)
    |> assign(:current_detail, trend_data)
    |> assign(:active_tab, "trends")
  end

  defp apply_action(socket, :region_detail, %{"region" => region_slug}, _uri) do
    region_data = get_region_detail(region_slug)

    socket
    |> assign(:page_title, "Regional Analysis: #{region_data.region}")
    |> assign(:detail_view, :region)
    |> assign(:current_detail, region_data)
    |> assign(:active_tab, "overview")
  end

  defp apply_action(socket, :analysis_detail, %{"type" => analysis_type}, _uri) do
    analysis_data = get_analysis_detail(analysis_type)

    socket
    |> assign(:page_title, "Analysis: #{analysis_data.title}")
    |> assign(:detail_view, :analysis)
    |> assign(:current_detail, analysis_data)
    |> assign(:active_tab, determine_tab_for_analysis(analysis_type))
  end

  # Data Extraction Functions (from real agent market intelligence)

  defp extract_market_data(market_intelligence) do
    %{
      market_size: Map.get(market_intelligence, :total_market_size, 0),
      growth_rate: Map.get(market_intelligence, :growth_rate, 0.0),
      market_share: Map.get(market_intelligence, :our_market_share, 0.0),
      addressable_market: Map.get(market_intelligence, :addressable_market, 0),
      segments: extract_market_segments(market_intelligence),
      regional_data: extract_regional_data(market_intelligence)
    }
  end

  defp extract_market_segments(market_intelligence) do
    market_intelligence
    |> Map.get(:market_segments, [])
    |> Enum.map(fn segment ->
      %{
        name: Map.get(segment, :name, "Unknown"),
        size: Map.get(segment, :size, 0),
        growth: Map.get(segment, :growth_rate, 0.0),
        share: Map.get(segment, :share_percentage, 0)
      }
    end)
  end

  defp extract_regional_data(market_intelligence) do
    market_intelligence
    |> Map.get(:regional_breakdown, [])
    |> Enum.map(fn region ->
      %{
        region: Map.get(region, :region_name, "Unknown"),
        size: Map.get(region, :market_size, 0),
        growth: Map.get(region, :growth_rate, 0.0),
        share: Map.get(region, :share_percentage, 0)
      }
    end)
  end

  defp extract_competitive_analysis(market_intelligence) do
    market_intelligence
    |> Map.get(:competitor_analysis, [])
    |> Enum.map(fn competitor ->
      %{
        name: Map.get(competitor, :name, "Unknown Competitor"),
        market_share: Map.get(competitor, :market_share, 0.0),
        revenue: Map.get(competitor, :estimated_revenue, 0),
        growth_rate: Map.get(competitor, :growth_rate, 0.0),
        strengths: Map.get(competitor, :strengths, []),
        weaknesses: Map.get(competitor, :weaknesses, []),
        threat_level: Map.get(competitor, :threat_level, "medium")
      }
    end)
  end

  defp extract_market_trends(market_intelligence) do
    market_intelligence
    |> Map.get(:market_trends, [])
    |> Enum.map(fn trend ->
      %{
        trend: Map.get(trend, :name, "Unknown Trend"),
        impact: Map.get(trend, :impact_level, "medium"),
        timeline: Map.get(trend, :expected_timeline, "12-18 months"),
        adoption_rate: trunc(Map.get(trend, :adoption_rate, 0.0) * 100),
        description: Map.get(trend, :description, "")
      }
    end)
  end

  # Private helper functions for detail views

  # Detail data functions for clickable navigation
  defp get_segment_detail(segment_slug) do
    market_intelligence = EnterpriseAgents.get_market_intelligence()
    market_data = extract_market_data(market_intelligence)
    segments = market_data.segments

    segment_name =
      segment_slug
      |> String.replace("-", " ")
      |> String.split()
      |> Enum.map_join(" ", &String.capitalize/1)

    segment =
      Enum.find(segments, &(&1.name == segment_name)) ||
        %{name: segment_name, size: 0, growth: 0, share: 0}

    Map.merge(segment, %{
      slug: segment_slug,
      description: get_segment_description(segment_name),
      key_players: get_segment_key_players(segment_name),
      opportunities: get_segment_opportunities(segment_name),
      challenges: get_segment_challenges(segment_name),
      forecast: get_segment_forecast(segment_name)
    })
  end

  defp get_competitor_detail(competitor_slug) do
    market_intelligence = EnterpriseAgents.get_market_intelligence()
    competitors = extract_competitive_analysis(market_intelligence)

    competitor_name =
      competitor_slug
      |> String.replace("-", " ")
      |> String.split()
      |> Enum.map_join(" ", &String.capitalize/1)
      |> String.replace("A", "A")
      |> String.replace("B", "B")
      |> String.replace("C", "C")

    competitor =
      Enum.find(competitors, fn c ->
        String.downcase(c.name) == String.downcase(competitor_name) or
          String.contains?(String.downcase(c.name), String.downcase(competitor_name))
      end) ||
        %{
          name: competitor_name,
          market_share: 0,
          revenue: 0,
          growth_rate: 0,
          strengths: [],
          weaknesses: [],
          threat_level: "low"
        }

    Map.merge(competitor, %{
      slug: competitor_slug,
      detailed_analysis: get_competitor_detailed_analysis(competitor.name),
      financial_metrics: get_competitor_financial_metrics(competitor.name),
      market_position: get_competitor_market_position(competitor.name),
      strategic_moves: get_competitor_strategic_moves(competitor.name)
    })
  end

  defp get_trend_detail(trend_slug) do
    market_intelligence = EnterpriseAgents.get_market_intelligence()
    trends = extract_market_trends(market_intelligence)

    trend_name =
      trend_slug
      |> String.replace("-", " ")
      |> String.split()
      |> Enum.map_join(" ", &String.capitalize/1)

    trend =
      Enum.find(trends, &(&1.trend == trend_name)) ||
        %{
          trend: trend_name,
          impact: "medium",
          timeline: "12-18 months",
          adoption_rate: 50,
          description: ""
        }

    Map.merge(trend, %{
      slug: trend_slug,
      detailed_description: get_trend_detailed_description(trend_name),
      market_drivers: get_trend_market_drivers(trend_name),
      implementation_strategies: get_trend_implementation_strategies(trend_name),
      risk_factors: get_trend_risk_factors(trend_name),
      investment_requirements: get_trend_investment_requirements(trend_name)
    })
  end

  defp get_region_detail(region_slug) do
    market_intelligence = EnterpriseAgents.get_market_intelligence()
    market_data = extract_market_data(market_intelligence)
    regions = market_data.regional_data

    region_name =
      region_slug
      |> String.replace("-", " ")
      |> String.split()
      |> Enum.map_join(" ", &String.capitalize/1)

    region =
      Enum.find(regions, &(&1.region == region_name)) ||
        %{region: region_name, size: 0, growth: 0, share: 0}

    Map.merge(region, %{
      slug: region_slug,
      economic_indicators: get_region_economic_indicators(region_name),
      regulatory_environment: get_region_regulatory_environment(region_name),
      competitive_landscape: get_region_competitive_landscape(region_name),
      market_dynamics: get_region_market_dynamics(region_name),
      investment_climate: get_region_investment_climate(region_name)
    })
  end

  defp get_analysis_detail(analysis_type) do
    %{
      type: analysis_type,
      title: format_analysis_title(analysis_type),
      description: get_analysis_description(analysis_type),
      methodology: get_analysis_methodology(analysis_type),
      key_findings: get_analysis_key_findings(analysis_type),
      recommendations: get_analysis_recommendations(analysis_type),
      data_sources: get_analysis_data_sources(analysis_type)
    }
  end

  # Helper functions for detail content
  defp get_segment_description("Enterprise"),
    do:
      "Large organizations with 1000+ employees requiring scalable, enterprise-grade solutions with advanced security and compliance features."

  defp get_segment_description("Mid-Market"),
    do:
      "Medium-sized organizations with 100-999 employees seeking professional solutions that balance functionality with cost-effectiveness."

  defp get_segment_description("SMB"),
    do:
      "Small and medium businesses with <100 employees looking for affordable, easy-to-use solutions with quick deployment."

  defp get_segment_description("Emerging"),
    do:
      "Fast-growing startups and digital-native companies requiring flexible, innovative solutions with rapid scalability."

  defp get_segment_description(_), do: "Specialized market segment with unique requirements and growth characteristics."

  defp get_segment_key_players("Enterprise"), do: ["Salesforce", "Microsoft", "Oracle", "SAP", "IBM"]

  defp get_segment_key_players("Mid-Market"), do: ["HubSpot", "Zoho", "Pipedrive", "Freshworks", "Monday.com"]

  defp get_segment_key_players("SMB"), do: ["QuickBooks", "Xero", "Square", "Shopify", "Mailchimp"]

  defp get_segment_key_players("Emerging"), do: ["Notion", "Airtable", "Figma", "Linear", "Vercel"]

  defp get_segment_key_players(_), do: ["Various specialized vendors"]

  defp get_segment_opportunities("Enterprise"),
    do: ["Digital transformation", "Cloud migration", "AI integration", "Security modernization"]

  defp get_segment_opportunities("Mid-Market"),
    do: ["Process automation", "Data analytics", "Customer experience", "Operational efficiency"]

  defp get_segment_opportunities("SMB"),
    do: ["Digital adoption", "E-commerce expansion", "Remote work tools", "Financial management"]

  defp get_segment_opportunities("Emerging"),
    do: ["Rapid scaling", "International expansion", "Technology innovation", "Market disruption"]

  defp get_segment_opportunities(_), do: ["Market expansion", "Technology adoption", "Operational optimization"]

  defp get_segment_challenges("Enterprise"),
    do: ["Legacy system integration", "Regulatory compliance", "Change management", "Budget constraints"]

  defp get_segment_challenges("Mid-Market"),
    do: ["Resource limitations", "Technology complexity", "Vendor management", "Skills gap"]

  defp get_segment_challenges("SMB"),
    do: ["Limited budget", "Technical expertise", "Time constraints", "Solution complexity"]

  defp get_segment_challenges("Emerging"),
    do: ["Rapid growth management", "Technology debt", "Resource allocation", "Market competition"]

  defp get_segment_challenges(_), do: ["Market uncertainty", "Technology adoption", "Resource constraints"]

  defp get_segment_forecast("Enterprise"),
    do: %{
      growth_rate: 12.5,
      market_size_2025: 22_680_000_000,
      key_trends: ["AI adoption", "Cloud-first"],
      investment_level: "High"
    }

  defp get_segment_forecast("Mid-Market"),
    do: %{
      growth_rate: 8.3,
      market_size_2025: 16_834_000_000,
      key_trends: ["Automation", "Analytics"],
      investment_level: "Medium"
    }

  defp get_segment_forecast("SMB"),
    do: %{
      growth_rate: 6.1,
      market_size_2025: 10_872_000_000,
      key_trends: ["Mobile-first", "SaaS"],
      investment_level: "Low"
    }

  defp get_segment_forecast("Emerging"),
    do: %{
      growth_rate: 15.2,
      market_size_2025: 6_312_000_000,
      key_trends: ["Innovation", "Disruption"],
      investment_level: "Very High"
    }

  defp get_segment_forecast(_),
    do: %{
      growth_rate: 8.0,
      market_size_2025: 5_000_000_000,
      key_trends: ["Growth", "Adoption"],
      investment_level: "Medium"
    }

  defp get_competitor_detailed_analysis(name) do
    %{
      business_model: "B2B SaaS with enterprise focus",
      target_customers: "Large enterprises and mid-market organizations",
      pricing_strategy: "Tiered subscription model with enterprise discounts",
      distribution_channels: ["Direct sales", "Partner network", "Online platform"],
      competitive_advantages: get_competitor_advantages(name),
      recent_developments: get_competitor_developments(name)
    }
  end

  defp get_competitor_advantages("Market Leader A"),
    do: ["Market dominance", "Extensive ecosystem", "Strong financials", "Global presence"]

  defp get_competitor_advantages("Competitor B"),
    do: ["Innovation speed", "Customer satisfaction", "Pricing flexibility", "Modern architecture"]

  defp get_competitor_advantages("Emerging Player C"),
    do: ["Technology leadership", "Agile development", "Customer focus", "Market disruption"]

  defp get_competitor_advantages(_), do: ["Market position", "Product quality", "Customer base", "Technology stack"]

  defp get_competitor_developments("Market Leader A"),
    do: [
      "Major acquisition announced",
      "New AI features launched",
      "Partnership expansion",
      "Cloud migration accelerated"
    ]

  defp get_competitor_developments("Competitor B"),
    do: [
      "Funding round completed",
      "Product line expansion",
      "International markets entered",
      "Technology upgrade deployed"
    ]

  defp get_competitor_developments("Emerging Player C"),
    do: ["IPO preparation", "Strategic hiring", "Technology patents filed", "Market share gains"]

  defp get_competitor_developments(_),
    do: ["Product updates", "Market expansion", "Strategic initiatives", "Technology investments"]

  defp get_competitor_financial_metrics(name) do
    case name do
      "Market Leader A" ->
        %{
          revenue_growth: 6.8,
          profit_margin: 23.5,
          rd_spending: 15.2,
          cash_reserves: 12_400_000_000
        }

      "Competitor B" ->
        %{
          revenue_growth: 12.4,
          profit_margin: 18.7,
          rd_spending: 22.1,
          cash_reserves: 3_200_000_000
        }

      "Emerging Player C" ->
        %{revenue_growth: 24.1, profit_margin: 8.3, rd_spending: 35.6, cash_reserves: 850_000_000}

      _ ->
        %{
          revenue_growth: 10.0,
          profit_margin: 15.0,
          rd_spending: 20.0,
          cash_reserves: 1_000_000_000
        }
    end
  end

  defp get_competitor_market_position(name) do
    %{
      market_leadership: determine_market_leadership(name),
      brand_strength: determine_brand_strength(name),
      customer_loyalty: determine_customer_loyalty(name),
      innovation_index: determine_innovation_index(name)
    }
  end

  defp determine_market_leadership("Market Leader A"), do: "Dominant"
  defp determine_market_leadership("Competitor B"), do: "Strong"
  defp determine_market_leadership("Emerging Player C"), do: "Growing"
  defp determine_market_leadership(_), do: "Moderate"

  defp determine_brand_strength("Market Leader A"), do: "Very High"
  defp determine_brand_strength("Competitor B"), do: "High"
  defp determine_brand_strength("Emerging Player C"), do: "Medium"
  defp determine_brand_strength(_), do: "Medium"

  defp determine_customer_loyalty("Market Leader A"), do: "High"
  defp determine_customer_loyalty("Competitor B"), do: "Very High"
  defp determine_customer_loyalty("Emerging Player C"), do: "Medium"
  defp determine_customer_loyalty(_), do: "Medium"

  defp determine_innovation_index("Market Leader A"), do: "Medium"
  defp determine_innovation_index("Competitor B"), do: "High"
  defp determine_innovation_index("Emerging Player C"), do: "Very High"
  defp determine_innovation_index(_), do: "Medium"

  defp get_competitor_strategic_moves(name) do
    case name do
      "Market Leader A" ->
        ["Acquisition strategy", "Cloud transformation", "AI integration", "Market consolidation"]

      "Competitor B" ->
        [
          "Product innovation",
          "Market expansion",
          "Partnership development",
          "Customer experience"
        ]

      "Emerging Player C" ->
        ["Rapid scaling", "Technology leadership", "Market disruption", "Talent acquisition"]

      _ ->
        ["Market growth", "Product development", "Customer acquisition", "Technology advancement"]
    end
  end

  defp get_trend_detailed_description("AI Integration"),
    do:
      "Artificial Intelligence and Machine Learning technologies are becoming integral to business operations, driving automation, insights, and competitive advantage across all industry sectors."

  defp get_trend_detailed_description("Cloud Migration"),
    do:
      "Organizations are accelerating their transition to cloud-based infrastructure and services, driven by scalability, cost optimization, and digital transformation initiatives."

  defp get_trend_detailed_description("Sustainability Focus"),
    do:
      "Environmental consciousness and sustainable business practices are increasingly influencing purchasing decisions and corporate strategies across all market segments."

  defp get_trend_detailed_description("Remote Work Solutions"),
    do:
      "The shift to hybrid and remote work models continues to drive demand for collaboration tools, productivity platforms, and distributed workforce management solutions."

  defp get_trend_detailed_description(_),
    do: "Emerging trend with significant potential impact on market dynamics and business operations."

  defp get_trend_market_drivers("AI Integration"),
    do: ["Data availability", "Computing power", "Competitive pressure", "Efficiency demands"]

  defp get_trend_market_drivers("Cloud Migration"),
    do: ["Cost reduction", "Scalability needs", "Security improvements", "Innovation acceleration"]

  defp get_trend_market_drivers("Sustainability Focus"),
    do: ["Regulatory requirements", "Consumer demand", "Cost savings", "Brand differentiation"]

  defp get_trend_market_drivers("Remote Work Solutions"),
    do: ["Workforce flexibility", "Productivity tools", "Cost optimization", "Global talent access"]

  defp get_trend_market_drivers(_),
    do: ["Market demand", "Technology advancement", "Competitive pressure", "Regulatory changes"]

  defp get_trend_implementation_strategies("AI Integration"),
    do: ["Pilot programs", "Data preparation", "Skills development", "Technology partnerships"]

  defp get_trend_implementation_strategies("Cloud Migration"),
    do: ["Assessment phase", "Migration planning", "Security framework", "Training programs"]

  defp get_trend_implementation_strategies("Sustainability Focus"),
    do: ["Impact measurement", "Green initiatives", "Supply chain optimization", "Reporting systems"]

  defp get_trend_implementation_strategies("Remote Work Solutions"),
    do: ["Tool evaluation", "Policy development", "Infrastructure upgrade", "Culture adaptation"]

  defp get_trend_implementation_strategies(_),
    do: ["Planning phase", "Implementation roadmap", "Change management", "Performance monitoring"]

  defp get_trend_risk_factors("AI Integration"),
    do: ["Data privacy concerns", "Implementation complexity", "Skills shortage", "Ethical considerations"]

  defp get_trend_risk_factors("Cloud Migration"),
    do: ["Security vulnerabilities", "Vendor lock-in", "Compliance challenges", "Performance issues"]

  defp get_trend_risk_factors("Sustainability Focus"),
    do: ["Implementation costs", "Measurement complexity", "Greenwashing risks", "Supply chain challenges"]

  defp get_trend_risk_factors("Remote Work Solutions"),
    do: ["Security risks", "Communication barriers", "Culture challenges", "Technology reliability"]

  defp get_trend_risk_factors(_),
    do: ["Implementation risks", "Market uncertainty", "Technology challenges", "Cost overruns"]

  defp get_trend_investment_requirements("AI Integration"),
    do: %{initial: 2_500_000, ongoing: 800_000, roi_timeline: "18-24 months", priority: "High"}

  defp get_trend_investment_requirements("Cloud Migration"),
    do: %{initial: 1_800_000, ongoing: 600_000, roi_timeline: "12-18 months", priority: "High"}

  defp get_trend_investment_requirements("Sustainability Focus"),
    do: %{initial: 1_200_000, ongoing: 400_000, roi_timeline: "24-36 months", priority: "Medium"}

  defp get_trend_investment_requirements("Remote Work Solutions"),
    do: %{initial: 800_000, ongoing: 300_000, roi_timeline: "6-12 months", priority: "High"}

  defp get_trend_investment_requirements(_),
    do: %{initial: 1_000_000, ongoing: 500_000, roi_timeline: "12-24 months", priority: "Medium"}

  defp get_region_economic_indicators("North America"),
    do: %{gdp_growth: 2.8, inflation: 3.2, unemployment: 3.7, consumer_confidence: 78.5}

  defp get_region_economic_indicators("Europe"),
    do: %{gdp_growth: 1.9, inflation: 2.8, unemployment: 6.2, consumer_confidence: 72.3}

  defp get_region_economic_indicators("Asia Pacific"),
    do: %{gdp_growth: 4.6, inflation: 2.1, unemployment: 4.1, consumer_confidence: 82.7}

  defp get_region_economic_indicators("Other"),
    do: %{gdp_growth: 3.2, inflation: 4.5, unemployment: 7.8, consumer_confidence: 65.4}

  defp get_region_economic_indicators(_),
    do: %{gdp_growth: 3.0, inflation: 3.0, unemployment: 5.0, consumer_confidence: 70.0}

  defp get_region_regulatory_environment("North America"),
    do: ["GDPR compliance", "SOX requirements", "CCPA regulations", "Sector-specific rules"]

  defp get_region_regulatory_environment("Europe"),
    do: ["GDPR enforcement", "Digital Services Act", "AI regulations", "Data localization"]

  defp get_region_regulatory_environment("Asia Pacific"),
    do: ["Data sovereignty", "Cybersecurity laws", "Financial regulations", "Trade policies"]

  defp get_region_regulatory_environment("Other"),
    do: ["Emerging regulations", "Trade agreements", "Data protection", "Industry standards"]

  defp get_region_regulatory_environment(_),
    do: ["Standard regulations", "Compliance requirements", "Industry guidelines", "Legal framework"]

  defp get_region_competitive_landscape("North America"),
    do: %{intensity: "Very High", key_players: 156, market_concentration: "Moderate", entry_barriers: "High"}

  defp get_region_competitive_landscape("Europe"),
    do: %{intensity: "High", key_players: 123, market_concentration: "Fragmented", entry_barriers: "Medium"}

  defp get_region_competitive_landscape("Asia Pacific"),
    do: %{intensity: "High", key_players: 89, market_concentration: "Emerging", entry_barriers: "Medium"}

  defp get_region_competitive_landscape("Other"),
    do: %{intensity: "Medium", key_players: 45, market_concentration: "Concentrated", entry_barriers: "Low"}

  defp get_region_competitive_landscape(_),
    do: %{intensity: "Medium", key_players: 75, market_concentration: "Moderate", entry_barriers: "Medium"}

  defp get_region_market_dynamics("North America"),
    do: ["Mature market", "Innovation focus", "High competition", "Premium pricing"]

  defp get_region_market_dynamics("Europe"),
    do: ["Regulatory compliance", "Sustainability focus", "Market consolidation", "Technology adoption"]

  defp get_region_market_dynamics("Asia Pacific"),
    do: ["Rapid growth", "Digital transformation", "Mobile-first", "Cost sensitivity"]

  defp get_region_market_dynamics("Other"),
    do: ["Emerging opportunities", "Infrastructure development", "Local adaptation", "Price competition"]

  defp get_region_market_dynamics(_),
    do: ["Market evolution", "Technology adoption", "Competitive dynamics", "Customer demands"]

  defp get_region_investment_climate("North America"),
    do: %{attractiveness: "Very High", risk_level: "Low", capital_availability: "High", regulatory_stability: "High"}

  defp get_region_investment_climate("Europe"),
    do: %{attractiveness: "High", risk_level: "Low", capital_availability: "Medium", regulatory_stability: "Medium"}

  defp get_region_investment_climate("Asia Pacific"),
    do: %{attractiveness: "High", risk_level: "Medium", capital_availability: "High", regulatory_stability: "Medium"}

  defp get_region_investment_climate("Other"),
    do: %{attractiveness: "Medium", risk_level: "High", capital_availability: "Low", regulatory_stability: "Low"}

  defp get_region_investment_climate(_),
    do: %{
      attractiveness: "Medium",
      risk_level: "Medium",
      capital_availability: "Medium",
      regulatory_stability: "Medium"
    }

  defp format_analysis_title(analysis_type) do
    analysis_type
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
    |> String.replace("Segment ", "Segment Analysis: ")
    |> String.replace("Competitor ", "Competitor Analysis: ")
  end

  defp get_analysis_description(analysis_type) do
    cond do
      String.contains?(analysis_type, "segment_") ->
        "Comprehensive analysis of market segment performance, opportunities, and strategic recommendations."

      String.contains?(analysis_type, "competitor_") ->
        "Detailed competitive analysis including financial metrics, market position, and strategic initiatives."

      true ->
        "In-depth market analysis providing insights and strategic recommendations for business decision making."
    end
  end

  defp get_analysis_methodology(_analysis_type) do
    [
      "Primary research",
      "Secondary data analysis",
      "Expert interviews",
      "Market surveys",
      "Competitive intelligence",
      "Financial analysis"
    ]
  end

  # Template rendering for detail views
  defp render_detail_view(%{detail_view: :segment, current_detail: segment} = assigns) do
    assigns = assign(assigns, :segment, segment)

    ~H"""
    <div class="space-y-8">
      <div class="flex items-center justify-between">
        <div>
          <.link
            navigate={~p"/enterprise/market"}
            class="inline-flex items-center text-sm font-medium text-indigo-600 hover:text-indigo-500 mb-2"
          >
            ← Back to Market Overview
          </.link>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">{@segment.name} Segment</h1>
          <p class="mt-2 text-lg text-gray-600 dark:text-gray-400">{@segment.description}</p>
        </div>
      </div>

      <.enterprise_grid cols="4">
        <.enterprise_card title="Market Size" icon="currency-dollar">
          <:metric
            value={"$#{Float.round(@segment.size / 1_000_000_000, 1)}B"}
            label="Total Market"
            trend="up"
            change={"+#{@segment.growth}%"}
          />
        </.enterprise_card>

        <.enterprise_card title="Growth Rate" icon="arrow-trending-up">
          <:metric
            value={"#{@segment.growth}%"}
            label="Annual Growth"
            trend="up"
          />
        </.enterprise_card>

        <.enterprise_card title="Market Share" icon="chart-pie">
          <:metric
            value={"#{@segment.share}%"}
            label="Current Share"
            trend="up"
          />
        </.enterprise_card>

        <.enterprise_card title="Investment Level" icon="banknotes">
          <:metric
            value={@segment.forecast.investment_level}
            label="Priority"
            trend="up"
          />
        </.enterprise_card>
      </.enterprise_grid>

      <.enterprise_grid cols="2">
        <.enterprise_card title="Key Players" subtitle="Market leaders in this segment">
          <div class="space-y-3">
            <%= for player <- @segment.key_players do %>
              <div class="flex items-center p-3 bg-gray-50 dark:bg-gray-800 rounded-lg">
                <div class="flex-shrink-0 w-8 h-8 bg-indigo-100 dark:bg-indigo-900 rounded-full flex items-center justify-center">
                  <span class="text-sm font-medium text-indigo-600 dark:text-indigo-400">
                    {String.first(player)}
                  </span>
                </div>
                <span class="ml-3 text-sm font-medium text-gray-900 dark:text-white">{player}</span>
              </div>
            <% end %>
          </div>
        </.enterprise_card>

        <.enterprise_card title="Growth Opportunities" subtitle="Key areas for expansion">
          <div class="space-y-3">
            <%= for opportunity <- @segment.opportunities do %>
              <div class="flex items-center">
                <svg class="w-5 h-5 text-green-500 mr-3" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                    clip-rule="evenodd"
                  />
                </svg>
                <span class="text-sm text-gray-700 dark:text-gray-300">{opportunity}</span>
              </div>
            <% end %>
          </div>
        </.enterprise_card>
      </.enterprise_grid>
    </div>
    """
  end

  defp render_detail_view(_assigns), do: nil

  defp get_analysis_key_findings(analysis_type) do
    cond do
      String.contains?(analysis_type, "segment_enterprise") ->
        [
          "Strong growth potential",
          "High profitability",
          "Technology adoption acceleration",
          "Competitive landscape intensifying"
        ]

      String.contains?(analysis_type, "segment_mid_market") ->
        [
          "Balanced growth opportunity",
          "Price sensitivity increasing",
          "Digital transformation driving demand",
          "Solution complexity challenges"
        ]

      String.contains?(analysis_type, "segment_smb") ->
        [
          "Cost-conscious buyers",
          "Simple solution preferences",
          "Rapid decision making",
          "High volume potential"
        ]

      String.contains?(analysis_type, "segment_emerging") ->
        [
          "Disruptive technologies",
          "Agile requirements",
          "Rapid scaling needs",
          "Innovation premium acceptance"
        ]

      String.contains?(analysis_type, "competitor_") ->
        [
          "Market position analysis",
          "Competitive advantages identified",
          "Vulnerability assessment",
          "Strategic move evaluation"
        ]

      true ->
        [
          "Market dynamics analysis",
          "Growth opportunities identified",
          "Risk factors assessed",
          "Strategic recommendations developed"
        ]
    end
  end

  defp get_analysis_recommendations(analysis_type) do
    cond do
      String.contains?(analysis_type, "segment_") ->
        [
          "Focus investment in high-growth areas",
          "Develop segment-specific solutions",
          "Strengthen competitive positioning",
          "Optimize pricing strategy"
        ]

      String.contains?(analysis_type, "competitor_") ->
        [
          "Monitor competitive moves",
          "Leverage identified weaknesses",
          "Strengthen competitive advantages",
          "Develop counter-strategies"
        ]

      true ->
        [
          "Implement strategic initiatives",
          "Monitor market developments",
          "Optimize resource allocation",
          "Enhance competitive position"
        ]
    end
  end

  defp get_analysis_data_sources(_analysis_type) do
    [
      "Industry reports",
      "Financial filings",
      "Market surveys",
      "Expert interviews",
      "Company websites",
      "Trade publications",
      "Government data",
      "Third-party research"
    ]
  end

  defp determine_tab_for_analysis(analysis_type) do
    cond do
      String.contains?(analysis_type, "segment_") -> "segments"
      String.contains?(analysis_type, "competitor_") -> "competitive"
      String.contains?(analysis_type, "trend_") -> "trends"
      String.contains?(analysis_type, "positioning") -> "positioning"
      true -> "overview"
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:enterprise_market}
          current_path="/enterprise/market"
          page_title="Enterprise Market Intelligence"
        /> --%>
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="Enterprise Market Intelligence"
          subtitle="Advanced market analysis, competitive intelligence, and positioning"
        />
      </div>
      
    <!-- 3. MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <%= if @detail_view do %>
          {render_detail_view(assigns)}
        <% else %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
            <p class="text-gray-600 dark:text-gray-400">
              Market intelligence dashboard - Full implementation pending
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end
