defmodule PrismaticWeb.SdkPlaygroundLive.CircuitBreakerMonitor do
  @moduledoc """
  Circuit breaker pattern monitoring for API services.

  Provides visualization and control of circuit breaker states across
  different API services and endpoints for the SDK Playground.
  """

  use GenServer

  require Logger

  @type circuit_state :: :closed | :open | :half_open
  @type service_name :: String.t()

  @type circuit_config :: %{
          failure_threshold: pos_integer(),
          timeout: pos_integer(),
          recovery_time: pos_integer(),
          success_threshold: pos_integer()
        }

  @type circuit_status :: %{
          service: service_name(),
          state: circuit_state(),
          failure_count: non_neg_integer(),
          success_count: non_neg_integer(),
          last_failure: DateTime.t() | nil,
          last_success: DateTime.t() | nil,
          state_changed_at: DateTime.t(),
          config: circuit_config(),
          next_retry_at: DateTime.t() | nil
        }

  # Default configuration
  @default_config %{
    failure_threshold: 5,
    timeout: 30_000,
    recovery_time: 60_000,
    success_threshold: 3
  }

  # Client API

  @doc """
  Starts the circuit breaker monitor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the status of all monitored circuit breakers.
  """
  @spec get_status_all() :: map()
  def get_status_all do
    GenServer.call(__MODULE__, :get_status_all, 5_000)
  end

  @doc """
  Gets the status of a specific circuit breaker.
  """
  @spec get_status(service_name()) :: {:ok, circuit_status()} | {:error, String.t()}
  def get_status(service) do
    GenServer.call(__MODULE__, {:get_status, service}, 5_000)
  end

  @doc """
  Records a successful operation for a service.
  """
  @spec record_success(service_name()) :: :ok
  def record_success(service) do
    GenServer.cast(__MODULE__, {:record_success, service})
  end

  @doc """
  Records a failed operation for a service.
  """
  @spec record_failure(service_name(), String.t()) :: :ok
  def record_failure(service, reason) do
    GenServer.cast(__MODULE__, {:record_failure, service, reason})
  end

  @doc """
  Manually resets a circuit breaker to closed state.
  """
  @spec reset_circuit(service_name()) :: :ok
  def reset_circuit(service) do
    GenServer.cast(__MODULE__, {:reset_circuit, service})
  end

  @doc """
  Updates the configuration for a circuit breaker.
  """
  @spec update_config(service_name(), circuit_config()) :: :ok
  def update_config(service, config) do
    GenServer.cast(__MODULE__, {:update_config, service, config})
  end

  @doc """
  Checks if a service call is allowed (circuit is not open).
  """
  @spec call_allowed?(service_name()) :: boolean()
  def call_allowed?(service) do
    GenServer.call(__MODULE__, {:call_allowed, service}, 5_000)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    # Initialize ETS table for circuit breaker states (if it doesn't exist)
    case :ets.whereis(:circuit_breakers) do
      :undefined -> :ets.new(:circuit_breakers, [:named_table, :public, :set])
      # Table already exists
      _table_id -> :ok
    end

    # Initialize with common API services
    initial_services = [
      "prismatic_api",
      "intelligence_api",
      "storage_api",
      "perimeter_api",
      "osint_api",
      "authentication_api"
    ]

    state = %{
      services: Map.new(initial_services, &{&1, create_initial_status(&1)}),
      cleanup_timer: nil
    }

    # Store in ETS
    Enum.each(state.services, fn {service, status} ->
      :ets.insert(:circuit_breakers, {service, status})
    end)

    # Start cleanup timer for expired entries
    timer = Process.send_after(self(), :cleanup_expired, 60_000)
    {:ok, %{state | cleanup_timer: timer}}
  end

  @impl true
  def handle_call(:get_status_all, _from, state) do
    status_map =
      state.services
      |> Map.values()
      |> Map.new(&{&1.service, build_public_status(&1)})

    {:reply, status_map, state}
  end

  @impl true
  def handle_call({:get_status, service}, _from, state) do
    case Map.get(state.services, service) do
      nil ->
        {:reply, {:error, "Service not found"}, state}

      status ->
        public_status = build_public_status(status)
        {:reply, {:ok, public_status}, state}
    end
  end

  @impl true
  def handle_call({:call_allowed, service}, _from, state) do
    case Map.get(state.services, service) do
      nil ->
        # Unknown service, allow by default but register it
        new_status = create_initial_status(service)
        services = Map.put(state.services, service, new_status)
        :ets.insert(:circuit_breakers, {service, new_status})

        Logger.info("Registered new service for circuit breaker monitoring", service: service)
        {:reply, true, %{state | services: services}}

      %{state: :open, next_retry_at: next_retry} ->
        # Circuit is open, check if we can retry
        allowed = DateTime.compare(DateTime.utc_now(), next_retry) != :lt

        updated_state =
          if allowed do
            # Transition to half-open state
            updated_status = %{
              state.services[service]
              | state: :half_open,
                state_changed_at: DateTime.utc_now(),
                next_retry_at: nil
            }

            services = Map.put(state.services, service, updated_status)
            :ets.insert(:circuit_breakers, {service, updated_status})

            broadcast_state_change(service, :half_open)
            Logger.info("Circuit breaker transitioned to half-open", service: service)

            %{state | services: services}
          else
            state
          end

        {:reply, allowed, updated_state}

      %{state: state_value} when state_value in [:closed, :half_open] ->
        {:reply, true, state}
    end
  end

  @impl true
  def handle_cast({:record_success, service}, state) do
    case Map.get(state.services, service) do
      nil ->
        # Create new service entry
        new_status = create_initial_status(service)
        services = Map.put(state.services, service, new_status)
        :ets.insert(:circuit_breakers, {service, new_status})

        {:noreply, %{state | services: services}}

      current_status ->
        updated_status = %{
          current_status
          | success_count: current_status.success_count + 1,
            last_success: DateTime.utc_now()
        }

        # Handle state transitions based on success
        updated_status =
          case current_status.state do
            :half_open ->
              # Check if we have enough successes to close the circuit
              if updated_status.success_count >= current_status.config.success_threshold do
                %{
                  updated_status
                  | state: :closed,
                    state_changed_at: DateTime.utc_now(),
                    failure_count: 0,
                    success_count: 0
                }
              else
                updated_status
              end

            :closed ->
              updated_status

            :open ->
              # Success while open shouldn't happen, but reset to closed
              %{
                updated_status
                | state: :closed,
                  state_changed_at: DateTime.utc_now(),
                  failure_count: 0,
                  success_count: 0
              }
          end

        services = Map.put(state.services, service, updated_status)
        :ets.insert(:circuit_breakers, {service, updated_status})

        if current_status.state != updated_status.state do
          broadcast_state_change(service, updated_status.state)

          Logger.info("Circuit breaker state changed",
            service: service,
            from: current_status.state,
            to: updated_status.state
          )
        end

        {:noreply, %{state | services: services}}
    end
  end

  @impl true
  def handle_cast({:record_failure, service, reason}, state) do
    case Map.get(state.services, service) do
      nil ->
        # Create new service entry with first failure
        new_status = %{create_initial_status(service) | failure_count: 1, last_failure: DateTime.utc_now()}
        services = Map.put(state.services, service, new_status)
        :ets.insert(:circuit_breakers, {service, new_status})

        Logger.warning("First failure recorded for new service", service: service, reason: reason)
        {:noreply, %{state | services: services}}

      current_status ->
        updated_status = %{
          current_status
          | failure_count: current_status.failure_count + 1,
            last_failure: DateTime.utc_now(),
            # Reset success count on failure
            success_count: 0
        }

        # Check if we need to open the circuit
        updated_status =
          if should_open_circuit?(updated_status) do
            next_retry = DateTime.add(DateTime.utc_now(), updated_status.config.recovery_time, :millisecond)

            %{updated_status | state: :open, state_changed_at: DateTime.utc_now(), next_retry_at: next_retry}
          else
            updated_status
          end

        services = Map.put(state.services, service, updated_status)
        :ets.insert(:circuit_breakers, {service, updated_status})

        if current_status.state == updated_status.state do
          Logger.warning("Failure recorded",
            service: service,
            failure_count: updated_status.failure_count,
            reason: reason
          )
        else
          broadcast_state_change(service, updated_status.state)

          Logger.warning("Circuit breaker opened due to failures",
            service: service,
            failure_count: updated_status.failure_count,
            reason: reason
          )
        end

        {:noreply, %{state | services: services}}
    end
  end

  @impl true
  def handle_cast({:reset_circuit, service}, state) do
    case Map.get(state.services, service) do
      nil ->
        Logger.warning("Attempted to reset unknown circuit breaker", service: service)
        {:noreply, state}

      current_status ->
        reset_status = %{
          current_status
          | state: :closed,
            state_changed_at: DateTime.utc_now(),
            failure_count: 0,
            success_count: 0,
            next_retry_at: nil
        }

        services = Map.put(state.services, service, reset_status)
        :ets.insert(:circuit_breakers, {service, reset_status})

        if current_status.state != :closed do
          broadcast_state_change(service, :closed)
          Logger.info("Circuit breaker manually reset", service: service)
        end

        {:noreply, %{state | services: services}}
    end
  end

  @impl true
  def handle_cast({:update_config, service, config}, state) do
    case Map.get(state.services, service) do
      nil ->
        # Create new service with custom config
        merged_config = Map.merge(@default_config, config)
        new_status = %{create_initial_status(service) | config: merged_config}
        services = Map.put(state.services, service, new_status)
        :ets.insert(:circuit_breakers, {service, new_status})

        Logger.info("Created new circuit breaker with custom config", service: service, config: merged_config)
        {:noreply, %{state | services: services}}

      current_status ->
        merged_config = Map.merge(current_status.config, config)
        updated_status = %{current_status | config: merged_config}

        services = Map.put(state.services, service, updated_status)
        :ets.insert(:circuit_breakers, {service, updated_status})

        Logger.info("Updated circuit breaker configuration", service: service, config: merged_config)
        {:noreply, %{state | services: services}}
    end
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    # Clean up old entries and reset success/failure counts periodically
    now = DateTime.utc_now()

    updated_services =
      Map.new(state.services, fn {service, status} ->
        # Reset counts if they're getting too old (1 hour)
        updated_status =
          if should_reset_counts?(status, now) do
            %{status | failure_count: 0, success_count: 0}
          else
            status
          end

        :ets.insert(:circuit_breakers, {service, updated_status})
        {service, updated_status}
      end)

    # Schedule next cleanup
    timer = Process.send_after(self(), :cleanup_expired, 60_000)
    {:noreply, %{state | services: updated_services, cleanup_timer: timer}}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("Circuit breaker monitor shutting down", reason: reason)

    if state.cleanup_timer do
      Process.cancel_timer(state.cleanup_timer)
    end

    :ok
  end

  # Private Functions

  @spec create_initial_status(service_name()) :: circuit_status()
  defp create_initial_status(service) do
    %{
      service: service,
      state: :closed,
      failure_count: 0,
      success_count: 0,
      last_failure: nil,
      last_success: nil,
      state_changed_at: DateTime.utc_now(),
      config: @default_config,
      next_retry_at: nil
    }
  end

  @spec build_public_status(circuit_status()) :: map()
  defp build_public_status(status) do
    %{
      service: status.service,
      state: status.state,
      failure_count: status.failure_count,
      success_count: status.success_count,
      last_failure: status.last_failure,
      last_success: status.last_success,
      state_changed_at: status.state_changed_at,
      next_retry_at: status.next_retry_at,
      config: status.config,
      health_percentage: calculate_health_percentage(status),
      state_duration_seconds: DateTime.diff(DateTime.utc_now(), status.state_changed_at)
    }
  end

  @spec should_open_circuit?(circuit_status()) :: boolean()
  defp should_open_circuit?(%{state: :open}), do: false

  defp should_open_circuit?(%{failure_count: count, config: %{failure_threshold: threshold}}) do
    count >= threshold
  end

  @spec should_reset_counts?(circuit_status(), DateTime.t()) :: boolean()
  defp should_reset_counts?(status, now) do
    # Reset counts if last activity was more than 1 hour ago
    last_activity =
      [status.last_failure, status.last_success]
      |> Enum.filter(&(&1 != nil))
      |> Enum.max(DateTime, fn -> DateTime.add(now, -3600, :second) end)

    DateTime.diff(now, last_activity) > 3600
  end

  @spec calculate_health_percentage(circuit_status()) :: float()
  defp calculate_health_percentage(%{success_count: 0, failure_count: 0}), do: 100.0

  defp calculate_health_percentage(%{success_count: success, failure_count: failure}) do
    total = success + failure

    if total > 0 do
      Float.round(success / total * 100.0, 1)
    else
      100.0
    end
  end

  @spec broadcast_state_change(service_name(), circuit_state()) :: :ok
  defp broadcast_state_change(service, new_state) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "api:circuit_breaker",
      {:circuit_state_changed, service, new_state, DateTime.utc_now()}
    )
  end
end
