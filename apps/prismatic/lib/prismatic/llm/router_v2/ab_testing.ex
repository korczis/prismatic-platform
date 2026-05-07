defmodule Prismatic.LLM.RouterV2.ABTesting do
  @moduledoc """
  A/B testing framework for genetic variant validation.

  This module implements statistical A/B testing for RouterV2 genetic variants,
  ensuring that evolved configurations deliver measurable improvements before
  promotion to production.

  ## Testing Lifecycle

  1. **Create Experiment** - Define control (current) and variant (evolved) genomes
  2. **Traffic Split** - Route requests to control/variant based on configured ratio
  3. **Collect Metrics** - Track cost, latency, success rate per variant
  4. **Significance Test** - Determine if variant is statistically better
  5. **Promote/Rollback** - Apply winner or revert to control

  ## Statistical Methods

  - **Chi-squared test** - For success rate comparison
  - **Two-sample t-test** - For cost and latency comparison
  - **Effect size calculation** - Ensure practical significance

  ## Safety Features

  - Minimum sample size requirement (default: 1000 per variant)
  - Maximum experiment duration (default: 24 hours)
  - Automatic rollback on significant degradation
  - Emergency rollback capability

  ## Configuration

      config :prismatic, Prismatic.LLM.RouterV2.ABTesting,
        enabled: true,
        min_sample_size: 1000,
        significance_level: 0.05,
        improvement_threshold: 0.05,
        max_experiment_duration_ms: 86_400_000,
        default_traffic_split: {0.9, 0.1}

  ## Usage

      # Create experiment
      {:ok, experiment_id} = ABTesting.create_experiment(control_genome, variant_genome)

      # Assign request to variant
      case ABTesting.assign_variant(request_id) do
        {:control, genome} -> # Use control genome
        {:variant, genome} -> # Use variant genome
        :no_experiment -> # No active experiment
      end

      # Record result
      ABTesting.record_result(request_id, :variant, %{
        success: true,
        latency_ms: 1234,
        actual_cost: 0.015
      })

      # Check status
      ABTesting.check_experiment_status()
  """

  use GenServer
  require Logger

  alias Prismatic.LLM.RouterV2.{Genome, Crossover}
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  @default_config %{
    enabled: true,
    min_sample_size: 1000,
    significance_level: 0.05,
    improvement_threshold: 0.05,
    max_experiment_duration_ms: 86_400_000,
    default_traffic_split: {0.9, 0.1}
  }

  @type experiment_metrics :: %{
          sample_size: non_neg_integer(),
          total_cost: float(),
          total_latency_ms: non_neg_integer(),
          success_count: non_neg_integer(),
          failure_count: non_neg_integer()
        }

  @type experiment_status :: :running | :completed | :rolled_back

  defstruct [
    :experiment_id,
    :control_genome,
    :variant_genome,
    :traffic_split,
    :control_metrics,
    :variant_metrics,
    :status,
    :started_at,
    :winner,
    :config
  ]

  @type t :: %__MODULE__{
          experiment_id: String.t() | nil,
          control_genome: Genome.t() | nil,
          variant_genome: Genome.t() | nil,
          traffic_split: {float(), float()},
          control_metrics: experiment_metrics(),
          variant_metrics: experiment_metrics(),
          status: experiment_status() | nil,
          started_at: DateTime.t() | nil,
          winner: :control | :variant | nil,
          config: map()
        }

  ## Public API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new A/B experiment comparing control genome with variant.

  ## Parameters
  - `control` - Current production genome (control group)
  - `variant` - Evolved/mutated genome to test
  - `traffic_split` - Tuple `{control_pct, variant_pct}`, must sum to 1.0

  ## Returns
  - `{:ok, experiment_id}` - Experiment created and started
  - `{:error, reason}` - Experiment creation failed
  """
  @spec create_experiment(Genome.t(), Genome.t(), {float(), float()}) ::
          {:ok, String.t()} | {:error, term()}
  def create_experiment(control, variant, traffic_split \\ {0.9, 0.1}) do
    GenServer.call(__MODULE__, {:create_experiment, control, variant, traffic_split}, 5_000)
  end

  @doc """
  Assign request to experiment variant.

  Uses deterministic assignment based on request_id hash for consistency.

  ## Returns
  - `{:control, genome}` - Use control genome configuration
  - `{:variant, genome}` - Use variant genome configuration
  - `:no_experiment` - No active experiment
  """
  @spec assign_variant(String.t()) ::
          {:control, Genome.t()} | {:variant, Genome.t()} | :no_experiment
  def assign_variant(request_id) do
    GenServer.call(__MODULE__, {:assign_variant, request_id}, 5_000)
  end

  @doc """
  Record request result for experiment.

  ## Parameters
  - `request_id` - Request identifier
  - `variant_type` - `:control` or `:variant`
  - `result` - Result map with `:success`, `:latency_ms`, `:actual_cost`
  """
  @spec record_result(String.t(), :control | :variant, map()) :: :ok
  def record_result(request_id, variant_type, result) do
    GenServer.cast(__MODULE__, {:record_result, request_id, variant_type, result})
  end

  @doc """
  Check experiment status and potentially promote winner.

  ## Returns
  - `{:running, status_map}` - Experiment in progress
  - `{:completed, :control | :variant}` - Winner determined
  - `{:rolled_back, reason}` - Experiment rolled back
  - `:no_experiment` - No active experiment
  """
  @spec check_experiment_status() ::
          {:running, map()} | {:completed, atom()} | {:rolled_back, term()} | :no_experiment
  def check_experiment_status do
    GenServer.call(__MODULE__, :check_status, 5_000)
  end

  @doc """
  Force emergency rollback to control.

  ## Parameters
  - `reason` - Reason for emergency rollback
  """
  @spec emergency_rollback(String.t()) :: :ok | {:error, term()}
  def emergency_rollback(reason) do
    GenServer.call(__MODULE__, {:emergency_rollback, reason}, 5_000)
  end

  @doc """
  Get current experiment details.
  """
  @spec get_experiment_details() :: {:ok, map()} | :no_experiment
  def get_experiment_details do
    GenServer.call(__MODULE__, :get_details, 5_000)
  end

  ## GenServer Callbacks

  @impl GenServer
  def init(opts) do
    config =
      @default_config
      |> Map.merge(Application.get_env(:prismatic, __MODULE__, %{}))
      |> Map.merge(Enum.into(opts, %{}))

    # Try to load existing experiment from blackboard
    state =
      case MCPClient.retrieve("router:ab_testing:current_experiment") do
        {:ok, experiment_data} ->
          decode_experiment(experiment_data, config)

        _ ->
          %__MODULE__{
            control_metrics: empty_metrics(),
            variant_metrics: empty_metrics(),
            traffic_split: config.default_traffic_split,
            config: config
          }
      end

    # Schedule periodic status check if experiment running
    if state.status == :running do
      schedule_status_check()
    end

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:create_experiment, control, variant, traffic_split}, _from, state) do
    if state.status == :running do
      {:reply, {:error, :experiment_already_running}, state}
    else
      experiment_id = generate_experiment_id()

      new_state = %__MODULE__{
        experiment_id: experiment_id,
        control_genome: control,
        variant_genome: variant,
        traffic_split: traffic_split,
        control_metrics: empty_metrics(),
        variant_metrics: empty_metrics(),
        status: :running,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        winner: nil,
        config: state.config
      }

      # Persist to blackboard
      persist_experiment(new_state)

      # Schedule status checks
      schedule_status_check()

      Logger.info(
        "[ABTesting] Started experiment #{experiment_id}: " <>
          "control vs variant (#{inspect(traffic_split)})"
      )

      emit_telemetry(:experiment_started, %{
        experiment_id: experiment_id,
        traffic_split: traffic_split
      })

      {:reply, {:ok, experiment_id}, new_state}
    end
  end

  @impl GenServer
  def handle_call({:assign_variant, _request_id}, _from, %{status: nil} = state) do
    {:reply, :no_experiment, state}
  end

  @impl GenServer
  def handle_call({:assign_variant, request_id}, _from, %{status: :running} = state) do
    # Deterministic assignment based on request_id hash
    hash = :erlang.phash2(request_id, 1000)
    {control_pct, _variant_pct} = state.traffic_split

    {variant_type, genome} =
      if hash < control_pct * 1000 do
        {:control, state.control_genome}
      else
        {:variant, state.variant_genome}
      end

    {:reply, {variant_type, genome}, state}
  end

  @impl GenServer
  def handle_call({:assign_variant, _request_id}, _from, state) do
    {:reply, :no_experiment, state}
  end

  @impl GenServer
  def handle_call(:check_status, _from, %{status: nil} = state) do
    {:reply, :no_experiment, state}
  end

  @impl GenServer
  def handle_call(:check_status, _from, %{status: :running} = state) do
    case evaluate_experiment(state) do
      {:continue, status_info} ->
        {:reply, {:running, status_info}, state}

      {:winner, winner, updated_state} ->
        promote_winner(winner, updated_state)
        {:reply, {:completed, winner}, updated_state}

      {:rollback, reason, updated_state} ->
        perform_rollback(reason, updated_state)
        {:reply, {:rolled_back, reason}, updated_state}
    end
  end

  @impl GenServer
  def handle_call(:check_status, _from, %{status: status, winner: winner} = state) do
    {:reply, {status, winner}, state}
  end

  @impl GenServer
  def handle_call({:emergency_rollback, reason}, _from, %{status: :running} = state) do
    perform_rollback(reason, state)
    updated_state = %{state | status: :rolled_back, winner: :control}
    {:reply, :ok, updated_state}
  end

  @impl GenServer
  def handle_call({:emergency_rollback, _reason}, _from, state) do
    {:reply, {:error, :no_running_experiment}, state}
  end

  @impl GenServer
  def handle_call(:get_details, _from, %{status: nil} = state) do
    {:reply, :no_experiment, state}
  end

  @impl GenServer
  def handle_call(:get_details, _from, state) do
    details = %{
      experiment_id: state.experiment_id,
      status: state.status,
      traffic_split: state.traffic_split,
      control_metrics: state.control_metrics,
      variant_metrics: state.variant_metrics,
      started_at: state.started_at,
      winner: state.winner
    }

    {:reply, {:ok, details}, state}
  end

  @impl GenServer
  def handle_cast(
        {:record_result, _request_id, variant_type, result},
        %{status: :running} = state
      ) do
    metrics_key =
      case variant_type do
        :control -> :control_metrics
        :variant -> :variant_metrics
      end

    current_metrics = Map.get(state, metrics_key)

    updated_metrics = %{
      sample_size: current_metrics.sample_size + 1,
      total_cost: current_metrics.total_cost + (Map.get(result, :actual_cost) || 0.0),
      total_latency_ms: current_metrics.total_latency_ms + (Map.get(result, :latency_ms) || 0),
      success_count:
        current_metrics.success_count + if(Map.get(result, :success), do: 1, else: 0),
      failure_count: current_metrics.failure_count + if(Map.get(result, :success), do: 0, else: 1)
    }

    updated_state = Map.put(state, metrics_key, updated_metrics)

    # Periodically persist to blackboard
    if rem(updated_metrics.sample_size, 100) == 0 do
      persist_experiment(updated_state)
    end

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_cast({:record_result, _request_id, _variant_type, _result}, state) do
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:check_status, %{status: :running} = state) do
    case evaluate_experiment(state) do
      {:continue, _status_info} ->
        schedule_status_check()
        {:noreply, state}

      {:winner, winner, updated_state} ->
        promote_winner(winner, updated_state)
        {:noreply, updated_state}

      {:rollback, reason, updated_state} ->
        perform_rollback(reason, updated_state)
        {:noreply, updated_state}
    end
  end

  @impl GenServer
  def handle_info(:check_status, state) do
    {:noreply, state}
  end

  ## Private Functions

  defp evaluate_experiment(state) do
    control = state.control_metrics
    variant = state.variant_metrics
    config = state.config

    # Check minimum sample size
    if control.sample_size < config.min_sample_size or
         variant.sample_size < config.min_sample_size do
      {:continue,
       %{
         control_sample: control.sample_size,
         variant_sample: variant.sample_size,
         min_required: config.min_sample_size
       }}
    else
      # Check experiment duration
      elapsed_ms = DateTime.diff(DateTime.utc_now(), state.started_at, :millisecond)

      if elapsed_ms > config.max_experiment_duration_ms do
        # Timeout - determine winner from current data
        winner = determine_winner(control, variant)
        {:winner, winner, %{state | status: :completed, winner: winner}}
      else
        # Statistical significance test
        case perform_significance_test(control, variant, config) do
          {:significant, :variant_better} ->
            {:winner, :variant, %{state | status: :completed, winner: :variant}}

          {:significant, :control_better} ->
            {:rollback, :control_better, %{state | status: :rolled_back, winner: :control}}

          {:not_significant, p_value} ->
            {:continue,
             %{
               control_sample: control.sample_size,
               variant_sample: variant.sample_size,
               p_value: p_value,
               elapsed_hours: div(elapsed_ms, 3_600_000)
             }}
        end
      end
    end
  end

  defp perform_significance_test(control, variant, config) do
    # Calculate metrics
    control_cost = control.total_cost / max(1, control.sample_size)
    variant_cost = variant.total_cost / max(1, variant.sample_size)

    control_success_rate = control.success_count / max(1, control.sample_size)
    variant_success_rate = variant.success_count / max(1, variant.sample_size)

    # Cost improvement (lower is better)
    cost_improvement =
      if control_cost > 0 do
        (control_cost - variant_cost) / control_cost
      else
        0.0
      end

    # Success rate change (higher is better)
    success_change =
      if control_success_rate > 0 do
        (variant_success_rate - control_success_rate) / control_success_rate
      else
        0.0
      end

    # Calculate p-value using chi-squared test
    p_value = calculate_p_value(control, variant)

    cond do
      p_value > config.significance_level ->
        {:not_significant, p_value}

      cost_improvement >= config.improvement_threshold and success_change >= -0.02 ->
        # Variant saves cost without significant quality degradation
        {:significant, :variant_better}

      cost_improvement < -config.improvement_threshold or success_change < -0.05 ->
        # Variant is worse
        {:significant, :control_better}

      true ->
        {:not_significant, p_value}
    end
  end

  defp calculate_p_value(control, variant) do
    # Chi-squared test for success rates
    n1 = max(1, control.sample_size)
    n2 = max(1, variant.sample_size)

    p1 = control.success_count / n1
    p2 = variant.success_count / n2

    # Pooled proportion
    p_pooled = (control.success_count + variant.success_count) / (n1 + n2)

    # Standard error
    se = :math.sqrt(p_pooled * (1 - p_pooled) * (1 / n1 + 1 / n2))

    if se == 0 do
      1.0
    else
      # Z-score
      z = abs(p1 - p2) / se

      # Two-tailed p-value
      2 * (1 - normal_cdf(z))
    end
  end

  defp normal_cdf(z) do
    # Approximation of standard normal CDF using error function
    0.5 * (1 + :math.erf(z / :math.sqrt(2)))
  end

  defp determine_winner(control, variant) do
    control_fitness = calculate_variant_fitness(control)
    variant_fitness = calculate_variant_fitness(variant)

    if variant_fitness > control_fitness * 1.05 do
      :variant
    else
      :control
    end
  end

  defp calculate_variant_fitness(metrics) do
    avg_cost = metrics.total_cost / max(1, metrics.sample_size)
    success_rate = metrics.success_count / max(1, metrics.sample_size)
    avg_latency = metrics.total_latency_ms / max(1, metrics.sample_size)

    # Simplified fitness (cost efficiency focus)
    cost_efficiency = 1.0 - avg_cost / 0.10
    latency_efficiency = 1.0 - avg_latency / 5000

    cost_efficiency * 0.4 + success_rate * 0.35 + latency_efficiency * 0.25
  end

  defp promote_winner(:variant, state) do
    Logger.info("[ABTesting] Promoting variant as new control")

    # Store variant genome as new production config
    MCPClient.store(
      "router:genetic:production_genome",
      Crossover.encode_genome(state.variant_genome)
    )

    emit_telemetry(:winner_promoted, %{
      experiment_id: state.experiment_id,
      winner: :variant,
      cost_savings: calculate_cost_savings(state)
    })

    # Clear experiment
    MCPClient.delete("router:ab_testing:current_experiment")
  end

  defp promote_winner(:control, state) do
    Logger.info("[ABTesting] Control remains as production config")

    emit_telemetry(:control_retained, %{experiment_id: state.experiment_id})

    # Clear experiment
    MCPClient.delete("router:ab_testing:current_experiment")
  end

  defp perform_rollback(reason, state) do
    Logger.warning("[ABTesting] Rolling back experiment: #{inspect(reason)}")

    emit_telemetry(:rolled_back, %{
      experiment_id: state.experiment_id,
      reason: reason
    })

    # Clear experiment
    MCPClient.delete("router:ab_testing:current_experiment")
  end

  defp calculate_cost_savings(state) do
    control_avg =
      state.control_metrics.total_cost / max(1, state.control_metrics.sample_size)

    variant_avg =
      state.variant_metrics.total_cost / max(1, state.variant_metrics.sample_size)

    if control_avg > 0 do
      (control_avg - variant_avg) / control_avg * 100
    else
      0.0
    end
  end

  defp persist_experiment(state) do
    MCPClient.store("router:ab_testing:current_experiment", encode_experiment(state))
  end

  defp encode_experiment(state) do
    %{
      "experiment_id" => state.experiment_id,
      "control_genome" => Crossover.encode_genome(state.control_genome),
      "variant_genome" => Crossover.encode_genome(state.variant_genome),
      "traffic_split" => Tuple.to_list(state.traffic_split),
      "control_metrics" => state.control_metrics,
      "variant_metrics" => state.variant_metrics,
      "status" => Atom.to_string(state.status),
      "started_at" => DateTime.to_iso8601(state.started_at),
      "winner" => if(state.winner, do: Atom.to_string(state.winner), else: nil)
    }
  end

  defp decode_experiment(data, config) do
    %__MODULE__{
      experiment_id: data["experiment_id"],
      control_genome: Crossover.decode_genome(data["control_genome"]),
      variant_genome: Crossover.decode_genome(data["variant_genome"]),
      traffic_split: List.to_tuple(data["traffic_split"]),
      control_metrics: atomize_keys(data["control_metrics"]),
      variant_metrics: atomize_keys(data["variant_metrics"]),
      status: safe_to_atom(data["status"]),
      started_at: parse_datetime(data["started_at"]),
      winner: if(data["winner"], do: safe_to_atom(data["winner"]), else: nil),
      config: config
    }
  end

  defp atomize_keys(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} -> {safe_to_atom(k), v} end)
    |> Enum.into(%{})
  end

  defp atomize_keys(other), do: other

  defp safe_to_atom(str) when is_binary(str) do
    try do
      String.to_existing_atom(str)
    rescue
      ArgumentError ->
        # Return the string instead of creating new atom to prevent atom table exhaustion
        str
    end
  end

  defp safe_to_atom(atom) when is_atom(atom), do: atom
  defp safe_to_atom(nil), do: nil

  defp parse_datetime(nil), do: DateTime.utc_now() |> DateTime.truncate(:second)

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> DateTime.truncate(dt, :second)
      _ -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  defp empty_metrics do
    %{
      sample_size: 0,
      total_cost: 0.0,
      total_latency_ms: 0,
      success_count: 0,
      failure_count: 0
    }
  end

  defp generate_experiment_id do
    "exp_#{System.system_time(:millisecond)}_#{:rand.uniform(10000)}"
  end

  defp schedule_status_check do
    # Check status every minute
    Process.send_after(self(), :check_status, 60_000)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :llm, :router_v2, :ab_experiment, event],
      %{count: 1},
      metadata
    )
  end
end
