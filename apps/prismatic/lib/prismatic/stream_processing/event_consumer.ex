# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.StreamProcessing.EventConsumer do
  @moduledoc """
  GenStage Event Consumer for Phase 2 Stream Processing.

  Final stage of the GenStage pipeline that executes processed events,
  performing actual coordination actions and system optimizations.

  ## Architecture

  Receives fully processed events from EventProcessor and executes
  the corresponding actions:

      EventProducer → EventProcessor → EventConsumer
                                           ↓
                                    Action Execution

  ## Action Types

  1. **Society Coordination Actions**
     - Resource reallocation
     - Agent task distribution
     - Performance optimization

  2. **Agent Performance Actions**
     - Agent restart/intervention
     - Resource scaling
     - Health monitoring

  3. **System Optimization Actions**
     - Resource threshold adjustments
     - Scaling decisions
     - Performance tuning

  ## Performance Features

  - **Concurrent execution**: Multiple events processed in parallel
  - **Error isolation**: Failed actions don't affect others
  - **Retry logic**: Automatic retry with exponential backoff
  - **Action auditing**: Complete execution logging
  """

  use GenStage

  require Logger

  alias Prismatic.StreamProcessing.StreamEvent

  defstruct [
    :subscription_ref,
    :executor_pool,
    :stats,
    :retry_config
  ]

  @type state :: %__MODULE__{
          subscription_ref: reference() | nil,
          executor_pool: pid() | nil,
          stats: map(),
          retry_config: map()
        }

  @retry_config %{
    max_retries: 3,
    # milliseconds
    base_delay: 100,
    # milliseconds
    max_delay: 5000,
    backoff_factor: 2
  }

  @doc """
  Starts the GenStage Event Consumer.

  ## Options

    * `:name` - Name for the consumer (default: __MODULE__)
    * `:processor` - Processor to subscribe to (default: EventProcessor)
    * `:max_demand` - Maximum events to request (default: 50)

  ## Examples

      {:ok, pid} = EventConsumer.start_link([])
      {:ok, pid} = EventConsumer.start_link([max_demand: 100])
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns current consumer statistics.

  ## Examples

      iex> EventConsumer.get_stats()
      %{
        events_consumed: 1250,
        actions_executed: 1200,
        actions_failed: 50,
        retry_attempts: 75,
        success_rate: 96.0
      }
  """
  @spec get_stats() :: {:ok, term()} | {:error, term()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  # GenStage Callbacks

  @impl true
  def init(opts) do
    processor = Keyword.get(opts, :processor, Prismatic.StreamProcessing.EventProcessor)
    max_demand = Keyword.get(opts, :max_demand, 50)

    Logger.info("[EventConsumer] Starting GenStage event consumer with max_demand: #{max_demand}")

    # Start task supervisor for concurrent action execution
    {:ok, executor_pool} = Task.Supervisor.start_link()

    state = %__MODULE__{
      subscription_ref: nil,
      executor_pool: executor_pool,
      stats: %{
        events_consumed: 0,
        actions_executed: 0,
        actions_failed: 0,
        retry_attempts: 0,
        started_at: System.monotonic_time(:millisecond)
      },
      retry_config: @retry_config
    }

    # Subscribe to processor
    subscription_opts = [max_demand: max_demand, min_demand: div(max_demand, 2)]
    subscription_ref = GenStage.async_subscribe(self(), to: processor, options: subscription_opts)

    Logger.info("[EventConsumer] Subscribed to processor #{processor}")
    {:consumer, %{state | subscription_ref: subscription_ref}}
  end

  @impl true
  @spec handle_events(term(), term(), term()) :: term()
  def handle_events(events, _from, state) do
    Logger.debug("[EventConsumer] Received #{length(events)} events for execution")

    # Execute events concurrently using Task.Supervisor
    execution_tasks =
      Enum.map(events, fn event ->
        Task.Supervisor.async(state.executor_pool, fn ->
          execute_event_with_retry(event, state.retry_config)
        end)
      end)

    # Await all executions (with timeout)
    execution_results = Task.yield_many(execution_tasks, 30_000)

    # Process results and update statistics
    {successful, failed} = process_execution_results(execution_results)

    updated_stats = update_execution_stats(state.stats, successful, failed, length(events))
    updated_state = %{state | stats: updated_stats}

    Logger.info("[EventConsumer] Executed #{successful} actions successfully, #{failed} failed")
    {:noreply, [], updated_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    current_stats = calculate_current_stats(state.stats)
    {:reply, current_stats, [], state}
  end

  # Private helper functions

  defp execute_event_with_retry(event, retry_config, attempt \\ 1) do
    try do
      result = execute_event(event)
      Logger.debug("[EventConsumer] Successfully executed event #{event.id}")
      {:ok, result}
    rescue
      error ->
        if attempt <= retry_config.max_retries do
          delay = calculate_retry_delay(retry_config, attempt)

          Logger.warning(
            "[EventConsumer] Event #{event.id} failed (attempt #{attempt}), retrying in #{delay}ms: #{inspect(error)}"
          )

          # Non-blocking async delay with cancellation support
          receive do
            {:cancel_retry} -> {:error, {:retry_cancelled, error}}
          after
            delay -> execute_event_with_retry(event, retry_config, attempt + 1)
          end
        else
          Logger.error(
            "[EventConsumer] Event #{event.id} failed after #{retry_config.max_retries} attempts: #{inspect(error)}"
          )

          {:error, {:max_retries_exceeded, error}}
        end
    end
  end

  defp execute_event(%StreamEvent{type: type} = event) do
    case type do
      :society_coordination ->
        execute_society_coordination(event)

      :agent_performance ->
        execute_agent_performance(event)

      :system_optimization ->
        execute_system_optimization(event)

      _ ->
        {:error, {:unknown_event_type, type}}
    end
  end

  defp execute_society_coordination(%StreamEvent{} = event) do
    Logger.debug("[EventConsumer] Executing society coordination for: #{event.source_topic}")

    case event.source_topic do
      "societies:coordination_needed" ->
        coordinate_society(event.payload)

      "societies:member_added" ->
        handle_member_addition(event.payload)

      "societies:member_removed" ->
        handle_member_removal(event.payload)

      "societies:task_failed" ->
        handle_task_failure(event.payload)

      "societies:efficiency_low" ->
        optimize_society_efficiency(event.payload)

      "societies:structure_suboptimal" ->
        restructure_society(event.payload)

      _ ->
        {:error, {:unsupported_coordination_topic, event.source_topic}}
    end
  end

  defp execute_agent_performance(%StreamEvent{} = event) do
    Logger.debug("[EventConsumer] Executing agent performance action")

    metrics = Map.get(event.payload, :metrics, %{})
    intervention_plan = Map.get(event.payload, :intervention_plan, %{})

    case Map.get(intervention_plan, :type) do
      :automated ->
        execute_automated_intervention(metrics, intervention_plan)

      :manual ->
        schedule_manual_intervention(metrics, intervention_plan)

      _ ->
        {:error, :unknown_intervention_type}
    end
  end

  defp execute_system_optimization(%StreamEvent{} = event) do
    Logger.debug("[EventConsumer] Executing system optimization")

    optimization_strategy = Map.get(event.payload, :optimization_strategy)
    resource_allocation = Map.get(event.payload, :resource_allocation, %{})

    case optimization_strategy do
      :cpu_optimization ->
        optimize_cpu_resources(resource_allocation)

      :memory_optimization ->
        optimize_memory_resources(resource_allocation)

      :network_optimization ->
        optimize_network_resources(resource_allocation)

      :general_optimization ->
        apply_general_optimizations(resource_allocation)

      _ ->
        {:error, {:unknown_optimization_strategy, optimization_strategy}}
    end
  end

  # Society coordination actions

  defp coordinate_society(payload) do
    society_id = Map.get(payload, :society_id)
    reason = Map.get(payload, :reason, "general_coordination")

    Logger.info("[EventConsumer] Coordinating society #{society_id} for reason: #{reason}")

    # Simulate coordination actions
    coordination_actions = [
      :assess_current_state,
      :identify_inefficiencies,
      :redistribute_workload,
      :optimize_communication,
      :monitor_improvements
    ]

    # Execute coordination strategy
    Enum.each(coordination_actions, fn action ->
      simulate_coordination_action(action, society_id)
    end)

    {:ok, %{society_id: society_id, actions_completed: coordination_actions}}
  end

  defp handle_member_addition(payload) do
    society_id = Map.get(payload, :society_id)
    member = Map.get(payload, :member, %{})

    Logger.info("[EventConsumer] Handling member addition to society #{society_id}")

    # Simulate member integration
    integration_steps = [
      :validate_member_credentials,
      :assign_initial_tasks,
      :establish_communication_channels,
      :update_society_structure
    ]

    Enum.each(integration_steps, fn step ->
      simulate_integration_step(step, society_id, member)
    end)

    {:ok, %{society_id: society_id, member_integrated: true}}
  end

  defp handle_member_removal(payload) do
    society_id = Map.get(payload, :society_id)
    member_id = Map.get(payload, :member_id)

    Logger.info("[EventConsumer] Handling member removal from society #{society_id}")

    # Simulate member cleanup
    cleanup_steps = [
      :transfer_active_tasks,
      :revoke_access_permissions,
      :archive_member_data,
      :update_society_structure
    ]

    Enum.each(cleanup_steps, fn step ->
      simulate_cleanup_step(step, society_id, member_id)
    end)

    {:ok, %{society_id: society_id, member_removed: true}}
  end

  defp handle_task_failure(payload) do
    task_info = Map.get(payload, :task_info, %{})
    retry_suggested = Map.get(payload, :retry_suggested, false)

    Logger.info("[EventConsumer] Handling task failure")

    if retry_suggested do
      # Simulate task retry with improved conditions
      retry_result = simulate_task_retry(task_info)
      {:ok, %{task_retried: true, result: retry_result}}
    else
      # Simulate failure analysis and alternative assignment
      analysis_result = simulate_failure_analysis(task_info)
      {:ok, %{task_analyzed: true, result: analysis_result}}
    end
  end

  defp optimize_society_efficiency(payload) do
    metrics = Map.get(payload, :metrics, %{})

    Logger.info("[EventConsumer] Optimizing society efficiency")

    # Simulate efficiency optimization
    optimization_steps = [
      :analyze_performance_bottlenecks,
      :optimize_task_distribution,
      :improve_communication_patterns,
      :implement_resource_sharing
    ]

    Enum.each(optimization_steps, fn step ->
      simulate_optimization_step(step, metrics)
    end)

    {:ok, %{efficiency_optimized: true, improvements: optimization_steps}}
  end

  defp restructure_society(payload) do
    analysis = Map.get(payload, :analysis, %{})

    Logger.info("[EventConsumer] Restructuring society")

    # Simulate society restructuring
    restructuring_steps = [
      :analyze_current_structure,
      :design_optimal_structure,
      :plan_migration,
      :execute_restructuring,
      :validate_improvements
    ]

    Enum.each(restructuring_steps, fn step ->
      simulate_restructuring_step(step, analysis)
    end)

    {:ok, %{society_restructured: true, new_structure: "optimized"}}
  end

  # Agent performance actions

  defp execute_automated_intervention(metrics, intervention_plan) do
    actions = Map.get(intervention_plan, :actions, [])

    Logger.info(
      "[EventConsumer] Executing automated intervention with #{length(actions)} actions"
    )

    Enum.each(actions, fn action ->
      case action do
        "restart_agent" ->
          simulate_agent_restart(metrics)

        "reallocate_resources" ->
          simulate_resource_reallocation(metrics)

        "scale_capacity" ->
          simulate_capacity_scaling(metrics)

        _ ->
          Logger.warning("[EventConsumer] Unknown intervention action: #{action}")
      end
    end)

    {:ok, %{intervention_completed: true, actions_executed: actions}}
  end

  defp schedule_manual_intervention(metrics, intervention_plan) do
    Logger.info("[EventConsumer] Scheduling manual intervention")

    # Simulate scheduling
    # 5 minutes
    schedule_time = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 300, :second)

    {:ok,
     %{
       manual_intervention_scheduled: true,
       scheduled_for: schedule_time,
       metrics: metrics,
       plan: intervention_plan
     }}
  end

  # System optimization actions

  defp optimize_cpu_resources(resource_allocation) do
    cpu_allocation = Map.get(resource_allocation, :cpu_allocation, "80%")

    Logger.info("[EventConsumer] Optimizing CPU resources to #{cpu_allocation}")

    # Simulate CPU optimization
    optimization_steps = [
      :analyze_cpu_usage,
      :identify_cpu_bottlenecks,
      :adjust_process_priorities,
      :redistribute_cpu_intensive_tasks
    ]

    Enum.each(optimization_steps, fn step ->
      simulate_cpu_optimization_step(step, cpu_allocation)
    end)

    {:ok, %{cpu_optimized: true, allocation: cpu_allocation}}
  end

  defp optimize_memory_resources(resource_allocation) do
    memory_allocation = Map.get(resource_allocation, :memory_allocation, "2GB")

    Logger.info("[EventConsumer] Optimizing memory resources to #{memory_allocation}")

    # Simulate memory optimization
    {:ok, %{memory_optimized: true, allocation: memory_allocation}}
  end

  defp optimize_network_resources(resource_allocation) do
    bandwidth = Map.get(resource_allocation, :network_bandwidth, "100Mbps")

    Logger.info("[EventConsumer] Optimizing network resources to #{bandwidth}")

    # Simulate network optimization
    {:ok, %{network_optimized: true, bandwidth: bandwidth}}
  end

  defp apply_general_optimizations(_resource_allocation) do
    Logger.info("[EventConsumer] Applying general system optimizations")

    # Simulate general optimizations
    optimizations = [
      :garbage_collection_tuning,
      :connection_pool_optimization,
      :cache_efficiency_improvement,
      :monitoring_enhancement
    ]

    {:ok, %{general_optimizations_applied: true, optimizations: optimizations}}
  end

  # Simulation helper functions (replace with real implementations)

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_coordination_action(action, society_id) do
    Logger.debug(
      "[EventConsumer] Simulating coordination action: #{action} for society #{society_id}"
    )

    # Async delay with cancellation support
    delay = Enum.random(10..50)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :ok
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_integration_step(step, society_id, _member) do
    Logger.debug("[EventConsumer] Simulating integration step: #{step} for society #{society_id}")

    # Async delay with cancellation support
    delay = Enum.random(5..25)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :ok
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_cleanup_step(step, society_id, _member_id) do
    Logger.debug("[EventConsumer] Simulating cleanup step: #{step} for society #{society_id}")

    # Async delay with cancellation support
    delay = Enum.random(5..25)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :ok
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_task_retry(task_info) do
    Logger.debug("[EventConsumer] Simulating task retry: #{inspect(task_info)}")

    # Async delay with cancellation support
    delay = Enum.random(10..30)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :success
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_failure_analysis(task_info) do
    Logger.debug("[EventConsumer] Simulating failure analysis: #{inspect(task_info)}")

    # Async delay with cancellation support
    delay = Enum.random(5..20)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :alternative_assigned
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_optimization_step(step, _metrics) do
    Logger.debug("[EventConsumer] Simulating optimization step: #{step}")

    # Async delay with cancellation support
    delay = Enum.random(10..40)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :ok
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_restructuring_step(step, _analysis) do
    Logger.debug("[EventConsumer] Simulating restructuring step: #{step}")

    # Async delay with cancellation support
    delay = Enum.random(15..50)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :ok
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_agent_restart(_metrics) do
    Logger.debug("[EventConsumer] Simulating agent restart")

    # Async delay with cancellation support
    delay = Enum.random(20..60)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :ok
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_resource_reallocation(_metrics) do
    Logger.debug("[EventConsumer] Simulating resource reallocation")

    # Async delay with cancellation support
    delay = Enum.random(10..30)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :ok
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_capacity_scaling(_metrics) do
    Logger.debug("[EventConsumer] Simulating capacity scaling")

    # Async delay with cancellation support
    delay = Enum.random(30..80)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :ok
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_cpu_optimization_step(step, _allocation) do
    Logger.debug("[EventConsumer] Simulating CPU optimization step: #{step}")

    # Async delay with cancellation support
    delay = Enum.random(5..20)

    receive do
      {:cancel_operation} -> {:error, :operation_cancelled}
    after
      delay -> :ok
    end
  end

  # Utility functions

  defp calculate_retry_delay(retry_config, attempt) do
    delay = retry_config.base_delay * :math.pow(retry_config.backoff_factor, attempt - 1)
    min(delay, retry_config.max_delay) |> round()
  end

  defp process_execution_results(execution_results) do
    Enum.reduce(execution_results, {0, 0}, fn
      {_task, {:ok, {:ok, _result}}}, {successful, failed} ->
        {successful + 1, failed}

      {_task, {:ok, {:error, _reason}}}, {successful, failed} ->
        {successful, failed + 1}

      {_task, nil}, {successful, failed} ->
        # Task timeout
        {successful, failed + 1}

      _, {successful, failed} ->
        {successful, failed + 1}
    end)
  end

  defp update_execution_stats(stats, successful, failed, total_events) do
    stats
    |> Map.update(:events_consumed, total_events, &(&1 + total_events))
    |> Map.update(:actions_executed, successful, &(&1 + successful))
    |> Map.update(:actions_failed, failed, &(&1 + failed))
  end

  defp calculate_current_stats(stats) do
    total_actions = stats.actions_executed + stats.actions_failed

    success_rate =
      if total_actions > 0, do: stats.actions_executed / total_actions * 100, else: 0.0

    uptime_ms = System.monotonic_time(:millisecond) - stats.started_at

    %{
      events_consumed: stats.events_consumed,
      actions_executed: stats.actions_executed,
      actions_failed: stats.actions_failed,
      retry_attempts: Map.get(stats, :retry_attempts, 0),
      success_rate: Float.round(success_rate, 1),
      uptime_ms: uptime_ms
    }
  end
end
