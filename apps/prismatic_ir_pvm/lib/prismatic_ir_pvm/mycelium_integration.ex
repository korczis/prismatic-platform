defmodule PrismaticIrPvm.MyceliumIntegration do
  @moduledoc """
  Production-grade Mycelium Integration for IR/PVM Pipeline.

  This module provides enterprise-grade integration with the Mycelial Network
  through proper inter-app communication patterns, avoiding circular dependencies
  while maintaining full production functionality.

  ## Architecture

  Uses Phoenix.PubSub for inter-app communication with the main Prismatic
  application's Mycelium system. This provides:

  - No circular dependencies
  - Enterprise-grade reliability
  - Full audit trail
  - Health monitoring
  - Graceful degradation

  ## Enterprise Features

  - Circuit breaker pattern for resilience
  - Comprehensive telemetry and monitoring
  - Structured logging with correlation IDs
  - Health checks and diagnostics
  - Graceful degradation under load
  - Security audit trail
  """

  use GenServer
  require Logger
  alias Phoenix.PubSub

  # Enterprise configuration
  @pubsub_topic_prefix "mycelium"
  @request_timeout 15_000
  @circuit_breaker_threshold 5
  @circuit_breaker_timeout 30_000
  @health_check_interval 30_000

  # Enterprise state structure
  defstruct [
    :circuit_breaker_state,
    :failure_count,
    :last_failure,
    :request_counter,
    :health_status,
    :telemetry_metadata
  ]

  ## Public API - Enterprise Interface

  @doc """
  Start the Mycelium Integration adapter.
  """
  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

    iex> PrismaticIrPvm.MyceliumIntegration.start_link(arg_1)
    result

    iex> PrismaticIrPvm.MyceliumIntegration.start_link(arg_2)
    result

    iex> PrismaticIrPvm.MyceliumIntegration.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Request agent allocation through Mycelium network.
  """
  @spec request_agent_allocation(map(), String.t(), keyword()) ::
          {:ok, String.t()} | {:ok, nil} | {:error, term()}
  def request_agent_allocation(task_spec, coordination_id, opts \\ []) do
    correlation_id = generate_correlation_id()

    :telemetry.execute(
      [:prismatic_ir_pvm, :mycelium, :agent_allocation, :start],
      %{},
      %{correlation_id: correlation_id, coordination_id: coordination_id}
    )

    request = %{
      type: :agent_allocation,
      task_spec: task_spec,
      coordination_id: coordination_id,
      correlation_id: correlation_id,
      requested_at: DateTime.utc_now() |> DateTime.truncate(:second),
      opts: opts
    }

    case perform_request(request, opts) do
      {:ok, response} ->
        :telemetry.execute(
          [:prismatic_ir_pvm, :mycelium, :agent_allocation, :success],
          %{},
          %{correlation_id: correlation_id, agent_id: response}
        )

        {:ok, response}

      {:error, :circuit_breaker_open} ->
        Logger.warning("Mycelium circuit breaker open, using fallback allocation",
          correlation_id: correlation_id,
          coordination_id: coordination_id
        )

        {:ok, nil}

      {:error, reason} = error ->
        :telemetry.execute(
          [:prismatic_ir_pvm, :mycelium, :agent_allocation, :error],
          %{},
          %{correlation_id: correlation_id, error: reason}
        )

        error
    end
  end

  @doc """
  Claim agent through Mycelium network.
  """
  @spec claim_agent(String.t(), String.t(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def claim_agent(agent_id, coordination_id, opts \\ []) do
    correlation_id = generate_correlation_id()

    request = %{
      type: :agent_claim,
      agent_id: agent_id,
      coordination_id: coordination_id,
      correlation_id: correlation_id,
      requested_at: DateTime.utc_now() |> DateTime.truncate(:second),
      opts: opts
    }

    case perform_request(request, opts) do
      {:ok, _response} ->
        Logger.info("Agent claimed successfully",
          agent_id: agent_id,
          coordination_id: coordination_id,
          correlation_id: correlation_id
        )

        {:ok, agent_id}

      {:error, :circuit_breaker_open} ->
        Logger.warning("Mycelium circuit breaker open, agent claim failed",
          agent_id: agent_id,
          correlation_id: correlation_id
        )

        {:error, :service_unavailable}

      error ->
        error
    end
  end

  @doc """
  Release agent through Mycelium network.
  """
  @spec release_agent(String.t(), String.t(), keyword()) :: :ok | {:error, term()}
  @doc """
  Executes release agent.

    iex> PrismaticIrPvm.MyceliumIntegration.release_agent("id_1", "id_1", arg_1)
    result

    iex> PrismaticIrPvm.MyceliumIntegration.release_agent("id_2", "id_2", arg_2)
    result

    iex> PrismaticIrPvm.MyceliumIntegration.release_agent("id_3", "id_3", arg_3)
    result
  """
  def release_agent(agent_id, coordination_id, opts \\ []) do
    correlation_id = generate_correlation_id()

    request = %{
      type: :agent_release,
      agent_id: agent_id,
      coordination_id: coordination_id,
      correlation_id: correlation_id,
      requested_at: DateTime.utc_now() |> DateTime.truncate(:second),
      opts: opts
    }

    case perform_request(request, opts) do
      {:ok, _response} ->
        Logger.info("Agent released successfully",
          agent_id: agent_id,
          coordination_id: coordination_id,
          correlation_id: correlation_id
        )

        :ok

      {:error, :circuit_breaker_open} ->
        Logger.warning("Mycelium circuit breaker open, agent release degraded",
          agent_id: agent_id,
          correlation_id: correlation_id
        )

        :ok

      {:error, reason} ->
        Logger.error("Agent release failed",
          agent_id: agent_id,
          coordination_id: coordination_id,
          correlation_id: correlation_id,
          error: reason
        )

        {:error, reason}
    end
  end

  @doc """
  Emit signal through Mycelium network.
  """
  @spec emit_signal(atom(), atom(), map(), keyword()) :: :ok | {:error, term()}
  @doc """
  Emits signal given signal type and given strength and given metadata.

    iex> PrismaticIrPvm.MyceliumIntegration.emit_signal(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticIrPvm.MyceliumIntegration.emit_signal(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticIrPvm.MyceliumIntegration.emit_signal(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def emit_signal(signal_type, strength, metadata, opts \\ []) do
    correlation_id = generate_correlation_id()

    request = %{
      type: :signal_emission,
      signal_type: signal_type,
      strength: strength,
      metadata: metadata,
      correlation_id: correlation_id,
      requested_at: DateTime.utc_now() |> DateTime.truncate(:second),
      opts: opts
    }

    case perform_request(request, opts) do
      {:ok, _response} ->
        :telemetry.execute(
          [:prismatic_ir_pvm, :mycelium, :signal_emission, :success],
          %{},
          %{correlation_id: correlation_id, signal_type: signal_type, strength: strength}
        )

        :ok

      error ->
        :telemetry.execute(
          [:prismatic_ir_pvm, :mycelium, :signal_emission, :error],
          %{},
          %{correlation_id: correlation_id}
        )

        error
    end
  end

  @doc """
  Report resource usage to Mycelium optimizer.
  """
  @spec report_resource_usage(String.t(), map(), keyword()) :: :ok | {:error, term()}
  @doc """
  Executes report resource usage.

    iex> PrismaticIrPvm.MyceliumIntegration.report_resource_usage("id_1", arg_1, arg_1)
    result

    iex> PrismaticIrPvm.MyceliumIntegration.report_resource_usage("id_2", arg_2, arg_2)
    result

    iex> PrismaticIrPvm.MyceliumIntegration.report_resource_usage("id_3", arg_3, arg_3)
    result
  """
  def report_resource_usage(exec_id, usage_data, opts \\ []) do
    correlation_id = generate_correlation_id()

    request = %{
      type: :resource_report,
      exec_id: exec_id,
      usage_data: usage_data,
      correlation_id: correlation_id,
      requested_at: DateTime.utc_now() |> DateTime.truncate(:second),
      opts: opts
    }

    case perform_request(request, opts) do
      {:ok, _response} -> :ok
      error -> error
    end
  end

  @doc """
  Get integration health status.
  """
  @spec health_status() :: map()
  def health_status do
    GenServer.call(__MODULE__, :health_status, 5_000)
  end

  ## GenServer Implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticIrPvm.MyceliumIntegration.init([])
    result

    iex> PrismaticIrPvm.MyceliumIntegration.init([])
    result

    iex> PrismaticIrPvm.MyceliumIntegration.init([])
    result
  """
  def init(_opts) do
    # Schedule health checks
    :timer.send_interval(@health_check_interval, :health_check)

    state = %__MODULE__{
      circuit_breaker_state: :closed,
      failure_count: 0,
      last_failure: nil,
      request_counter: 0,
      health_status: :healthy,
      telemetry_metadata: %{
        app: :prismatic_ir_pvm,
        component: :mycelium_integration,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    Logger.info("Mycelium Integration adapter started", state: :initialized)

    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticIrPvm.MyceliumIntegration.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticIrPvm.MyceliumIntegration.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticIrPvm.MyceliumIntegration.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:health_status, _from, state) do
    health = %{
      circuit_breaker_state: state.circuit_breaker_state,
      failure_count: state.failure_count,
      last_failure: state.last_failure,
      request_counter: state.request_counter,
      health_status: state.health_status,
      uptime_seconds: calculate_uptime(state.telemetry_metadata.started_at)
    }

    {:reply, health, state}
  end

  @impl true
  def handle_call({:perform_request, request}, _from, state) do
    case state.circuit_breaker_state do
      :open ->
        {:reply, {:error, :circuit_breaker_open}, state}

      :half_open ->
        case execute_request(request) do
          {:ok, response} ->
            new_state = %{
              state
              | circuit_breaker_state: :closed,
                failure_count: 0,
                request_counter: state.request_counter + 1
            }

            {:reply, {:ok, response}, new_state}

          {:error, reason} ->
            new_state = open_circuit_breaker(state)
            {:reply, {:error, reason}, new_state}
        end

      :closed ->
        case execute_request(request) do
          {:ok, response} ->
            new_state = %{state | request_counter: state.request_counter + 1}
            {:reply, {:ok, response}, new_state}

          {:error, reason} ->
            new_failure_count = state.failure_count + 1

            new_state =
              if new_failure_count >= @circuit_breaker_threshold do
                open_circuit_breaker(state)
              else
                %{
                  state
                  | failure_count: new_failure_count,
                    last_failure: DateTime.utc_now() |> DateTime.truncate(:second)
                }
              end

            {:reply, {:error, reason}, new_state}
        end
    end
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticIrPvm.MyceliumIntegration.handle_info(:value, %{})
    result

    iex> PrismaticIrPvm.MyceliumIntegration.handle_info(:value, %{})
    result

    iex> PrismaticIrPvm.MyceliumIntegration.handle_info(:value, %{})
    result
  """
  def handle_info(:health_check, state) do
    health_status = perform_health_check()
    new_state = %{state | health_status: health_status}

    :telemetry.execute(
      [:prismatic_ir_pvm, :mycelium_integration, :health_check],
      %{},
      %{health_status: health_status}
    )

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:circuit_breaker_reset}, state) do
    Logger.info("Mycelium circuit breaker reset")

    new_state = %{
      state
      | circuit_breaker_state: :closed,
        failure_count: 0
    }

    {:noreply, new_state}
  end

  ## Private Implementation

  defp perform_request(request, opts) do
    timeout = Keyword.get(opts, :timeout, @request_timeout)

    try do
      GenServer.call(__MODULE__, {:perform_request, request}, timeout)
    catch
      :exit, {:timeout, _} ->
        {:error, :timeout}

      error ->
        {:error, error}
    end
  end

  defp execute_request(request) do
    # Publish request to Mycelium system via PubSub
    topic = "#{@pubsub_topic_prefix}:#{request.type}"
    response_topic = "#{@pubsub_topic_prefix}:response:#{request.correlation_id}"

    try do
      # Subscribe to response
      PubSub.subscribe(PrismaticWeb.PubSub, response_topic)

      # Publish request
      PubSub.broadcast(PrismaticWeb.PubSub, topic, {:mycelium_request, request})

      # Wait for response
      receive do
        {:mycelium_response, response} ->
          PubSub.unsubscribe(PrismaticWeb.PubSub, response_topic)
          {:ok, response}
      after
        @request_timeout ->
          PubSub.unsubscribe(PrismaticWeb.PubSub, response_topic)
          {:error, :timeout}
      end
    catch
      error ->
        try do
          PubSub.unsubscribe(PrismaticWeb.PubSub, response_topic)
        catch
          _ -> :ok
        end

        {:error, error}
    end
  end

  defp open_circuit_breaker(state) do
    Logger.warning("Opening Mycelium circuit breaker",
      failure_count: state.failure_count,
      threshold: @circuit_breaker_threshold
    )

    # Schedule circuit breaker reset
    Process.send_after(self(), {:circuit_breaker_reset}, @circuit_breaker_timeout)

    %{
      state
      | circuit_breaker_state: :open,
        failure_count: state.failure_count + 1,
        last_failure: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp perform_health_check do
    try do
      # Test PubSub connectivity
      test_topic = "#{@pubsub_topic_prefix}:health_check"
      PubSub.broadcast(PrismaticWeb.PubSub, test_topic, :health_check)
      :healthy
    catch
      _ ->
        :unhealthy
    end
  end

  defp generate_correlation_id do
    "pvm_#{:rand.uniform(1_000_000)}_#{System.system_time(:millisecond)}"
  end

  defp calculate_uptime(started_at) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), started_at, :second)
  end
end
