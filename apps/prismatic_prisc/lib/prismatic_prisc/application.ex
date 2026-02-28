defmodule PrismaticPrisc.Application do
  @moduledoc """
  PriSC Application supervisor.

  Starts the core PriSC services:
  - EventStore for immutable audit trail
  - StateMachine for life status management

  ## Configuration

      config :prismatic_prisc,
        enabled: true,
        autostart: false,
        heartbeat_timeout_days: 21,
        pending_duration_days: 21,
        finalizing_duration_days: 30,
        grace_period_days: 10

  ## Environment Variables

  - `PRISC_ENABLED` - Enable PriSC services (default: false)
  - `PRISC_AUTOSTART` - Auto-start state machine (default: false)

  """

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    children = build_children()

    opts = [strategy: :one_for_one, name: PrismaticPrisc.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        if enabled?() do
          Logger.info("[PrismaticPrisc] PriSC services started")
        end

        {:ok, pid}

      error ->
        error
    end
  end

  defp build_children do
    if enabled?() do
      [
        # Audit trail (must start first)
        PrismaticPrisc.Audit.EventStore,

        # Vault storage for secrets
        PrismaticPrisc.Vault.SecretStorage,
        PrismaticPrisc.Vault.ReleaseController,

        # Governance
        PrismaticPrisc.Guardian.Council,

        # Core state machine (starts last)
        {PrismaticPrisc.StateMachine, autostart: autostart?()}
      ]
    else
      []
    end
  end

  defp enabled? do
    env_enabled? = System.get_env("PRISC_ENABLED", "false") == "true"
    config_enabled? = Application.get_env(:prismatic_prisc, :enabled, false)

    not_test? = Application.get_env(:prismatic_prisc, :env, :prod) != :test

    (env_enabled? or config_enabled?) and not_test?
  end

  defp autostart? do
    env_autostart? = System.get_env("PRISC_AUTOSTART", "false") == "true"
    config_autostart? = Application.get_env(:prismatic_prisc, :autostart, false)

    env_autostart? or config_autostart?
  end
end
