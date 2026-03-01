defmodule PrismaticWeb.Navigation.Registry do
  @moduledoc """
  Supreme Navigation Registry - Single source of truth for all 122 navigation links

  This module maintains a comprehensive registry of all navigation links across:
  - Zola static site (promo site)
  - Phoenix LiveView platform
  - External API endpoints

  Used by comprehensive navigation testing system to ensure 100% link integrity.
  """

  @type link_entry :: %{
          group: String.t(),
          text: String.t(),
          href: String.t(),
          system: :zola | :liveview | :external,
          auth: :required | :optional | :none,
          expected_status: non_neg_integer() | [non_neg_integer()],
          performance_limit_ms: non_neg_integer(),
          tags: [atom()]
        }

  @type link_system :: :zola | :liveview | :external | :all

  @doc "All navigation links across the platform"
  @spec all_links() :: [link_entry()]
  def all_links do
    zola_static_links() ++ liveview_platform_links() ++ external_api_links()
  end

  @doc "Links for a specific system"
  @spec by_system(link_system()) :: [link_entry()]
  def by_system(:all), do: all_links()
  def by_system(:zola), do: zola_static_links()
  def by_system(:liveview), do: liveview_platform_links()
  def by_system(:external), do: external_api_links()

  @doc "Total count of navigation links"
  @spec total_count() :: non_neg_integer()
  def total_count, do: length(all_links())

  @doc "Count by system"
  @spec count_by_system() :: %{atom() => non_neg_integer()}
  def count_by_system do
    %{
      zola: length(zola_static_links()),
      liveview: length(liveview_platform_links()),
      external: length(external_api_links()),
      total: total_count()
    }
  end

  @doc "Links requiring authentication"
  @spec authenticated_links() :: [link_entry()]
  def authenticated_links do
    Enum.filter(all_links(), &(&1.auth == :required))
  end

  @doc "Critical performance links (sub-100ms)"
  @spec critical_performance_links() :: [link_entry()]
  def critical_performance_links do
    Enum.filter(all_links(), &(&1.performance_limit_ms < 100))
  end

  # ============================================================================
  # ZOLA STATIC SITE NAVIGATION LINKS (Promo Site)
  # ============================================================================

  # Zola static site navigation links from promo site navbar
  @spec zola_static_links() :: [link_entry()]
  defp zola_static_links do
    [
      # Platform Dropdown (7 links)
      %{
        group: "Platform",
        text: "Due Diligence",
        href: "/dd/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :platform, :dd]
      },
      %{
        group: "Platform",
        text: "OSINT Sources",
        href: "/osint/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :platform, :osint]
      },
      %{
        group: "Platform",
        text: "Labs",
        href: "/lab/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :platform, :labs]
      },
      %{
        group: "Platform",
        text: "Agents",
        href: "/agents/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :platform, :agents]
      },
      %{
        group: "Platform",
        text: "Apps",
        href: "/apps/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :platform, :apps]
      },
      %{
        group: "Platform",
        text: "Applications",
        href: "/applications/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :platform, :applications]
      },
      %{
        group: "Platform",
        text: "Hub",
        href: "/hub/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :platform, :hub]
      },

      # Developers Dropdown (8 links)
      %{
        group: "Developers",
        text: "Developer Portal",
        href: "/developers/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :developers, :portal]
      },
      %{
        group: "Developers",
        text: "SDK",
        href: "/developers/sdk/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :developers, :sdk]
      },
      %{
        group: "Developers",
        text: "API Reference",
        href: "/api/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :developers, :api]
      },
      %{
        group: "Developers",
        text: "Commands Registry",
        href: "/commands/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :developers, :commands]
      },
      %{
        group: "Developers",
        text: "Agent Registry",
        href: "/registry/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :developers, :registry]
      },
      %{
        group: "Developers",
        text: "Plugin Kit",
        href: "/developers/plugins/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :developers, :plugins]
      },
      %{
        group: "Developers",
        text: "UI Components",
        href: "/developers/ui-components/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :developers, :ui]
      },
      %{
        group: "Developers",
        text: "Community",
        href: "/developers/community/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :developers, :community]
      },

      # Learn Dropdown (7 links)
      %{
        group: "Learn",
        text: "Academy",
        href: "/academy/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :learn, :academy]
      },
      %{
        group: "Learn",
        text: "Capabilities",
        href: "/capabilities/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :learn, :capabilities]
      },
      %{
        group: "Learn",
        text: "Architecture",
        href: "/architecture/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :learn, :architecture]
      },
      %{
        group: "Learn",
        text: "Technologies",
        href: "/technologies/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :learn, :technologies]
      },
      %{
        group: "Learn",
        text: "Glossary",
        href: "/glossary/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :learn, :glossary]
      },
      %{
        group: "Learn",
        text: "Blog",
        href: "/blog",
        system: :phoenix,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :learn, :blog]
      },
      %{
        group: "Learn",
        text: "FAQ",
        href: "/faq/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :learn, :faq]
      },

      # Company Dropdown (7 links)
      %{
        group: "Company",
        text: "Executive",
        href: "/executive/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :company, :executive]
      },
      %{
        group: "Company",
        text: "Color Teams",
        href: "/teams/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :company, :teams]
      },
      %{
        group: "Company",
        text: "Meet the Creator",
        href: "/about/author/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :company, :author]
      },
      %{
        group: "Company",
        text: "For Executives",
        href: "/about/for-executives/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :company, :executives]
      },
      %{
        group: "Company",
        text: "For Architects",
        href: "/about/for-architects/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :company, :architects]
      },
      %{
        group: "Company",
        text: "For Developers",
        href: "/about/for-developers/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :company, :developers]
      },
      %{
        group: "Company",
        text: "For Security",
        href: "/about/for-security/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:navbar, :company, :security]
      },

      # Sidebar Quick Links (8 links)
      %{
        group: "Sidebar",
        text: "Teams",
        href: "/teams/",
        system: :zola,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:sidebar, :quick_links, :teams]
      }
    ]
  end

  # ============================================================================
  # PHOENIX LIVEVIEW PLATFORM LINKS
  # ============================================================================

  # Phoenix LiveView platform navigation links
  @spec liveview_platform_links() :: [link_entry()]
  defp liveview_platform_links do
    [
      # Main Dashboard Links
      %{
        group: "Dashboard",
        text: "Main Dashboard",
        href: "/hub/dashboard",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:main, :dashboard, :critical]
      },
      %{
        group: "Dashboard",
        text: "Home",
        href: "/",
        system: :liveview,
        auth: :optional,
        expected_status: 200,
        performance_limit_ms: 100,
        tags: [:main, :home, :critical]
      },

      # Intelligence Section (12 OSINT sub-items)
      %{
        group: "Intelligence",
        text: "OSINT Hub",
        href: "/hub/osint",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :hub]
      },
      %{
        group: "Intelligence",
        text: "OSINT Analyze",
        href: "/hub/osint/analyze",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :analyze]
      },
      %{
        group: "Intelligence",
        text: "OSINT Cases",
        href: "/hub/osint/cases",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :cases]
      },
      %{
        group: "Intelligence",
        text: "OSINT Investigations",
        href: "/hub/osint/investigations",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :investigations]
      },
      %{
        group: "Intelligence",
        text: "OSINT Email",
        href: "/hub/osint/email",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :email]
      },
      %{
        group: "Intelligence",
        text: "OSINT Reports",
        href: "/hub/osint/reports",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :reports]
      },
      %{
        group: "Intelligence",
        text: "OSINT Graph",
        href: "/hub/osint/graph",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :graph]
      },
      %{
        group: "Intelligence",
        text: "OSINT Toolbox",
        href: "/hub/osint/toolbox",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :toolbox]
      },
      %{
        group: "Intelligence",
        text: "OSINT EU Providers",
        href: "/hub/osint/eu-providers",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :eu]
      },
      %{
        group: "Intelligence",
        text: "Google Hacking",
        href: "/hub/osint/google-dorks",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :google]
      },
      %{
        group: "Intelligence",
        text: "Breach Intelligence",
        href: "/hub/osint/breach",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :breach]
      },
      %{
        group: "Intelligence",
        text: "Darkweb Intelligence",
        href: "/hub/osint/darkweb",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:intelligence, :osint, :darkweb]
      },

      # Due Diligence Platform (7 links)
      %{
        group: "DD Platform",
        text: "DD Overview",
        href: "/hub/dd",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:dd, :overview]
      },
      %{
        group: "DD Platform",
        text: "DD Investigate",
        href: "/hub/dd/investigate",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:dd, :investigate]
      },
      %{
        group: "DD Platform",
        text: "DD Cases",
        href: "/hub/dd/cases",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:dd, :cases]
      },
      %{
        group: "DD Platform",
        text: "DD Entities",
        href: "/hub/dd/entities",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:dd, :entities]
      },
      %{
        group: "DD Platform",
        text: "DD Graph",
        href: "/hub/dd/graph",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:dd, :graph]
      },
      %{
        group: "DD Platform",
        text: "DD Pipeline",
        href: "/hub/dd/pipeline",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:dd, :pipeline]
      },
      %{
        group: "DD Platform",
        text: "DD Bulk Operations",
        href: "/hub/dd/bulk",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:dd, :bulk]
      },

      # Investigations
      %{
        group: "Investigations",
        text: "Investigations Hub",
        href: "/hub/investigations",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:investigations, :hub]
      },

      # Learning Section (8 links)
      %{
        group: "Learning",
        text: "Academy Dashboard",
        href: "/hub/academy",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:learning, :academy, :dashboard]
      },
      %{
        group: "Learning",
        text: "Academy Cases",
        href: "/hub/academy/cases",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:learning, :academy, :cases]
      },
      %{
        group: "Learning",
        text: "Crisis Lab Alpha",
        href: "/crisis/alpha",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:learning, :crisis, :alpha]
      },
      %{
        group: "Learning",
        text: "Crisis Lab Beta",
        href: "/crisis/beta",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:learning, :crisis, :beta]
      },
      %{
        group: "Learning",
        text: "Crisis Lab Gamma",
        href: "/crisis/gamma",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:learning, :crisis, :gamma]
      },
      %{
        group: "Learning",
        text: "Interactive Labs",
        href: "/hub/labs",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:learning, :labs, :interactive]
      },
      %{
        group: "Learning",
        text: "Glossary Dashboard",
        href: "/hub/glossary",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:learning, :glossary]
      },
      %{
        group: "Learning",
        text: "Prompts Library",
        href: "/hub/prompts",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:learning, :prompts]
      },

      # Security Section (4 links)
      %{
        group: "Security",
        text: "Perimeter Dashboard",
        href: "/hub/perimeter",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:security, :perimeter, :dashboard]
      },
      %{
        group: "Security",
        text: "Perimeter Assets",
        href: "/hub/perimeter/assets",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:security, :perimeter, :assets]
      },
      %{
        group: "Security",
        text: "Perimeter Compliance",
        href: "/hub/perimeter/compliance",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:security, :perimeter, :compliance]
      },
      %{
        group: "Security",
        text: "Perimeter EASM",
        href: "/hub/perimeter/easm",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:security, :perimeter, :easm]
      },

      # Platform Section (7 links)
      %{
        group: "Platform",
        text: "Agents Registry",
        href: "/hub/agents",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:platform, :agents, :registry]
      },
      %{
        group: "Platform",
        text: "Kernel Dashboard",
        href: "/hub/kernel",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:platform, :kernel, :dashboard]
      },
      %{
        group: "Platform",
        text: "MCP Integration",
        href: "/hub/mcp",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:platform, :mcp, :integration]
      },
      %{
        group: "Platform",
        text: "Blackboard System",
        href: "/hub/blackboard",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:platform, :blackboard]
      },
      %{
        group: "Platform",
        text: "Analytics Dashboard",
        href: "/hub/analytics",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:platform, :analytics]
      },
      %{
        group: "Platform",
        text: "Commit Analyzer",
        href: "/hub/commits",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:platform, :commits, :analyzer]
      },
      %{
        group: "Platform",
        text: "API Gateway",
        href: "/hub/api",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:platform, :api, :gateway]
      },

      # Tools Section (3 links)
      %{
        group: "Tools",
        text: "LLM Hub",
        href: "/hub/llm",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:tools, :llm, :hub]
      },
      %{
        group: "Tools",
        text: "Prompt IDE",
        href: "/hub/prompts",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:tools, :prompts, :ide]
      },
      %{
        group: "Tools",
        text: "Code IDE",
        href: "/hub/ide",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:tools, :code, :ide]
      },

      # Monitoring Section (4 links)
      %{
        group: "Monitoring",
        text: "Health Dashboard",
        href: "/hub/health-dashboard",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:monitoring, :health, :dashboard]
      },
      %{
        group: "Monitoring",
        text: "System Observability",
        href: "/hub/observability",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:monitoring, :observability]
      },
      %{
        group: "Monitoring",
        text: "Telemetry Hub",
        href: "/hub/telemetry",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:monitoring, :telemetry, :hub]
      },
      %{
        group: "Monitoring",
        text: "Command Center",
        href: "/hub/system/command-center",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:monitoring, :command_center]
      },

      # Operations Section (6 links)
      %{
        group: "Operations",
        text: "Ops Center",
        href: "/hub/ops",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:operations, :center]
      },
      %{
        group: "Operations",
        text: "Mycelial Dashboard",
        href: "/hub/mycelial/dashboard",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:operations, :mycelial, :dashboard]
      },
      %{
        group: "Operations",
        text: "Mycelial Network",
        href: "/hub/mycelial/network",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:operations, :mycelial, :network]
      },
      %{
        group: "Operations",
        text: "Mycelial Living",
        href: "/hub/mycelial/living",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:operations, :mycelial, :living]
      },
      %{
        group: "Operations",
        text: "AutoEvolve",
        href: "/hub/autoevolve",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:operations, :autoevolve]
      },
      %{
        group: "Operations",
        text: "AutoHeal",
        href: "/hub/autoheal",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:operations, :autoheal]
      },

      # Admin Section (5 links)
      %{
        group: "Admin",
        text: "System Health",
        href: "/hub/system/health",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:admin, :system, :health]
      },
      %{
        group: "Admin",
        text: "Database Performance",
        href: "/hub/database/performance",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:admin, :database, :performance]
      },
      %{
        group: "Admin",
        text: "Storage Adapters",
        href: "/hub/adapters",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:admin, :adapters]
      },
      %{
        group: "Admin",
        text: "Routes Diagnostics",
        href: "/hub/kernel/routes",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:admin, :routes, :diagnostics]
      },
      %{
        group: "Admin",
        text: "Kernel Settings",
        href: "/hub/kernel/settings",
        system: :liveview,
        auth: :required,
        expected_status: 200,
        performance_limit_ms: 150,
        tags: [:admin, :kernel, :settings]
      }
    ]
  end

  # ============================================================================
  # EXTERNAL API ENDPOINTS
  # ============================================================================

  # External API and health check endpoints
  @spec external_api_links() :: [link_entry()]
  defp external_api_links do
    [
      # Primary API Gateway (port 4004)
      %{
        group: "API Gateway",
        text: "Health Check",
        href: "http://localhost:4004/api/v1/health",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 50,
        tags: [:api, :health, :critical]
      },
      %{
        group: "API Gateway",
        text: "Endpoints List",
        href: "http://localhost:4004/api/v1/endpoints",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 100,
        tags: [:api, :endpoints]
      },
      %{
        group: "API Gateway",
        text: "OpenAPI Spec",
        href: "http://localhost:4004/api/openapi",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 100,
        tags: [:api, :openapi, :spec]
      },
      %{
        group: "API Gateway",
        text: "Swagger UI",
        href: "http://localhost:4004/api/swaggerui",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:api, :swagger, :ui]
      },

      # Platform App Health Checks
      %{
        group: "Health Checks",
        text: "Main Platform Health",
        href: "http://localhost:4000/health/live",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 50,
        tags: [:health, :platform, :critical]
      },
      %{
        group: "Health Checks",
        text: "Platform Readiness",
        href: "http://localhost:4000/health/ready",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 100,
        tags: [:health, :platform, :readiness]
      },
      %{
        group: "Health Checks",
        text: "Telemetry Endpoint",
        href: "http://localhost:4000/telemetry",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 100,
        tags: [:health, :telemetry]
      },

      # External Service Links (Production) - URLs built from environment variables
      %{
        group: "Production",
        text: "Production Health",
        href: build_fly_url("prismatic-prod", "/health/live"),
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:production, :health, :critical]
      },
      %{
        group: "Production",
        text: "Staging Health",
        href: build_fly_url("prismatic-staging", "/health/live"),
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 250,
        tags: [:staging, :health]
      },

      # GitHub/GitLab Integration
      %{
        group: "External",
        text: "GitHub Repository",
        href: "https://github.com/korczis/prismatic-platform",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 1000,
        tags: [:external, :github]
      },
      %{
        group: "External",
        text: "GitLab Repository",
        href: "https://gitlab.com/korczis/prismatic-platform",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 1000,
        tags: [:external, :gitlab]
      },
      %{
        group: "External",
        text: "LinkedIn Profile",
        href: "https://linkedin.com/in/korczis",
        system: :external,
        auth: :none,
        expected_status: 200,
        performance_limit_ms: 1000,
        tags: [:external, :linkedin]
      }
    ]
  end

  @doc false
  defp build_fly_url(default_app_name, path) do
    app_name = System.get_env("FLY_APP_NAME", default_app_name)
    "https://#{app_name}.fly.dev#{path}"
  end
end
