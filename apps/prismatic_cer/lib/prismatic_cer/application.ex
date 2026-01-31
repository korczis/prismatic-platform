defmodule PrismaticCer.Application do
  @moduledoc """
  OTP Application for Prismatic CER Compliance Platform.

  Supervises:
  - ETS cache management
  - Monitoring scheduler
  - Background job processing
  - Telemetry handlers
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    # Check if we should start based on product isolation
    if should_start?() do
      start_supervised()
    else
      # Return minimal supervisor with no children for isolation
      opts = [strategy: :one_for_one, name: PrismaticCer.MinimalSupervisor]
      Supervisor.start_link([], opts)
    end
  end

  defp should_start? do
    # Check if ProductGate is available and use it
    if Code.ensure_loaded?(PrismaticKernel.ProductGate) do
      # CER is not in the core perimeter product but may be required
      PrismaticKernel.ProductGate.should_start?(:prismatic_cer)
    else
      # Fallback: CER starts unless we're in a specific product mode
      case System.get_env("PRISMATIC_PRODUCT") do
        nil -> true  # Default to starting if no product set
        "perimeter" -> false  # Don't start in perimeter-only mode
        "ai_drift" -> false   # Don't start in ai_drift mode
        "sparkline" -> false  # Don't start in sparkline mode
        _ -> true
      end
    end
  end

  defp start_supervised do
    children = [
      # ETS cache manager
      PrismaticCer.Cache,
      # Registry for monitoring processes
      {Registry, keys: :unique, name: PrismaticCer.MonitorRegistry},
      # Monitoring supervisor
      PrismaticCer.Monitoring.Supervisor,
      # Telemetry handlers
      PrismaticCer.Telemetry
      # PDF generation supervisor (Chrome-based) - DISABLED for production
      # Only needed for PDF report generation, not for HTML upload/display
      # {ChromicPDF, chromic_pdf_opts()}
    ]

    opts = [strategy: :one_for_one, name: PrismaticCer.Supervisor]

    Logger.info("Starting Prismatic CER Compliance Platform")

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("Prismatic CER started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("Failed to start Prismatic CER: #{inspect(reason)}")
        error
    end
  end

  # ChromicPDF configuration for production-grade PDF generation (DISABLED)
  # Supports Czech UTF-8 characters and professional document styling
  # defp chromic_pdf_opts do
  #   [
  #     # Session pool for concurrent PDF generation
  #     session_pool: [size: 2],
  #     # Disable GPU for server environments
  #     no_sandbox: true,
  #     # Chrome/Chromium path (auto-detected if not set)
  #     # chrome_executable: "/usr/bin/chromium-browser",
  #     # Timeout for PDF generation (30 seconds default)
  #     timeout: 30_000,
  #     # Disable Chrome's output (cleaner logs)
  #     discard_stderr: true
  #   ]
  # end
end
