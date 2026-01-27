defmodule PrismaticOsintCore.CircuitBreakerSupervisor do
  @moduledoc """
  Dynamic supervisor for circuit breaker processes.

  This supervisor manages all circuit breaker instances across OSINT adapters,
  providing automatic restart and isolation. Each adapter gets its own circuit
  breaker process, which is started on-demand and supervised independently.

  ## Features

  - **Dynamic Child Management**: Circuit breakers started on-demand
  - **Isolation**: Each adapter has independent circuit breaker
  - **Automatic Restart**: Failed circuit breakers automatically restarted
  - **Process Registry**: Circuit breakers registered by service name

  ## Supervision Strategy

  - **Strategy**: `:one_for_one` - Independent failure isolation
  - **Restart**: `:transient` - Restart only on abnormal termination
  - **Max Restarts**: 10 per 60 seconds

  ## Usage

  Typically started by application supervisor. Circuit breakers are started
  automatically when adapters use `CircuitBreakerMixin`.

      # In application.ex
      children = [
        {Registry, keys: :unique, name: PrismaticOsintCore.CircuitBreakerRegistry},
        PrismaticOsintCore.CircuitBreakerSupervisor
      ]

      Supervisor.start_link(children, strategy: :one_for_one)
  """

  use DynamicSupervisor
  require Logger

  @doc """
  Starts the circuit breaker supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Starts a circuit breaker for a specific service.

  ## Parameters

  - `service_name` - Atom identifying the service
  - `opts` - Circuit breaker configuration options

  ## Returns

  - `{:ok, pid}` - Circuit breaker started successfully
  - `{:error, {:already_started, pid}}` - Circuit breaker already running
  - `{:error, reason}` - Start failed

  ## Examples

      {:ok, pid} = CircuitBreakerSupervisor.start_circuit_breaker(:czech_ares)

      {:ok, pid} = CircuitBreakerSupervisor.start_circuit_breaker(
        :czech_ares,
        failure_threshold: 10,
        recovery_timeout: 60_000
      )
  """
  @spec start_circuit_breaker(atom(), keyword()) ::
          DynamicSupervisor.on_start_child()
  def start_circuit_breaker(service_name, opts \\ []) when is_atom(service_name) do
    child_spec = {
      PrismaticOsintCore.Infrastructure.CircuitBreaker,
      [service_name, opts]
    }

    case DynamicSupervisor.start_child(__MODULE__, child_spec) do
      {:ok, _pid} = success ->
        Logger.debug("[CircuitBreakerSupervisor] Started circuit breaker for #{service_name}")
        success

      {:error, {:already_started, _pid}} = already_started ->
        Logger.debug(
          "[CircuitBreakerSupervisor] Circuit breaker for #{service_name} already running"
        )

        already_started

      {:error, reason} = error ->
        Logger.error(
          "[CircuitBreakerSupervisor] Failed to start circuit breaker for #{service_name}: #{inspect(reason)}"
        )

        error
    end
  end

  @doc """
  Stops a circuit breaker for a specific service.

  ## Parameters

  - `service_name` - Atom identifying the service

  ## Returns

  - `:ok` - Circuit breaker stopped successfully
  - `{:error, :not_found}` - No circuit breaker found for service

  ## Examples

      :ok = CircuitBreakerSupervisor.stop_circuit_breaker(:czech_ares)
  """
  @spec stop_circuit_breaker(atom()) :: :ok | {:error, :not_found}
  def stop_circuit_breaker(service_name) when is_atom(service_name) do
    case Registry.lookup(PrismaticOsintCore.CircuitBreakerRegistry, service_name) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)
        Logger.debug("[CircuitBreakerSupervisor] Stopped circuit breaker for #{service_name}")
        :ok

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Lists all active circuit breakers.

  Returns a list of `{service_name, pid}` tuples.

  ## Examples

      circuit_breakers = CircuitBreakerSupervisor.list_circuit_breakers()
      # => [{:czech_ares, #PID<0.123.0>}, {:companies_house_uk, #PID<0.124.0>}]
  """
  @spec list_circuit_breakers() :: [{atom(), pid()}]
  def list_circuit_breakers do
    DynamicSupervisor.which_children(__MODULE__)
    |> Enum.map(fn {_, pid, _, _} ->
      case Registry.keys(PrismaticOsintCore.CircuitBreakerRegistry, pid) do
        [service_name] -> {service_name, pid}
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Gets the count of active circuit breakers.

  ## Examples

      count = CircuitBreakerSupervisor.count_circuit_breakers()
      # => 15
  """
  @spec count_circuit_breakers() :: non_neg_integer()
  def count_circuit_breakers do
    DynamicSupervisor.count_children(__MODULE__)[:active] || 0
  end

  @doc """
  Gets health status of all circuit breakers.

  Returns a map of `service_name => status` for all active circuit breakers.

  ## Examples

      health = CircuitBreakerSupervisor.health_check()
      # => %{
      #   czech_ares: :closed,
      #   companies_house_uk: :half_open,
      #   opencorporates_global: :open
      # }
  """
  @spec health_check() :: %{atom() => atom()}
  def health_check do
    list_circuit_breakers()
    |> Enum.map(fn {service_name, _pid} ->
      case PrismaticOsintCore.Infrastructure.CircuitBreaker.status(service_name) do
        {:ok, status} -> {service_name, status}
        _ -> {service_name, :unknown}
      end
    end)
    |> Map.new()
  end

  # Supervisor Callbacks

  @impl true
  def init(_opts) do
    # Strategy: one_for_one - Each circuit breaker is independent
    # If one circuit breaker crashes, others continue running
    DynamicSupervisor.init(
      strategy: :one_for_one,
      max_restarts: 10,
      max_seconds: 60
    )
  end
end
