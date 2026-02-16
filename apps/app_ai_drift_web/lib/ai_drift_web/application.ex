defmodule AppAiDriftWeb.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    require Logger

    # Use new ProductGate for application gating
    if not PrismaticKernel.ProductGate.should_start?(:app_ai_drift_web) do
      mode = PrismaticKernel.ProductGate.mode_description()
      Logger.warning("[AppAiDriftWeb] Skipping AppAiDriftWeb startup - Running in #{mode}")
      Logger.info("[AppAiDriftWeb] Starting noop supervisor to satisfy OTP Application contract")

      {:ok, pid} =
        Supervisor.start_link([], strategy: :one_for_one, name: AppAiDriftWeb.NoopSupervisor)

      {:ok, pid}
    else
      # GUARDRAIL: Enforce AI Drift must be started via canonical script
      enforce_script_start!()

      children = [
        # Start the Telemetry supervisor
        AppAiDriftWeb.Telemetry,
        # Start the Endpoint (http/https)
        AppAiDriftWeb.Endpoint
        # Start a worker by calling: AppAiDriftWeb.Worker.start_link(arg)
        # {AppAiDriftWeb.Worker, arg}
      ]

      # See https://hexdocs.pm/elixir/Supervisor.html
      # for other strategies and supported options
      opts = [strategy: :one_for_one, name: AppAiDriftWeb.Supervisor]
      Supervisor.start_link(children, opts)
    end
  end

  @doc """
  Check if the application should run in standalone mode.
  Returns true if STANDALONE environment variable is set to "true", "1", "yes" or "YES".

  @deprecated Use PrismaticKernel.ProductGate.should_start?/1 instead
  """
  def standalone_mode? do
    # Delegate to ProductGate for backward compatibility
    PrismaticKernel.ProductGate.standalone_mode?()
  end

  # Enforce that AI Drift is started only via the canonical script.
  # This guardrail prevents accidental direct startup via mix phx.server.
  defp enforce_script_start! do
    product = System.get_env("PRISMATIC_PRODUCT")
    env = System.get_env("MIX_ENV", "dev")
    started = System.get_env("AI_DRIFT_STARTED_BY_SCRIPT") == "true"

    if product == "ai_drift" and env == "dev" and not started do
      raise """

      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      AI DRIFT STARTUP BLOCKED
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

      AI Drift must be started ONLY via the canonical script:
      /Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone/scripts/start_ai_drift_server.sh

      Do NOT start via:
      - mix phx.server
      - iex -S mix phx.server
      - or any other direct method

      To start AI Drift properly:
      ./ai_drift_standalone/scripts/start_ai_drift_server.sh

      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      """
    end
  end
end
