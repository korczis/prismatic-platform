defmodule PrismaticCore.Integration.Supervisor do
  @moduledoc """
  Supervisor for the Prismatic Integration Layer.

  Manages the three core integration services:
  1. Gateway -- circuit-broken cross-domain function calls
  2. EventBus -- persistent cross-domain event sourcing
  3. UnifiedTelemetry -- aggregated observability

  ## Supervision Strategy

  Uses `:rest_for_one` -- if the Gateway crashes, EventBus and Telemetry
  restart too (since they may depend on gateway health state). If only
  UnifiedTelemetry crashes, the other two stay up.

  ## Usage

  Add to your application supervisor:

      children = [
        # ... existing children
        {PrismaticCore.Integration.Supervisor, []}
      ]

  Or start standalone:

      {:ok, pid} = PrismaticCore.Integration.Supervisor.start_link([])

  ## Configuration

      config :prismatic_core, PrismaticCore.Integration.Supervisor,
        enabled: true,
        gateway: [],       # Gateway options
        event_bus: [],      # EventBus options
        telemetry: []       # UnifiedTelemetry options

  """

  use Supervisor

  @doc """
  Start the integration layer supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    app_config =
      Application.get_env(:prismatic_core, __MODULE__, [])
      |> Keyword.merge(opts)

    enabled = Keyword.get(app_config, :enabled, true)

    if enabled do
      gateway_opts = Keyword.get(app_config, :gateway, [])
      event_bus_opts = Keyword.get(app_config, :event_bus, [])
      telemetry_opts = Keyword.get(app_config, :telemetry, [])

      children = [
        {PrismaticCore.Integration.Gateway, gateway_opts},
        {PrismaticCore.Integration.EventBus, event_bus_opts},
        {PrismaticCore.Integration.UnifiedTelemetry, telemetry_opts}
      ]

      Supervisor.init(children, strategy: :rest_for_one)
    else
      Supervisor.init([], strategy: :one_for_one)
    end
  end
end
