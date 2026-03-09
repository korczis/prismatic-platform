defmodule PrismaticAcademy.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # High-performance topic registry (ETS-based)
      PrismaticAcademy.TopicRegistry,
      # Interconnection engine for semantic linking
      PrismaticAcademy.InterconnectionEngine,
      # Academy case registry (legacy support)
      {Registry, keys: :unique, name: PrismaticAcademy.CaseRegistry},
      # Academy progress tracker
      PrismaticAcademy.ProgressTracker,
      # Academy session manager
      PrismaticAcademy.SessionManager,
      # Academy telemetry
      PrismaticAcademy.Telemetry,
      # Unified progress tracker for Academy-DD integration
      PrismaticAcademy.UnifiedProgressTracker
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: PrismaticAcademy.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
