defmodule PrismaticDark.Application do
  @moduledoc """
  PrismaticDark Reference Application

  Educational surveillance simulation system with strict ethical constraints.

  **IMPORTANT**: This application is designed for educational purposes only.
  All data is synthetic and the system includes multiple safeguards to prevent
  real-world surveillance applications.
  """

  use Application

  @system_purpose "[EDUCATIONAL SIMULATION ONLY - NOT FOR REAL SURVEILLANCE]"

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting PrismaticDark Reference System...")
    Logger.info("System Purpose: #{@system_purpose}")

    # Validate ethical constraints BEFORE starting any processes
    case PrismaticDark.Ethics.validate_startup_constraints() do
      :ok ->
        Logger.info("✅ Ethical constraints validated successfully")

      {:error, reason} ->
        Logger.error("❌ ETHICAL CONSTRAINT VIOLATION: #{reason}")
        Logger.error("🚨 SYSTEM STARTUP BLOCKED - Ethical safeguards activated")
        raise PrismaticDark.Ethics.EthicalViolationError, reason
    end

    children = [
      # PubSub system for real-time monitoring
      {Phoenix.PubSub, name: PrismaticDark.PubSub},

      # Ethical monitoring supervisor (highest priority)
      PrismaticDark.Ethics.Supervisor,

      # Sandbox isolation supervisor
      PrismaticDark.Sandbox.Supervisor,

      # Synthetic data generation supervisor
      PrismaticDark.Synthetic.Supervisor,

      # Domain modeling supervisor
      PrismaticDark.Domain.Supervisor,

      # Telemetry and audit logging
      PrismaticDark.Telemetry,

      # Web interface supervisor
      PrismaticDarkWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: PrismaticDark.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("✅ PrismaticDark Reference System started successfully")
        Logger.info("🎓 Educational mode active - all data is synthetic")
        {:ok, pid}

      {:error, reason} ->
        Logger.error("❌ Failed to start PrismaticDark system: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("Stopping PrismaticDark Reference System...")

    # Generate final audit report
    PrismaticDark.Ethics.generate_shutdown_audit()

    Logger.info("✅ PrismaticDark system stopped safely")
    :ok
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    PrismaticDarkWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
