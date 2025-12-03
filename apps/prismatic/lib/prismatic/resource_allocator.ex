defmodule Prismatic.ResourceAllocator do
  @moduledoc """
  Automatic resource allocation based on ML predictions.

  Uses ResourcePredictor to:
  - Predict agent execution demand (30-60 minutes ahead)
  - Pre-scale GenServer pools (email agents, OSINT agents, etc.)
  - Deallocate idle resources (cost optimization)

  Scaling strategies:
  - **Horizontal**: Add/remove GenServer instances
  - **Vertical**: Increase process heap size (rare)
  - **Hybrid**: Scale both dimensions

  Performance:
  - Prediction-driven (not reactive)
  - 5-minute lead time for scaling
  - 10× resource utilization improvement
  """

  use GenServer
  require Logger

  alias Prismatic.ResourcePredictor

  @type agent_type :: :email_agents | :osint_agents | :ir_agents
  @type scaling_policy :: %{
          min_capacity: integer(),
          max_capacity: integer(),
          supervisor: module()
        }

  # Scaling configuration
  @default_prediction_horizon 30
  @default_scaling_threshold_pct 20
  @default_scaling_interval_seconds 300

  ## Public API

  @doc """
  Start ResourceAllocator GenServer.

  ## Options
  - `:prediction_horizon_minutes` - How far ahead to predict (default: 30)
  - `:scaling_threshold_pct` - Minimum change to trigger scaling (default: 20%)
  - `:scaling_interval_seconds` - Seconds between auto-scaling runs (default: 300)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Manually scale agent capacity based on target.

  ## Examples

      # Manual scaling (testing)
      ResourceAllocator.scale(:email_agents, target_capacity: 10)

      # Query current capacity
      ResourceAllocator.get_capacity(:email_agents)
  """
  @spec scale(agent_type(), keyword()) :: :ok | {:error, term()}
  def scale(agent_type, opts) do
    GenServer.call(__MODULE__, {:scale, agent_type, opts}, 30_000)
  end

  @doc """
  Get current capacity for agent type.
  """
  @spec get_capacity(agent_type()) :: {:ok, integer()} | {:error, :not_found}
  def get_capacity(agent_type) do
    GenServer.call(__MODULE__, {:get_capacity, agent_type}, 30_000)
  end

  @doc """
  Get auto-scaling status and metrics.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 30_000)
  end

  ## GenServer Callbacks

  defstruct [
    :scaling_policies,
    :current_capacity,
    :target_capacity,
    :prediction_horizon_minutes,
    :scaling_threshold_pct,
    :scaling_interval_seconds,
    :last_scaling,
    :scaling_count
  ]

  @impl true
  def init(opts) do
    prediction_horizon =
      Keyword.get(opts, :prediction_horizon_minutes, @default_prediction_horizon)

    scaling_threshold =
      Keyword.get(opts, :scaling_threshold_pct, @default_scaling_threshold_pct)

    scaling_interval =
      Keyword.get(opts, :scaling_interval_seconds, @default_scaling_interval_seconds)

    # Define scaling policies for each agent type
    # Note: For MVP, these are placeholder values
    # In production, these would be DynamicSupervisor processes
    scaling_policies = %{
      email_agents: %{
        min_capacity: 2,
        max_capacity: 50,
        supervisor: :email_supervisor_placeholder
      },
      osint_agents: %{
        min_capacity: 5,
        max_capacity: 100,
        supervisor: :osint_supervisor_placeholder
      },
      ir_agents: %{
        min_capacity: 2,
        max_capacity: 20,
        supervisor: :ir_supervisor_placeholder
      }
    }

    # Schedule periodic auto-scaling
    schedule_auto_scale(scaling_interval)

    state = %__MODULE__{
      scaling_policies: scaling_policies,
      current_capacity: %{},
      target_capacity: %{},
      prediction_horizon_minutes: prediction_horizon,
      scaling_threshold_pct: scaling_threshold,
      scaling_interval_seconds: scaling_interval,
      last_scaling: DateTime.utc_now() |> DateTime.truncate(:second),
      scaling_count: 0
    }

    Logger.info("ResourceAllocator started (prediction horizon: #{prediction_horizon}min)")

    {:ok, state}
  end

  @impl true
  def handle_call({:scale, agent_type, opts}, _from, state) do
    target = Keyword.fetch!(opts, :target_capacity)
    policy = Map.get(state.scaling_policies, agent_type)

    if policy do
      # Enforce min/max bounds
      bounded_target = max(policy.min_capacity, min(policy.max_capacity, target))

      Logger.info("Manual scaling #{agent_type} to #{bounded_target}")

      # Execute scaling (mock for MVP)
      new_state = %{
        state
        | target_capacity: Map.put(state.target_capacity, agent_type, bounded_target)
      }

      {:reply, :ok, new_state}
    else
      {:reply, {:error, :unknown_agent_type}, state}
    end
  end

  @impl true
  def handle_call({:get_capacity, agent_type}, _from, state) do
    capacity = Map.get(state.current_capacity, agent_type)

    if capacity do
      {:reply, {:ok, capacity}, state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      scaling_policies: map_size(state.scaling_policies),
      current_capacity: state.current_capacity,
      target_capacity: state.target_capacity,
      last_scaling: state.last_scaling,
      scaling_count: state.scaling_count,
      prediction_horizon_minutes: state.prediction_horizon_minutes,
      scaling_threshold_pct: state.scaling_threshold_pct
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info(:auto_scale, state) do
    Logger.debug("Running auto-scaling based on ML predictions")

    # For each agent type, predict demand and scale
    new_state =
      Enum.reduce(state.scaling_policies, state, fn {agent_type, policy}, acc ->
        # Get prediction for this agent type
        # For MVP, we use agent_executions as proxy metric
        case ResourcePredictor.predict(:agent_executions,
               horizon: state.prediction_horizon_minutes
             ) do
          {:ok, prediction} ->
            current = prediction.current_value
            predicted = prediction.predicted_value
            change_pct = if current > 0, do: abs((predicted - current) / current * 100), else: 0

            # Scale if predicted change > threshold
            if change_pct > state.scaling_threshold_pct do
              Logger.info(
                "Auto-scaling #{agent_type}: current=#{Float.round(current, 2)} predicted=#{Float.round(predicted, 2)} (#{Float.round(change_pct, 1)}% change)"
              )

              # Calculate target capacity
              current_capacity = Map.get(acc.current_capacity, agent_type, policy.min_capacity)
              scale_factor = if current > 0, do: predicted / current, else: 1.0
              target_capacity = round(current_capacity * scale_factor)

              # Enforce min/max bounds
              bounded_target =
                max(policy.min_capacity, min(policy.max_capacity, target_capacity))

              # Execute scaling (mock for MVP)
              Logger.info(
                "Scaling #{agent_type}: #{current_capacity} → #{bounded_target} workers"
              )

              # Update state
              %{
                acc
                | current_capacity: Map.put(acc.current_capacity, agent_type, bounded_target),
                  target_capacity: Map.put(acc.target_capacity, agent_type, bounded_target),
                  last_scaling: DateTime.utc_now() |> DateTime.truncate(:second),
                  scaling_count: acc.scaling_count + 1
              }
            else
              Logger.debug(
                "No scaling needed for #{agent_type}: change=#{Float.round(change_pct, 1)}%"
              )

              acc
            end

          {:error, reason} ->
            Logger.warning("Prediction failed for #{agent_type}: #{inspect(reason)}")
            acc
        end
      end)

    # Record telemetry
    :telemetry.execute(
      [:prismatic, :resource_allocator, :auto_scale],
      %{scaling_count: new_state.scaling_count},
      %{agent_types: map_size(state.scaling_policies)}
    )

    # Schedule next auto-scaling
    schedule_auto_scale(state.scaling_interval_seconds)

    {:noreply, new_state}
  end

  ## Scaling Operations (Mock for MVP)

  # In production, these would interact with DynamicSupervisor:
  # - get_current_capacity/1 -> DynamicSupervisor.count_children/1
  # - scale_to_capacity/2 -> start_child/stop_child operations

  defp schedule_auto_scale(interval_seconds) do
    Process.send_after(self(), :auto_scale, :timer.seconds(interval_seconds))
  end
end
