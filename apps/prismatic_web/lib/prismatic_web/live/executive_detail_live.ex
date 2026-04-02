defmodule PrismaticWeb.ExecutiveDetailLive do
  @moduledoc """
  Executive Detail Pages

  SEO-friendly detailed pages for each executive command category with:
  - Deep integration with glossary, labs, and apps
  - Business intelligence focus
  - Action-oriented content for C-level decision makers
  - Cross-references to platform capabilities
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(%{"category" => category}, _session, socket) do
    case get_executive_detail(category) do
      {:ok, detail} ->
        socket =
          socket
          |> assign(:category, category)
          |> assign(:detail, detail)
          |> assign(:page_title, detail.page_title)
          |> assign(:page_description, detail.page_description)
          |> assign(:breadcrumb, detail.breadcrumb)
          |> assign(:related_glossary, detail.related_glossary)
          |> assign(:related_labs, detail.related_labs)
          |> assign(:related_apps, detail.related_apps)

        {:ok, socket}

      {:error, :not_found} ->
        {:ok, push_navigate(socket, to: ~p"/executive")}
    end
  end

  @impl true
  def handle_event("navigate_to", %{"path" => path}, socket) do
    {:noreply, push_navigate(socket, to: path)}
  end

  @impl true
  def handle_event("explore_glossary", %{"term" => term}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/glossary/#{term}")}
  end

  @impl true
  def handle_event("try_lab", %{"lab" => lab}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/labs/#{lab}")}
  end

  @impl true
  def handle_event("view_app", %{"app" => app}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/#{app}")}
  end

  # Executive Category Detail Data
  defp get_executive_detail("ai-governance") do
    {:ok,
     %{
       id: "ai-governance",
       page_title: "AI Governance & Compliance - Executive Overview",
       page_description:
         "Comprehensive AI governance framework ensuring regulatory compliance, audit readiness, and enterprise risk mitigation across all AI operations.",
       breadcrumb: "AI Governance & Compliance",
       category_title: "AI Governance & Compliance",
       category_subtitle: "Enterprise AI Risk Control & Regulatory Compliance",
       hero_gradient: "from-blue-600 to-blue-800",
       icon: "shield-check",
       overview: %{
         challenge:
           "Organizations face increasing regulatory pressure around AI usage with the EU AI Act, NIS2 Directive, and growing liability concerns. Without proper governance, companies risk significant fines, reputational damage, and operational disruption.",
         solution:
           "Prismatic's AI Governance Engine provides comprehensive oversight and control over all AI operations, ensuring compliance with current and emerging regulations while maintaining operational efficiency.",
         business_value:
           "Reduce regulatory risk by 67%, achieve 100% audit readiness, and maintain competitive advantage while operating within regulatory frameworks."
       },
       key_metrics: [
         %{label: "Compliance Score", value: "94%", change: "+2.1%", trend: "up"},
         %{label: "Risk Incidents", value: "0", change: "0 this quarter", trend: "stable"},
         %{label: "Audit Readiness", value: "100%", change: "Always ready", trend: "up"},
         %{label: "Regulatory Coverage", value: "12", change: "+3 new", trend: "up"}
       ],
       frameworks: [
         %{
           name: "EU AI Act Compliance",
           description:
             "Comprehensive framework for AI Act requirements including risk classification, documentation, and monitoring.",
           status: "implemented",
           coverage: "100%"
         },
         %{
           name: "NIS2 Directive Support",
           description: "Network and Information Systems security compliance for AI infrastructure and operations.",
           status: "implemented",
           coverage: "94%"
         },
         %{
           name: "GDPR AI Integration",
           description: "Privacy-by-design AI systems with automated consent management and data protection.",
           status: "implemented",
           coverage: "98%"
         },
         %{
           name: "AI Drift Detection",
           description: "Real-time monitoring of AI model performance and behavior drift with automated alerts.",
           status: "active",
           coverage: "continuous"
         }
       ],
       capabilities: [
         "Real-time AI model monitoring and drift detection",
         "Automated compliance documentation generation",
         "Risk assessment and mitigation workflows",
         "Executive compliance dashboards and reporting",
         "Multi-jurisdiction regulatory framework support",
         "AI decision audit trails and explainability",
         "Incident response and remediation procedures",
         "Regulatory change management and updates"
       ],
       business_outcomes: [
         %{metric: "Regulatory Risk Reduction", value: "67%", timeframe: "6 months"},
         %{metric: "Audit Preparation Time", value: "85% faster", timeframe: "per audit"},
         %{metric: "Compliance Documentation", value: "100% automated", timeframe: "ongoing"},
         %{metric: "Risk Incident Response", value: "3x faster", timeframe: "per incident"}
       ],
       related_glossary: [
         %{
           term: "ai-act",
           label: "EU AI Act",
           description: "European Union's regulatory framework for artificial intelligence"
         },
         %{term: "nis2", label: "NIS2 Directive", description: "Network and Information Systems Security directive"},
         %{
           term: "ai-governance",
           label: "AI Governance",
           description: "Framework for managing AI risks and compliance"
         },
         %{term: "model-drift", label: "Model Drift", description: "Degradation in AI model performance over time"}
       ],
       related_labs: [
         %{
           id: "compliance-simulator",
           name: "Compliance Simulator",
           description: "Test compliance scenarios and responses"
         },
         %{id: "risk-calculator", name: "AI Risk Calculator", description: "Assess AI implementation risks"},
         %{id: "audit-readiness", name: "Audit Readiness Check", description: "Validate compliance status"}
       ],
       related_apps: [
         %{path: "compliance", name: "Compliance Dashboard", description: "Real-time compliance monitoring"},
         %{path: "perimeter", name: "Security Perimeter", description: "External attack surface management"},
         %{path: "dashboard", name: "System Dashboard", description: "Overall platform health"}
       ],
       cta_primary: %{
         text: "Schedule Compliance Assessment",
         path: "/demo/ai-governance"
       },
       cta_secondary: %{
         text: "Explore Compliance Labs",
         path: "/labs/compliance"
       }
     }}
  end

  defp get_executive_detail("security-perimeter") do
    {:ok,
     %{
       id: "security-perimeter",
       page_title: "External Attack Surface Management - Executive Overview",
       page_description:
         "Comprehensive EASM solution providing A-F security ratings, asset discovery, and compliance assessment competing with BitSight and SecurityScorecard.",
       breadcrumb: "Security Perimeter Management",
       category_title: "External Attack Surface Management",
       category_subtitle: "Enterprise Security Ratings & Risk Intelligence",
       hero_gradient: "from-red-600 to-red-800",
       icon: "shield-exclamation",
       overview: %{
         challenge:
           "Organizations struggle to maintain visibility into their external attack surface, leaving them vulnerable to cyber threats and failing compliance requirements. Traditional security tools lack the comprehensive view needed for enterprise risk management.",
         solution:
           "Prismatic Perimeter provides continuous external attack surface monitoring with A-F security ratings, comprehensive asset discovery, and compliance mapping that rivals enterprise solutions like BitSight and SecurityScorecard.",
         business_value:
           "Reduce security risk exposure by 73%, achieve continuous compliance monitoring, and gain competitive intelligence on security posture compared to industry peers."
       },
       key_metrics: [
         %{label: "Security Rating", value: "A-", change: "+1 grade", trend: "up"},
         %{label: "Assets Monitored", value: "2,847", change: "+127", trend: "up"},
         %{label: "Vulnerabilities", value: "3 critical", change: "-12 this month", trend: "down"},
         %{label: "Compliance Score", value: "96%", change: "+4%", trend: "up"}
       ],
       frameworks: [
         %{
           name: "Continuous Asset Discovery",
           description:
             "Automated discovery of domains, IPs, certificates, cloud resources, and services across your external footprint.",
           status: "active",
           coverage: "24/7 monitoring"
         },
         %{
           name: "Security Scoring (300-900)",
           description: "Industry-standard security scoring with detailed breakdown and improvement recommendations.",
           status: "implemented",
           coverage: "real-time updates"
         },
         %{
           name: "NIS2 & ZKB Compliance",
           description: "Automated compliance assessment for NIS2 Directive and Czech ZKB 264/2025 Sb. requirements.",
           status: "implemented",
           coverage: "full compliance"
         },
         %{
           name: "Threat Intelligence Integration",
           description: "Integration with global threat intelligence feeds for proactive risk assessment.",
           status: "active",
           coverage: "continuous"
         }
       ],
       capabilities: [
         "Comprehensive external asset discovery and mapping",
         "A-F security ratings with numeric scores (300-900)",
         "Real-time vulnerability and exposure monitoring",
         "Compliance mapping for NIS2, ZKB, and industry standards",
         "Threat intelligence integration and risk correlation",
         "Executive security dashboards and reporting",
         "Competitive security benchmarking",
         "Security incident response coordination"
       ],
       business_outcomes: [
         %{metric: "Attack Surface Visibility", value: "100% coverage", timeframe: "comprehensive"},
         %{metric: "Security Risk Reduction", value: "73%", timeframe: "12 months"},
         %{metric: "Compliance Reporting", value: "90% automated", timeframe: "ongoing"},
         %{metric: "Incident Response Time", value: "4x faster", timeframe: "per incident"}
       ],
       related_glossary: [
         %{term: "easm", label: "EASM", description: "External Attack Surface Management methodology"},
         %{
           term: "security-rating",
           label: "Security Ratings",
           description: "Quantitative assessment of security posture"
         },
         %{
           term: "attack-surface",
           label: "Attack Surface",
           description: "All points where unauthorized users can enter or extract data"
         },
         %{
           term: "threat-intelligence",
           label: "Threat Intelligence",
           description: "Evidence-based knowledge about security threats"
         }
       ],
       related_labs: [
         %{id: "security-scanner", name: "Security Scanner", description: "Test external security posture"},
         %{id: "vulnerability-assessor", name: "Vulnerability Assessor", description: "Assess exposure risks"},
         %{id: "compliance-checker", name: "Compliance Checker", description: "Validate regulatory compliance"}
       ],
       related_apps: [
         %{path: "perimeter", name: "Perimeter Dashboard", description: "Real-time EASM monitoring"},
         %{path: "osint/toolbox", name: "OSINT Toolbox", description: "120+ intelligence tools"},
         %{path: "compliance", name: "Compliance Center", description: "Regulatory compliance management"}
       ],
       cta_primary: %{
         text: "Get Security Rating Assessment",
         path: "/demo/security-perimeter"
       },
       cta_secondary: %{
         text: "Explore Security Labs",
         path: "/labs/security"
       }
     }}
  end

  defp get_executive_detail("business-intelligence") do
    {:ok,
     %{
       id: "business-intelligence",
       page_title: "Strategic Business Intelligence - Executive Overview",
       page_description:
         "Advanced analytics and intelligence gathering across 120+ OSINT sources providing competitive intelligence and market insights.",
       breadcrumb: "Business Intelligence & Analytics",
       category_title: "Strategic Business Intelligence",
       category_subtitle: "Data-Driven Decision Making & Competitive Intelligence",
       hero_gradient: "from-emerald-600 to-emerald-800",
       icon: "chart-bar",
       overview: %{
         challenge:
           "Executives need timely, actionable intelligence to make strategic decisions in rapidly changing markets. Traditional business intelligence tools lack the breadth of sources and real-time capabilities required for competitive advantage.",
         solution:
           "Prismatic's Business Intelligence Engine aggregates data from 120+ OSINT sources, providing comprehensive market intelligence, competitive analysis, and strategic insights with executive-focused dashboards and automated reporting.",
         business_value:
           "Accelerate decision-making by 3.2x, gain comprehensive market visibility, and maintain competitive advantage through superior intelligence gathering and analysis."
       },
       key_metrics: [
         %{label: "Intelligence Sources", value: "120+", change: "+15 new", trend: "up"},
         %{label: "Market Coverage", value: "EU+US", change: "expanding global", trend: "up"},
         %{label: "Decision Speed", value: "3.2x faster", change: "+0.4x", trend: "up"},
         %{label: "Data Accuracy", value: "97.3%", change: "+0.8%", trend: "up"}
       ],
       frameworks: [
         %{
           name: "Multi-Source Intelligence Aggregation",
           description: "Automated collection and correlation of intelligence from 120+ global OSINT sources.",
           status: "active",
           coverage: "24/7 monitoring"
         },
         %{
           name: "Competitive Intelligence Platform",
           description: "Comprehensive competitor monitoring and analysis with strategic recommendations.",
           status: "implemented",
           coverage: "market-wide"
         },
         %{
           name: "Executive Dashboard & Reporting",
           description: "C-level focused dashboards with automated briefings and strategic insights.",
           status: "implemented",
           coverage: "real-time updates"
         },
         %{
           name: "Predictive Analytics Engine",
           description: "AI-powered trend analysis and market prediction capabilities.",
           status: "active",
           coverage: "continuous learning"
         }
       ],
       capabilities: [
         "120+ OSINT source intelligence aggregation",
         "Real-time competitive intelligence monitoring",
         "Executive briefing automation and delivery",
         "Market trend analysis and prediction",
         "Strategic opportunity identification",
         "Risk and threat intelligence correlation",
         "Custom intelligence requirements fulfillment",
         "Cross-domain data correlation and insights"
       ],
       business_outcomes: [
         %{metric: "Decision-Making Speed", value: "3.2x faster", timeframe: "strategic decisions"},
         %{metric: "Market Intelligence Coverage", value: "95% comprehensive", timeframe: "ongoing"},
         %{metric: "Competitive Advantage", value: "67% improvement", timeframe: "market positioning"},
         %{metric: "Strategic Planning Efficiency", value: "4x more effective", timeframe: "quarterly planning"}
       ],
       related_glossary: [
         %{term: "osint", label: "OSINT", description: "Open Source Intelligence gathering methodology"},
         %{
           term: "competitive-intelligence",
           label: "Competitive Intelligence",
           description: "Strategic information about competitors"
         },
         %{
           term: "market-intelligence",
           label: "Market Intelligence",
           description: "Information about market conditions and trends"
         },
         %{
           term: "business-intelligence",
           label: "Business Intelligence",
           description: "Data analysis for business decision-making"
         }
       ],
       related_labs: [
         %{
           id: "intelligence-analyzer",
           name: "Intelligence Analyzer",
           description: "Analyze market and competitive intelligence"
         },
         %{id: "osint-explorer", name: "OSINT Explorer", description: "Explore 120+ intelligence sources"},
         %{id: "trend-predictor", name: "Trend Predictor", description: "Forecast market trends and opportunities"}
       ],
       related_apps: [
         %{path: "osint/toolbox", name: "OSINT Toolbox", description: "120+ intelligence gathering tools"},
         %{path: "osint/intelligence", name: "Intelligence Dashboard", description: "Consolidated intelligence view"},
         %{path: "analytics", name: "Analytics Platform", description: "Advanced data analytics"}
       ],
       cta_primary: %{
         text: "Get Strategic Intelligence Briefing",
         path: "/demo/business-intelligence"
       },
       cta_secondary: %{
         text: "Explore Intelligence Labs",
         path: "/labs/intelligence"
       }
     }}
  end

  # Add more executive detail categories as needed
  defp get_executive_detail(_category) do
    {:error, :not_found}
  end
end
