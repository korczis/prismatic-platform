defmodule PrismaticWeb.LLM.Orchestrator do
  @moduledoc """
  LLM Server Orchestration and Management System.

  This module provides centralized orchestration for LLM operations, including:
  - Request queuing and load balancing
  - Provider failover and circuit breaking
  - Request prioritization and throttling
  - Cost tracking and budget enforcement
  - Memory consolidation scheduling
  - Performance monitoring and telemetry

  ## Architecture

  The orchestrator uses GenServer-based architecture with:
  - Main orchestrator process for coordination
  - Worker pool for parallel processing
  - Circuit breaker pattern for provider reliability
  - Background tasks for maintenance operations

  ## Features

  - **Load Balancing**: Distribute requests across multiple providers
  - **Circuit Breaking**: Automatic failover when providers are unhealthy
  - **Cost Management**: Track usage and enforce budgets
  - **Memory Management**: Schedule consolidation and cleanup
  - **Telemetry**: Comprehensive metrics and monitoring
  """

  use GenServer

  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter
  alias PrismaticWeb.LLM.CostTracker
  alias PrismaticWeb.LLM.MemoryManager
  alias PrismaticWeb.LLM.Providers.AnthropicAdapter
  alias PrismaticWeb.LLM.Providers.LmStudioAdapter
  alias PrismaticWeb.LLM.Providers.OllamaAdapter
  alias PrismaticWeb.LLM.Providers.OpenaiAdapter

  require Logger

  @vsn "1.0.0"

  # Circuit breaker states
  # @circuit_states [:closed, :open, :half_open]  # Unused module attribute

  defstruct [
    :providers,
    :request_queue,
    :active_requests,
    :circuit_breakers,
    :metrics,
    :config
  ]

  @type provider_name :: :openai | :anthropic | :ollama | :lm_studio
  @type circuit_state :: :closed | :open | :half_open
  @type request_priority :: :low | :normal | :high | :critical

  @type orchestrator_state :: %__MODULE__{
          providers: %{provider_name() => module()},
          request_queue: :queue.queue(),
          active_requests: %{String.t() => map()},
          circuit_breakers: %{
            provider_name() => %{
              state: circuit_state(),
              failures: non_neg_integer(),
              last_failure: DateTime.t() | nil
            }
          },
          metrics: map(),
          config: map()
        }

  # Public API

  @doc """
  Starts the LLM orchestrator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Submits a chat request to the orchestrator.

  ## Parameters
  - `request`: Chat request map with messages, agent, and options
  - `opts`: Request options including priority and timeout

  ## Examples

      request = %{
        messages: [%{role: "user", content: "Hello"}],
        agent: %LlmAgents{provider: :openai, model: "gpt-4"},
        conversation_id: "conv-123"
      }

      {:ok, response} = Orchestrator.chat_request(request, priority: :normal)
  """
  @spec chat_request(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def chat_request(request, opts \\ []) do
    GenServer.call(__MODULE__, {:chat_request, request, opts}, 30_000)
  end

  @doc """
  Gets current orchestrator status and metrics.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Updates orchestrator configuration.
  """
  @spec update_config(map()) :: :ok
  def update_config(config_updates) do
    GenServer.cast(__MODULE__, {:update_config, config_updates})
  end

  @doc """
  Forces a provider circuit breaker to open (for testing/maintenance).
  """
  @spec force_circuit_open(provider_name()) :: :ok
  def force_circuit_open(provider) do
    GenServer.cast(__MODULE__, {:force_circuit_open, provider})
  end

  @doc """
  Resets a provider circuit breaker to closed state.
  """
  @spec reset_circuit(provider_name()) :: :ok
  def reset_circuit(provider) do
    GenServer.cast(__MODULE__, {:reset_circuit, provider})
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    config = build_config(opts)

    state = %__MODULE__{
      providers: %{
        openai: OpenaiAdapter,
        anthropic: AnthropicAdapter,
        ollama: OllamaAdapter,
        lm_studio: LmStudioAdapter
      },
      request_queue: :queue.new(),
      active_requests: %{},
      circuit_breakers: init_circuit_breakers(),
      metrics: init_metrics(),
      config: config
    }

    # Schedule periodic tasks
    schedule_maintenance()
    schedule_metrics_collection()

    Logger.info("LLM Orchestrator started with config: #{inspect(config)}")
    {:ok, state}
  end

  @impl true
  def handle_call({:chat_request, request, opts}, from, state) do
    request_id = generate_request_id()
    priority = Keyword.get(opts, :priority, :normal)
    timeout = Keyword.get(opts, :timeout, 30_000)

    # Check if we should queue or process immediately
    if should_queue_request?(state, priority) do
      queued_request = %{
        id: request_id,
        request: request,
        from: from,
        priority: priority,
        timeout: timeout,
        queued_at: DateTime.utc_now()
      }

      new_queue = enqueue_by_priority(state.request_queue, queued_request)
      new_state = %{state | request_queue: new_queue}

      # Emit mycelial event - request enqueued
      provider = request.agent.provider

      RuntimeAdapter.step_enqueued(
        request_id,
        request_id,
        provider,
        "#{request_id}-#{provider}",
        %{
          priority: priority,
          provider: provider,
          model: request.agent.model,
          conversation_id: request[:conversation_id]
        }
      )

      Logger.debug("Request #{request_id} queued with priority #{priority}")
      {:noreply, new_state}
    else
      case process_request_immediately(request, request_id, state) do
        {:ok, response, new_state} ->
          {:reply, {:ok, response}, new_state}

        {:error, reason, new_state} ->
          {:reply, {:error, reason}, new_state}
      end
    end
  end

  def handle_call(:get_status, _from, state) do
    status = %{
      queue_length: :queue.len(state.request_queue),
      active_requests: map_size(state.active_requests),
      circuit_breakers: state.circuit_breakers,
      metrics: state.metrics,
      uptime: get_uptime(),
      memory_usage: get_memory_usage()
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_cast({:update_config, config_updates}, state) do
    new_config = Map.merge(state.config, config_updates)
    new_state = %{state | config: new_config}

    Logger.info("Orchestrator config updated: #{inspect(config_updates)}")
    {:noreply, new_state}
  end

  def handle_cast({:force_circuit_open, provider}, state) do
    new_breakers = put_in(state.circuit_breakers[provider].state, :open)
    new_state = %{state | circuit_breakers: new_breakers}

    Logger.warning("Circuit breaker for #{provider} forced open")
    {:noreply, new_state}
  end

  def handle_cast({:reset_circuit, provider}, state) do
    new_breaker = %{state: :closed, failures: 0, last_failure: nil}
    new_breakers = Map.put(state.circuit_breakers, provider, new_breaker)
    new_state = %{state | circuit_breakers: new_breakers}

    Logger.info("Circuit breaker for #{provider} reset to closed")
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:process_queue, state) do
    new_state = process_queued_requests(state)
    schedule_queue_processing()
    {:noreply, new_state}
  end

  def handle_info(:maintenance, state) do
    new_state = perform_maintenance(state)
    schedule_maintenance()
    {:noreply, new_state}
  end

  def handle_info(:collect_metrics, state) do
    new_state = collect_metrics(state)
    schedule_metrics_collection()
    {:noreply, new_state}
  end

  def handle_info({:request_completed, request_id, result}, state) do
    case Map.pop(state.active_requests, request_id) do
      {nil, _} ->
        Logger.warning("Completed request #{request_id} not found in active requests")
        {:noreply, state}

      {request_info, new_active} ->
        # Calculate execution time from start_time
        execution_time =
          case Map.get(request_info, :start_time) do
            nil ->
              0

            start_time ->
              System.monotonic_time(:millisecond) - start_time
          end

        # Update metrics
        duration = DateTime.diff(DateTime.utc_now(), request_info.started_at, :millisecond)

        new_metrics =
          update_request_metrics(state.metrics, request_info.provider, duration, result)

        # Update circuit breaker
        new_breakers =
          update_circuit_breaker(state.circuit_breakers, request_info.provider, result)

        # Emit mycelial event based on result
        case result do
          {:ok, response} ->
            RuntimeAdapter.step_finished(
              request_id,
              request_id,
              "ok",
              response,
              execution_time,
              request_info.provider,
              "#{request_id}-#{request_info.provider}"
            )

          {:error, reason} ->
            RuntimeAdapter.step_failed(
              request_id,
              request_id,
              inspect(reason),
              %{provider: request_info.provider},
              request_info.provider,
              "#{request_id}-#{request_info.provider}"
            )
        end

        # Reply to caller if still waiting
        if request_info.from do
          GenServer.reply(request_info.from, result)
        end

        new_state = %{
          state
          | active_requests: new_active,
            metrics: new_metrics,
            circuit_breakers: new_breakers
        }

        Logger.debug("Request #{request_id} completed in #{duration}ms")
        {:noreply, new_state}
    end
  end

  @impl true
  def code_change("1.0.0", state, _extra) do
    # Migration from version 1.0.0 (no changes needed for initial version)
    {:ok, state}
  end

  def code_change("1.1.0", old_state, _extra) do
    # Example migration from v1.0.0 to v1.1.0
    # Handles: queue migration, circuit breaker enhancement, new metrics
    Logger.info("Migrating Orchestrator from v1.0.0 to v1.1.0")

    # 1. Migrate request_queue (:queue is opaque type)
    queue_list = :queue.to_list(old_state.request_queue)

    migrated_queue_items =
      Enum.map(queue_list, fn request ->
        # Add new fields or transform existing request structure
        request
        |> Map.put_new(:timeout_ms, 30_000)
        |> Map.put_new(:retry_count, 0)
        |> Map.put_new(:metadata, %{})
        |> Map.put_new(:enqueued_at, DateTime.utc_now())
      end)

    new_queue = :queue.from_list(migrated_queue_items)

    # 2. Enhance circuit breakers with new fields
    enhanced_circuit_breakers =
      Map.new(old_state.circuit_breakers, fn {provider, breaker} ->
        enhanced_breaker =
          breaker
          |> Map.put_new(:consecutive_successes, 0)
          |> Map.put_new(:last_success, nil)
          |> Map.put_new(:half_open_timeout, to_timeout(second: 30))

        {provider, enhanced_breaker}
      end)

    # 3. Add new metrics tracking
    enhanced_metrics =
      old_state.metrics
      |> Map.put_new(:queue_depth_history, [])
      |> Map.put_new(:provider_latencies, %{})
      |> Map.put_new(:cost_per_provider, %{})

    # 4. Build new state
    new_state = %{
      old_state
      | request_queue: new_queue,
        circuit_breakers: enhanced_circuit_breakers,
        metrics: enhanced_metrics
    }

    # 5. Add new top-level fields
    final_state =
      new_state
      |> Map.put_new(:rate_limits, %{})
      |> Map.put_new(:health_check_interval, to_timeout(minute: 1))

    Logger.info(
      "Orchestrator migration completed: #{:queue.len(final_state.request_queue)} queued, #{map_size(final_state.active_requests)} active"
    )

    {:ok, final_state}
  end

  def code_change("1.2.0", old_state, _extra) do
    # Example: Breaking change to queue structure (priority queue)
    Logger.info("Migrating Orchestrator from v1.1.0 to v1.2.0 (priority queue)")

    # 1. Extract all queued requests
    queue_list = :queue.to_list(old_state.request_queue)

    # 2. Transform to priority queue structure
    #    For this example, we'll use a simple map of priority levels
    priority_queues =
      queue_list
      |> Enum.group_by(fn req -> Map.get(req, :priority, :normal) end)
      |> Map.new(fn {priority, requests} ->
        {priority, :queue.from_list(requests)}
      end)
      |> Map.put_new(:critical, :queue.new())
      |> Map.put_new(:high, :queue.new())
      |> Map.put_new(:normal, :queue.new())
      |> Map.put_new(:low, :queue.new())

    # 3. Build new state with priority queue structure
    new_state = %{
      old_state
      | request_queue: priority_queues
    }

    Logger.info("Migrated to priority queue: #{map_size(priority_queues)} priority levels")

    {:ok, new_state}
  end

  def code_change(old_vsn, state, _extra) do
    # Default: minimal migration
    # Note: request_queue (:queue type) persists across hot-swaps
    Logger.info("code_change called for Orchestrator from unknown version #{inspect(old_vsn)}")

    # Verify queue is valid
    new_state =
      if is_map(state.request_queue) do
        # Already migrated to priority queue structure
        state
      else
        # Still using single queue, ensure it's valid
        if :queue.is_queue(state.request_queue) do
          state
        else
          %{state | request_queue: :queue.new()}
        end
      end

    {:ok, new_state}
  end

  # Private Functions

  defp build_config(opts) do
    defaults = %{
      max_concurrent_requests: 10,
      queue_size_limit: 100,
      circuit_breaker_failure_threshold: 5,
      circuit_breaker_timeout: 60_000,
      # 5 minutes
      maintenance_interval: 300_000,
      # 1 minute
      metrics_collection_interval: 60_000,
      request_timeout: 30_000,
      cost_tracking_enabled: true,
      memory_management_enabled: true
    }

    Enum.into(opts, defaults)
  end

  defp init_circuit_breakers do
    providers = [:openai, :anthropic, :ollama, :lm_studio]

    Map.new(providers, fn provider ->
      {provider, %{state: :closed, failures: 0, last_failure: nil}}
    end)
  end

  defp init_metrics do
    %{
      total_requests: 0,
      successful_requests: 0,
      failed_requests: 0,
      average_response_time: 0,
      total_tokens: 0,
      total_cost: 0.0,
      provider_metrics: %{},
      started_at: DateTime.utc_now()
    }
  end

  defp should_queue_request?(state, priority) do
    active_count = map_size(state.active_requests)
    max_concurrent = state.config.max_concurrent_requests

    cond do
      # Always process critical requests immediately
      priority == :critical -> false
      active_count >= max_concurrent -> true
      # Process queue first
      :queue.len(state.request_queue) > 0 -> true
      true -> false
    end
  end

  defp enqueue_by_priority(queue, request) do
    # Simple priority queue implementation
    case request.priority do
      # Add to front
      :critical -> :queue.in_r(request, queue)
      # Add to front
      :high -> :queue.in_r(request, queue)
      # Add to back
      _ -> :queue.in(request, queue)
    end
  end

  defp process_request_immediately(request, request_id, state) do
    agent = request.agent
    provider = agent.provider

    case get_available_provider(provider, state.circuit_breakers) do
      {:ok, selected_provider} ->
        adapter_module = state.providers[selected_provider]

        # Start async request processing
        spawn_link(fn ->
          result = execute_chat_request(adapter_module, request)
          send(__MODULE__, {:request_completed, request_id, result})
        end)

        # Track start time for latency calculation
        start_time = System.monotonic_time(:millisecond)

        # Track active request
        request_info = %{
          id: request_id,
          provider: selected_provider,
          started_at: DateTime.utc_now(),
          start_time: start_time,
          # Since we're replying immediately
          from: nil
        }

        new_active = Map.put(state.active_requests, request_id, request_info)
        new_state = %{state | active_requests: new_active}

        # Emit mycelial event - request started
        RuntimeAdapter.step_started(
          request_id,
          request_id,
          selected_provider,
          "#{request_id}-#{selected_provider}",
          %{
            provider: selected_provider,
            model: request.agent.model,
            conversation_id: request[:conversation_id]
          }
        )

        # For immediate processing, we'll return a placeholder and send the real result later
        # In a real implementation, this would be handled with proper async patterns
        {:ok, %{request_id: request_id, status: :processing}, new_state}

      {:error, reason} ->
        {:error, reason, state}
    end
  end

  defp get_available_provider(preferred_provider, circuit_breakers) do
    case circuit_breakers[preferred_provider] do
      %{state: :closed} ->
        {:ok, preferred_provider}

      %{state: :half_open} ->
        # Allow one request through to test
        {:ok, preferred_provider}

      %{state: :open} ->
        # Try to find an alternative provider
        case find_alternative_provider(preferred_provider, circuit_breakers) do
          {:ok, alternative} -> {:ok, alternative}
          {:error, :no_available_providers} -> {:error, :all_providers_unavailable}
        end
    end
  end

  defp find_alternative_provider(failed_provider, circuit_breakers) do
    available =
      circuit_breakers
      |> Enum.filter(fn {provider, breaker} ->
        provider != failed_provider and breaker.state in [:closed, :half_open]
      end)
      |> Enum.map(fn {provider, _} -> provider end)

    case available do
      [] -> {:error, :no_available_providers}
      [provider | _] -> {:ok, provider}
    end
  end

  defp execute_chat_request(adapter_module, request) do
    # Extract messages and options
    messages = request.messages
    agent = request.agent

    # Build chat options
    opts = %{
      model: agent.model,
      temperature: Map.get(agent.settings || %{}, "temperature", 0.7),
      max_tokens: Map.get(agent.settings || %{}, "max_tokens"),
      # For simplicity, disable streaming in orchestrator
      stream: false
    }

    # Call the adapter
    case adapter_module.chat(messages, opts) do
      {:ok, response} ->
        # Track cost if enabled
        if request[:track_cost] do
          CostTracker.track_usage(agent.id, response)
        end

        # Update memory if enabled
        if request[:update_memory] do
          MemoryManager.process_interaction(
            agent.id,
            request.conversation_id,
            request.messages,
            response
          )
        end

        {:ok, response}

      {:error, reason} ->
        Logger.error("Chat request failed: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("Chat request exception: #{inspect(error)}")
      {:error, :request_failed}
  end

  defp process_queued_requests(state) do
    max_concurrent = state.config.max_concurrent_requests
    active_count = map_size(state.active_requests)
    available_slots = max_concurrent - active_count

    if available_slots > 0 and not :queue.is_empty(state.request_queue) do
      process_queue_batch(state, available_slots)
    else
      state
    end
  end

  defp process_queue_batch(state, slots_available) when slots_available > 0 do
    case :queue.out(state.request_queue) do
      {{:value, queued_request}, new_queue} ->
        # Check if request hasn't timed out
        age = DateTime.diff(DateTime.utc_now(), queued_request.queued_at, :millisecond)

        if age < queued_request.timeout do
          case process_request_immediately(queued_request.request, queued_request.id, state) do
            {:ok, response, intermediate_state} ->
              # Reply to the waiting caller
              GenServer.reply(queued_request.from, {:ok, response})

              new_state = %{intermediate_state | request_queue: new_queue}
              process_queue_batch(new_state, slots_available - 1)

            {:error, reason, intermediate_state} ->
              # Reply to the waiting caller
              GenServer.reply(queued_request.from, {:error, reason})

              new_state = %{intermediate_state | request_queue: new_queue}
              process_queue_batch(new_state, slots_available - 1)
          end
        else
          # Request timed out, reply with error and continue
          GenServer.reply(queued_request.from, {:error, :timeout})
          new_state = %{state | request_queue: new_queue}
          process_queue_batch(new_state, slots_available)
        end

      {:empty, _} ->
        state
    end
  end

  defp process_queue_batch(state, 0), do: state

  defp update_request_metrics(metrics, provider, duration, result) do
    new_total = metrics.total_requests + 1

    {new_successful, new_failed} =
      case result do
        {:ok, _} -> {metrics.successful_requests + 1, metrics.failed_requests}
        {:error, _} -> {metrics.successful_requests, metrics.failed_requests + 1}
      end

    # Update average response time
    current_avg = metrics.average_response_time
    new_avg = (current_avg * (new_total - 1) + duration) / new_total

    # Update provider-specific metrics
    provider_key = to_string(provider)

    provider_metrics =
      Map.get(metrics.provider_metrics, provider_key, %{requests: 0, avg_time: 0})

    new_provider_requests = provider_metrics.requests + 1

    new_provider_avg =
      (provider_metrics.avg_time * (new_provider_requests - 1) + duration) / new_provider_requests

    new_provider_metrics = %{
      requests: new_provider_requests,
      avg_time: new_provider_avg
    }

    %{
      metrics
      | total_requests: new_total,
        successful_requests: new_successful,
        failed_requests: new_failed,
        average_response_time: new_avg,
        provider_metrics: Map.put(metrics.provider_metrics, provider_key, new_provider_metrics)
    }
  end

  defp update_circuit_breaker(breakers, provider, result) do
    current_breaker = breakers[provider]

    case result do
      {:ok, _} ->
        # Success - reset failure count and close circuit if it was half-open
        new_breaker = %{current_breaker | failures: 0, state: :closed}
        Map.put(breakers, provider, new_breaker)

      {:error, _} ->
        new_failures = current_breaker.failures + 1
        # Could be configurable
        threshold = 5

        new_state =
          if new_failures >= threshold do
            :open
          else
            current_breaker.state
          end

        new_breaker = %{
          state: new_state,
          failures: new_failures,
          last_failure: DateTime.utc_now()
        }

        Map.put(breakers, provider, new_breaker)
    end
  end

  defp perform_maintenance(state) do
    Logger.debug("Performing orchestrator maintenance")

    # Clean up old completed requests
    # 5 minutes ago
    cutoff = DateTime.add(DateTime.utc_now(), -300, :second)

    cleaned_active =
      state.active_requests
      |> Enum.filter(fn {_id, info} ->
        DateTime.after?(info.started_at, cutoff)
      end)
      |> Map.new()

    # Check circuit breakers for timeout recovery
    updated_breakers = check_circuit_breaker_recovery(state.circuit_breakers)

    # Trigger memory consolidation if enabled
    if state.config.memory_management_enabled do
      spawn(fn -> MemoryManager.consolidate_memories() end)
    end

    %{state | active_requests: cleaned_active, circuit_breakers: updated_breakers}
  end

  defp check_circuit_breaker_recovery(breakers) do
    # 1 minute timeout
    timeout = 60_000

    Map.new(breakers, fn {provider, breaker} ->
      case breaker do
        %{state: :open, last_failure: last_failure} when not is_nil(last_failure) ->
          age = DateTime.diff(DateTime.utc_now(), last_failure, :millisecond)

          if age > timeout do
            {provider, %{breaker | state: :half_open}}
          else
            {provider, breaker}
          end

        _ ->
          {provider, breaker}
      end
    end)
  end

  defp collect_metrics(state) do
    # Collect system metrics
    memory_usage = get_memory_usage()

    # Broadcast metrics for real-time updates
    Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "llm_metrics", %{
      orchestrator_metrics: state.metrics,
      memory_usage: memory_usage,
      timestamp: DateTime.utc_now()
    })

    state
  end

  defp schedule_queue_processing do
    # Every second
    Process.send_after(self(), :process_queue, 1000)
  end

  defp schedule_maintenance do
    # Every 5 minutes
    Process.send_after(self(), :maintenance, 300_000)
  end

  defp schedule_metrics_collection do
    # Every minute
    Process.send_after(self(), :collect_metrics, 60_000)
  end

  defp generate_request_id do
    16 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
  end

  defp get_uptime do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    uptime_ms
  end

  defp get_memory_usage do
    memory_info = :erlang.memory()

    %{
      total: memory_info[:total],
      processes: memory_info[:processes],
      system: memory_info[:system],
      atom: memory_info[:atom],
      binary: memory_info[:binary],
      ets: memory_info[:ets]
    }
  end
end
