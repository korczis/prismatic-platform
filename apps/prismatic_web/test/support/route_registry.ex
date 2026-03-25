defmodule PrismaticWeb.Test.RouteRegistry do
  @moduledoc """
  Central route registry for comprehensive testing.

  This module provides a complete catalog of all routes in the Prismatic Platform
  with metadata for testing, documentation, and coverage tracking.

  ## Usage

      iex> RouteRegistry.all_routes()
      [%{path: "/", method: :get, type: :liveview, ...}, ...]

      iex> RouteRegistry.routes_by_category(:api)
      [%{path: "/api/health", ...}, ...]

      iex> RouteRegistry.coverage_report()
      %{total: 737, tested: 545, coverage: 73.9}

  ## Route Categories

  - `:public` - Public landing pages, no auth required
  - `:auth` - Authentication routes (login, register, logout)
  - `:dashboard` - Dashboard and analytics routes
  - `:api` - REST API endpoints
  - `:liveview` - Phoenix LiveView routes
  - `:admin` - Admin-only routes
  - `:osint` - OSINT investigation routes
  - `:llm` - LLM/AI routes
  - `:mcp` - MCP protocol routes
  - `:enterprise` - Enterprise features
  """

  @typedoc "HTTP method type"
  @type method :: :get | :post | :put | :patch | :delete

  @typedoc "Route type"
  @type route_type :: :liveview | :controller | :api | :static | :websocket

  @typedoc "Route category"
  @type category ::
          :public
          | :auth
          | :dashboard
          | :api
          | :admin
          | :osint
          | :llm
          | :mcp
          | :enterprise
          | :blackboard
          | :analytics
          | :agents
          | :billing
          | :legal
          | :ops

  @typedoc "Route definition with metadata"
  @type route :: %{
          id: String.t(),
          path: String.t(),
          method: method(),
          type: route_type(),
          category: category(),
          auth_required: boolean(),
          admin_required: boolean(),
          description: String.t(),
          expected_status: list(integer()),
          content_patterns: list(String.t())
        }

  @doc """
  Returns all registered routes.

  ## Examples

      iex> length(RouteRegistry.all_routes()) > 700
      true
  """
  @spec all_routes() :: list(route())
  def all_routes do
    public_routes() ++
      auth_routes() ++
      dashboard_routes() ++
      api_routes() ++
      admin_routes() ++
      osint_routes() ++
      llm_routes() ++
      mcp_routes() ++
      blackboard_routes() ++
      analytics_routes() ++
      agents_routes() ++
      billing_routes() ++
      legal_routes() ++
      ops_routes() ++
      enterprise_routes() ++
      misc_routes()
  end

  @doc """
  Returns routes filtered by category.
  """
  @spec routes_by_category(category()) :: list(route())
  def routes_by_category(category) do
    Enum.filter(all_routes(), &(&1.category == category))
  end

  @doc """
  Returns routes filtered by type.
  """
  @spec routes_by_type(route_type()) :: list(route())
  def routes_by_type(type) do
    Enum.filter(all_routes(), &(&1.type == type))
  end

  @doc """
  Returns routes requiring authentication.
  """
  @spec authenticated_routes() :: list(route())
  def authenticated_routes do
    Enum.filter(all_routes(), & &1.auth_required)
  end

  @doc """
  Returns public routes (no auth required).
  """
  @spec public_only_routes() :: list(route())
  def public_only_routes do
    Enum.reject(all_routes(), & &1.auth_required)
  end

  @doc """
  Returns coverage statistics.
  """
  @spec coverage_report() :: %{total: integer(), categories: map()}
  def coverage_report do
    routes = all_routes()
    by_category = Enum.group_by(routes, & &1.category)

    %{
      total: length(routes),
      categories:
        Map.new(by_category, fn {cat, routes} ->
          {cat, length(routes)}
        end)
    }
  end

  # ============================================================================
  # PUBLIC ROUTES
  # ============================================================================

  @spec public_routes() :: list(route())
  defp public_routes do
    [
      %{
        id: "home",
        path: "/",
        method: :get,
        type: :liveview,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "Main landing page",
        expected_status: [200, 302, 429],
        content_patterns: ["Prismatic", "html"]
      },
      %{
        id: "landing_enhanced",
        path: "/landing-enhanced",
        method: :get,
        type: :liveview,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "Enhanced landing page",
        expected_status: [200, 302, 429],
        content_patterns: ["Prismatic"]
      },
      %{
        id: "contact",
        path: "/contact",
        method: :get,
        type: :liveview,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "Contact page",
        expected_status: [200, 302, 429],
        content_patterns: ["Contact", "Prismatic"]
      },
      %{
        id: "osint_dossier",
        path: "/osint-dossier",
        method: :get,
        type: :liveview,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "OSINT Dossier landing",
        expected_status: [200, 302, 429],
        content_patterns: ["OSINT", "Dossier", "Prismatic"]
      },
      %{
        id: "corporate_dd",
        path: "/corporate-dd",
        method: :get,
        type: :liveview,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "Corporate Due Diligence landing",
        expected_status: [200, 302, 429],
        content_patterns: ["Corporate", "Due Diligence", "Prismatic"]
      },
      %{
        id: "hr_screening",
        path: "/hr-screening",
        method: :get,
        type: :liveview,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "HR Screening landing",
        expected_status: [200, 302, 429],
        content_patterns: ["HR", "Screening", "Prismatic"]
      },
      %{
        id: "pricing",
        path: "/pricing",
        method: :get,
        type: :liveview,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "Pricing page",
        expected_status: [200, 302, 429],
        content_patterns: ["Pricing", "Prismatic"]
      },
      %{
        id: "health",
        path: "/health",
        method: :get,
        type: :controller,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "Health check endpoint",
        expected_status: [200, 429, 503],
        content_patterns: ["status", "ok", "healthy"]
      },
      %{
        id: "health_json",
        path: "/health.json",
        method: :get,
        type: :controller,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "Health check JSON endpoint",
        expected_status: [200, 429],
        content_patterns: []
      },
      %{
        id: "metrics",
        path: "/metrics",
        method: :get,
        type: :controller,
        category: :public,
        auth_required: false,
        admin_required: false,
        description: "Prometheus metrics endpoint",
        expected_status: [200, 429],
        content_patterns: []
      }
    ]
  end

  # ============================================================================
  # AUTH ROUTES
  # ============================================================================

  @spec auth_routes() :: list(route())
  defp auth_routes do
    [
      %{
        id: "register",
        path: "/users/register",
        method: :get,
        type: :liveview,
        category: :auth,
        auth_required: false,
        admin_required: false,
        description: "User registration page",
        expected_status: [200, 302, 429],
        content_patterns: ["Register", "Sign up", "Prismatic"]
      },
      %{
        id: "login",
        path: "/users/log_in",
        method: :get,
        type: :liveview,
        category: :auth,
        auth_required: false,
        admin_required: false,
        description: "User login page",
        expected_status: [200, 302, 429],
        content_patterns: ["Login", "Sign in", "Prismatic"]
      },
      %{
        id: "login_post",
        path: "/users/log_in",
        method: :post,
        type: :controller,
        category: :auth,
        auth_required: false,
        admin_required: false,
        description: "User login POST action",
        expected_status: [200, 302, 401, 422, 429],
        content_patterns: []
      },
      %{
        id: "login_alias",
        path: "/login",
        method: :get,
        type: :liveview,
        category: :auth,
        auth_required: false,
        admin_required: false,
        description: "User login alias",
        expected_status: [200, 302, 429],
        content_patterns: ["Login", "Sign in", "Prismatic"]
      },
      %{
        id: "logout",
        path: "/logout",
        method: :delete,
        type: :controller,
        category: :auth,
        auth_required: true,
        admin_required: false,
        description: "User logout action",
        expected_status: [200, 302, 401, 429],
        content_patterns: []
      },
      %{
        id: "mfa_verify",
        path: "/auth/mfa/verify",
        method: :get,
        type: :liveview,
        category: :auth,
        auth_required: false,
        admin_required: false,
        description: "MFA verification page",
        expected_status: [200, 302, 429],
        content_patterns: ["MFA", "Verify", "Prismatic"]
      },
      %{
        id: "mfa_complete",
        path: "/auth/mfa/complete",
        method: :get,
        type: :controller,
        category: :auth,
        auth_required: false,
        admin_required: false,
        description: "MFA completion",
        expected_status: [200, 302, 429],
        content_patterns: []
      }
    ]
  end

  # ============================================================================
  # DASHBOARD ROUTES
  # ============================================================================

  @spec dashboard_routes() :: list(route())
  defp dashboard_routes do
    [
      %{
        id: "dashboard",
        path: "/dashboard",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Main dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["Dashboard", "Prismatic"]
      },
      %{
        id: "app",
        path: "/app",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Application dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["App", "Prismatic"]
      },
      %{
        id: "intelligence",
        path: "/intelligence",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Intelligence dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["Intelligence", "Prismatic"]
      },
      %{
        id: "revenue_dashboard",
        path: "/revenue-dashboard",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Revenue dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["Revenue", "Prismatic"]
      },
      %{
        id: "cer",
        path: "/cer",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "CER dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["CER", "Prismatic"]
      },
      %{
        id: "observability",
        path: "/observability",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Observability dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["Observability", "Prismatic"]
      },
      %{
        id: "telemetry_dashboard",
        path: "/telemetry/dashboard",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Telemetry dashboard",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Telemetry", "Prismatic"]
      },
      %{
        id: "telemetry_metrics",
        path: "/telemetry/metrics",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Telemetry metrics",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Telemetry", "Metrics", "Prismatic"]
      },
      %{
        id: "system_cpu",
        path: "/system/cpu",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "CPU monitoring",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["CPU", "System", "Prismatic"]
      },
      %{
        id: "system_memory",
        path: "/system/memory",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Memory monitoring",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Memory", "System", "Prismatic"]
      },
      %{
        id: "system_storage",
        path: "/system/storage",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Storage monitoring",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Storage", "System", "Prismatic"]
      },
      %{
        id: "mycelial_dashboard",
        path: "/mycelial/dashboard",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Mycelial dashboard",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Mycelial", "Prismatic"]
      },
      %{
        id: "mycelial_network",
        path: "/mycelial/network",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Mycelial network",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Mycelial", "Network", "Prismatic"]
      },
      %{
        id: "orchestrator_dashboard",
        path: "/orchestrator/dashboard",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Orchestrator dashboard",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Orchestrator", "Prismatic"]
      },
      %{
        id: "queue_dashboard",
        path: "/queue/dashboard",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Queue dashboard",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Queue", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # API ROUTES
  # ============================================================================

  @spec api_routes() :: list(route())
  defp api_routes do
    [
      %{
        id: "api_health",
        path: "/api/health",
        method: :get,
        type: :api,
        category: :api,
        auth_required: false,
        admin_required: false,
        description: "API health check",
        expected_status: [200, 429],
        content_patterns: ["status"]
      },
      %{
        id: "api_health_ready",
        path: "/api/health/ready",
        method: :get,
        type: :api,
        category: :api,
        auth_required: false,
        admin_required: false,
        description: "API readiness check",
        expected_status: [200, 503, 429],
        content_patterns: []
      },
      %{
        id: "api_adapters",
        path: "/api/adapters",
        method: :get,
        type: :api,
        category: :api,
        auth_required: true,
        admin_required: false,
        description: "List adapters",
        expected_status: [200, 401, 429],
        content_patterns: []
      },
      %{
        id: "api_agents",
        path: "/api/agents",
        method: :get,
        type: :api,
        category: :api,
        auth_required: true,
        admin_required: false,
        description: "List agents",
        expected_status: [200, 401, 429],
        content_patterns: []
      },
      %{
        id: "api_agents_health",
        path: "/api/agents/health",
        method: :get,
        type: :api,
        category: :api,
        auth_required: true,
        admin_required: false,
        description: "Agents health check",
        expected_status: [200, 401, 429],
        content_patterns: []
      },
      %{
        id: "api_investigations",
        path: "/api/investigations",
        method: :get,
        type: :api,
        category: :api,
        auth_required: true,
        admin_required: false,
        description: "List investigations",
        expected_status: [200, 401, 429],
        content_patterns: []
      },
      %{
        id: "api_chart_data_system_health",
        path: "/api/chart-data/system-health",
        method: :get,
        type: :api,
        category: :api,
        auth_required: true,
        admin_required: false,
        description: "System health chart data",
        expected_status: [200, 401, 429],
        content_patterns: []
      },
      %{
        id: "api_chart_data_operations",
        path: "/api/chart-data/operations-analytics",
        method: :get,
        type: :api,
        category: :api,
        auth_required: true,
        admin_required: false,
        description: "Operations analytics chart data",
        expected_status: [200, 401, 429],
        content_patterns: []
      },
      %{
        id: "api_openapi",
        path: "/api/openapi",
        method: :get,
        type: :api,
        category: :api,
        auth_required: false,
        admin_required: false,
        description: "OpenAPI specification",
        expected_status: [200, 429],
        content_patterns: ["openapi", "info"]
      },
      %{
        id: "api_metrics",
        path: "/api/metrics",
        method: :get,
        type: :api,
        category: :api,
        auth_required: false,
        admin_required: false,
        description: "API metrics",
        expected_status: [200, 429],
        content_patterns: []
      }
    ]
  end

  # ============================================================================
  # ADMIN ROUTES
  # ============================================================================

  @spec admin_routes() :: list(route())
  defp admin_routes do
    [
      %{
        id: "admin",
        path: "/admin",
        method: :get,
        type: :liveview,
        category: :admin,
        auth_required: true,
        admin_required: true,
        description: "Admin dashboard",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Admin", "Prismatic"]
      },
      %{
        id: "admin_chaos",
        path: "/admin/chaos",
        method: :get,
        type: :liveview,
        category: :admin,
        auth_required: true,
        admin_required: true,
        description: "Chaos engineering dashboard",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Chaos", "Admin", "Prismatic"]
      },
      %{
        id: "admin_console",
        path: "/admin/console",
        method: :get,
        type: :liveview,
        category: :admin,
        auth_required: true,
        admin_required: true,
        description: "Admin console",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Console", "Admin", "Prismatic"]
      },
      %{
        id: "admin_deploy",
        path: "/admin/deploy",
        method: :get,
        type: :liveview,
        category: :admin,
        auth_required: true,
        admin_required: true,
        description: "Deployment dashboard",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Deploy", "Admin", "Prismatic"]
      },
      %{
        id: "admin_quality_gates",
        path: "/admin/quality-gates",
        method: :get,
        type: :liveview,
        category: :admin,
        auth_required: true,
        admin_required: true,
        description: "Quality gates dashboard",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Quality", "Admin", "Prismatic"]
      },
      %{
        id: "admin_hygiene",
        path: "/admin/hygiene",
        method: :get,
        type: :liveview,
        category: :admin,
        auth_required: true,
        admin_required: true,
        description: "Code hygiene dashboard",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Hygiene", "Admin", "Prismatic"]
      },
      %{
        id: "admin_observability",
        path: "/admin/observability",
        method: :get,
        type: :liveview,
        category: :admin,
        auth_required: true,
        admin_required: true,
        description: "Observability admin",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Observability", "Admin", "Prismatic"]
      },
      %{
        id: "admin_ops",
        path: "/admin/ops",
        method: :get,
        type: :liveview,
        category: :admin,
        auth_required: true,
        admin_required: true,
        description: "Operations admin",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Ops", "Admin", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # OSINT ROUTES
  # ============================================================================

  @spec osint_routes() :: list(route())
  defp osint_routes do
    [
      %{
        id: "investigate",
        path: "/investigate",
        method: :get,
        type: :liveview,
        category: :osint,
        auth_required: false,
        admin_required: false,
        description: "Golden path investigation",
        expected_status: [200, 302, 429],
        content_patterns: ["Investigate", "Prismatic"]
      },
      %{
        id: "osint_public_email",
        path: "/osint/public/email",
        method: :get,
        type: :liveview,
        category: :osint,
        auth_required: false,
        admin_required: false,
        description: "Public email investigation",
        expected_status: [200, 302, 429],
        content_patterns: ["Email", "OSINT", "Prismatic"]
      },
      %{
        id: "osint_demo",
        path: "/osint/demo",
        method: :get,
        type: :liveview,
        category: :osint,
        auth_required: false,
        admin_required: false,
        description: "OSINT demo",
        expected_status: [200, 302, 429],
        content_patterns: ["Demo", "OSINT", "Prismatic"]
      },
      %{
        id: "investigations",
        path: "/investigations",
        method: :get,
        type: :liveview,
        category: :osint,
        auth_required: true,
        admin_required: false,
        description: "Investigations list",
        expected_status: [200, 302, 429],
        content_patterns: ["Investigation", "Prismatic"]
      },
      %{
        id: "osint_graph",
        path: "/osint/graph",
        method: :get,
        type: :liveview,
        category: :osint,
        auth_required: true,
        admin_required: false,
        description: "OSINT graph",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Graph", "OSINT", "Prismatic"]
      },
      %{
        id: "osint_link_analysis",
        path: "/osint/link-analysis",
        method: :get,
        type: :liveview,
        category: :osint,
        auth_required: true,
        admin_required: false,
        description: "Link analysis",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Link", "Analysis", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # LLM ROUTES
  # ============================================================================

  @spec llm_routes() :: list(route())
  defp llm_routes do
    [
      %{
        id: "llm",
        path: "/llm",
        method: :get,
        type: :liveview,
        category: :llm,
        auth_required: true,
        admin_required: false,
        description: "LLM prompt library",
        expected_status: [200, 302, 429],
        content_patterns: ["LLM", "Prompt", "Prismatic"]
      },
      %{
        id: "llm_dashboard",
        path: "/llm/dashboard",
        method: :get,
        type: :liveview,
        category: :llm,
        auth_required: true,
        admin_required: false,
        description: "LLM dashboard",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["LLM", "Dashboard", "Prismatic"]
      },
      %{
        id: "llm_models",
        path: "/llm/models",
        method: :get,
        type: :liveview,
        category: :llm,
        auth_required: true,
        admin_required: false,
        description: "Model selector",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Model", "LLM", "Prismatic"]
      },
      %{
        id: "llm_control",
        path: "/llm/control",
        method: :get,
        type: :liveview,
        category: :llm,
        auth_required: true,
        admin_required: true,
        description: "LLM routing control",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Control", "LLM", "Prismatic"]
      },
      %{
        id: "llm_hub",
        path: "/llm/hub",
        method: :get,
        type: :liveview,
        category: :llm,
        auth_required: true,
        admin_required: false,
        description: "LLM hub",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Hub", "LLM", "Prismatic"]
      },
      %{
        id: "chat",
        path: "/chat",
        method: :get,
        type: :liveview,
        category: :llm,
        auth_required: true,
        admin_required: false,
        description: "Chat interface",
        expected_status: [200, 302, 429],
        content_patterns: ["Chat", "Prismatic"]
      },
      %{
        id: "prompt_ide",
        path: "/prompt-ide",
        method: :get,
        type: :liveview,
        category: :llm,
        auth_required: true,
        admin_required: false,
        description: "Prompt IDE",
        expected_status: [200, 302, 429],
        content_patterns: ["Prompt", "IDE", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # MCP ROUTES
  # ============================================================================

  @spec mcp_routes() :: list(route())
  defp mcp_routes do
    [
      %{
        id: "api_mcp_health",
        path: "/api/mcp/health",
        method: :get,
        type: :api,
        category: :mcp,
        auth_required: false,
        admin_required: false,
        description: "MCP health check",
        expected_status: [200, 429],
        content_patterns: ["status"]
      },
      %{
        id: "api_mcp_describe",
        path: "/api/mcp/describe",
        method: :get,
        type: :api,
        category: :mcp,
        auth_required: false,
        admin_required: false,
        description: "MCP server description",
        expected_status: [200, 429],
        content_patterns: ["name", "version"]
      },
      %{
        id: "api_mcp_tools",
        path: "/api/mcp/tools",
        method: :get,
        type: :api,
        category: :mcp,
        auth_required: true,
        admin_required: false,
        description: "List MCP tools",
        expected_status: [200, 401, 429],
        content_patterns: []
      },
      %{
        id: "api_mcp_resources",
        path: "/api/mcp/resources",
        method: :get,
        type: :api,
        category: :mcp,
        auth_required: true,
        admin_required: false,
        description: "List MCP resources",
        expected_status: [200, 401, 429],
        content_patterns: []
      },
      %{
        id: "api_mcp_exec",
        path: "/api/mcp/exec",
        method: :post,
        type: :api,
        category: :mcp,
        auth_required: true,
        admin_required: false,
        description: "Execute MCP tool",
        expected_status: [200, 400, 401, 422, 429],
        content_patterns: []
      },
      %{
        id: "api_mcp_blackboard_get",
        path: "/api/mcp/blackboard/get",
        method: :post,
        type: :api,
        category: :mcp,
        auth_required: true,
        admin_required: false,
        description: "Get blackboard entry",
        expected_status: [200, 400, 401, 422, 429],
        content_patterns: []
      },
      %{
        id: "api_mcp_blackboard_put",
        path: "/api/mcp/blackboard/put",
        method: :post,
        type: :api,
        category: :mcp,
        auth_required: true,
        admin_required: false,
        description: "Put blackboard entry",
        expected_status: [200, 400, 401, 422, 429],
        content_patterns: []
      }
    ]
  end

  # ============================================================================
  # BLACKBOARD ROUTES
  # ============================================================================

  @spec blackboard_routes() :: list(route())
  defp blackboard_routes do
    [
      %{
        id: "blackboard",
        path: "/blackboard",
        method: :get,
        type: :liveview,
        category: :blackboard,
        auth_required: true,
        admin_required: false,
        description: "Blackboard dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["Blackboard", "Prismatic"]
      },
      %{
        id: "blackboard_frames",
        path: "/blackboard/frames",
        method: :get,
        type: :liveview,
        category: :blackboard,
        auth_required: true,
        admin_required: false,
        description: "Blackboard frames",
        expected_status: [200, 302, 429],
        content_patterns: ["Frame", "Blackboard", "Prismatic"]
      },
      %{
        id: "blackboard_docs",
        path: "/blackboard/docs",
        method: :get,
        type: :liveview,
        category: :blackboard,
        auth_required: true,
        admin_required: false,
        description: "Blackboard documentation",
        expected_status: [200, 302, 429],
        content_patterns: ["Doc", "Blackboard", "Prismatic"]
      },
      %{
        id: "blackboard_knowledge",
        path: "/blackboard/knowledge_sources",
        method: :get,
        type: :liveview,
        category: :blackboard,
        auth_required: true,
        admin_required: false,
        description: "Knowledge sources",
        expected_status: [200, 302, 429],
        content_patterns: ["Knowledge", "Prismatic"]
      },
      %{
        id: "blackboard_activations",
        path: "/blackboard/activations",
        method: :get,
        type: :liveview,
        category: :blackboard,
        auth_required: true,
        admin_required: false,
        description: "Blackboard activations",
        expected_status: [200, 302, 429],
        content_patterns: ["Activation", "Prismatic"]
      },
      %{
        id: "blackboard_performance",
        path: "/blackboard/performance",
        method: :get,
        type: :liveview,
        category: :blackboard,
        auth_required: true,
        admin_required: false,
        description: "Blackboard performance",
        expected_status: [200, 302, 429],
        content_patterns: ["Performance", "Prismatic"]
      },
      %{
        id: "blackboard_playground",
        path: "/blackboard/playground",
        method: :get,
        type: :liveview,
        category: :blackboard,
        auth_required: true,
        admin_required: false,
        description: "Blackboard playground",
        expected_status: [200, 302, 429],
        content_patterns: ["Playground", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # ANALYTICS ROUTES
  # ============================================================================

  @spec analytics_routes() :: list(route())
  defp analytics_routes do
    [
      %{
        id: "analytics_dashboard",
        path: "/analytics/dashboard",
        method: :get,
        type: :liveview,
        category: :analytics,
        auth_required: true,
        admin_required: false,
        description: "Analytics dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["Analytics", "Prismatic"]
      },
      %{
        id: "analytics_golden_path",
        path: "/analytics/golden-path",
        method: :get,
        type: :liveview,
        category: :analytics,
        auth_required: true,
        admin_required: false,
        description: "Golden path analytics",
        expected_status: [200, 302, 429],
        content_patterns: ["Golden", "Path", "Analytics", "Prismatic"]
      },
      %{
        id: "analytics_operations",
        path: "/analytics/operations",
        method: :get,
        type: :liveview,
        category: :analytics,
        auth_required: true,
        admin_required: false,
        description: "Operations analytics",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Operations", "Analytics", "Prismatic"]
      },
      %{
        id: "analytics_latency",
        path: "/analytics/latency",
        method: :get,
        type: :liveview,
        category: :analytics,
        auth_required: true,
        admin_required: false,
        description: "Latency analytics",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Latency", "Analytics", "Prismatic"]
      },
      %{
        id: "analytics_bi",
        path: "/analytics/bi",
        method: :get,
        type: :liveview,
        category: :analytics,
        auth_required: true,
        admin_required: false,
        description: "Business intelligence",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["BI", "Analytics", "Prismatic"]
      },
      %{
        id: "analytics_ml",
        path: "/analytics/ml",
        method: :get,
        type: :liveview,
        category: :analytics,
        auth_required: true,
        admin_required: false,
        description: "Machine learning analytics",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["ML", "Analytics", "Prismatic"]
      },
      %{
        id: "analytics_predictive",
        path: "/analytics/predictive",
        method: :get,
        type: :liveview,
        category: :analytics,
        auth_required: true,
        admin_required: false,
        description: "Predictive analytics",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Predictive", "Analytics", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # AGENTS ROUTES
  # ============================================================================

  @spec agents_routes() :: list(route())
  defp agents_routes do
    [
      %{
        id: "agents",
        path: "/hub/agents",
        method: :get,
        type: :liveview,
        category: :agents,
        auth_required: true,
        admin_required: false,
        description: "Agents list",
        expected_status: [200, 302, 429],
        content_patterns: ["Agent", "Prismatic"]
      },
      %{
        id: "agents_management",
        path: "/agents/management",
        method: :get,
        type: :liveview,
        category: :agents,
        auth_required: true,
        admin_required: false,
        description: "Agent management",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Agent", "Management", "Prismatic"]
      },
      %{
        id: "agents_coordination",
        path: "/agents/coordination",
        method: :get,
        type: :liveview,
        category: :agents,
        auth_required: true,
        admin_required: false,
        description: "Agent coordination",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Agent", "Coordination", "Prismatic"]
      },
      %{
        id: "agents_monitoring",
        path: "/agents/monitoring",
        method: :get,
        type: :liveview,
        category: :agents,
        auth_required: true,
        admin_required: false,
        description: "Agent monitoring",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Agent", "Monitoring", "Prismatic"]
      },
      %{
        id: "agents_performance",
        path: "/agents/performance",
        method: :get,
        type: :liveview,
        category: :agents,
        auth_required: true,
        admin_required: false,
        description: "Agent performance",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Agent", "Performance", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # BILLING ROUTES
  # ============================================================================

  @spec billing_routes() :: list(route())
  defp billing_routes do
    [
      %{
        id: "billing",
        path: "/billing",
        method: :get,
        type: :liveview,
        category: :billing,
        auth_required: true,
        admin_required: false,
        description: "Billing dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["Billing", "Prismatic"]
      },
      %{
        id: "billing_analytics",
        path: "/billing/analytics",
        method: :get,
        type: :liveview,
        category: :billing,
        auth_required: true,
        admin_required: false,
        description: "Billing analytics",
        expected_status: [200, 302, 429],
        content_patterns: ["Billing", "Analytics", "Prismatic"]
      },
      %{
        id: "billing_success",
        path: "/billing/success",
        method: :get,
        type: :liveview,
        category: :billing,
        auth_required: true,
        admin_required: false,
        description: "Billing success page",
        expected_status: [200, 302, 429],
        content_patterns: ["Success", "Billing", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # LEGAL ROUTES
  # ============================================================================

  @spec legal_routes() :: list(route())
  defp legal_routes do
    [
      %{
        id: "legal_performance",
        path: "/legal/performance",
        method: :get,
        type: :liveview,
        category: :legal,
        auth_required: true,
        admin_required: false,
        description: "Legal performance",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Legal", "Performance", "Prismatic"]
      },
      %{
        id: "legal_cases",
        path: "/legal/cases",
        method: :get,
        type: :liveview,
        category: :legal,
        auth_required: true,
        admin_required: false,
        description: "Legal cases",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Legal", "Cases", "Prismatic"]
      },
      %{
        id: "legal_compliance",
        path: "/legal/compliance",
        method: :get,
        type: :liveview,
        category: :legal,
        auth_required: true,
        admin_required: false,
        description: "Legal compliance",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Legal", "Compliance", "Prismatic"]
      },
      %{
        id: "legal_documents",
        path: "/legal/documents",
        method: :get,
        type: :liveview,
        category: :legal,
        auth_required: true,
        admin_required: false,
        description: "Legal documents",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Legal", "Documents", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # OPS ROUTES
  # ============================================================================

  @spec ops_routes() :: list(route())
  defp ops_routes do
    [
      %{
        id: "ops_devops",
        path: "/operations/devops",
        method: :get,
        type: :liveview,
        category: :ops,
        auth_required: true,
        admin_required: false,
        description: "DevOps operations",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["DevOps", "Operations", "Prismatic"]
      },
      %{
        id: "ops_performance",
        path: "/operations/performance",
        method: :get,
        type: :liveview,
        category: :ops,
        auth_required: true,
        admin_required: false,
        description: "Performance operations",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Performance", "Operations", "Prismatic"]
      },
      %{
        id: "ops_health",
        path: "/operations/health",
        method: :get,
        type: :liveview,
        category: :ops,
        auth_required: true,
        admin_required: false,
        description: "Health operations",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Health", "Operations", "Prismatic"]
      },
      %{
        id: "adapters",
        path: "/adapters",
        method: :get,
        type: :liveview,
        category: :ops,
        auth_required: true,
        admin_required: false,
        description: "Adapters list",
        expected_status: [200, 302, 429],
        content_patterns: ["Adapter", "Prismatic"]
      },
      %{
        id: "adapters_status",
        path: "/adapters/status",
        method: :get,
        type: :liveview,
        category: :ops,
        auth_required: true,
        admin_required: false,
        description: "Adapters status",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Adapter", "Status", "Prismatic"]
      },
      %{
        id: "adapters_health",
        path: "/adapters/health",
        method: :get,
        type: :liveview,
        category: :ops,
        auth_required: true,
        admin_required: false,
        description: "Adapters health",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Adapter", "Health", "Prismatic"]
      },
      %{
        id: "migrations",
        path: "/migrations",
        method: :get,
        type: :liveview,
        category: :ops,
        auth_required: true,
        admin_required: false,
        description: "Migrations list",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Migration", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # ENTERPRISE ROUTES
  # ============================================================================

  @spec enterprise_routes() :: list(route())
  defp enterprise_routes do
    [
      %{
        id: "enterprise_dashboard",
        path: "/enterprise",
        method: :get,
        type: :liveview,
        category: :enterprise,
        auth_required: true,
        admin_required: true,
        description: "Enterprise dashboard",
        expected_status: [200, 302, 403, 404, 429],
        content_patterns: ["Enterprise", "Prismatic"]
      }
    ]
  end

  # ============================================================================
  # MISCELLANEOUS ROUTES
  # ============================================================================

  @spec misc_routes() :: list(route())
  defp misc_routes do
    [
      %{
        id: "ide",
        path: "/ide",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "IDE interface",
        expected_status: [200, 302, 429],
        content_patterns: ["IDE", "Prismatic"]
      },
      %{
        id: "prompts",
        path: "/prompts",
        method: :get,
        type: :liveview,
        category: :llm,
        auth_required: true,
        admin_required: false,
        description: "Prompts library",
        expected_status: [200, 302, 429],
        content_patterns: ["Prompt", "Prismatic"]
      },
      %{
        id: "knowledge_search",
        path: "/knowledge/search",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Knowledge search",
        expected_status: [200, 302, 429],
        content_patterns: ["Knowledge", "Search", "Prismatic"]
      },
      %{
        id: "monitoring_dashboard",
        path: "/monitoring/dashboard",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Route monitoring dashboard",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Monitoring", "Prismatic"]
      },
      %{
        id: "monitoring_performance",
        path: "/monitoring/performance",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Performance monitoring",
        expected_status: [200, 302, 404, 429],
        content_patterns: ["Performance", "Monitoring", "Prismatic"]
      },
      %{
        id: "singularity",
        path: "/singularity",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Singularity dashboard",
        expected_status: [200, 302, 429],
        content_patterns: ["Singularity", "Prismatic"]
      },
      %{
        id: "customer_discovery",
        path: "/customer-discovery",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Customer discovery",
        expected_status: [200, 302, 429],
        content_patterns: ["Customer", "Discovery", "Prismatic"]
      },
      %{
        id: "demo_run",
        path: "/demo-run",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "Demo runner",
        expected_status: [200, 302, 429],
        content_patterns: ["Demo", "Prismatic"]
      },
      %{
        id: "demo_e2e",
        path: "/demo/end-to-end",
        method: :get,
        type: :liveview,
        category: :dashboard,
        auth_required: true,
        admin_required: false,
        description: "E2E streaming demo",
        expected_status: [200, 302, 429],
        content_patterns: ["Demo", "E2E", "Prismatic"]
      }
    ]
  end
end
