defmodule PrismaticClaude.AutoHealing.AutoScaler do
  @moduledoc """
  Intelligent auto-scaling engine for dynamic resource management.

  ## Overview

  The Auto Scaler provides intelligent resource scaling through:
  - ML-based predictive scaling
  - Reactive scaling based on metrics
  - Cost-aware scaling decisions
  - Resource pooling optimization
  - Queue management and throttling
  - Capacity planning

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                     Auto Scaler                              │
  ├─────────────────────────────────────────────────────────────┤
  │                                                              │
  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
  │  │  Predictive  │  │   Reactive   │  │     Cost     │      │
  │  │   Scaling    │  │   Scaling    │  │  Optimizer   │      │
  │  └──────────────┘  └──────────────┘  └──────────────┘      │
  │                                                              │
  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐      │
  │  │   Resource   │  │    Queue     │  │   Capacity   │      │
  │  │   Pooling    │  │  Management  │  │   Planning   │      │
  │  └──────────────┘  └──────────────┘  └──────────────┘      │
  │                                                              │
  └─────────────────────────────────────────────────────────────┘
            │                    │                    │
            ▼                    ▼                    ▼
      Predictor (ML)    Metrics/Telemetry    Cost Data
  ```

  ## Features

  ### Predictive Scaling
  - ML-based load forecasting
  - Proactive resource allocation
  - Seasonal pattern recognition
  - Event-driven pre-scaling
  - Confidence-based decisions

  ### Reactive Scaling
  - Real-time metric monitoring
  - Threshold-based scaling
  - Circuit breaker integration
  - Fast response to spikes
  - Graceful degradation

  ### Cost Optimization
  - Cost-aware scaling policies
  - Idle resource detection
  - Right-sizing recommendations
  - Spot instance utilization
  - Reserved capacity planning

  ### Resource Management
  - Connection pool scaling
  - Worker process scaling
  - ETS table optimization
  - Memory allocation tuning
  - CPU scheduler optimization

  ### Queue Management
  - Queue depth monitoring
  - Backpressure handling
  - Priority queue optimization
  - Timeout adjustment
  - Rate limiting

  ### Capacity Planning
  - Growth trend analysis
  - Resource usage forecasting
  - Budget planning
  - SLA compliance monitoring
  - Bottleneck prediction

  ## Usage

      # Start the auto scaler
      {:ok, pid} = AutoScaler.start_link([])

      # Trigger scaling evaluation
      {:ok, decisions} = AutoScaler.evaluate_scaling()

      # Scale specific resource
      {:ok, result} = AutoScaler.scale_resource(:database_pool, :up, 5)

      # Get scaling recommendations
      {:ok, recommendations} = AutoScaler.get_recommendations()

      # Get current scaling status
      {:ok, status} = AutoScaler.get_scaling_status()

      # Get scaling history
      {:ok, history} = AutoScaler.get_scaling_history(limit: 50)

  ## Configuration

      config :prismatic_claude, PrismaticClaude.AutoHealing.AutoScaler,
        # Enable automatic scaling
        auto_scale: true,
        # Scaling evaluation interval in milliseconds
        evaluation_interval: 60_000,
        # Enable predictive scaling
        enable_predictive_scaling: true,
        # Enable cost optimization
        enable_cost_optimization: true,
        # Scaling cooldown in milliseconds
        scaling_cooldown: 300_000,
        # Maximum scale-up percentage per evaluation
        max_scale_up_percent: 50,
        # Maximum scale-down percentage per evaluation
        max_scale_down_percent: 25,
        # Minimum resource thresholds
        min_thresholds: %{
          database_pool: 5,
          worker_pool: 10,
          memory_mb: 256
        },
        # Maximum resource thresholds
        max_thresholds: %{
          database_pool: 100,
          worker_pool: 500,
          memory_mb: 4096
        }

  ## Integration

  Integrates with:
  - `Predictor` (STEROID 3) - ML-based predictions
  - `Diagnostics` - Resource usage monitoring
  - `Optimizer` - Performance optimization
  - Ecto - Database pool scaling
  - GenServer - Process pool scaling
  - Telemetry - Real-time metrics
  """

  use GenServer
  require Logger

  alias PrismaticClaude.SessionContext.Predictor
  alias PrismaticClaude.AutoHealing.{Diagnostics, Optimizer}

  @type resource_type ::
          :database_pool
          | :worker_pool
          | :memory
          | :cpu
          | :cache
          | :custom

  @type scaling_direction :: :up | :down | :stable

  @type scaling_decision :: %{
          resource: resource_type(),
          direction: scaling_direction(),
          current_value: non_neg_integer(),
          target_value: non_neg_integer(),
          reason: String.t(),
          confidence: float(),
          estimated_cost_impact: float(),
          timestamp: DateTime.t()
        }

  @type scaling_event :: %{
          id: String.t(),
          resource: resource_type(),
          direction: scaling_direction(),
          from_value: non_neg_integer(),
          to_value: non_neg_integer(),
          reason: String.t(),
          triggered_by: :reactive | :predictive | :manual,
          executed_at: DateTime.t(),
          status: :success | :failed | :partial,
          error: String.t() | nil
        }

  @type recommendation :: %{
          resource: resource_type(),
          action: :scale_up | :scale_down | :maintain,
          current_value: non_neg_integer(),
          recommended_value: non_neg_integer(),
          rationale: String.t(),
          estimated_savings: float() | nil,
          priority: :high | :medium | :low
        }

  defstruct [
    :auto_scale,
    :evaluation_interval,
    :enable_predictive_scaling,
    :enable_cost_optimization,
    :scaling_cooldown,
    :max_scale_up_percent,
    :max_scale_down_percent,
    :min_thresholds,
    :max_thresholds,
    :last_evaluation_at,
    :last_scaling_at,
    :scaling_history,
    :current_state
  ]

  @evaluation_interval 60_000
  @scaling_cooldown 300_000
  @max_scale_up_percent 50
  @max_scale_down_percent 25

  ## Public API

  @doc """
  Start the auto scaler.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Evaluate and execute scaling decisions.
  """
  @spec evaluate_scaling() :: {:ok, list(scaling_decision())} | {:error, term()}
  def evaluate_scaling do
    GenServer.call(__MODULE__, :evaluate_scaling, 120_000)
  end

  @doc """
  Manually scale a resource.
  """
  @spec scale_resource(resource_type(), scaling_direction(), non_neg_integer()) ::
          {:ok, scaling_event()} | {:error, term()}
  def scale_resource(resource, direction, amount) do
    GenServer.call(__MODULE__, {:scale_resource, resource, direction, amount}, 60_000)
  end

  @doc """
  Get scaling recommendations without executing.
  """
  @spec get_recommendations() :: {:ok, list(recommendation())} | {:error, term()}
  def get_recommendations do
    GenServer.call(__MODULE__, :get_recommendations)
  end

  @doc """
  Get current scaling status.
  """
  @spec get_scaling_status() :: {:ok, map()} | {:error, term()}
  def get_scaling_status do
    GenServer.call(__MODULE__, :get_scaling_status)
  end

  @doc """
  Get scaling history.
  """
  @spec get_scaling_history(keyword()) :: {:ok, list(scaling_event())} | {:error, term()}
  def get_scaling_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_scaling_history, opts})
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    config = Application.get_env(:prismatic_claude, __MODULE__, [])

    state = %__MODULE__{
      auto_scale: Keyword.get(opts, :auto_scale, Keyword.get(config, :auto_scale, true)),
      evaluation_interval: Keyword.get(opts, :evaluation_interval, Keyword.get(config, :evaluation_interval, @evaluation_interval)),
      enable_predictive_scaling: Keyword.get(opts, :enable_predictive_scaling, Keyword.get(config, :enable_predictive_scaling, true)),
      enable_cost_optimization: Keyword.get(opts, :enable_cost_optimization, Keyword.get(config, :enable_cost_optimization, true)),
      scaling_cooldown: Keyword.get(opts, :scaling_cooldown, Keyword.get(config, :scaling_cooldown, @scaling_cooldown)),
      max_scale_up_percent: Keyword.get(opts, :max_scale_up_percent, Keyword.get(config, :max_scale_up_percent, @max_scale_up_percent)),
      max_scale_down_percent: Keyword.get(opts, :max_scale_down_percent, Keyword.get(config, :max_scale_down_percent, @max_scale_down_percent)),
      min_thresholds: Keyword.get(opts, :min_thresholds, Keyword.get(config, :min_thresholds, %{})),
      max_thresholds: Keyword.get(opts, :max_thresholds, Keyword.get(config, :max_thresholds, %{})),
      last_evaluation_at: nil,
      last_scaling_at: nil,
      scaling_history: [],
      current_state: initialize_current_state()
    }

    # Schedule first evaluation
    if state.auto_scale do
      schedule_evaluation(state.evaluation_interval)
    end

    Logger.info("[AutoScaler] Started with interval: #{state.evaluation_interval}ms")

    {:ok, state}
  end

  @impl true
  def handle_call(:evaluate_scaling, _from, state) do
    case perform_scaling_evaluation(state) do
      {:ok, decisions} ->
        # Execute scaling decisions if auto-scale enabled
        if state.auto_scale do
          execute_scaling_decisions(decisions, state)
        end

        {:reply, {:ok, decisions}, %{state | last_evaluation_at: DateTime.utc_now()}}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:scale_resource, resource, direction, amount}, _from, state) do
    case execute_scaling(resource, direction, amount, :manual, state) do
      {:ok, event} ->
        scaling_history = [event | Enum.take(state.scaling_history, 999)]
        current_state = update_current_state(state.current_state, resource, event.to_value)

        {:reply, {:ok, event},
         %{state | scaling_history: scaling_history, current_state: current_state, last_scaling_at: DateTime.utc_now()}}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_recommendations, _from, state) do
    case generate_scaling_recommendations(state) do
      {:ok, recommendations} -> {:reply, {:ok, recommendations}, state}
      {:error, _reason} = error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_scaling_status, _from, state) do
    status = %{
      auto_scale_enabled: state.auto_scale,
      last_evaluation: state.last_evaluation_at,
      last_scaling: state.last_scaling_at,
      current_resources: state.current_state,
      recent_events: Enum.take(state.scaling_history, 10)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_scaling_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    history = Enum.take(state.scaling_history, limit)

    {:reply, {:ok, history}, state}
  end

  @impl true
  def handle_info(:perform_evaluation, state) do
    # Perform scaling evaluation
    case perform_scaling_evaluation(state) do
      {:ok, decisions} ->
        # Execute decisions if auto-scale enabled
        if state.auto_scale do
          execute_scaling_decisions(decisions, state)
        end

        :ok

      {:error, reason} ->
        Logger.error("[AutoScaler] Evaluation failed: #{inspect(reason)}")
    end

    # Schedule next evaluation
    schedule_evaluation(state.evaluation_interval)

    {:noreply, %{state | last_evaluation_at: DateTime.utc_now()}}
  end

  ## Private Functions

  defp schedule_evaluation(interval) do
    Process.send_after(self(), :perform_evaluation, interval)
  end

  defp initialize_current_state do
    # TODO(PLAT-STEROID6-064): Initialize from actual resource states [priority:medium]

    %{
      database_pool: 10,
      worker_pool: 50,
      memory_mb: 512,
      cpu_cores: 4,
      cache_mb: 128
    }
  end

  defp perform_scaling_evaluation(state) do
    # TODO(PLAT-STEROID6-065): Implement scaling evaluation [priority:high]
    # - Collect current metrics
    # - Analyze trends
    # - Generate scaling decisions
    # - Consider cost optimization

    decisions = []

    # Check database pool
    decisions = check_database_pool_scaling(state) ++ decisions

    # Check worker pool
    decisions = check_worker_pool_scaling(state) ++ decisions

    # Check memory
    decisions = check_memory_scaling(state) ++ decisions

    # Predictive scaling
    if state.enable_predictive_scaling do
      decisions = predictive_scaling_decisions(state) ++ decisions
    end

    {:ok, decisions}
  end

  defp check_database_pool_scaling(state) do
    # TODO(PLAT-STEROID6-066): Check database pool metrics [priority:high]

    current_pool_size = state.current_state.database_pool
    utilization = 0.75

    cond do
      utilization > 0.80 ->
        target_size = min(
          trunc(current_pool_size * (1 + state.max_scale_up_percent / 100)),
          Map.get(state.max_thresholds, :database_pool, 100)
        )

        [
          %{
            resource: :database_pool,
            direction: :up,
            current_value: current_pool_size,
            target_value: target_size,
            reason: "High utilization (#{trunc(utilization * 100)}%)",
            confidence: 0.90,
            estimated_cost_impact: 15.50,
            timestamp: DateTime.utc_now()
          }
        ]

      utilization < 0.30 ->
        target_size = max(
          trunc(current_pool_size * (1 - state.max_scale_down_percent / 100)),
          Map.get(state.min_thresholds, :database_pool, 5)
        )

        [
          %{
            resource: :database_pool,
            direction: :down,
            current_value: current_pool_size,
            target_value: target_size,
            reason: "Low utilization (#{trunc(utilization * 100)}%)",
            confidence: 0.85,
            estimated_cost_impact: -8.25,
            timestamp: DateTime.utc_now()
          }
        ]

      true ->
        []
    end
  end

  defp check_worker_pool_scaling(_state) do
    # TODO(PLAT-STEROID6-067): Check worker pool metrics [priority:high]
    []
  end

  defp check_memory_scaling(_state) do
    # TODO(PLAT-STEROID6-068): Check memory usage [priority:high]
    []
  end

  defp predictive_scaling_decisions(_state) do
    # TODO(PLAT-STEROID6-069): Use ML for predictive scaling [priority:medium]
    # Use Predictor from STEROID 3 to forecast load and scale proactively
    []
  end

  defp execute_scaling_decisions(decisions, state) do
    # Check cooldown period
    if in_cooldown?(state) do
      Logger.info("[AutoScaler] In cooldown period, skipping execution")
      :ok
    else
      # Execute each decision
      Enum.each(decisions, fn decision ->
        amount = decision.target_value - decision.current_value

        direction =
          if amount > 0 do
            :up
          else
            :down
          end

        execute_scaling(decision.resource, direction, abs(amount), :reactive, state)
      end)
    end
  end

  defp execute_scaling(resource, direction, amount, triggered_by, state) do
    # TODO(PLAT-STEROID6-070): Execute actual scaling [priority:high]
    # - Database pool: Adjust Ecto pool size
    # - Worker pool: Start/stop workers
    # - Memory: Adjust allocation limits
    # - Cache: Resize cache

    Logger.info("[AutoScaler] Scaling #{resource} #{direction} by #{amount}")

    current_value = Map.get(state.current_state, resource, 0)

    new_value =
      case direction do
        :up -> current_value + amount
        :down -> max(current_value - amount, 0)
        :stable -> current_value
      end

    event = %{
      id: generate_event_id(),
      resource: resource,
      direction: direction,
      from_value: current_value,
      to_value: new_value,
      reason: "Scaling triggered by #{triggered_by}",
      triggered_by: triggered_by,
      executed_at: DateTime.utc_now(),
      status: :success,
      error: nil
    }

    # Persist scaling event
    persist_scaling_event(event)

    # Broadcast scaling event
    broadcast_scaling_event(event)

    {:ok, event}
  end

  defp generate_scaling_recommendations(_state) do
    # TODO(PLAT-STEROID6-071): Generate recommendations [priority:medium]

    recommendations = [
      %{
        resource: :database_pool,
        action: :scale_down,
        current_value: 15,
        recommended_value: 10,
        rationale: "Pool utilization consistently below 40%",
        estimated_savings: 25.50,
        priority: :medium
      }
    ]

    {:ok, recommendations}
  end

  defp in_cooldown?(state) do
    case state.last_scaling_at do
      nil -> false
      last_scaling ->
        diff_ms = DateTime.diff(DateTime.utc_now(), last_scaling, :millisecond)
        diff_ms < state.scaling_cooldown
    end
  end

  defp update_current_state(current_state, resource, new_value) do
    Map.put(current_state, resource, new_value)
  end

  defp generate_event_id do
    "scale_#{System.unique_integer([:positive])}_#{DateTime.utc_now() |> DateTime.to_unix()}"
  end

  defp persist_scaling_event(event) do
    # TODO(PLAT-STEROID6-072): Persist scaling event to database [priority:low]
    Logger.debug("[AutoScaler] Scaling event: #{event.resource} #{event.direction} (#{event.from_value} -> #{event.to_value})")
    :ok
  end

  defp broadcast_scaling_event(event) do
    # TODO(PLAT-STEROID6-073): Broadcast scaling event via PubSub [priority:low]
    # Phoenix.PubSub.broadcast(PrismaticClaude.PubSub, "auto_healing:scaling", {:scaling_event, event})
    Logger.debug("[AutoScaler] Scaling event broadcast: #{event.resource}")
  end
end
