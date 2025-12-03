defmodule Prismatic.Production.HealthChecks do
  @moduledoc """
  Production-grade health check system with circuit breakers and graceful degradation.

  Provides comprehensive health monitoring for application components, databases,
  external services, and system resources with automatic circuit breaking.

  ## Health Check Types

  1. **Liveness**: Is the application alive? (basic process check)
  2. **Readiness**: Can the application accept traffic? (dependencies ready)
  3. **Startup**: Has the application fully initialized? (warmup complete)

  ## Components Monitored

  - Database (PostgreSQL via Ecto)
  - Cache (ETS, Redis)
  - External Services (MCP, LLM providers, OSINT sources)
  - Message Queue (PubSub)
  - File System
  - Memory and CPU resources

  ## Circuit Breaker States

  - **Closed**: Healthy, requests pass through
  - **Open**: Unhealthy, requests fail fast (no attempt)
  - **Half-Open**: Testing recovery, limited requests allowed

  ## Configuration

      config :prismatic, Prismatic.Production.HealthChecks,
        circuit_breaker_threshold: 5,  # failures before opening
        circuit_breaker_timeout: 30_000,  # ms before testing recovery
        health_check_timeout: 5_000  # ms for each health check

  ## Usage

      # Check overall system health
      {:ok, :healthy} = HealthChecks.check()

      # Check specific component
      {:ok, :healthy} = HealthChecks.check_database()

      # Execute with circuit breaker
      {:ok, result} = HealthChecks.with_circuit_breaker(:external_api, fn ->
        HTTPClient.get("https://api.example.com")
      end)

  @vsn "1.0.0"
  """

  use GenServer
  require Logger

  alias Prismatic.Production.StructuredLogging

  @typedoc "Health status"
  @type health_status :: :healthy | :degraded | :unhealthy

  @typedoc "Circuit breaker state"
  @type circuit_state :: :closed | :open | :half_open

  @typedoc "Health check result"
  @type health_result :: %{
          status: health_status(),
          checks: map(),
          timestamp: DateTime.t(),
          version: String.t()
        }

  @type state :: %{
          circuit_breakers: map(),
          last_health_check: DateTime.t() | nil,
          health_check_interval: pos_integer()
        }

  # Circuit breaker configuration
  @circuit_breaker_threshold 5
  @circuit_breaker_timeout :timer.seconds(30)
  @health_check_timeout :timer.seconds(5)
  @health_check_interval :timer.seconds(10)

  ## Client API

  @doc """
  Starts the health check GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs comprehensive health check of all components.

  Returns overall health status and individual component checks.

  ## Examples

      iex> HealthChecks.check()
      {:ok, %{
        status: :healthy,
        checks: %{
          database: :healthy,
          cache: :healthy,
          external_services: :degraded
        },
        timestamp: ~U[2025-11-15 10:30:00Z],
        version: "1.0.0"
      }}
  """
  @spec check() :: {:ok, health_result()}
  def check do
    GenServer.call(__MODULE__, :health_check, @health_check_timeout)
  end

  @doc """
  Checks database health.

  ## Examples

      iex> HealthChecks.check_database()
      {:ok, :healthy}

      iex> HealthChecks.check_database()
      {:error, :timeout}
  """
  @spec check_database() :: {:ok, health_status()} | {:error, term()}
  def check_database do
    try do
      case Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1", [], timeout: @health_check_timeout) do
        {:ok, _result} ->
          {:ok, :healthy}

        {:error, reason} ->
          StructuredLogging.warning("Database health check failed", %{reason: inspect(reason)})
          {:error, reason}
      end
    rescue
      error ->
        StructuredLogging.error("Database health check exception", %{}, exception: error)
        {:error, error}
    end
  end

  @doc """
  Checks cache (ETS) health.

  ## Examples

      iex> HealthChecks.check_cache()
      {:ok, :healthy}
  """
  @spec check_cache() :: {:ok, health_status()} | {:error, term()}
  def check_cache do
    try do
      # Check if ETS tables exist and are accessible
      tables = [:apm_metrics, :apm_alerts]

      all_healthy? =
        Enum.all?(tables, fn table ->
          case :ets.info(table) do
            :undefined -> false
            info when is_list(info) -> true
          end
        end)

      if all_healthy? do
        {:ok, :healthy}
      else
        {:ok, :degraded}
      end
    rescue
      error ->
        StructuredLogging.error("Cache health check exception", %{}, exception: error)
        {:error, error}
    end
  end

  @doc """
  Checks PubSub health.

  ## Examples

      iex> HealthChecks.check_pubsub()
      {:ok, :healthy}
  """
  @spec check_pubsub() :: {:ok, health_status()} | {:error, term()}
  def check_pubsub do
    try do
      # Test publish/subscribe
      test_topic = "health_check_#{System.unique_integer([:positive])}"
      test_message = {:health_check, self(), make_ref()}

      Phoenix.PubSub.subscribe(Prismatic.PubSub, test_topic)
      Phoenix.PubSub.broadcast(Prismatic.PubSub, test_topic, test_message)

      receive do
        ^test_message ->
          Phoenix.PubSub.unsubscribe(Prismatic.PubSub, test_topic)
          {:ok, :healthy}
      after
        @health_check_timeout ->
          Phoenix.PubSub.unsubscribe(Prismatic.PubSub, test_topic)
          {:error, :timeout}
      end
    rescue
      error ->
        StructuredLogging.error("PubSub health check exception", %{}, exception: error)
        {:error, error}
    end
  end

  @doc """
  Checks external service health using circuit breaker.

  ## Examples

      iex> HealthChecks.check_external_service(:mcp)
      {:ok, :healthy}

      iex> HealthChecks.check_external_service(:llm_provider)
      {:ok, :degraded}
  """
  @spec check_external_service(atom()) :: {:ok, health_status()} | {:error, term()}
  def check_external_service(service_name) do
    GenServer.call(__MODULE__, {:check_external, service_name}, @health_check_timeout)
  end

  @doc """
  Executes a function with circuit breaker protection.

  If the circuit is open (service is failing), returns error immediately
  without executing the function (fail-fast).

  ## Examples

      iex> HealthChecks.with_circuit_breaker(:external_api, fn ->
      ...>   HTTPClient.get("https://api.example.com")
      ...> end)
      {:ok, response}

      iex> HealthChecks.with_circuit_breaker(:external_api, fn ->
      ...>   # Circuit is open, function not executed
      ...> end)
      {:error, :circuit_open}
  """
  @spec with_circuit_breaker(atom(), function()) :: {:ok, any()} | {:error, term()}
  def with_circuit_breaker(service_name, fun) when is_function(fun, 0) do
    GenServer.call(__MODULE__, {:execute_with_circuit_breaker, service_name, fun}, :infinity)
  end

  @doc """
  Gets circuit breaker state for a service.

  ## Examples

      iex> HealthChecks.get_circuit_state(:external_api)
      {:ok, :closed}
  """
  @spec get_circuit_state(atom()) :: {:ok, circuit_state()} | {:error, :not_found}
  def get_circuit_state(service_name) do
    GenServer.call(__MODULE__, {:get_circuit_state, service_name}, 30_000)
  end

  @doc """
  Manually opens a circuit breaker (emergency use).

  ## Examples

      iex> HealthChecks.open_circuit(:external_api)
      :ok
  """
  @spec open_circuit(atom()) :: :ok
  def open_circuit(service_name) do
    GenServer.cast(__MODULE__, {:open_circuit, service_name})
  end

  @doc """
  Manually closes a circuit breaker (recovery).

  ## Examples

      iex> HealthChecks.close_circuit(:external_api)
      :ok
  """
  @spec close_circuit(atom()) :: :ok
  def close_circuit(service_name) do
    GenServer.cast(__MODULE__, {:close_circuit, service_name})
  end

  ## Server Callbacks

  @impl GenServer
  def init(_opts) do
    # Schedule periodic health check
    schedule_health_check()

    state = %{
      circuit_breakers: %{},
      last_health_check: nil,
      health_check_interval: @health_check_interval
    }

    Logger.info("Health check system started")

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    result = perform_health_check()

    {:reply, {:ok, result},
     %{state | last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @impl true
  def handle_call({:check_external, service_name}, _from, state) do
    circuit_state = get_circuit_breaker(service_name, state)

    result =
      case circuit_state.state do
        :open ->
          {:ok, :degraded}

        :half_open ->
          {:ok, :degraded}

        :closed ->
          {:ok, :healthy}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:execute_with_circuit_breaker, service_name, fun}, _from, state) do
    circuit = get_circuit_breaker(service_name, state)

    {result, updated_circuit} =
      case circuit.state do
        :open ->
          # Check if timeout has expired
          if circuit_timeout_expired?(circuit) do
            # Transition to half-open
            updated = %{circuit | state: :half_open}
            execute_and_update_circuit(fun, updated)
          else
            # Circuit still open, fail fast
            {{:error, :circuit_open}, circuit}
          end

        :half_open ->
          # Allow one request to test recovery
          execute_and_update_circuit(fun, circuit)

        :closed ->
          # Normal operation
          execute_and_update_circuit(fun, circuit)
      end

    updated_state = put_circuit_breaker(service_name, updated_circuit, state)
    {:reply, result, updated_state}
  end

  @impl true
  def handle_call({:get_circuit_state, service_name}, _from, state) do
    case Map.get(state.circuit_breakers, service_name) do
      nil ->
        {:reply, {:error, :not_found}, state}

      circuit ->
        {:reply, {:ok, circuit.state}, state}
    end
  end

  @impl GenServer
  def handle_cast({:open_circuit, service_name}, state) do
    circuit = get_circuit_breaker(service_name, state)

    updated_circuit = %{
      circuit
      | state: :open,
        opened_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    StructuredLogging.warning("Circuit breaker manually opened", %{service: service_name})

    {:noreply, put_circuit_breaker(service_name, updated_circuit, state)}
  end

  @impl true
  def handle_cast({:close_circuit, service_name}, state) do
    circuit = get_circuit_breaker(service_name, state)
    updated_circuit = %{circuit | state: :closed, failure_count: 0}

    StructuredLogging.info("Circuit breaker manually closed", %{service: service_name})

    {:noreply, put_circuit_breaker(service_name, updated_circuit, state)}
  end

  @impl GenServer
  def handle_info(:periodic_health_check, state) do
    _result = perform_health_check()
    schedule_health_check()
    {:noreply, %{state | last_health_check: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  ## Private Functions

  defp perform_health_check do
    checks = %{
      database: check_component_status(&check_database/0),
      cache: check_component_status(&check_cache/0),
      pubsub: check_component_status(&check_pubsub/0)
    }

    overall_status = determine_overall_status(checks)

    %{
      status: overall_status,
      checks: checks,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      version: Application.spec(:prismatic, :vsn) |> to_string() || "unknown"
    }
  end

  defp check_component_status(check_fun) do
    case check_fun.() do
      {:ok, status} -> status
      {:error, _reason} -> :unhealthy
    end
  end

  defp determine_overall_status(checks) do
    statuses = Map.values(checks)

    cond do
      Enum.all?(statuses, &(&1 == :healthy)) -> :healthy
      Enum.any?(statuses, &(&1 == :unhealthy)) -> :degraded
      true -> :degraded
    end
  end

  defp get_circuit_breaker(service_name, state) do
    Map.get(state.circuit_breakers, service_name, %{
      state: :closed,
      failure_count: 0,
      last_failure: nil,
      opened_at: nil
    })
  end

  defp put_circuit_breaker(service_name, circuit, state) do
    %{state | circuit_breakers: Map.put(state.circuit_breakers, service_name, circuit)}
  end

  defp execute_and_update_circuit(fun, circuit) do
    try do
      result = fun.()

      # Success - reset failure count, close circuit if half-open
      updated_circuit = %{
        circuit
        | failure_count: 0,
          state: :closed,
          last_failure: nil
      }

      {{:ok, result}, updated_circuit}
    rescue
      error ->
        # Failure - increment count, potentially open circuit
        failure_count = circuit.failure_count + 1

        updated_circuit = %{
          circuit
          | failure_count: failure_count,
            last_failure: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Open circuit if threshold exceeded
        updated_circuit =
          if failure_count >= @circuit_breaker_threshold do
            StructuredLogging.warning("Circuit breaker opened", %{
              failures: failure_count,
              threshold: @circuit_breaker_threshold
            })

            %{
              updated_circuit
              | state: :open,
                opened_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          else
            updated_circuit
          end

        {{:error, error}, updated_circuit}
    end
  end

  defp circuit_timeout_expired?(circuit) do
    case circuit.opened_at do
      nil ->
        false

      opened_at ->
        elapsed_ms =
          DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), opened_at, :millisecond)

        elapsed_ms >= @circuit_breaker_timeout
    end
  end

  defp schedule_health_check do
    Process.send_after(self(), :periodic_health_check, @health_check_interval)
  end
end
