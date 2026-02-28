defmodule PrismaticAgents.Integration do
  @moduledoc """
  Unified facade for the consolidated integration architecture.

  Provides a single, clean entry point to all integration subsystems:
  - **Event Bus**: Persistent event routing with topic-based pub/sub
  - **Unified Telemetry**: Aggregated metrics with OTLP export readiness
  - **API Gateway**: Circuit-breaker protected unified API surface

  ## Design Principles

  1. **Zero Breaking Changes**: All existing APIs remain unchanged
  2. **Gradual Enablement**: Each subsystem can be enabled independently
  3. **Fail-Safe**: Subsystem failures are isolated and do not cascade
  4. **Observable**: Full telemetry instrumentation from day one

  ## Quick Start

      # Check overall integration status
      {:ok, status} = PrismaticAgents.Integration.status()

      # Publish an event
      {:ok, event_id} = PrismaticAgents.Integration.publish_event("agents.started", %{agent_id: "test"})

      # Get integration health
      {:ok, health} = PrismaticAgents.Integration.health()

      # Execute through API Gateway
      {:ok, result} = PrismaticAgents.Integration.gateway_execute(:agent, :list, %{})

  ## Architecture

  ```
  PrismaticAgents.Integration (Facade)
  |
  +-- Integration.Supervisor (rest_for_one)
      |
      +-- Integration.EventBus (GenServer + ETS persistence)
      |
      +-- Integration.UnifiedTelemetry (GenServer + sliding windows)
      |
      +-- Integration.Gateway (GenServer + circuit breakers)
  ```

  """

  alias PrismaticAgents.Integration.{EventBus, Gateway, UnifiedTelemetry}

  require Logger

  # ----- Status & Health -----

  @doc """
  Returns the overall integration system status.

  Checks all subsystems and returns their individual states
  along with an aggregate health assessment.

  ## Examples

      iex> {:ok, status} = PrismaticAgents.Integration.status()
      iex> Map.has_key?(status, :subsystems)
      true

  """
  @spec status() :: {:ok, map()}
  def status do
    subsystems = subsystem_status()

    running_count = Enum.count(subsystems, fn {_k, v} -> v == :running end)
    total_count = map_size(subsystems)

    {:ok,
     %{
       status: if(running_count == total_count, do: :fully_operational, else: :partial),
       subsystems: subsystems,
       running_count: running_count,
       total_count: total_count,
       checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Returns integration health including telemetry-derived health score.

  ## Examples

      iex> {:ok, health} = PrismaticAgents.Integration.health()
      iex> is_float(health.score)
      true

  """
  @spec health() :: {:ok, map()}
  def health do
    score =
      if subsystem_alive?(:unified_telemetry) do
        case UnifiedTelemetry.health_score() do
          {:ok, s} -> s
          _ -> 0.0
        end
      else
        compute_basic_health_score()
      end

    {:ok,
     %{
       score: score,
       status: health_status_from_score(score),
       subsystems: subsystem_status(),
       checked_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  # ----- Event Bus Operations -----

  @doc """
  Publishes an event through the Event Bus.

  Returns `{:ok, event_id}` if the Event Bus is running,
  or a graceful degradation if it is not.

  ## Examples

      iex> {:ok, id} = PrismaticAgents.Integration.publish_event("test.topic", %{key: "value"})
      iex> is_binary(id)
      true

  """
  @spec publish_event(String.t(), map(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def publish_event(topic, payload, opts \\ []) do
    if subsystem_alive?(:event_bus) do
      EventBus.publish(topic, payload, opts)
    else
      Logger.debug("[Integration] Event Bus not running, event dropped: #{topic}")
      {:error, :event_bus_unavailable}
    end
  end

  @doc """
  Subscribes to events on the Event Bus.
  """
  @spec subscribe(String.t()) :: :ok | {:error, term()}
  def subscribe(topic) do
    if subsystem_alive?(:event_bus) do
      EventBus.subscribe(topic)
    else
      {:error, :event_bus_unavailable}
    end
  end

  @doc """
  Retrieves recent events for a topic.
  """
  @spec recent_events(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def recent_events(topic, opts \\ []) do
    if subsystem_alive?(:event_bus) do
      EventBus.recent_events(topic, opts)
    else
      {:ok, []}
    end
  end

  # ----- Gateway Operations -----

  @doc """
  Executes an operation through the API Gateway with circuit breaker protection.

  ## Examples

      iex> {:ok, agents} = PrismaticAgents.Integration.gateway_execute(:agent, :list, %{})
      iex> is_list(agents)
      true

  """
  @spec gateway_execute(atom(), atom(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  def gateway_execute(subsystem, operation, params \\ %{}, opts \\ []) do
    if subsystem_alive?(:api_gateway) do
      Gateway.execute(subsystem, operation, params, opts)
    else
      {:error, :gateway_unavailable}
    end
  end

  @doc """
  Returns the circuit breaker status for all subsystems.
  """
  @spec circuit_breaker_status() :: {:ok, map()} | {:error, term()}
  def circuit_breaker_status do
    if subsystem_alive?(:api_gateway) do
      Gateway.circuit_breaker_status()
    else
      {:error, :gateway_unavailable}
    end
  end

  # ----- Telemetry Operations -----

  @doc """
  Returns the integration telemetry dashboard.

  ## Examples

      iex> {:ok, dashboard} = PrismaticAgents.Integration.dashboard()
      iex> is_map(dashboard)
      true

  """
  @spec dashboard() :: {:ok, map()} | {:error, term()}
  def dashboard do
    if subsystem_alive?(:unified_telemetry) do
      UnifiedTelemetry.dashboard()
    else
      {:ok, %{status: :telemetry_unavailable, subsystems: subsystem_status()}}
    end
  end

  @doc """
  Returns metrics in OTLP-compatible format for export to external observability systems.
  """
  @spec otlp_export() :: {:ok, map()} | {:error, term()}
  def otlp_export do
    if subsystem_alive?(:unified_telemetry) do
      UnifiedTelemetry.otlp_export()
    else
      {:error, :telemetry_unavailable}
    end
  end

  @doc """
  Records a custom metric value.
  """
  @spec record_metric(String.t(), number(), map()) :: :ok
  def record_metric(name, value, tags \\ %{}) do
    if subsystem_alive?(:unified_telemetry) do
      UnifiedTelemetry.record(name, value, tags)
    else
      :ok
    end
  end

  # ----- Private Helpers -----

  @spec subsystem_status() :: map()
  defp subsystem_status do
    %{
      event_bus: if(subsystem_alive?(:event_bus), do: :running, else: :stopped),
      unified_telemetry: if(subsystem_alive?(:unified_telemetry), do: :running, else: :stopped),
      api_gateway: if(subsystem_alive?(:api_gateway), do: :running, else: :stopped)
    }
  end

  @spec subsystem_alive?(atom()) :: boolean()
  defp subsystem_alive?(subsystem) do
    module =
      case subsystem do
        :event_bus -> PrismaticAgents.Integration.EventBus
        :unified_telemetry -> PrismaticAgents.Integration.UnifiedTelemetry
        :api_gateway -> PrismaticAgents.Integration.Gateway
        _ -> nil
      end

    module != nil and Process.whereis(module) != nil
  end

  @spec compute_basic_health_score() :: float()
  defp compute_basic_health_score do
    running =
      [:event_bus, :unified_telemetry, :api_gateway]
      |> Enum.count(&subsystem_alive?/1)

    Float.round(running / 3.0, 3)
  end

  @spec health_status_from_score(float()) :: atom()
  defp health_status_from_score(score) when score >= 0.9, do: :healthy
  defp health_status_from_score(score) when score >= 0.7, do: :degraded
  defp health_status_from_score(score) when score >= 0.5, do: :unhealthy
  defp health_status_from_score(_score), do: :critical
end
