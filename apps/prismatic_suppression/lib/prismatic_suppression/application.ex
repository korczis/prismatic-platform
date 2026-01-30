defmodule PrismaticSuppression.Application do
  @moduledoc """
  OTP Application for Prismatic Suppression Engine.

  Manages supervised processes for epistemic suppression detection and research.
  All operations are in research-only mode with comprehensive audit logging.

  ## CRITICAL ETHICAL NOTICE

  This application implements DETECTION and RESEARCH capabilities only.
  It cannot and does not perform actual epistemic suppression. The
  "forgetting mechanism" is intentionally absent.

  ## Supervision Tree

      PrismaticSuppression.Supervisor (one_for_one)
      +-- Registry (DetectionRegistry)
      +-- Task.Supervisor (AnalysisSupervisor)
      +-- PrismaticSuppression.DetectionCache (ETS-based cache)
      +-- PrismaticSuppression.AuditLogger (GenServer)
      +-- PrismaticSuppression.EthicsMonitor (GenServer)

  ## Startup Sequence

  1. Validate ethical constraints
  2. Initialize audit logging
  3. Start ethics monitoring
  4. Start detection services
  5. Log startup completion

  """

  use Application

  require Logger

  @system_purpose "[RESEARCH AND DETECTION ONLY - NO ACTUAL SUPPRESSION]"

  @impl true
  def start(_type, _args) do
    Logger.info("[PrismaticSuppression] Starting epistemic suppression detection engine...")
    Logger.info("[PrismaticSuppression] System Purpose: #{@system_purpose}")

    # Validate ethical constraints BEFORE starting any processes
    case PrismaticSuppression.Ethics.validate_startup_constraints() do
      :ok ->
        Logger.info("[PrismaticSuppression] Ethical constraints validated successfully")

      {:error, reason} ->
        Logger.error("[PrismaticSuppression] ETHICAL CONSTRAINT VIOLATION: #{reason}")
        Logger.error("[PrismaticSuppression] STARTUP BLOCKED - Ethical safeguards activated")
        raise PrismaticSuppression.Ethics.EthicalViolationError, reason
    end

    children = [
      # Detection Registry
      {Registry, keys: :unique, name: PrismaticSuppression.DetectionRegistry},

      # Analysis Task Supervisor
      {Task.Supervisor, name: PrismaticSuppression.AnalysisSupervisor},

      # Detection Cache (ETS-backed)
      PrismaticSuppression.DetectionCache,

      # Audit Logger (mandatory for all operations)
      PrismaticSuppression.AuditLogger,

      # Ethics Monitor (continuous constraint validation)
      PrismaticSuppression.EthicsMonitor
    ]

    opts = [strategy: :one_for_one, name: PrismaticSuppression.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[PrismaticSuppression] Detection engine started successfully")
        Logger.info("[PrismaticSuppression] Research mode active - detection only")
        {:ok, pid}

      {:error, reason} ->
        Logger.error("[PrismaticSuppression] Failed to start: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[PrismaticSuppression] Stopping detection engine...")

    # Generate final audit report
    PrismaticSuppression.Ethics.generate_shutdown_audit()

    Logger.info("[PrismaticSuppression] Detection engine stopped safely")
    :ok
  end
end
