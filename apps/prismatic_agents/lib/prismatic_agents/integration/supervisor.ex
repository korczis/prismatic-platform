defmodule PrismaticAgents.Integration.Supervisor do
  @moduledoc """
  Supervision tree for the consolidated integration layer.

  Manages the lifecycle of all integration subsystems:
  - Event Bus: Persistent event routing with topic-based pub/sub
  - Unified Telemetry: Aggregated metrics with OTLP export readiness
  - API Gateway: Circuit-breaker protected unified API surface

  ## Supervision Strategy

  Uses `:rest_for_one` strategy because subsystems have ordered dependencies:
  1. Event Bus starts first (other components publish events)
  2. Unified Telemetry starts next (collects metrics from Event Bus)
  3. API Gateway starts last (depends on both for health checks)

  ## Gradual Enablement

  Each subsystem can be independently enabled/disabled via application config:

      config :prismatic_agents, :integration,
        event_bus: true,
        unified_telemetry: true,
        api_gateway: false  # Enable after validation

  ## Examples

      # Check integration status
      {:ok, status} = PrismaticAgents.Integration.Supervisor.status()
      # => {:ok, %{event_bus: :running, unified_telemetry: :running, api_gateway: :disabled}}

  """

  use Supervisor

  require Logger

  @doc """
  Starts the integration supervisor with configured subsystems.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(keyword()) :: {:ok, {Supervisor.sup_flags(), [Supervisor.child_spec()]}}
  def init(_opts) do
    config = integration_config()

    children =
      []
      |> maybe_add_child(config, :event_bus, PrismaticAgents.Integration.EventBus)
      |> maybe_add_child(config, :unified_telemetry, PrismaticAgents.Integration.UnifiedTelemetry)
      |> maybe_add_child(config, :api_gateway, PrismaticAgents.Integration.Gateway)
      |> Enum.reverse()

    enabled_count = length(children)
    total_count = 3

    Logger.info(
      "[Integration.Supervisor] Starting with #{enabled_count}/#{total_count} subsystems enabled"
    )

    Supervisor.init(children, strategy: :rest_for_one)
  end

  @doc """
  Returns the status of all integration subsystems.

  ## Examples

      iex> {:ok, status} = PrismaticAgents.Integration.Supervisor.status()
      iex> is_map(status)
      true

  """
  @spec status() :: {:ok, map()}
  def status do
    config = integration_config()

    subsystems = %{
      event_bus: subsystem_status(:event_bus, config, PrismaticAgents.Integration.EventBus),
      unified_telemetry:
        subsystem_status(
          :unified_telemetry,
          config,
          PrismaticAgents.Integration.UnifiedTelemetry
        ),
      api_gateway: subsystem_status(:api_gateway, config, PrismaticAgents.Integration.Gateway)
    }

    {:ok, subsystems}
  end

  @doc """
  Returns whether a specific subsystem is enabled and running.
  """
  @spec subsystem_alive?(atom()) :: boolean()
  def subsystem_alive?(subsystem) do
    module =
      case subsystem do
        :event_bus -> PrismaticAgents.Integration.EventBus
        :unified_telemetry -> PrismaticAgents.Integration.UnifiedTelemetry
        :api_gateway -> PrismaticAgents.Integration.Gateway
        _ -> nil
      end

    module != nil and Process.whereis(module) != nil
  end

  # Private helpers

  @spec integration_config() :: map()
  defp integration_config do
    defaults = %{
      event_bus: true,
      unified_telemetry: true,
      api_gateway: true
    }

    case Application.get_env(:prismatic_agents, :integration) do
      nil ->
        defaults

      config when is_list(config) ->
        Map.merge(defaults, Map.new(config))

      config when is_map(config) ->
        Map.merge(defaults, config)
    end
  end

  @spec maybe_add_child([Supervisor.child_spec()], map(), atom(), module()) :: [
          Supervisor.child_spec()
        ]
  defp maybe_add_child(children, config, key, module) do
    if Map.get(config, key, false) do
      Logger.info("[Integration.Supervisor] Enabling subsystem: #{key}")
      [module | children]
    else
      Logger.info("[Integration.Supervisor] Subsystem disabled: #{key}")
      children
    end
  end

  @spec subsystem_status(atom(), map(), module()) :: :running | :stopped | :disabled
  defp subsystem_status(key, config, module) do
    cond do
      not Map.get(config, key, false) -> :disabled
      Process.whereis(module) != nil -> :running
      true -> :stopped
    end
  end
end
