# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticCore.Integration do
  @moduledoc """
  Facade module for the Prismatic Integration Layer.

  Provides convenient access to the three integration subsystems:

  - **Gateway** -- resilient cross-domain function calls with circuit breakers
  - **EventBus** -- persistent cross-domain event sourcing with replay
  - **UnifiedTelemetry** -- aggregated observability across all 79 apps

  ## Quick Start

  Add the integration supervisor to your application:

      # In prismatic_core/lib/prismatic_core/application.ex
      children = [
        # ... existing children
        PrismaticCore.Integration.Supervisor
      ]

  Then use the integration layer:

      # Cross-domain call with circuit protection
      {:ok, result} = PrismaticCore.Integration.call(
        :osint,
        {PrismaticOsintCore, :investigate, [target]}
      )

      # Emit cross-domain event
      PrismaticCore.Integration.emit_event(
        :bifurcation,
        :detection_complete,
        %{type: :hopf, confidence: 0.92}
      )

      # Subscribe to domain events
      PrismaticCore.Integration.subscribe(:bifurcation)

      # Get platform health
      health = PrismaticCore.Integration.health()

  ## Architecture

  ```
  +---------------------------------------------------------+
  | PrismaticCore.Integration (Facade)                      |
  |                                                         |
  |  +----------------+  +-------------+  +--------------+  |
  |  | Gateway        |  | EventBus    |  | Unified      |  |
  |  | - Circuit      |  | - Emit      |  | Telemetry    |  |
  |  |   Breakers     |  | - Subscribe |  | - Aggregate  |  |
  |  | - Health-aware  |  | - Replay    |  | - Export     |  |
  |  |   Routing      |  | - Dead      |  | - Dashboard  |  |
  |  | - Retry/       |  |   Letter    |  |   Feed       |  |
  |  |   Fallback     |  | - Persist   |  | - OTLP       |  |
  |  +----------------+  +-------------+  +--------------+  |
  |                                                         |
  |  Supervisor (rest_for_one)                              |
  +---------------------------------------------------------+
          |              |               |
       79 Apps       Phoenix.PubSub    :telemetry
  ```
  """

  alias PrismaticCore.Integration.{EventBus, Gateway, UnifiedTelemetry}

  # -------------------------------------------------------------------
  # Gateway delegation
  # -------------------------------------------------------------------

  @doc """
  Execute a cross-domain function call through the gateway.

  See `PrismaticCore.Integration.Gateway.call/3` for full documentation.

  ## Examples

      {:ok, result} = PrismaticCore.Integration.call(
        :osint,
        {PrismaticOsintCore, :investigate, ["example.com", [depth: 3]]} # REAL:DOCTEST_OK - documentation/test example
      )

      # With retry and fallback
      {:ok, result} = PrismaticCore.Integration.call(
        :bifurcation,
        {PrismaticBifurcation, :detect, [signal]},
        retry: 2,
        timeout: 60_000,
        fallback: fn -> {:ok, :no_detection} end
      )

  """
  @spec call(Gateway.domain(), Gateway.mfa_tuple(), Gateway.call_opts()) ::
          {:ok, term()} | {:error, term()}
  defdelegate call(domain, mfa, opts \\ []), to: Gateway

  @doc """
  Get health status for a specific domain.
  """
  @spec domain_health(Gateway.domain()) :: {:ok, map()} | {:error, :unknown_domain}
  defdelegate domain_health(domain), to: Gateway

  @doc """
  Get overall platform health from the gateway.
  """
  @spec health() :: Gateway.gateway_health()
  defdelegate health(), to: Gateway

  @doc """
  List all registered integration domains.
  """
  @spec list_domains() :: [Gateway.domain()]
  defdelegate list_domains(), to: Gateway

  @doc """
  Register a new domain at runtime.
  """
  @spec register_domain(Gateway.domain(), [module()], keyword()) :: :ok
  defdelegate register_domain(domain, modules, opts \\ []), to: Gateway

  @doc """
  Reset a domain's circuit breaker.
  """
  @spec reset_circuit(Gateway.domain()) :: :ok | {:error, :unknown_domain}
  defdelegate reset_circuit(domain), to: Gateway

  @doc """
  Get gateway metrics.
  """
  @spec gateway_metrics() :: map()
  defdelegate gateway_metrics(), to: Gateway, as: :metrics

  # -------------------------------------------------------------------
  # EventBus delegation
  # -------------------------------------------------------------------

  @doc """
  Emit a cross-domain event.

  See `PrismaticCore.Integration.EventBus.emit/4` for full documentation.

  ## Examples

      PrismaticCore.Integration.emit_event(
        :agents,
        :task_completed,
        %{agent_id: "osint-1", task_id: "t_abc", result: :success},
        correlation_id: "session_xyz"
      )

  """
  @spec emit_event(EventBus.domain(), EventBus.event_type(), map(), EventBus.emit_opts()) ::
          :ok | {:error, term()}
  defdelegate emit_event(domain, event_type, payload, opts \\ []), to: EventBus, as: :emit

  @doc """
  Subscribe to all events from a domain.
  """
  @spec subscribe(EventBus.domain()) :: :ok | {:error, term()}
  defdelegate subscribe(domain), to: EventBus

  @doc """
  Subscribe to a specific event type from a domain.
  """
  @spec subscribe_event(EventBus.domain(), EventBus.event_type()) :: :ok | {:error, term()}
  def subscribe_event(domain, event_type) do
    EventBus.subscribe(domain, event_type)
  end

  @doc """
  Replay events from the persistence buffer.
  """
  @spec replay(EventBus.domain(), EventBus.replay_opts()) :: [EventBus.envelope()]
  defdelegate replay(domain, opts \\ []), to: EventBus

  @doc """
  Get dead letter queue entries.
  """
  @spec dead_letters(keyword()) :: [map()]
  defdelegate dead_letters(opts \\ []), to: EventBus

  @doc """
  Get event bus metrics.
  """
  @spec event_bus_metrics() :: map()
  defdelegate event_bus_metrics(), to: EventBus, as: :metrics

  # -------------------------------------------------------------------
  # UnifiedTelemetry delegation
  # -------------------------------------------------------------------

  @doc """
  Get aggregated metrics for a domain.
  """
  @spec telemetry_for(UnifiedTelemetry.domain()) :: UnifiedTelemetry.domain_summary()
  defdelegate telemetry_for(domain), to: UnifiedTelemetry, as: :domain_metrics

  @doc """
  Get platform-wide telemetry summary.
  """
  @spec telemetry_summary() :: map()
  defdelegate telemetry_summary(), to: UnifiedTelemetry, as: :platform_summary

  @doc """
  Get metric history for a specific event pattern.
  """
  @spec metric_history(UnifiedTelemetry.event_name(), keyword()) ::
          [UnifiedTelemetry.aggregated_metric()]
  defdelegate metric_history(event_name, opts \\ []), to: UnifiedTelemetry

  @doc """
  Export telemetry data for external consumption (OTLP, Prometheus, etc.).
  """
  @spec telemetry_export() :: map()
  defdelegate telemetry_export(), to: UnifiedTelemetry, as: :export

  # -------------------------------------------------------------------
  # Convenience: Combined status
  # -------------------------------------------------------------------

  @doc """
  Get a combined status report from all three integration subsystems.

  Returns gateway health, event bus metrics, and telemetry summary
  in a single call for dashboard consumption.

  ## Examples

      status = PrismaticCore.Integration.status()
      # %{
      #   gateway: %{status: :healthy, ...},
      #   event_bus: %{total_events_emitted: 1234, ...},
      #   telemetry: %{total_events: 56789, ...}
      # }

  """
  @spec status() :: map()
  def status do
    %{
      gateway: safe_call(fn -> Gateway.health() end, %{status: :unavailable}),
      event_bus: safe_call(fn -> EventBus.metrics() end, %{status: :unavailable}),
      telemetry: safe_call(fn -> UnifiedTelemetry.platform_summary() end, %{status: :unavailable})
    }
  end

  defp safe_call(fun, default) do
    fun.()
  rescue
    _ -> default
  catch
    :exit, _ -> default
  end
end
