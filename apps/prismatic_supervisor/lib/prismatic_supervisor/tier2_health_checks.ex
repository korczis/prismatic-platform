defmodule PrismaticSupervisor.Tier2HealthChecks do
  @moduledoc """
  Health check implementations for Tier 2 critical services.

  Provides specialized health checks for the 22 Tier 2 applications
  across Intelligence & OSINT, Feature Applications, and Platform Services.

  ## Tier 2 Applications

  **Intelligence & OSINT (8 apps)**:
  - prismatic_osint_core, prismatic_osint_sources, prismatic_osint_monitoring
  - prismatic_osint_czech_legal, prismatic_osint_business_financial
  - prismatic_osint_network, prismatic_osint_social_media, prismatic_osint_eu_institutions

  **Feature Applications (6 apps)**:
  - prismatic_perimeter, prismatic_perimeter_web, prismatic_hawkeye
  - prismatic_hawkeye_web, prismatic_competitive_intelligence, prismatic_visitor_intelligence

  **Platform Services (8 apps)**:
  - prismatic_agents, prismatic_claude, prismatic_telemetry
  - prismatic_mcp, prismatic_ollama, prismatic_performance, prismatic_tracking, prismatic_audit

  ## Usage

      # Register all Tier 2 health checks
      Tier2HealthChecks.register_all()

      # Register specific category
      Tier2HealthChecks.register_intelligence_osint()
      Tier2HealthChecks.register_feature_applications()
      Tier2HealthChecks.register_platform_services()
  """

  require Logger
  alias PrismaticSupervisor.HealthMonitor

  @type health_status :: :healthy | :unhealthy | :degraded | :unknown

  # Intelligence & OSINT apps
  @intelligence_osint_apps [
    :prismatic_osint_core,
    :prismatic_osint_sources,
    :prismatic_osint_monitoring,
    :prismatic_osint_czech_legal,
    :prismatic_osint_business_financial,
    :prismatic_osint_network,
    :prismatic_osint_social_media,
    :prismatic_osint_eu_institutions
  ]

  # Feature Applications
  @feature_apps [
    :prismatic_perimeter,
    :prismatic_perimeter_web,
    :prismatic_hawkeye,
    :prismatic_hawkeye_web,
    :prismatic_competitive_intelligence,
    :prismatic_visitor_intelligence
  ]

  # Platform Services
  @platform_services [
    :prismatic_agents,
    :prismatic_claude,
    :prismatic_telemetry,
    :prismatic_mcp,
    :prismatic_ollama,
    :prismatic_tracking,
    :prismatic_audit
  ]

  @doc """
  Register health checks for all Tier 2 applications.

  This is the main entry point that registers all categories.

  ## Examples

      iex> :ok = PrismaticSupervisor.Tier2HealthChecks.register_all()
      :ok
  """
  @spec register_all() :: :ok
  def register_all do
    Logger.info("[Tier2HealthChecks] Registering all Tier 2 health checks...")

    register_intelligence_osint()
    register_feature_applications()
    register_platform_services()

    Logger.info("[Tier2HealthChecks] All Tier 2 health checks registered")
    :ok
  end

  @doc """
  Register health checks for Intelligence & OSINT applications.

  ## Examples

      iex> :ok = PrismaticSupervisor.Tier2HealthChecks.register_intelligence_osint()
      :ok
  """
  @spec register_intelligence_osint() :: :ok
  def register_intelligence_osint do
    Logger.info("[Tier2HealthChecks] Registering Intelligence & OSINT health checks...")

    if Process.whereis(HealthMonitor) do
      for app <- @intelligence_osint_apps do
        check_fn = create_osint_health_check(app)
        HealthMonitor.register_check(app, check_fn)
      end
    else
      Logger.warning("[Tier2HealthChecks] HealthMonitor not available, skipping Intelligence & OSINT registration")
    end

    :ok
  end

  @doc """
  Register health checks for Feature Applications.

  ## Examples

      iex> :ok = PrismaticSupervisor.Tier2HealthChecks.register_feature_applications()
      :ok
  """
  @spec register_feature_applications() :: :ok
  def register_feature_applications do
    Logger.info("[Tier2HealthChecks] Registering Feature Applications health checks...")

    if Process.whereis(HealthMonitor) do
      for app <- @feature_apps do
        check_fn = create_feature_app_health_check(app)
        HealthMonitor.register_check(app, check_fn)
      end
    else
      Logger.warning("[Tier2HealthChecks] HealthMonitor not available, skipping Feature Applications registration")
    end

    :ok
  end

  @doc """
  Register health checks for Platform Services.

  ## Examples

      iex> :ok = PrismaticSupervisor.Tier2HealthChecks.register_platform_services()
      :ok
  """
  @spec register_platform_services() :: :ok
  def register_platform_services do
    Logger.info("[Tier2HealthChecks] Registering Platform Services health checks...")

    if Process.whereis(HealthMonitor) do
      for app <- @platform_services do
        check_fn = create_platform_service_health_check(app)
        HealthMonitor.register_check(app, check_fn)
      end
    else
      Logger.warning("[Tier2HealthChecks] HealthMonitor not available, skipping Platform Services registration")
    end

    :ok
  end

  # --- Private Health Check Creators ---

  @spec create_osint_health_check(atom()) :: (-> health_status())
  defp create_osint_health_check(app) do
    fn ->
      try do
        # Check application is started
        unless app_started?(app), do: throw({:error, :app_not_started})

        # App-specific OSINT checks
        case app do
          :prismatic_osint_core ->
            check_osint_core()

          :prismatic_osint_sources ->
            check_osint_sources()

          :prismatic_osint_monitoring ->
            check_osint_monitoring()

          :prismatic_osint_czech_legal ->
            check_osint_czech_legal()

          :prismatic_osint_business_financial ->
            check_osint_business_financial()

          :prismatic_osint_network ->
            check_osint_network()

          :prismatic_osint_social_media ->
            check_osint_social_media()

          :prismatic_osint_eu_institutions ->
            check_osint_eu_institutions()

          _ ->
            :healthy
        end
      rescue
        _error -> :unhealthy
      catch
        {:error, _reason} -> :unhealthy
      end
    end
  end

  @spec create_feature_app_health_check(atom()) :: (-> health_status())
  defp create_feature_app_health_check(app) do
    fn ->
      try do
        # Check application is started
        unless app_started?(app), do: throw({:error, :app_not_started})

        # App-specific feature checks
        case app do
          :prismatic_perimeter ->
            check_perimeter()

          :prismatic_perimeter_web ->
            check_perimeter_web()

          :prismatic_hawkeye ->
            check_hawkeye()

          :prismatic_hawkeye_web ->
            check_hawkeye_web()

          :prismatic_competitive_intelligence ->
            check_competitive_intelligence()

          :prismatic_visitor_intelligence ->
            check_visitor_intelligence()

          _ ->
            :healthy
        end
      rescue
        _error -> :unhealthy
      catch
        {:error, _reason} -> :unhealthy
      end
    end
  end

  @spec create_platform_service_health_check(atom()) :: (-> health_status())
  defp create_platform_service_health_check(app) do
    fn ->
      try do
        # Check application is started
        unless app_started?(app), do: throw({:error, :app_not_started})

        # App-specific platform service checks
        case app do
          :prismatic_agents ->
            check_agents()

          :prismatic_claude ->
            check_claude()

          :prismatic_telemetry ->
            check_telemetry()

          :prismatic_mcp ->
            check_mcp()

          :prismatic_ollama ->
            check_ollama()

          :prismatic_performance ->
            check_performance()

          :prismatic_tracking ->
            check_tracking()

          :prismatic_audit ->
            check_audit()

          _ ->
            :healthy
        end
      rescue
        _error -> :unhealthy
      catch
        {:error, _reason} -> :unhealthy
      end
    end
  end

  # --- OSINT Health Checks ---

  @spec check_osint_core() :: health_status()
  defp check_osint_core do
    # Check core OSINT registry and tool system
    cond do
      !process_exists?(PrismaticOsintCore.ToolRegistry) ->
        :unhealthy

      !ets_table_exists?(:osint_tools_registry) ->
        :degraded

      true ->
        try do
          # Verify basic tool registry functionality
          case :ets.info(:osint_tools_registry, :size) do
            :undefined -> :degraded
            0 -> :degraded
            size when is_integer(size) -> :healthy
          end
        catch
          _ -> :degraded
        end
    end
  end

  @spec check_osint_sources() :: health_status()
  defp check_osint_sources do
    # Check OSINT source adapters are available
    try do
      # Verify key source modules are loadable
      modules_to_check = [
        PrismaticOsintSources.Adapters.Czech.Ares,
        PrismaticOsintSources.Adapters.Global.Shodan,
        PrismaticOsintSources.Adapters.Czech.Justice
      ]

      loaded_count =
        Enum.count(modules_to_check, fn module ->
          Code.ensure_loaded?(module)
        end)

      cond do
        loaded_count == length(modules_to_check) -> :healthy
        loaded_count >= 2 -> :degraded
        true -> :unhealthy
      end
    catch
      _ -> :unhealthy
    end
  end

  @spec check_osint_monitoring() :: health_status()
  defp check_osint_monitoring do
    # Check OSINT monitoring services
    cond do
      !process_exists?(PrismaticOsintMonitoring.Supervisor) ->
        :unhealthy

      !process_exists?(PrismaticOsintMonitoring.HealthChecker) ->
        :degraded

      true ->
        :healthy
    end
  end

  @spec check_osint_czech_legal() :: health_status()
  defp check_osint_czech_legal do
    # Check Czech legal OSINT adapters
    key_adapters = [
      PrismaticOsintCzechLegal.Justice,
      PrismaticOsintCzechLegal.CommercialRegister,
      PrismaticOsintCzechLegal.Ares
    ]

    check_adapter_availability(key_adapters)
  end

  @spec check_osint_business_financial() :: health_status()
  defp check_osint_business_financial do
    # Check business/financial OSINT adapters
    key_adapters = [
      PrismaticOsintBusinessFinancial.FinancialRegistry,
      PrismaticOsintBusinessFinancial.CompanyData,
      PrismaticOsintBusinessFinancial.BusinessIntelligence
    ]

    check_adapter_availability(key_adapters)
  end

  @spec check_osint_network() :: health_status()
  defp check_osint_network do
    # Check network OSINT capabilities
    key_modules = [
      PrismaticOsintNetwork.Scanner,
      PrismaticOsintNetwork.DnsAnalyzer,
      PrismaticOsintNetwork.PortScanner
    ]

    check_module_availability(key_modules)
  end

  @spec check_osint_social_media() :: health_status()
  defp check_osint_social_media do
    # Check social media OSINT adapters
    key_modules = [
      PrismaticOsintSocialMedia.Twitter,
      PrismaticOsintSocialMedia.LinkedIn,
      PrismaticOsintSocialMedia.Facebook
    ]

    check_module_availability(key_modules)
  end

  @spec check_osint_eu_institutions() :: health_status()
  defp check_osint_eu_institutions do
    # Check EU institutions OSINT adapters
    key_modules = [
      PrismaticOsintEuInstitutions.EuropeanBusinessRegister,
      PrismaticOsintEuInstitutions.SanctionsList,
      PrismaticOsintEuInstitutions.ComplianceCheck
    ]

    check_module_availability(key_modules)
  end

  # --- Feature Application Health Checks ---

  @spec check_perimeter() :: health_status()
  defp check_perimeter do
    # Check Prismatic Perimeter core services
    cond do
      !process_exists?(PrismaticPerimeter.Supervisor) ->
        :unhealthy

      !process_exists?(PrismaticPerimeter.SecurityRating) ->
        :degraded

      !process_exists?(PrismaticPerimeter.AssetDiscovery) ->
        :degraded

      true ->
        :healthy
    end
  end

  @spec check_perimeter_web() :: health_status()
  defp check_perimeter_web do
    # Check Perimeter web interface
    try do
      # Verify key LiveView modules are loadable
      modules = [
        PrismaticPerimeterWeb.PerimeterLive.Dashboard,
        PrismaticPerimeterWeb.PerimeterLive.Assets,
        PrismaticPerimeterWeb.PerimeterLive.Compliance
      ]

      if Enum.all?(modules, &Code.ensure_loaded?/1) do
        :healthy
      else
        :degraded
      end
    catch
      _ -> :unhealthy
    end
  end

  @spec check_hawkeye() :: health_status()
  defp check_hawkeye do
    # Check Hawkeye visitor intelligence core
    cond do
      !process_exists?(PrismaticHawkeye.Supervisor) ->
        :unhealthy

      !process_exists?(PrismaticHawkeye.VisitorTracker) ->
        :degraded

      true ->
        :healthy
    end
  end

  @spec check_hawkeye_web() :: health_status()
  defp check_hawkeye_web do
    # Check Hawkeye web interface
    try do
      key_modules = [
        PrismaticHawkeyeWeb.HawkeyeLive.Dashboard,
        PrismaticHawkeyeWeb.HawkeyeLive.Visitors
      ]

      if Enum.all?(key_modules, &Code.ensure_loaded?/1) do
        :healthy
      else
        :degraded
      end
    catch
      _ -> :unhealthy
    end
  end

  @spec check_competitive_intelligence() :: health_status()
  defp check_competitive_intelligence do
    # PrismaticCompetitiveIntelligence app removed (zero value)
    :healthy
  end

  @spec check_visitor_intelligence() :: health_status()
  defp check_visitor_intelligence do
    # Check visitor intelligence services
    cond do
      !process_exists?(PrismaticVisitorIntelligence.Supervisor) ->
        :unhealthy

      !process_exists?(PrismaticVisitorIntelligence.Tracker) ->
        :degraded

      true ->
        :healthy
    end
  end

  # --- Platform Service Health Checks ---

  @spec check_agents() :: health_status()
  defp check_agents do
    # Check AIAD agent system
    cond do
      !process_exists?(PrismaticAgents.Supervisor) ->
        :unhealthy

      !process_exists?(PrismaticAgents.Registry) ->
        :unhealthy

      !ets_table_exists?(:aiad_agents_registry) ->
        :degraded

      true ->
        try do
          # Check agent registry has reasonable number of agents
          case :ets.info(:aiad_agents_registry, :size) do
            :undefined -> :degraded
            size when size < 100 -> :degraded  # Should have 500+ agents
            _size -> :healthy
          end
        catch
          _ -> :degraded
        end
    end
  end

  @spec check_claude() :: health_status()
  defp check_claude do
    # Check Claude integration services
    cond do
      !process_exists?(PrismaticClaude.StackConversation) ->
        :unhealthy

      !process_exists?(PrismaticClaude.SessionLifecycle) ->
        :unhealthy

      !process_exists?(PrismaticClaude.SessionHooks) ->
        :degraded

      true ->
        # Check if essential files exist
        essential_files = [
          ".claude/stack-conversation/",
          ".claude/session-context/"
        ]

        if Enum.all?(essential_files, &File.exists?/1) do
          :healthy
        else
          :degraded
        end
    end
  end

  @spec check_telemetry() :: health_status()
  defp check_telemetry do
    # Check telemetry collection system
    cond do
      !process_exists?(PrismaticTelemetry.Supervisor) ->
        :unhealthy

      !process_exists?(PrismaticTelemetry.MetricsCollector) ->
        :degraded

      true ->
        :healthy
    end
  end

  @spec check_mcp() :: health_status()
  defp check_mcp do
    # Check MCP server integration
    try do
      key_modules = [
        PrismaticMcp.Server,
        PrismaticMcp.ToolRegistry
      ]

      check_module_availability(key_modules)
    catch
      _ -> :unhealthy
    end
  end

  @spec check_ollama() :: health_status()
  defp check_ollama do
    # Check Ollama local AI integration
    cond do
      !process_exists?(PrismaticOllama.Coordinator) ->
        :unhealthy

      !process_exists?(PrismaticOllama.ModelManager) ->
        :degraded

      true ->
        # Check if Ollama service is reachable (optional)
        case check_ollama_connection() do
          :ok -> :healthy
          :degraded -> :degraded
          :error -> :degraded  # Still considered degraded, not unhealthy
        end
    end
  end

  @spec check_performance() :: health_status()
  defp check_performance do
    # Check performance monitoring
    cond do
      true ->
        # PrismaticPerformance app removed (zero value) - performance monitoring via telemetry
        :healthy
    end
  end

  @spec check_tracking() :: health_status()
  defp check_tracking do
    # Check user/event tracking system
    cond do
      !process_exists?(PrismaticTracking.Supervisor) ->
        :unhealthy

      !process_exists?(PrismaticTracking.EventProcessor) ->
        :degraded

      true ->
        :healthy
    end
  end

  @spec check_audit() :: health_status()
  defp check_audit do
    # Check audit logging system
    cond do
      !process_exists?(PrismaticAudit.Logger) ->
        :unhealthy

      !process_exists?(PrismaticAudit.EventStore) ->
        :degraded

      true ->
        # Check if audit store is functional
        try do
          case GenServer.call(PrismaticAudit.EventStore, :health_check, 1000) do
            :ok -> :healthy
            _ -> :degraded
          end
        catch
          _ -> :degraded
        end
    end
  end

  # --- Helper Functions ---

  @spec app_started?(atom()) :: boolean()
  defp app_started?(app_name) do
    Application.started_applications()
    |> Enum.any?(fn {name, _desc, _vsn} -> name == app_name end)
  end

  @spec process_exists?(atom()) :: boolean()
  defp process_exists?(name) do
    case Process.whereis(name) do
      nil -> false
      pid when is_pid(pid) -> Process.alive?(pid)
    end
  end

  @spec ets_table_exists?(atom()) :: boolean()
  defp ets_table_exists?(table_name) do
    case :ets.info(table_name) do
      :undefined -> false
      _ -> true
    end
  end

  @spec check_module_availability([module()]) :: health_status()
  defp check_module_availability(modules) do
    loaded_count = Enum.count(modules, &Code.ensure_loaded?/1)
    total_count = length(modules)

    cond do
      loaded_count == total_count -> :healthy
      loaded_count >= div(total_count, 2) -> :degraded
      true -> :unhealthy
    end
  end

  @spec check_adapter_availability([module()]) :: health_status()
  defp check_adapter_availability(adapters) do
    # Same logic as module availability for now
    check_module_availability(adapters)
  end

  @spec check_ollama_connection() :: :ok | :degraded | :error
  defp check_ollama_connection do
    try do
      # Quick connection test to Ollama service
      case :gen_tcp.connect(~c"localhost", 11_434, [], 1000) do
        {:ok, socket} ->
          :gen_tcp.close(socket)
          :ok

        {:error, :econnrefused} ->
          :degraded

        {:error, _reason} ->
          :error
      end
    catch
      _ -> :error
    end
  end
end
