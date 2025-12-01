defmodule PrismaticWeb.DarkWebIntelligenceLive do
  @moduledoc """
  Enterprise Dark Web Intelligence Dashboard

  Advanced threat intelligence and dark web monitoring platform featuring:
  - Real-time threat monitoring and alerting
  - Dark web marketplace intelligence and tracking
  - Threat actor profiling and behavioral analysis  
  - Credential leak detection and impact assessment
  - Forum monitoring and intelligence gathering
  - Advanced threat analytics and reporting
  - Multi-source data correlation and analysis
  - Automated threat hunting and investigation workflows

  Optimized LiveView implementation with Chart.js integration for professional
  threat intelligence reporting and cybersecurity analytics.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PageHeader

  require Logger

  # 15 seconds for threat data updates
  @update_interval 15_000
  # 3 seconds for real-time threat charts
  @chart_update_interval 3_000
  @threat_severity_levels [:critical, :high, :medium, :low, :informational]

  # Valid sub-routes for safe atom conversion
  @valid_sub_routes ~w(monitoring threats marketplace credentials forums reports)a

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(params, _session, socket) do
    # Extract sub-route from params
    sub_route = params["sub_route"] || "monitoring"
    entity_id = params["entity_id"] || "demo"

    socket =
      socket
      |> assign(:page_title, "Dark Web Intelligence Hub")
      |> assign(:current_page, :osint)
      |> assign(:sub_route, sub_route)
      |> assign(:entity_id, entity_id)
      |> assign(:entity_name, get_entity_name(entity_id))
      |> assign(:loading, true)
      |> assign(:active_tab, safe_sub_route(sub_route))

    socket =
      if connected?(socket) do
        # Subscribe to dark web intelligence updates
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "darkweb_threats")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "threat_intelligence")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "credential_leaks")

        # Schedule periodic updates for threat data
        :timer.send_interval(@update_interval, self(), :update_threat_data)
        # Schedule frequent chart updates for real-time threat visualization
        :timer.send_interval(@chart_update_interval, self(), :update_threat_charts)

        Logger.info("Dark Web Intelligence LiveView connected")

        # Load all data when connected
        socket
        |> assign_threat_overview()
        |> assign_monitoring_data()
        |> assign_marketplace_intelligence()
        |> assign_threat_actors()
        |> assign_credential_leaks()
        |> assign_forum_intelligence()
        |> assign_threat_analytics()
        |> assign_chart_data()
        |> assign(:loading, false)
      else
        # For disconnected mount, just assign minimal data to prevent KeyError
        socket
        |> assign(:threat_overview, %{})
        |> assign(:monitoring_data, %{})
        |> assign(:marketplace_intelligence, %{})
        |> assign(:threat_actors, %{})
        |> assign(:credential_leaks, %{})
        |> assign(:forum_intelligence, %{})
        |> assign(:threat_analytics, %{})
        |> assign(:chart_data, %{})
      end

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    sub_route = params["sub_route"] || "monitoring"
    entity_id = params["entity_id"] || socket.assigns.entity_id

    socket =
      socket
      |> assign(:sub_route, sub_route)
      |> assign(:entity_id, entity_id)
      |> assign(:active_tab, safe_sub_route(sub_route))
      |> update_data_for_route(sub_route)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_threat_data, socket) do
    entity_id = socket.assigns.entity_id

    socket =
      socket
      |> update_threat_metrics(entity_id)
      |> update_monitoring_data(entity_id)
      |> update_marketplace_data(entity_id)

    {:noreply, socket}
  end

  def handle_info(:update_threat_charts, socket) do
    entity_id = socket.assigns.entity_id

    socket =
      socket
      |> update_chart_data(entity_id)
      |> push_chart_updates()

    {:noreply, socket}
  end

  def handle_info({:threat_update, data}, socket) do
    {:noreply, assign(socket, :threat_metrics, data)}
  end

  def handle_info({:credential_leak_detected, leak_data}, socket) do
    socket =
      socket
      |> put_flash(:error, "Critical: New credential leak detected - #{leak_data.source}")
      |> update(:credential_leaks, fn leaks -> [leak_data | leaks] end)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    sub_route = socket.assigns.sub_route

    socket =
      socket
      |> assign_threat_overview()
      |> assign_monitoring_data()
      |> assign_marketplace_intelligence()
      |> assign_threat_actors()
      |> assign_credential_leaks()
      |> assign_forum_intelligence()
      |> assign_threat_analytics()
      |> assign_chart_data()
      |> update_data_for_route(sub_route)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_threat_report", %{"format" => format}, socket) do
    case format do
      "pdf" -> generate_threat_pdf_report(socket.assigns)
      "csv" -> generate_threat_csv_export(socket.assigns)
      "excel" -> generate_threat_excel_report(socket.assigns)
    end

    {:noreply, put_flash(socket, :info, "#{String.upcase(format)} threat report generated successfully")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_entity", %{"entity_id" => new_entity_id}, socket) do
    sub_route = socket.assigns.sub_route
    {:noreply, push_navigate(socket, to: ~p"/osint/darkweb/#{sub_route}/#{new_entity_id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("navigate_to", %{"route" => route}, socket) do
    entity_id = socket.assigns.entity_id
    {:noreply, push_navigate(socket, to: ~p"/osint/darkweb/#{route}/#{entity_id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("start_investigation", %{"threat_id" => threat_id}, socket) do
    # Start automated threat investigation
    Task.start(fn ->
      investigate_threat(threat_id, socket.assigns.entity_id)
    end)

    {:noreply, put_flash(socket, :info, "Automated threat investigation started for #{threat_id}")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("mark_threat_resolved", %{"threat_id" => threat_id}, socket) do
    socket =
      update(socket, :threat_overview, fn overview ->
        update_threat_status(overview, threat_id, :resolved)
      end)

    {:noreply, put_flash(socket, :info, "Threat #{threat_id} marked as resolved")}
  end

  # Private helper functions

  defp safe_sub_route(route_string) when is_binary(route_string) do
    atom = String.to_existing_atom(route_string)
    if atom in @valid_sub_routes, do: atom, else: :monitoring
  rescue
    ArgumentError -> :monitoring
  end

  defp safe_sub_route(_), do: :monitoring

  defp get_entity_name("demo"), do: "Demo Organization"
  defp get_entity_name(entity_id), do: "Organization #{entity_id}"

  defp update_data_for_route(socket, route) do
    case route do
      "monitoring" -> assign_monitoring_data(socket)
      "threats" -> assign_threat_actors(socket)
      "reports" -> assign_threat_analytics(socket)
      "marketplace" -> assign_marketplace_intelligence(socket)
      "credentials" -> assign_credential_leaks(socket)
      "forums" -> assign_forum_intelligence(socket)
      _ -> socket
    end
  end

  defp assign_threat_overview(socket) do
    overview = %{
      active_threats: generate_threat_count(:active),
      critical_threats: generate_threat_count(:critical),
      new_threats_24h: generate_threat_count(:new_24h),
      resolved_threats: generate_threat_count(:resolved),
      threat_trend: generate_threat_trend(),
      threat_distribution: generate_threat_distribution(),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    assign(socket, :threat_overview, overview)
  end

  defp assign_monitoring_data(socket) do
    monitoring = %{
      monitored_sources: 247,
      active_monitors: 89,
      data_points_collected: 15_847,
      alerts_generated: 23,
      monitoring_coverage: 94.7,
      source_health: generate_source_health(),
      recent_alerts: generate_recent_alerts(),
      monitoring_metrics: generate_monitoring_metrics()
    }

    assign(socket, :monitoring_data, monitoring)
  end

  defp assign_marketplace_intelligence(socket) do
    marketplace = %{
      monitored_marketplaces: 45,
      new_listings_24h: 127,
      suspicious_vendors: 8,
      price_trends: generate_price_trends(),
      category_breakdown: generate_category_breakdown(),
      vendor_activity: generate_vendor_activity(),
      market_health: generate_market_health()
    }

    assign(socket, :marketplace_intelligence, marketplace)
  end

  defp assign_threat_actors(socket) do
    actors = %{
      tracked_actors: 156,
      active_campaigns: 23,
      new_actors_detected: 4,
      actor_profiles: generate_actor_profiles(),
      campaign_analysis: generate_campaign_analysis(),
      attribution_confidence: generate_attribution_data(),
      behavioral_patterns: generate_behavioral_patterns()
    }

    assign(socket, :threat_actors, actors)
  end

  defp assign_credential_leaks(socket) do
    leaks = %{
      total_leaked_accounts: 2_847_391,
      new_leaks_24h: 15_847,
      affected_domains: 1_247,
      breach_sources: 89,
      leak_timeline: generate_leak_timeline(),
      domain_impact: generate_domain_impact(),
      credential_types: generate_credential_types(),
      recent_breaches: generate_recent_breaches()
    }

    assign(socket, :credential_leaks, leaks)
  end

  defp assign_forum_intelligence(socket) do
    forums = %{
      monitored_forums: 78,
      active_discussions: 342,
      threat_mentions: 156,
      intelligence_posts: 89,
      forum_activity: generate_forum_activity(),
      trending_topics: generate_trending_topics(),
      sentiment_analysis: generate_sentiment_analysis(),
      key_actors: generate_key_forum_actors()
    }

    assign(socket, :forum_intelligence, forums)
  end

  defp assign_threat_analytics(socket) do
    analytics = %{
      reports_generated: 247,
      active_investigations: 15,
      completed_cases: 89,
      intelligence_quality: 94.2,
      analytics_metrics: generate_analytics_metrics(),
      case_outcomes: generate_case_outcomes(),
      investigation_pipeline: generate_investigation_pipeline(),
      threat_correlation: generate_threat_correlation()
    }

    assign(socket, :threat_analytics, analytics)
  end

  defp assign_chart_data(socket) do
    chart_data = %{
      threat_timeline: generate_threat_timeline_data(),
      threat_severity: generate_threat_severity_data(),
      geographic_threats: generate_geographic_data(),
      threat_categories: generate_threat_category_data(),
      monitoring_performance: generate_monitoring_performance_data(),
      marketplace_trends: generate_marketplace_trend_data()
    }

    assign(socket, :chart_data, chart_data)
  end

  defp update_threat_metrics(socket, _entity_id) do
    assign_threat_overview(socket)
  end

  defp update_monitoring_data(socket, _entity_id) do
    assign_monitoring_data(socket)
  end

  defp update_marketplace_data(socket, _entity_id) do
    assign_marketplace_intelligence(socket)
  end

  defp update_chart_data(socket, _entity_id) do
    assign_chart_data(socket)
  end

  defp push_chart_updates(socket) do
    # Push real-time chart updates to frontend
    push_event(socket, "update_threat_charts", %{
      threat_timeline: socket.assigns.chart_data.threat_timeline,
      threat_severity: socket.assigns.chart_data.threat_severity,
      geographic_threats: socket.assigns.chart_data.geographic_threats
    })
  end

  # Data generation functions (in production, these would query real threat intelligence sources)

  defp generate_threat_count(:active), do: Enum.random(450..650)
  defp generate_threat_count(:critical), do: Enum.random(15..35)
  defp generate_threat_count(:new_24h), do: Enum.random(85..125)
  defp generate_threat_count(:resolved), do: Enum.random(1200..1800)

  defp generate_threat_trend do
    trend_value = Enum.random(-15..25)
    %{value: trend_value, direction: if(trend_value >= 0, do: :up, else: :down)}
  end

  defp generate_threat_distribution do
    Enum.map(@threat_severity_levels, fn level ->
      %{level: level, count: Enum.random(50..200), percentage: Enum.random(10..35)}
    end)
  end

  defp generate_source_health do
    Enum.map(1..10, fn i ->
      %{
        source: "Source #{i}",
        status: Enum.random([:healthy, :degraded, :offline]),
        uptime: Enum.random(85..99) + Enum.random(0..99) / 100,
        last_seen:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-Enum.random(60..3600), :second)
      }
    end)
  end

  defp generate_recent_alerts do
    Enum.map(1..5, fn i ->
      %{
        id: "alert_#{i}",
        severity: Enum.random(@threat_severity_levels),
        message: "Threat detected in #{Enum.random(["Forum Alpha", "Market Beta", "Channel Gamma"])}",
        timestamp:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-Enum.random(300..7200), :second),
        source: "Source #{Enum.random(1..10)}"
      }
    end)
  end

  defp generate_monitoring_metrics do
    %{
      data_collection_rate: Enum.random(85..99) + Enum.random(0..99) / 100,
      processing_latency: Enum.random(150..500),
      alert_accuracy: Enum.random(92..98) + Enum.random(0..99) / 100,
      false_positive_rate: Enum.random(2..8) + Enum.random(0..99) / 100
    }
  end

  defp generate_price_trends do
    categories = ["Malware", "Data", "Services", "Tools", "Credentials"]

    Enum.map(categories, fn category ->
      %{
        category: category,
        avg_price: Enum.random(50..5000),
        trend: Enum.random([-25..25]),
        volume: Enum.random(100..1000)
      }
    end)
  end

  defp generate_category_breakdown do
    categories = ["Stolen Data", "Malware", "Services", "Drugs", "Weapons", "Other"]

    Enum.map(categories, fn category ->
      %{category: category, percentage: Enum.random(5..35), count: Enum.random(50..500)}
    end)
  end

  defp generate_vendor_activity do
    Enum.map(1..10, fn i ->
      %{
        vendor: "Vendor#{i}",
        reputation: Enum.random(1..10),
        listings: Enum.random(5..50),
        activity_score: Enum.random(60..95),
        risk_level: Enum.random(@threat_severity_levels)
      }
    end)
  end

  defp generate_market_health do
    %{
      total_markets: 45,
      active_markets: 38,
      down_markets: 7,
      avg_uptime: Enum.random(85..95) + Enum.random(0..99) / 100
    }
  end

  defp generate_actor_profiles do
    Enum.map(1..8, fn i ->
      %{
        id: "actor_#{i}",
        alias: "Actor#{i}",
        threat_level: Enum.random(@threat_severity_levels),
        active_campaigns: Enum.random(1..5),
        last_activity:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-Enum.random(3600..86_400), :second),
        attribution_confidence: Enum.random(60..95)
      }
    end)
  end

  defp generate_campaign_analysis do
    Enum.map(1..5, fn i ->
      %{
        campaign: "Campaign #{i}",
        status: Enum.random([:active, :dormant, :concluded]),
        targets: Enum.random(10..100),
        success_rate: Enum.random(20..80),
        start_date:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-Enum.random(86_400..2_592_000), :second)
      }
    end)
  end

  defp generate_attribution_data do
    %{
      high_confidence: Enum.random(15..25),
      medium_confidence: Enum.random(30..50),
      low_confidence: Enum.random(20..40),
      unknown: Enum.random(10..30)
    }
  end

  defp generate_behavioral_patterns do
    patterns = [
      "TTPs Analysis",
      "Infrastructure Overlap",
      "Code Similarity",
      "Timeline Correlation"
    ]

    Enum.map(patterns, fn pattern ->
      %{
        pattern: pattern,
        confidence: Enum.random(60..95),
        matches: Enum.random(5..25),
        last_seen:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-Enum.random(3600..86_400), :second)
      }
    end)
  end

  defp generate_leak_timeline do
    1..30
    |> Enum.map(fn days_ago ->
      %{
        date: Date.add(Date.utc_today(), -days_ago),
        count: Enum.random(1000..50_000),
        severity: Enum.random(@threat_severity_levels)
      }
    end)
    |> Enum.reverse()
  end

  defp generate_domain_impact do
    domains = ["example.com", "testsite.org", "company.net", "service.io", "platform.co"]

    Enum.map(domains, fn domain ->
      %{
        domain: domain,
        leaked_accounts: Enum.random(1000..100_000),
        breach_count: Enum.random(1..5),
        last_breach:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-Enum.random(86_400..2_592_000), :second)
      }
    end)
  end

  defp generate_credential_types do
    types = ["Email/Password", "Hashed Passwords", "Personal Data", "Financial Data", "API Keys"]

    Enum.map(types, fn type ->
      %{type: type, percentage: Enum.random(10..35), count: Enum.random(10_000..500_000)}
    end)
  end

  defp generate_recent_breaches do
    Enum.map(1..5, fn i ->
      %{
        source: "Breach Source #{i}",
        accounts: Enum.random(10_000..1_000_000),
        date:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-Enum.random(86_400..2_592_000), :second),
        severity: Enum.random(@threat_severity_levels),
        data_types:
          Enum.take_random(
            ["emails", "passwords", "names", "addresses", "phones"],
            Enum.random(2..4)
          )
      }
    end)
  end

  defp generate_forum_activity do
    Enum.map(1..10, fn i ->
      %{
        forum: "Forum #{i}",
        posts_24h: Enum.random(50..500),
        threat_mentions: Enum.random(5..50),
        activity_score: Enum.random(60..95),
        risk_level: Enum.random(@threat_severity_levels)
      }
    end)
  end

  defp generate_trending_topics do
    topics = ["New Malware", "Data Breaches", "Ransomware", "Crypto Fraud", "Zero Days"]

    Enum.map(topics, fn topic ->
      %{
        topic: topic,
        mentions: Enum.random(50..300),
        trend: Enum.random(-20..50),
        sentiment: Enum.random([:positive, :negative, :neutral])
      }
    end)
  end

  defp generate_sentiment_analysis do
    %{
      positive: Enum.random(10..30),
      negative: Enum.random(40..70),
      neutral: Enum.random(20..40)
    }
  end

  defp generate_key_forum_actors do
    Enum.map(1..5, fn i ->
      %{
        actor: "ForumUser#{i}",
        reputation: Enum.random(1..10),
        posts: Enum.random(100..1000),
        threat_score: Enum.random(30..95),
        last_activity:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-Enum.random(3600..86_400), :second)
      }
    end)
  end

  defp generate_analytics_metrics do
    %{
      report_accuracy: Enum.random(90..98) + Enum.random(0..99) / 100,
      investigation_speed: Enum.random(2..8),
      correlation_rate: Enum.random(75..90) + Enum.random(0..99) / 100,
      automation_level: Enum.random(60..85)
    }
  end

  defp generate_case_outcomes do
    outcomes = ["Mitigated", "Ongoing", "Escalated", "Closed", "Referred"]

    Enum.map(outcomes, fn outcome ->
      %{outcome: outcome, count: Enum.random(10..50), percentage: Enum.random(10..30)}
    end)
  end

  defp generate_investigation_pipeline do
    stages = ["Collection", "Analysis", "Correlation", "Attribution", "Reporting"]

    Enum.map(stages, fn stage ->
      %{
        stage: stage,
        active_cases: Enum.random(5..25),
        avg_duration: Enum.random(2..48),
        success_rate: Enum.random(80..95)
      }
    end)
  end

  defp generate_threat_correlation do
    %{
      correlated_threats: Enum.random(150..300),
      correlation_accuracy: Enum.random(85..95),
      false_correlations: Enum.random(5..15),
      correlation_speed: Enum.random(100..500)
    }
  end

  defp generate_threat_timeline_data do
    1..24
    |> Enum.map(fn hours_ago ->
      %{
        time:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-hours_ago * 3600, :second),
        threats: Enum.random(10..50),
        critical: Enum.random(0..5),
        high: Enum.random(2..12),
        medium: Enum.random(5..20),
        low: Enum.random(3..15)
      }
    end)
    |> Enum.reverse()
  end

  defp generate_threat_severity_data do
    Enum.map(@threat_severity_levels, fn level ->
      %{severity: level, count: Enum.random(10..100)}
    end)
  end

  defp generate_geographic_data do
    countries = ["US", "RU", "CN", "DE", "UK", "FR", "BR", "IN", "KR", "JP"]

    Enum.map(countries, fn country ->
      %{
        country: country,
        threats: Enum.random(10..100),
        percentage: Enum.random(5..25)
      }
    end)
  end

  defp generate_threat_category_data do
    categories = ["Malware", "Phishing", "Data Breach", "Ransomware", "APT", "Fraud"]

    Enum.map(categories, fn category ->
      %{category: category, count: Enum.random(20..150)}
    end)
  end

  defp generate_monitoring_performance_data do
    1..24
    |> Enum.map(fn hours_ago ->
      %{
        time:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(-hours_ago * 3600, :second),
        sources_active: Enum.random(200..250),
        data_collected: Enum.random(1000..5000),
        alerts_generated: Enum.random(10..50)
      }
    end)
    |> Enum.reverse()
  end

  defp generate_marketplace_trend_data do
    1..30
    |> Enum.map(fn days_ago ->
      %{
        date: Date.add(Date.utc_today(), -days_ago),
        listings: Enum.random(100..500),
        vendors: Enum.random(20..50),
        transactions: Enum.random(50..200)
      }
    end)
    |> Enum.reverse()
  end

  # Export functions

  defp generate_threat_pdf_report(_assigns) do
    # In production, this would generate a comprehensive PDF report
    Logger.info("Generating PDF threat intelligence report")
  end

  defp generate_threat_csv_export(_assigns) do
    # In production, this would export threat data to CSV
    Logger.info("Generating CSV threat data export")
  end

  defp generate_threat_excel_report(_assigns) do
    # In production, this would generate an Excel report with multiple sheets
    Logger.info("Generating Excel threat intelligence report")
  end

  # Investigation functions

  defp investigate_threat(threat_id, entity_id) do
    # In production, this would start an automated investigation workflow
    Logger.info("Starting automated investigation for threat #{threat_id} on entity #{entity_id}")
  end

  defp update_threat_status(overview, threat_id, new_status) do
    # In production, this would update the threat status in the database
    Logger.info("Updating threat #{threat_id} status to #{new_status}")
    overview
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumb Navigation -->
      <PrismaticWeb.Components.Navigation.auto_breadcrumb
        current_page={:osint}
        current_path="/osint/darkweb"
        page_title={@page_title}
      />
      
    <!-- Page Header -->
      <.page_header
        title="🕵️ Dark Web Intelligence Hub"
        subtitle="Advanced threat intelligence and dark web monitoring platform"
      />
      
    <!-- Sub-navigation Tabs -->
      <div class="bg-white shadow-sm border-b border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8" aria-label="Dark Web Intelligence Navigation">
            <.nav_tab
              active={@active_tab == :monitoring}
              route="monitoring"
              entity_id={@entity_id}
              icon="🔍"
            >
              Threat Monitoring
            </.nav_tab>

            <.nav_tab
              active={@active_tab == :threats}
              route="threats"
              entity_id={@entity_id}
              icon="⚠️"
            >
              Threat Actors
            </.nav_tab>

            <.nav_tab
              active={@active_tab == :marketplace}
              route="marketplace"
              entity_id={@entity_id}
              icon="🏪"
            >
              Marketplace Intel
            </.nav_tab>

            <.nav_tab
              active={@active_tab == :credentials}
              route="credentials"
              entity_id={@entity_id}
              icon="🔐"
            >
              Credential Leaks
            </.nav_tab>

            <.nav_tab
              active={@active_tab == :forums}
              route="forums"
              entity_id={@entity_id}
              icon="💬"
            >
              Forum Intelligence
            </.nav_tab>

            <.nav_tab
              active={@active_tab == :reports}
              route="reports"
              entity_id={@entity_id}
              icon="📊"
            >
              Analytics & Reports
            </.nav_tab>
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= if @loading do %>
          <div class="flex justify-center items-center h-64">
            <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-indigo-600"></div>
          </div>
        <% else %>
          <!-- Content based on active tab -->
          <%= case @active_tab do %>
            <% :monitoring -> %>
              <.render_monitoring assigns={assigns} />
            <% :threats -> %>
              <.render_threat_actors assigns={assigns} />
            <% :marketplace -> %>
              <.render_marketplace_intelligence assigns={assigns} />
            <% :credentials -> %>
              <.render_credential_leaks assigns={assigns} />
            <% :forums -> %>
              <.render_forum_intelligence assigns={assigns} />
            <% :reports -> %>
              <.render_analytics_reports assigns={assigns} />
            <% _ -> %>
              <.render_monitoring assigns={assigns} />
          <% end %>
        <% end %>
      </div>
      
    <!-- Real-time Chart Integration -->
      <div
        id="threat-charts"
        phx-hook="ThreatCharts"
        data-chart-config={Jason.encode!(@chart_data)}
        class="hidden"
      >
      </div>
    </div>
    """
  end

  # Navigation tab component
  defp nav_tab(assigns) do
    ~H"""
    <button
      phx-click="navigate_to"
      phx-value-route={@route}
      class={[
        "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm transition-colors duration-200",
        if(@active,
          do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
    >
      <span class="mr-2">{@icon}</span>
      {render_slot(@inner_block)}
    </button>
    """
  end

  # Individual content rendering functions

  defp render_monitoring(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Threat Overview Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.metric_card
          title="Active Threats"
          value={Map.get(@threat_overview, :active_threats, 0)}
          trend={Map.get(@threat_overview, :threat_trend, %{value: 0, direction: :up})}
          icon="⚠️"
          color="red"
        />
        <.metric_card
          title="Critical Alerts"
          value={Map.get(@threat_overview, :critical_threats, 0)}
          icon="🚨"
          color="red"
        />
        <.metric_card
          title="New Threats (24h)"
          value={Map.get(@threat_overview, :new_threats_24h, 0)}
          icon="📈"
          color="amber"
        />
        <.metric_card
          title="Resolved Threats"
          value={Map.get(@threat_overview, :resolved_threats, 0)}
          icon="✅"
          color="green"
        />
      </div>
      
    <!-- Monitoring Performance -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Real-time Threat Timeline Chart -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Threat Timeline (24h)</h3>
          </div>
          <div class="p-6">
            <div
              id="threat-timeline-chart"
              phx-hook="ThreatTimelineChart"
              data-chart-data={Jason.encode!(Map.get(@chart_data, :threat_timeline, []))}
              class="h-64"
            >
            </div>
          </div>
        </div>
        
    <!-- Source Health Status -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Source Health</h3>
          </div>
          <div class="p-6">
            <div class="space-y-3">
              <%= for source <- Map.get(@monitoring_data, :source_health, []) do %>
                <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div class="flex items-center space-x-3">
                    <div class={[
                      "w-3 h-3 rounded-full",
                      source.status == :healthy && "bg-green-500",
                      source.status == :degraded && "bg-yellow-500",
                      source.status == :offline && "bg-red-500"
                    ]}>
                    </div>
                    <span class="font-medium text-gray-900 dark:text-white">{source.source}</span>
                  </div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">
                    {Float.round(source.uptime, 1)}% uptime
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Recent Alerts -->
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Recent Threat Alerts</h3>
        </div>
        <div class="p-6">
          <div class="space-y-4">
            <%= for alert <- Map.get(@monitoring_data, :recent_alerts, []) do %>
              <div class="flex items-center justify-between p-4 border border-gray-200 dark:border-gray-600 rounded-lg">
                <div class="flex items-center space-x-4">
                  <div class={[
                    "px-2 py-1 rounded-full text-xs font-medium",
                    alert.severity == :critical &&
                      "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200",
                    alert.severity == :high &&
                      "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200",
                    alert.severity == :medium &&
                      "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200",
                    alert.severity == :low &&
                      "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
                  ]}>
                    {String.upcase(to_string(alert.severity))}
                  </div>
                  <div>
                    <p class="font-medium text-gray-900 dark:text-white">{alert.message}</p>
                    <p class="text-sm text-gray-500 dark:text-gray-400">
                      {alert.source} • {Calendar.strftime(alert.timestamp, "%H:%M")}
                    </p>
                  </div>
                </div>
                <button
                  phx-click="start_investigation"
                  phx-value-threat_id={alert.id}
                  class="px-3 py-1 bg-indigo-600 text-white text-sm rounded-md hover:bg-indigo-700 transition-colors"
                >
                  Investigate
                </button>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_threat_actors(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Threat Actor Overview -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <.metric_card
          title="Tracked Actors"
          value={Map.get(@threat_actors, :tracked_actors, 0)}
          icon="👤"
          color="blue"
        />
        <.metric_card
          title="Active Campaigns"
          value={Map.get(@threat_actors, :active_campaigns, 0)}
          icon="🎯"
          color="red"
        />
        <.metric_card
          title="New Actors (24h)"
          value={Map.get(@threat_actors, :new_actors_detected, 0)}
          icon="🆕"
          color="amber"
        />
      </div>
      
    <!-- Threat Actor Profiles -->
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            High-Priority Threat Actors
          </h3>
        </div>
        <div class="p-6">
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-600">
              <thead class="bg-gray-50 dark:bg-gray-700">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Actor
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Threat Level
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Campaigns
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Last Activity
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Attribution
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Actions
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-600">
                <%= for actor <- Map.get(@threat_actors, :actor_profiles, []) do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <div class="text-sm font-medium text-gray-900 dark:text-white">
                        {actor.alias}
                      </div>
                      <div class="text-sm text-gray-500 dark:text-gray-400">{actor.id}</div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={[
                        "px-2 py-1 rounded-full text-xs font-medium",
                        actor.threat_level == :critical &&
                          "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200",
                        actor.threat_level == :high &&
                          "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200",
                        actor.threat_level == :medium &&
                          "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200",
                        actor.threat_level == :low &&
                          "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
                      ]}>
                        {String.upcase(to_string(actor.threat_level))}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {actor.active_campaigns}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {Calendar.strftime(actor.last_activity, "%m/%d %H:%M")}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {actor.attribution_confidence}%
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm space-x-2">
                      <button class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400">
                        View Profile
                      </button>
                      <button class="text-green-600 hover:text-green-900 dark:text-green-400">
                        Track
                      </button>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
      
    <!-- Campaign Analysis -->
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Active Campaign Analysis
          </h3>
        </div>
        <div class="p-6">
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            <%= for campaign <- @threat_actors.campaign_analysis do %>
              <div class="p-4 border border-gray-200 dark:border-gray-600 rounded-lg">
                <div class="flex items-center justify-between mb-2">
                  <h4 class="font-medium text-gray-900 dark:text-white">{campaign.campaign}</h4>
                  <span class={[
                    "px-2 py-1 rounded-full text-xs font-medium",
                    campaign.status == :active &&
                      "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200",
                    campaign.status == :dormant &&
                      "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200",
                    campaign.status == :concluded &&
                      "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
                  ]}>
                    {String.upcase(to_string(campaign.status))}
                  </span>
                </div>
                <div class="space-y-1 text-sm text-gray-500 dark:text-gray-400">
                  <p>Targets: {campaign.targets}</p>
                  <p>Success Rate: {campaign.success_rate}%</p>
                  <p>Started: {Calendar.strftime(campaign.start_date, "%m/%d/%Y")}</p>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_marketplace_intelligence(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Marketplace Overview -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <.metric_card
          title="Monitored Markets"
          value={Map.get(@marketplace_intelligence, :monitored_marketplaces, 0)}
          icon="🏪"
          color="blue"
        />
        <.metric_card
          title="New Listings (24h)"
          value={Map.get(@marketplace_intelligence, :new_listings_24h, 0)}
          icon="📦"
          color="green"
        />
        <.metric_card
          title="Suspicious Vendors"
          value={Map.get(@marketplace_intelligence, :suspicious_vendors, 0)}
          icon="⚠️"
          color="red"
        />
        <.metric_card
          title="Market Health"
          value={
            Map.get(@marketplace_intelligence, :market_health, %{})
            |> (fn mh -> "#{Map.get(mh, :active_markets, 0)}/#{Map.get(mh, :total_markets, 0)}" end).()
          }
          icon="❤️"
          color="green"
        />
      </div>
      
    <!-- Price Trends and Category Breakdown -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Category Breakdown Chart -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Category Breakdown</h3>
          </div>
          <div class="p-6">
            <div
              id="category-chart"
              phx-hook="CategoryChart"
              data-chart-data={Jason.encode!(@marketplace_intelligence.category_breakdown)}
              class="h-64"
            >
            </div>
          </div>
        </div>
        
    <!-- Price Trends -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Price Trends</h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <%= for trend <- Map.get(@marketplace_intelligence, :price_trends, []) do %>
                <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div>
                    <p class="font-medium text-gray-900 dark:text-white">{trend.category}</p>
                    <p class="text-sm text-gray-500 dark:text-gray-400">Avg: ${trend.avg_price}</p>
                  </div>
                  <div class="text-right">
                    <div class={[
                      "font-medium",
                      trend.trend >= 0 && "text-green-600",
                      trend.trend < 0 && "text-red-600"
                    ]}>
                      {if trend.trend >= 0, do: "+", else: ""}{trend.trend}%
                    </div>
                    <p class="text-sm text-gray-500 dark:text-gray-400">Vol: {trend.volume}</p>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Vendor Activity -->
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Vendor Activity Analysis
          </h3>
        </div>
        <div class="p-6">
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-600">
              <thead class="bg-gray-50 dark:bg-gray-700">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Vendor
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Reputation
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Listings
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Activity Score
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Risk Level
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Actions
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-600">
                <%= for vendor <- Map.get(@marketplace_intelligence, :vendor_activity, []) do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                      {vendor.vendor}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      <div class="flex items-center">
                        <%= for _i <- 1..vendor.reputation do %>
                          <span class="text-yellow-400">⭐</span>
                        <% end %>
                        <span class="ml-2">{vendor.reputation}/10</span>
                      </div>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {vendor.listings}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {vendor.activity_score}%
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <span class={[
                        "px-2 py-1 rounded-full text-xs font-medium",
                        vendor.risk_level == :critical &&
                          "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200",
                        vendor.risk_level == :high &&
                          "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200",
                        vendor.risk_level == :medium &&
                          "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200",
                        vendor.risk_level == :low &&
                          "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
                      ]}>
                        {String.upcase(to_string(vendor.risk_level))}
                      </span>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm space-x-2">
                      <button class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400">
                        Monitor
                      </button>
                      <button class="text-red-600 hover:text-red-900 dark:text-red-400">Flag</button>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_credential_leaks(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Credential Leak Overview -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <.metric_card
          title="Total Leaked Accounts"
          value={Number.Delimit.number_to_delimited(Map.get(@credential_leaks, :total_leaked_accounts, 0))}
          icon="🔐"
          color="red"
        />
        <.metric_card
          title="New Leaks (24h)"
          value={Number.Delimit.number_to_delimited(Map.get(@credential_leaks, :new_leaks_24h, 0))}
          icon="🆕"
          color="amber"
        />
        <.metric_card
          title="Affected Domains"
          value={Map.get(@credential_leaks, :affected_domains, 0)}
          icon="🌐"
          color="blue"
        />
        <.metric_card
          title="Breach Sources"
          value={Map.get(@credential_leaks, :breach_sources, 0)}
          icon="💥"
          color="purple"
        />
      </div>
      
    <!-- Leak Timeline and Domain Impact -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Leak Timeline Chart -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
              Leak Timeline (30 days)
            </h3>
          </div>
          <div class="p-6">
            <div
              id="leak-timeline-chart"
              phx-hook="LeakTimelineChart"
              data-chart-data={Jason.encode!(@credential_leaks.leak_timeline)}
              class="h-64"
            >
            </div>
          </div>
        </div>
        
    <!-- Credential Types Breakdown -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Credential Types</h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <%= for type <- Map.get(@credential_leaks, :credential_types, []) do %>
                <div class="flex items-center justify-between">
                  <div class="flex items-center space-x-3">
                    <div class="w-4 h-4 bg-indigo-500 rounded"></div>
                    <span class="text-sm font-medium text-gray-900 dark:text-white">{type.type}</span>
                  </div>
                  <div class="text-right">
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      {type.percentage}%
                    </div>
                    <div class="text-xs text-gray-500 dark:text-gray-400">
                      {Number.Delimit.number_to_delimited(type.count)}
                    </div>
                  </div>
                </div>
                <div class="w-full bg-gray-200 rounded-full h-1.5 dark:bg-gray-600">
                  <div class="bg-indigo-600 h-1.5 rounded-full" style={"width: #{type.percentage}%"}></div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Recent Breaches -->
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Recent Credential Breaches
          </h3>
        </div>
        <div class="p-6">
          <div class="space-y-4">
            <%= for breach <- Map.get(@credential_leaks, :recent_breaches, []) do %>
              <div class="flex items-center justify-between p-4 border border-gray-200 dark:border-gray-600 rounded-lg">
                <div class="flex items-center space-x-4">
                  <div class={[
                    "px-2 py-1 rounded-full text-xs font-medium",
                    breach.severity == :critical &&
                      "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200",
                    breach.severity == :high &&
                      "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200",
                    breach.severity == :medium &&
                      "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200",
                    breach.severity == :low &&
                      "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
                  ]}>
                    {String.upcase(to_string(breach.severity))}
                  </div>
                  <div>
                    <p class="font-medium text-gray-900 dark:text-white">{breach.source}</p>
                    <p class="text-sm text-gray-500 dark:text-gray-400">
                      {Number.Delimit.number_to_delimited(breach.accounts)} accounts • {Calendar.strftime(
                        breach.date,
                        "%m/%d/%Y"
                      )}
                    </p>
                    <div class="flex flex-wrap gap-1 mt-1">
                      <%= for data_type <- breach.data_types do %>
                        <span class="px-2 py-0.5 bg-gray-100 dark:bg-gray-600 text-xs text-gray-600 dark:text-gray-300 rounded">
                          {data_type}
                        </span>
                      <% end %>
                    </div>
                  </div>
                </div>
                <div class="space-x-2">
                  <button class="px-3 py-1 bg-indigo-600 text-white text-sm rounded-md hover:bg-indigo-700 transition-colors">
                    Analyze
                  </button>
                  <button class="px-3 py-1 bg-red-600 text-white text-sm rounded-md hover:bg-red-700 transition-colors">
                    Alert
                  </button>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Domain Impact Analysis -->
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Domain Impact Analysis</h3>
        </div>
        <div class="p-6">
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-600">
              <thead class="bg-gray-50 dark:bg-gray-700">
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Domain
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Leaked Accounts
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Breach Count
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Last Breach
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                    Actions
                  </th>
                </tr>
              </thead>
              <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-600">
                <%= for domain <- Map.get(@credential_leaks, :domain_impact, []) do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                      {domain.domain}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {Number.Delimit.number_to_delimited(domain.leaked_accounts)}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                      {domain.breach_count}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                      {Calendar.strftime(domain.last_breach, "%m/%d/%Y")}
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm space-x-2">
                      <button class="text-indigo-600 hover:text-indigo-900 dark:text-indigo-400">
                        Monitor
                      </button>
                      <button class="text-green-600 hover:text-green-900 dark:text-green-400">
                        Report
                      </button>
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_forum_intelligence(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Forum Intelligence Overview -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <.metric_card
          title="Monitored Forums"
          value={Map.get(@forum_intelligence, :monitored_forums, 0)}
          icon="💬"
          color="blue"
        />
        <.metric_card
          title="Active Discussions"
          value={Map.get(@forum_intelligence, :active_discussions, 0)}
          icon="🗣️"
          color="green"
        />
        <.metric_card
          title="Threat Mentions"
          value={Map.get(@forum_intelligence, :threat_mentions, 0)}
          icon="⚠️"
          color="red"
        />
        <.metric_card
          title="Intelligence Posts"
          value={Map.get(@forum_intelligence, :intelligence_posts, 0)}
          icon="🎯"
          color="purple"
        />
      </div>
      
    <!-- Forum Activity and Trending Topics -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Forum Activity -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Forum Activity</h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <%= for forum <- Map.get(@forum_intelligence, :forum_activity, []) do %>
                <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div>
                    <p class="font-medium text-gray-900 dark:text-white">{forum.forum}</p>
                    <p class="text-sm text-gray-500 dark:text-gray-400">
                      {forum.posts_24h} posts • {forum.threat_mentions} threats
                    </p>
                  </div>
                  <div class="text-right">
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      {forum.activity_score}%
                    </div>
                    <span class={[
                      "px-2 py-1 rounded-full text-xs font-medium",
                      forum.risk_level == :critical &&
                        "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200",
                      forum.risk_level == :high &&
                        "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200",
                      forum.risk_level == :medium &&
                        "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200",
                      forum.risk_level == :low &&
                        "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
                    ]}>
                      {String.upcase(to_string(forum.risk_level))}
                    </span>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Trending Topics -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Trending Topics</h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <%= for topic <- Map.get(@forum_intelligence, :trending_topics, []) do %>
                <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div>
                    <p class="font-medium text-gray-900 dark:text-white">{topic.topic}</p>
                    <p class="text-sm text-gray-500 dark:text-gray-400">
                      {topic.mentions} mentions
                    </p>
                  </div>
                  <div class="text-right">
                    <div class={[
                      "font-medium",
                      topic.trend >= 0 && "text-green-600",
                      topic.trend < 0 && "text-red-600"
                    ]}>
                      {if topic.trend >= 0, do: "+", else: ""}{topic.trend}%
                    </div>
                    <div class={[
                      "text-xs px-2 py-1 rounded-full",
                      topic.sentiment == :positive &&
                        "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200",
                      topic.sentiment == :negative &&
                        "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200",
                      topic.sentiment == :neutral &&
                        "bg-gray-100 text-gray-800 dark:bg-gray-600 dark:text-gray-200"
                    ]}>
                      {String.upcase(to_string(topic.sentiment))}
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Sentiment Analysis -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Sentiment Distribution -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Sentiment Analysis</h3>
          </div>
          <div class="p-6">
            <div
              id="sentiment-chart"
              phx-hook="SentimentChart"
              data-chart-data={Jason.encode!(@forum_intelligence.sentiment_analysis)}
              class="h-64"
            >
            </div>
          </div>
        </div>
        
    <!-- Key Forum Actors -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Key Forum Actors</h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <%= for actor <- Map.get(@forum_intelligence, :key_actors, []) do %>
                <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div>
                    <p class="font-medium text-gray-900 dark:text-white">{actor.actor}</p>
                    <p class="text-sm text-gray-500 dark:text-gray-400">
                      {actor.posts} posts • Rep: {actor.reputation}/10
                    </p>
                    <p class="text-xs text-gray-400 dark:text-gray-500">
                      Last active: {Calendar.strftime(actor.last_activity, "%m/%d %H:%M")}
                    </p>
                  </div>
                  <div class="text-right">
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      Threat Score: {actor.threat_score}%
                    </div>
                    <button class="mt-1 px-2 py-1 bg-indigo-600 text-white text-xs rounded hover:bg-indigo-700 transition-colors">
                      Profile
                    </button>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_analytics_reports(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Analytics Overview -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <.metric_card
          title="Reports Generated"
          value={@threat_analytics.reports_generated}
          icon="📊"
          color="blue"
        />
        <.metric_card
          title="Active Investigations"
          value={@threat_analytics.active_investigations}
          icon="🔍"
          color="amber"
        />
        <.metric_card
          title="Completed Cases"
          value={@threat_analytics.completed_cases}
          icon="✅"
          color="green"
        />
        <.metric_card
          title="Intelligence Quality"
          value={"#{@threat_analytics.intelligence_quality}%"}
          icon="⭐"
          color="purple"
        />
      </div>
      
    <!-- Export Controls -->
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Export Threat Intelligence Reports
          </h3>
        </div>
        <div class="p-6">
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <button
              phx-click="export_threat_report"
              phx-value-format="pdf"
              class="flex items-center justify-center px-4 py-3 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
            >
              <span class="mr-2">📄</span> Export PDF Report
            </button>

            <button
              phx-click="export_threat_report"
              phx-value-format="csv"
              class="flex items-center justify-center px-4 py-3 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
            >
              <span class="mr-2">📊</span> Export CSV Data
            </button>

            <button
              phx-click="export_threat_report"
              phx-value-format="excel"
              class="flex items-center justify-center px-4 py-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
            >
              <span class="mr-2">📈</span> Export Excel Report
            </button>
          </div>
        </div>
      </div>
      
    <!-- Analytics Metrics and Case Outcomes -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Analytics Performance -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Analytics Performance</h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <div class="flex justify-between items-center">
                <span class="text-sm text-gray-600 dark:text-gray-400">Report Accuracy</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {Float.round(@threat_analytics.analytics_metrics.report_accuracy, 1)}%
                </span>
              </div>
              <div class="w-full bg-gray-200 rounded-full h-2 dark:bg-gray-600">
                <div
                  class="bg-green-600 h-2 rounded-full"
                  style={"width: #{@threat_analytics.analytics_metrics.report_accuracy}%"}
                >
                </div>
              </div>

              <div class="flex justify-between items-center">
                <span class="text-sm text-gray-600 dark:text-gray-400">
                  Investigation Speed (hrs)
                </span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {@threat_analytics.analytics_metrics.investigation_speed}
                </span>
              </div>

              <div class="flex justify-between items-center">
                <span class="text-sm text-gray-600 dark:text-gray-400">Correlation Rate</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {Float.round(@threat_analytics.analytics_metrics.correlation_rate, 1)}%
                </span>
              </div>
              <div class="w-full bg-gray-200 rounded-full h-2 dark:bg-gray-600">
                <div
                  class="bg-blue-600 h-2 rounded-full"
                  style={"width: #{@threat_analytics.analytics_metrics.correlation_rate}%"}
                >
                </div>
              </div>

              <div class="flex justify-between items-center">
                <span class="text-sm text-gray-600 dark:text-gray-400">Automation Level</span>
                <span class="font-medium text-gray-900 dark:text-white">
                  {@threat_analytics.analytics_metrics.automation_level}%
                </span>
              </div>
              <div class="w-full bg-gray-200 rounded-full h-2 dark:bg-gray-600">
                <div
                  class="bg-purple-600 h-2 rounded-full"
                  style={"width: #{@threat_analytics.analytics_metrics.automation_level}%"}
                >
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Case Outcomes -->
        <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Case Outcomes</h3>
          </div>
          <div class="p-6">
            <div
              id="case-outcomes-chart"
              phx-hook="CaseOutcomesChart"
              data-chart-data={Jason.encode!(@threat_analytics.case_outcomes)}
              class="h-64"
            >
            </div>
          </div>
        </div>
      </div>
      
    <!-- Investigation Pipeline -->
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Investigation Pipeline</h3>
        </div>
        <div class="p-6">
          <div class="grid grid-cols-1 md:grid-cols-5 gap-4">
            <%= for stage <- @threat_analytics.investigation_pipeline do %>
              <div class="text-center p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
                <h4 class="font-medium text-gray-900 dark:text-white">{stage.stage}</h4>
                <div class="mt-2">
                  <div class="text-2xl font-bold text-indigo-600 dark:text-indigo-400">
                    {stage.active_cases}
                  </div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">Active Cases</div>
                </div>
                <div class="mt-2 text-sm">
                  <div class="text-gray-600 dark:text-gray-300">
                    Avg: {stage.avg_duration}h
                  </div>
                  <div class="text-green-600 dark:text-green-400">
                    {stage.success_rate}% success
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Threat Correlation Analysis -->
      <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            Threat Correlation Analysis
          </h3>
        </div>
        <div class="p-6">
          <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
            <div class="text-center">
              <div class="text-3xl font-bold text-indigo-600 dark:text-indigo-400">
                {@threat_analytics.threat_correlation.correlated_threats}
              </div>
              <div class="text-sm text-gray-500 dark:text-gray-400">Correlated Threats</div>
            </div>

            <div class="text-center">
              <div class="text-3xl font-bold text-green-600 dark:text-green-400">
                {@threat_analytics.threat_correlation.correlation_accuracy}%
              </div>
              <div class="text-sm text-gray-500 dark:text-gray-400">Accuracy</div>
            </div>

            <div class="text-center">
              <div class="text-3xl font-bold text-red-600 dark:text-red-400">
                {@threat_analytics.threat_correlation.false_correlations}
              </div>
              <div class="text-sm text-gray-500 dark:text-gray-400">False Positives</div>
            </div>

            <div class="text-center">
              <div class="text-3xl font-bold text-blue-600 dark:text-blue-400">
                {@threat_analytics.threat_correlation.correlation_speed}ms
              </div>
              <div class="text-sm text-gray-500 dark:text-gray-400">Avg Speed</div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Reusable metric card component
  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white shadow-lg rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
      <div class="p-6">
        <div class="flex items-center justify-between">
          <div>
            <p class="text-sm font-medium text-gray-500 dark:text-gray-400">{@title}</p>
            <p class="text-2xl font-bold text-gray-900 dark:text-white">{@value}</p>
            <%= if Map.get(assigns, :trend) do %>
              <div class={[
                "flex items-center text-sm",
                @trend.direction == :up && "text-green-600",
                @trend.direction == :down && "text-red-600"
              ]}>
                <span class="mr-1">
                  {if @trend.direction == :up, do: "↗️", else: "↘️"}
                </span>
                {abs(@trend.value)}%
              </div>
            <% end %>
          </div>
          <div class="text-3xl">
            {@icon}
          </div>
        </div>
      </div>
    </div>
    """
  end
end
