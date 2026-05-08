defmodule PrismaticPerimeterWeb.Application do
  @moduledoc """
  OTP Application for Prismatic Perimeter Web.

  This application provides the web interface for Prismatic Perimeter with product isolation support.
  """

  use Application

  require Logger

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    cond do
      not auto_start_enabled?() ->
        Logger.info(
          "[PrismaticPerimeterWeb] Skipping auto-start (set START_PRISMATIC_PERIMETER_WEB=true, " <>
            "PRISMATIC_PRODUCT=perimeter, or config :prismatic_perimeter_web, :auto_start, true)"
        )

        Supervisor.start_link([],
          strategy: :one_for_one,
          name: PrismaticPerimeterWeb.MinimalSupervisor
        )

      should_start?() ->
        start_supervised()

      true ->
        Supervisor.start_link([],
          strategy: :one_for_one,
          name: PrismaticPerimeterWeb.MinimalSupervisor
        )
    end
  end

  defp auto_start_enabled? do
    System.get_env("START_PRISMATIC_PERIMETER_WEB") == "true" or
      System.get_env("PRISMATIC_PRODUCT") == "perimeter" or
      Application.get_env(:prismatic_perimeter_web, :auto_start, false) == true
  end

  defp should_start? do
    # Check if ProductGate is available and use it
    if Code.ensure_loaded?(PrismaticKernel.ProductGate) do
      PrismaticKernel.ProductGate.should_start?(:prismatic_perimeter_web)
    else
      # Fallback: Check environment directly
      case System.get_env("PRISMATIC_PRODUCT") do
        "perimeter" -> true
        nil -> true
        _ -> false
      end
    end
  end

  defp start_supervised do
    Logger.info("[PrismaticPerimeterWeb] Starting application...")

    base_children = [
      # Telemetry
      PrismaticPerimeterWeb.Telemetry,

      # Registry owned by prismatic_perimeter, NOT by prismatic_perimeter_web
      # {Registry, keys: :unique, name: PrismaticPerimeter.TenantRegistry},

      # Memory Store for Phases 2-4 (before database layer)
      PrismaticPerimeterWeb.MemoryStore,

      # Security Infrastructure (use web-specific modules)
      PrismaticPerimeterWeb.Security.Authentication,
      PrismaticPerimeterWeb.Security.RateLimiter,

      # Monitoring Infrastructure (use web-specific modules)
      PrismaticPerimeterWeb.Monitoring.MetricsCollector,
      PrismaticPerimeterWeb.Monitoring.HealthCheck

      # Core Services: ALL owned by prismatic_perimeter, NOT by prismatic_perimeter_web
      # This app only provides web interface, business logic is handled by prismatic_perimeter
    ]

    # Add ChromicPDF if needed (but NOT if already started or Chrome unavailable)
    children =
      if Application.get_env(:prismatic_perimeter_web, :env, :prod) != :test and should_start?() and
           not chromic_pdf_started?() and chrome_available?() do
        base_children ++ [{ChromicPDF, chromic_pdf_opts()}]
      else
        base_children
      end

    # Add Sandbox.Supervisor conditionally based on configuration
    children =
      if Application.get_env(:prismatic_perimeter, :sandbox_enabled, true) do
        children ++ [{PrismaticPerimeterWeb.Sandbox.Supervisor, sandbox_opts()}]
      else
        children
      end

    # Add Endpoint as the LAST child - must start after all other services
    children = children ++ [PrismaticPerimeterWeb.Endpoint]

    opts = [strategy: :rest_for_one, name: PrismaticPerimeterWeb.Supervisor]

    Logger.info("[PrismaticPerimeter] Starting application...")

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticPerimeterWeb] Application started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("[PrismaticPerimeterWeb] Failed to start: #{inspect(reason)}")
        error
    end
  end

  defp chromic_pdf_started? do
    # Check if ChromicPDF is already running
    case Process.whereis(ChromicPDF) do
      nil -> false
      pid when is_pid(pid) -> true
    end
  end

  defp chrome_available? do
    # Check if any Chrome/Chromium executable is available on the system
    chrome_executables = [
      "chromium-browser",
      "chromium",
      "google-chrome",
      "chrome",
      "/usr/bin/chromium-browser",
      "/usr/bin/chromium",
      "/usr/bin/google-chrome"
    ]

    Enum.any?(chrome_executables, fn exe ->
      case System.find_executable(exe) do
        nil -> false
        _path -> true
      end
    end)
  end

  defp chromic_pdf_opts do
    # ChromicPDF configuration options
    [
      # Session pool for concurrent PDF generation
      session_pool: [size: 2],
      # Disable GPU for server environments
      no_sandbox: true,
      # Timeout for PDF generation (30 seconds default)
      timeout: 30_000,
      # Disable Chrome's output (cleaner logs)
      discard_stderr: true
    ]
  end

  @impl true
  @spec stop(map() | term()) :: term()
  def stop(_state) do
    Logger.info("[PrismaticPerimeter] Stopping application...")
    :ok
  end

  @doc """
  Returns health status of all services.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    checks = %{
      # Security Infrastructure (P0 #1315) - web-specific modules
      authentication: check_genserver(PrismaticPerimeterWeb.Security.Authentication),
      rate_limiter: check_genserver(PrismaticPerimeterWeb.Security.RateLimiter),

      # Monitoring Infrastructure (P0 #1316) - web-specific modules
      metrics_collector: check_genserver(PrismaticPerimeterWeb.Monitoring.MetricsCollector),
      health_check: check_genserver(PrismaticPerimeterWeb.Monitoring.HealthCheck),

      # Core Services: Health checked but owned by prismatic_perimeter, NOT by prismatic_perimeter_web
      # These are checked for connectivity but not started by this app
      monitor_supervisor: check_supervisor(PrismaticPerimeter.AttackSurface.MonitorSupervisor),
      threat_intelligence: check_genserver(PrismaticPerimeter.ThreatIntelligence.Aggregator),
      compliance: check_genserver(PrismaticPerimeter.Compliance.Assessor),
      risk_scorer: check_genserver(PrismaticPerimeter.Risk.UnifiedScorer),
      exposure_analyzer: check_genserver(PrismaticPerimeter.Exposure.Analyzer),
      cve_inference: check_genserver(PrismaticPerimeter.CVE.Inference),
      breach_detector: check_genserver(PrismaticPerimeter.Breach.Detector),
      remediation: check_genserver(PrismaticPerimeter.Remediation.Recommender),
      audit_exporter: check_genserver(PrismaticPerimeter.Audit.Exporter)
    }

    all_healthy = Enum.all?(checks, fn {_k, v} -> v == :healthy end)

    status = %{
      healthy: all_healthy,
      services: checks,
      timestamp: DateTime.utc_now()
    }

    {:ok, status}
  end

  defp check_supervisor(name) do
    case Process.whereis(name) do
      nil -> :down
      pid when is_pid(pid) -> :healthy
    end
  end

  defp check_genserver(name) do
    case Process.whereis(name) do
      nil -> :down
      pid when is_pid(pid) -> :healthy
    end
  end

  defp sandbox_opts do
    Application.get_env(:prismatic_perimeter, :sandbox, [])
  end
end
