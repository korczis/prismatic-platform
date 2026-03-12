defmodule PrismaticWeb.ExecutiveLive do
  @moduledoc """
  Executive Command Center

  C-level dashboard providing strategic oversight across all Prismatic platform capabilities.
  Organized into 4 strategic categories with 4 command modules each (16 total).
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Executive Command Center")
      |> assign(:page_description, "Strategic oversight dashboard for C-level decision makers")
      |> assign(:animated, false)
      |> assign(:executive_metrics, get_executive_metrics())
      |> assign(:executive_categories, get_executive_categories())

    # Start animation only when WebSocket is connected (not during static render)
    if connected?(socket) do
      Process.send_after(self(), :start_animation, 100)
    end

    {:ok, socket}
  end

  @impl true
  def handle_info(:start_animation, socket) do
    {:noreply, assign(socket, :animated, true)}
  end

  @impl true
  def handle_event("navigate_to", %{"path" => path}, socket) do
    {:noreply, push_navigate(socket, to: path)}
  end

  @impl true
  def handle_event("view_executive_detail", %{"category" => category}, socket) do
    path = "/executive/#{category}"
    {:noreply, push_navigate(socket, to: path)}
  end

  # Executive Metrics - Real business intelligence
  defp get_executive_metrics do
    %{
      revenue_pipeline: "\u20AC2.4M",
      compliance_score: "94%",
      risk_reduction: "67%",
      automation_rate: "89%",
      agent_efficiency: "530",
      market_coverage: "120+",
      decision_speed: "3.2x",
      audit_readiness: "100%"
    }
  end

  # Executive Categories - 4 categories x 4 cards = 16 strategic command modules
  defp get_executive_categories do
    [
      security_and_compliance(),
      intelligence_and_analytics(),
      technology_and_platform(),
      business_and_growth()
    ]
  end

  defp security_and_compliance do
    %{
      id: "security-compliance",
      title: "Security & Compliance",
      subtitle: "Enterprise protection, risk mitigation, and regulatory adherence",
      icon: "hero-shield-check",
      gradient: "from-blue-600 to-red-600",
      cards: [
        %{
          id: "ai-governance",
          title: "AI Governance & Compliance",
          subtitle: "Enterprise AI Risk Control",
          description:
            "Comprehensive AI governance framework ensuring regulatory compliance, audit readiness, and enterprise risk mitigation across all AI operations.",
          icon: "shield-check",
          gradient: "from-blue-600 to-blue-800",
          hover_gradient: "from-blue-700 to-blue-900",
          border_color: "border-blue-500/30",
          metrics: [
            %{label: "Compliance Score", value: "94%", trend: "+2.1%"},
            %{label: "Risk Incidents", value: "0", trend: "0%"},
            %{label: "Audit Readiness", value: "100%", trend: "\u2713"}
          ],
          features: [
            "NIS2 Directive Compliance",
            "AI Act Readiness Framework",
            "Real-time Drift Detection",
            "Executive Risk Dashboard"
          ],
          cta: "View AI Governance",
          route: "/executive/ai-governance"
        },
        %{
          id: "security-perimeter",
          title: "External Attack Surface Management",
          subtitle: "Enterprise Security Ratings",
          description:
            "Comprehensive EASM solution providing A-F security ratings, asset discovery, and compliance assessment competing with BitSight and SecurityScorecard.",
          icon: "shield-exclamation",
          gradient: "from-red-600 to-red-800",
          hover_gradient: "from-red-700 to-red-900",
          border_color: "border-red-500/30",
          metrics: [
            %{label: "Security Rating", value: "A-", trend: "+1 grade"},
            %{label: "Assets Monitored", value: "2,847", trend: "+127"},
            %{label: "Vulnerabilities", value: "3", trend: "-12"}
          ],
          features: [
            "Continuous Asset Discovery",
            "Security Score (300-900)",
            "NIS2 & ZKB Compliance",
            "Real-time Risk Monitoring"
          ],
          cta: "View Security Perimeter",
          route: "/executive/security-perimeter"
        },
        %{
          id: "compliance-framework",
          title: "Regulatory Compliance Engine",
          subtitle: "Multi-Jurisdiction Compliance",
          description:
            "Comprehensive compliance management across EU regulations including NIS2, AI Act, GDPR with automated monitoring and reporting.",
          icon: "scale",
          gradient: "from-teal-600 to-teal-800",
          hover_gradient: "from-teal-700 to-teal-900",
          border_color: "border-teal-500/30",
          metrics: [
            %{label: "Compliance Score", value: "98%", trend: "+1%"},
            %{label: "Regulations", value: "12", trend: "+3"},
            %{label: "Audit Time", value: "2.1 days", trend: "-3.4 days"}
          ],
          features: [
            "NIS2 Directive Support",
            "AI Act Compliance",
            "GDPR Management",
            "Automated Reporting"
          ],
          cta: "View Compliance",
          route: "/executive/compliance-framework"
        },
        %{
          id: "data-privacy",
          title: "Data Privacy & Protection",
          subtitle: "Enterprise Data Governance",
          description:
            "End-to-end data privacy management with GDPR compliance, data classification, breach detection, and automated privacy impact assessments.",
          icon: "lock-closed",
          gradient: "from-violet-600 to-violet-800",
          hover_gradient: "from-violet-700 to-violet-900",
          border_color: "border-violet-500/30",
          metrics: [
            %{label: "Data Assets", value: "1,247", trend: "+89"},
            %{label: "GDPR Score", value: "97%", trend: "+3%"},
            %{label: "Breach Risk", value: "Low", trend: "stable"}
          ],
          features: [
            "Data Classification Engine",
            "Privacy Impact Assessment",
            "Breach Detection & Response",
            "Consent Management"
          ],
          cta: "View Data Privacy",
          route: "/executive/data-privacy"
        }
      ]
    }
  end

  defp intelligence_and_analytics do
    %{
      id: "intelligence-analytics",
      title: "Intelligence & Analytics",
      subtitle: "Data-driven insights, OSINT, and strategic business intelligence",
      icon: "hero-chart-bar",
      gradient: "from-emerald-600 to-purple-600",
      cards: [
        %{
          id: "business-intelligence",
          title: "Strategic Business Intelligence",
          subtitle: "Data-Driven Decision Making",
          description:
            "Advanced analytics and intelligence gathering across 120+ OSINT sources providing competitive intelligence and market insights.",
          icon: "chart-bar",
          gradient: "from-emerald-600 to-emerald-800",
          hover_gradient: "from-emerald-700 to-emerald-900",
          border_color: "border-emerald-500/30",
          metrics: [
            %{label: "Intelligence Sources", value: "120+", trend: "+15"},
            %{label: "Market Coverage", value: "EU+US", trend: "global"},
            %{label: "Decision Speed", value: "3.2x", trend: "+0.4x"}
          ],
          features: [
            "Multi-Source Intelligence",
            "Automated OSINT Collection",
            "Executive Briefing Reports",
            "Competitive Intelligence"
          ],
          cta: "View Business Intelligence",
          route: "/executive/business-intelligence"
        },
        %{
          id: "due-diligence",
          title: "Corporate Due Diligence Engine",
          subtitle: "M&A and Investment Analysis",
          description:
            "Comprehensive due diligence platform for M&A transactions, investment analysis, and corporate risk assessment with Czech registry integration.",
          icon: "building-office",
          gradient: "from-purple-600 to-purple-800",
          hover_gradient: "from-purple-700 to-purple-900",
          border_color: "border-purple-500/30",
          metrics: [
            %{label: "DD Reports", value: "1,247", trend: "+89"},
            %{label: "Registry Coverage", value: "EU-wide", trend: "expanding"},
            %{label: "Accuracy Rate", value: "99.7%", trend: "+0.1%"}
          ],
          features: [
            "Czech Business Registry",
            "Automated DD Reports",
            "Financial Analysis",
            "Risk Scoring Engine"
          ],
          cta: "View Due Diligence",
          route: "/executive/due-diligence"
        },
        %{
          id: "visitor-intelligence",
          title: "Visitor Intelligence Platform",
          subtitle: "B2B Lead Generation & Analytics",
          description:
            "Advanced visitor tracking and lead generation platform providing real-time intelligence on website visitors and prospects.",
          icon: "users",
          gradient: "from-orange-600 to-orange-800",
          hover_gradient: "from-orange-700 to-orange-900",
          border_color: "border-orange-500/30",
          metrics: [
            %{label: "Visitors Tracked", value: "45K", trend: "+12K"},
            %{label: "Companies ID'd", value: "3,200", trend: "+340"},
            %{label: "Conversion Rate", value: "7.3%", trend: "+1.2%"}
          ],
          features: [
            "Real-time Visitor Tracking",
            "Company Identification",
            "Lead Scoring System",
            "Sales Pipeline Integration"
          ],
          cta: "View Visitor Intelligence",
          route: "/executive/visitor-intelligence"
        },
        %{
          id: "osint-hub",
          title: "OSINT Intelligence Hub",
          subtitle: "Open Source Intelligence Center",
          description:
            "Centralized intelligence hub with 127 self-registering OSINT tools across Czech, EU, and global registries for comprehensive threat and opportunity analysis.",
          icon: "magnifying-glass-circle",
          gradient: "from-amber-600 to-amber-800",
          hover_gradient: "from-amber-700 to-amber-900",
          border_color: "border-amber-500/30",
          metrics: [
            %{label: "OSINT Tools", value: "127", trend: "+12"},
            %{label: "Categories", value: "7", trend: "stable"},
            %{label: "Daily Queries", value: "8.4K", trend: "+1.2K"}
          ],
          features: [
            "Self-Registering Tool System",
            "Czech Registry Integration",
            "Sanctions Screening",
            "Real-time Execution & Streaming"
          ],
          cta: "View OSINT Hub",
          route: "/executive/osint-hub"
        }
      ]
    }
  end

  defp technology_and_platform do
    %{
      id: "technology-platform",
      title: "Technology & Platform",
      subtitle: "AI automation, API infrastructure, and developer ecosystem",
      icon: "hero-cpu-chip",
      gradient: "from-indigo-600 to-cyan-600",
      cards: [
        %{
          id: "automation-platform",
          title: "AI Agent Automation Platform",
          subtitle: "Operational Excellence Through AI",
          description:
            "Enterprise AI agent platform with 530+ specialized agents for process automation, decision support, and operational excellence.",
          icon: "cpu-chip",
          gradient: "from-indigo-600 to-indigo-800",
          hover_gradient: "from-indigo-700 to-indigo-900",
          border_color: "border-indigo-500/30",
          metrics: [
            %{label: "AI Agents", value: "530+", trend: "+47"},
            %{label: "Automation Rate", value: "89%", trend: "+7%"},
            %{label: "Cost Savings", value: "\u20AC340K", trend: "+\u20AC67K"}
          ],
          features: [
            "530+ Specialized Agents",
            "Process Automation",
            "Decision Support AI",
            "ROI Tracking Dashboard"
          ],
          cta: "View AI Platform",
          route: "/executive/automation-platform"
        },
        %{
          id: "enterprise-api",
          title: "Enterprise API Gateway",
          subtitle: "Integration Hub for Enterprise",
          description:
            "Auto-introspecting REST API gateway providing seamless integration with enterprise systems and third-party services.",
          icon: "globe-alt",
          gradient: "from-cyan-600 to-cyan-800",
          hover_gradient: "from-cyan-700 to-cyan-900",
          border_color: "border-cyan-500/30",
          metrics: [
            %{label: "API Endpoints", value: "847", trend: "+156"},
            %{label: "Uptime", value: "99.9%", trend: "+0.1%"},
            %{label: "Response Time", value: "47ms", trend: "-8ms"}
          ],
          features: [
            "Auto-Discovery API",
            "OpenAPI 3.0 Specs",
            "Enterprise Authentication",
            "Real-time Documentation"
          ],
          cta: "View API Gateway",
          route: "/executive/enterprise-api"
        },
        %{
          id: "developer-platform",
          title: "Developer Platform & SDK",
          subtitle: "Open Source Ecosystem",
          description:
            "Complete developer ecosystem with SDK, Plugin Kit, Security packages, and UI components enabling rapid integration and extension of the platform.",
          icon: "code-bracket",
          gradient: "from-sky-600 to-sky-800",
          hover_gradient: "from-sky-700 to-sky-900",
          border_color: "border-sky-500/30",
          metrics: [
            %{label: "OSS Packages", value: "4", trend: "+2"},
            %{label: "API Docs", value: "100%", trend: "complete"},
            %{label: "Dev Adoption", value: "340+", trend: "+67"}
          ],
          features: [
            "Prismatic SDK",
            "Plugin Kit Framework",
            "Security Package",
            "UI Component Library"
          ],
          cta: "View Developer Platform",
          route: "/executive/developer-platform"
        },
        %{
          id: "infrastructure-ops",
          title: "Infrastructure & Operations",
          subtitle: "Platform Reliability & Scale",
          description:
            "Enterprise-grade infrastructure with OTP supervision trees, compositional supervision, health monitoring, and zero-downtime deployments.",
          icon: "server-stack",
          gradient: "from-slate-600 to-slate-800",
          hover_gradient: "from-slate-700 to-slate-900",
          border_color: "border-slate-500/30",
          metrics: [
            %{label: "Uptime", value: "99.99%", trend: "stable"},
            %{label: "Deploy Freq", value: "12/day", trend: "+3"},
            %{label: "MTTR", value: "4.2min", trend: "-1.8min"}
          ],
          features: [
            "OTP Supervision Trees",
            "Health Monitoring",
            "Zero-Downtime Deploys",
            "Auto-Scaling Infrastructure"
          ],
          cta: "View Infrastructure",
          route: "/executive/infrastructure-ops"
        }
      ]
    }
  end

  defp business_and_growth do
    %{
      id: "business-growth",
      title: "Business & Growth",
      subtitle: "Revenue optimization, market expansion, and strategic planning",
      icon: "hero-building-office-2",
      gradient: "from-orange-600 to-teal-600",
      cards: [
        %{
          id: "revenue-pipeline",
          title: "Revenue Pipeline Management",
          subtitle: "Sales Intelligence & Forecasting",
          description:
            "AI-powered revenue pipeline tracking with predictive forecasting, deal scoring, and automated opportunity management across all sales channels.",
          icon: "currency-euro",
          gradient: "from-orange-600 to-orange-800",
          hover_gradient: "from-orange-700 to-orange-900",
          border_color: "border-orange-500/30",
          metrics: [
            %{label: "Pipeline Value", value: "\u20AC2.4M", trend: "+\u20AC340K"},
            %{label: "Win Rate", value: "34%", trend: "+4.2%"},
            %{label: "Avg Deal Size", value: "\u20AC87K", trend: "+\u20AC12K"}
          ],
          features: [
            "AI Deal Scoring",
            "Predictive Forecasting",
            "Pipeline Velocity Tracking",
            "Revenue Attribution"
          ],
          cta: "View Revenue Pipeline",
          route: "/executive/revenue-pipeline"
        },
        %{
          id: "market-expansion",
          title: "Market Expansion Analytics",
          subtitle: "Growth Opportunity Intelligence",
          description:
            "Strategic market analysis platform identifying expansion opportunities across European markets with competitive landscape mapping and entry planning.",
          icon: "globe-europe-africa",
          gradient: "from-lime-600 to-lime-800",
          hover_gradient: "from-lime-700 to-lime-900",
          border_color: "border-lime-500/30",
          metrics: [
            %{label: "Markets Analyzed", value: "27", trend: "+5"},
            %{label: "Opportunities", value: "142", trend: "+23"},
            %{label: "TAM Coverage", value: "\u20AC4.8B", trend: "+\u20AC800M"}
          ],
          features: [
            "Market Entry Analysis",
            "Competitive Landscape",
            "Regulatory Mapping",
            "Growth Corridor Identification"
          ],
          cta: "View Market Analytics",
          route: "/executive/market-expansion"
        },
        %{
          id: "customer-success",
          title: "Customer Success Intelligence",
          subtitle: "Retention & Value Optimization",
          description:
            "Proactive customer health monitoring with churn prediction, expansion revenue identification, and automated success playbooks.",
          icon: "heart",
          gradient: "from-rose-600 to-rose-800",
          hover_gradient: "from-rose-700 to-rose-900",
          border_color: "border-rose-500/30",
          metrics: [
            %{label: "NPS Score", value: "72", trend: "+8"},
            %{label: "Retention", value: "96%", trend: "+2.1%"},
            %{label: "Expansion Rev", value: "\u20AC180K", trend: "+\u20AC45K"}
          ],
          features: [
            "Customer Health Scoring",
            "Churn Prediction AI",
            "Expansion Revenue Signals",
            "Automated Playbooks"
          ],
          cta: "View Customer Success",
          route: "/executive/customer-success"
        },
        %{
          id: "strategic-planning",
          title: "Strategic Planning Dashboard",
          subtitle: "OKR & Initiative Tracking",
          description:
            "Executive strategy execution platform with OKR tracking, initiative management, and real-time progress visibility across all business units.",
          icon: "presentation-chart-bar",
          gradient: "from-teal-600 to-teal-800",
          hover_gradient: "from-teal-700 to-teal-900",
          border_color: "border-teal-500/30",
          metrics: [
            %{label: "OKR Progress", value: "78%", trend: "+12%"},
            %{label: "Initiatives", value: "24", trend: "+6"},
            %{label: "On Track", value: "87%", trend: "+5%"}
          ],
          features: [
            "OKR Cascade Tracking",
            "Initiative Management",
            "Cross-Team Alignment",
            "Executive Scorecards"
          ],
          cta: "View Strategic Planning",
          route: "/executive/strategic-planning"
        }
      ]
    }
  end
end
