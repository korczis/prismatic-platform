defmodule PVM.Optimizer.EarlyTerminator do
  @moduledoc """
  Early termination logic for PVM execution optimization.

  PVM 3.0 Core Component - Phase 4.2

  ## Purpose

  Enables intelligent early termination of execution paths based on:
  - Cost budget exhaustion
  - Low branch prediction confidence
  - Timeout thresholds
  - Explicit termination signals
  - Error rate thresholds

  ## Termination Policies

  - `:strict` - Terminate immediately when any threshold exceeded
  - `:lenient` - Allow grace period before termination
  - `:adaptive` - Adjust thresholds based on historical data
  - `:manual` - Only terminate on explicit request

  ## Integration Points

  - **BranchPredictor** - Uses prediction confidence for decisions
  - **CostBudget** - Monitors cost constraints
  - **Checkpoint** - Creates checkpoints before termination for recovery

  ## Example

      # Start terminator
      {:ok, terminator} = EarlyTerminator.start_link(policy: :adaptive)

      # Check if execution should continue
      {:continue, state} = EarlyTerminator.check_continuation(terminator, execution_context)

      # Or termination is recommended
      {:terminate, reason, checkpoint_id} = EarlyTerminator.check_continuation(terminator, context)

  """

  use GenServer
  require Logger

  alias PVM.Optimizer.BranchPredictor
  alias PVM.Scheduler.CostBudget

  # ============================================================================
  # Types
  # ============================================================================

  @type policy :: :strict | :lenient | :adaptive | :manual
  @type termination_reason ::
          :budget_exhausted
          | :timeout
          | :low_confidence
          | :error_threshold
          | :explicit_request
          | :speculation_failed

  @type termination_result ::
          {:continue, map()}
          | {:terminate, termination_reason(), String.t() | nil}
          | {:checkpoint_and_continue, String.t()}

  @type threshold_config :: %{
          min_confidence: float(),
          max_error_rate: float(),
          budget_margin: float(),
          timeout_ms: non_neg_integer() | :unlimited
        }

  @type config :: %{
          policy: policy(),
          thresholds: threshold_config(),
          grace_period_ms: non_neg_integer(),
          checkpoint_on_terminate: boolean(),
          predictor: GenServer.server() | nil
        }

  @type execution_context :: %{
          session_id: String.t(),
          instruction_id: String.t() | nil,
          branch_id: String.t() | nil,
          cost_budget: CostBudget.t() | nil,
          start_time: DateTime.t(),
          error_count: non_neg_integer(),
          total_instructions: non_neg_integer()
        }

  @type state :: %{
          config: config(),
          pending_terminations: map(),
          termination_stats: %{
            total_checks: non_neg_integer(),
            terminations: non_neg_integer(),
            by_reason: map()
          },
          adaptation_data: %{
            false_positives: non_neg_integer(),
            true_positives: non_neg_integer()
          }
        }

  # ============================================================================
  # Constants
  # ============================================================================

  @default_thresholds %{
    min_confidence: 0.3,
    max_error_rate: 0.1,
    budget_margin: 0.05,
    timeout_ms: 300_000
  }

  @default_config %{
    policy: :adaptive,
    thresholds: @default_thresholds,
    grace_period_ms: 1000,
    checkpoint_on_terminate: true,
    predictor: nil
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the early terminator.

  ## Options

  - `:policy` - Termination policy (default: :adaptive)
  - `:thresholds` - Threshold configuration map
  - `:grace_period_ms` - Grace period before strict termination (default: 1000)
  - `:checkpoint_on_terminate` - Create checkpoint before termination (default: true)
  - `:predictor` - BranchPredictor server for confidence checks
  - `:name` - GenServer name (default: __MODULE__)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PVM.Optimizer.EarlyTerminator.start_link(arg_1)
    result

    iex> PVM.Optimizer.EarlyTerminator.start_link(arg_2)
    result

    iex> PVM.Optimizer.EarlyTerminator.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Checks whether execution should continue or terminate.

  Returns:
  - `{:continue, updated_context}` - Execution should continue
  - `{:terminate, reason, checkpoint_id}` - Execution should terminate
  - `{:checkpoint_and_continue, checkpoint_id}` - Create checkpoint but continue
  """
  @spec check_continuation(GenServer.server(), execution_context()) :: termination_result()
  @doc """
  Checks continuation given server and given context.

    iex> PVM.Optimizer.EarlyTerminator.check_continuation(arg_1, arg_1)
    result

    iex> PVM.Optimizer.EarlyTerminator.check_continuation(arg_2, arg_2)
    result

    iex> PVM.Optimizer.EarlyTerminator.check_continuation(arg_3, arg_3)
    result
  """
  def check_continuation(server, context) do
    GenServer.call(server, {:check_continuation, context}, 30_000)
  end

  @doc """
  Requests explicit termination of an execution path.
  """
  @spec request_termination(GenServer.server(), String.t(), termination_reason()) :: :ok
  @doc """
  Executes request termination.

    iex> PVM.Optimizer.EarlyTerminator.request_termination(arg_1, "id_1", arg_1)
    result

    iex> PVM.Optimizer.EarlyTerminator.request_termination(arg_2, "id_2", arg_2)
    result

    iex> PVM.Optimizer.EarlyTerminator.request_termination(arg_3, "id_3", arg_3)
    result
  """
  def request_termination(server, session_id, reason \\ :explicit_request) do
    GenServer.cast(server, {:request_termination, session_id, reason})
  end

  @doc """
  Reports that a termination decision was validated (for adaptive learning).
  """
  @spec report_outcome(GenServer.server(), String.t(), :correct | :incorrect) :: :ok
  @doc """
  Executes report outcome.

    iex> PVM.Optimizer.EarlyTerminator.report_outcome(arg_1, "id_1", arg_1)
    result

    iex> PVM.Optimizer.EarlyTerminator.report_outcome(arg_2, "id_2", arg_2)
    result

    iex> PVM.Optimizer.EarlyTerminator.report_outcome(arg_3, "id_3", arg_3)
    result
  """
  def report_outcome(server, session_id, outcome) do
    GenServer.cast(server, {:report_outcome, session_id, outcome})
  end

  @doc """
  Cancels a pending termination request.
  """
  @spec cancel_termination(GenServer.server(), String.t()) :: :ok | {:error, :not_found}
  @doc """
  Executes cancel termination.

    iex> PVM.Optimizer.EarlyTerminator.cancel_termination(arg_1, "id_1")
    result

    iex> PVM.Optimizer.EarlyTerminator.cancel_termination(arg_2, "id_2")
    result

    iex> PVM.Optimizer.EarlyTerminator.cancel_termination(arg_3, "id_3")
    result
  """
  def cancel_termination(server, session_id) do
    GenServer.call(server, {:cancel_termination, session_id}, 30_000)
  end

  @doc """
  Gets termination statistics.
  """
  @spec get_stats(GenServer.server()) :: map()
  @doc """
  Gets stats given server.

    iex> PVM.Optimizer.EarlyTerminator.get_stats(arg_1)
    {:ok, result}

    iex> PVM.Optimizer.EarlyTerminator.get_stats(arg_2)
    {:ok, result}

    iex> PVM.Optimizer.EarlyTerminator.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(server) do
    GenServer.call(server, :get_stats, 30_000)
  end

  @doc """
  Updates threshold configuration.
  """
  @spec update_thresholds(GenServer.server(), map()) :: :ok
  @doc """
  Updates thresholds given server and given thresholds.

    iex> PVM.Optimizer.EarlyTerminator.update_thresholds(arg_1, arg_1)
    {:ok, updated}

    iex> PVM.Optimizer.EarlyTerminator.update_thresholds(arg_2, arg_2)
    {:ok, updated}

    iex> PVM.Optimizer.EarlyTerminator.update_thresholds(arg_3, arg_3)
    {:ok, updated}
  """
  def update_thresholds(server, thresholds) do
    GenServer.call(server, {:update_thresholds, thresholds}, 30_000)
  end

  @doc """
  Gets current threshold configuration.
  """
  @spec get_thresholds(GenServer.server()) :: threshold_config()
  @doc """
  Gets thresholds given server.

    iex> PVM.Optimizer.EarlyTerminator.get_thresholds(arg_1)
    {:ok, result}

    iex> PVM.Optimizer.EarlyTerminator.get_thresholds(arg_2)
    {:ok, result}

    iex> PVM.Optimizer.EarlyTerminator.get_thresholds(arg_3)
    {:ok, result}
  """
  def get_thresholds(server) do
    GenServer.call(server, :get_thresholds, 30_000)
  end

  @doc """
  Resets all statistics and pending terminations.
  """
  @spec reset(GenServer.server()) :: :ok
  @doc """
  Executes reset.

    iex> PVM.Optimizer.EarlyTerminator.reset(arg_1)
    result

    iex> PVM.Optimizer.EarlyTerminator.reset(arg_2)
    result

    iex> PVM.Optimizer.EarlyTerminator.reset(arg_3)
    result
  """
  def reset(server) do
    GenServer.call(server, :reset, 30_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.Optimizer.EarlyTerminator.init([])
    result

    iex> PVM.Optimizer.EarlyTerminator.init([])
    result

    iex> PVM.Optimizer.EarlyTerminator.init([])
    result
  """
  def init(opts) do
    config = build_config(opts)

    state = %{
      config: config,
      pending_terminations: %{},
      termination_stats: %{
        total_checks: 0,
        terminations: 0,
        by_reason: %{}
      },
      adaptation_data: %{
        false_positives: 0,
        true_positives: 0
      }
    }

    Logger.info("[PVM.Optimizer.EarlyTerminator] Started with policy: #{config.policy}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:check_continuation, context}, _from, state) do
    new_stats = %{
      state.termination_stats
      | total_checks: state.termination_stats.total_checks + 1
    }

    state = %{state | termination_stats: new_stats}

    result = evaluate_continuation(context, state)

    case result do
      {:terminate, reason, _} = term_result ->
        # Update termination stats
        by_reason =
          Map.update(state.termination_stats.by_reason, reason, 1, &(&1 + 1))

        new_stats = %{
          state.termination_stats
          | terminations: state.termination_stats.terminations + 1,
            by_reason: by_reason
        }

        {:reply, term_result, %{state | termination_stats: new_stats}}

      other ->
        {:reply, other, state}
    end
  end

  @impl GenServer
  def handle_call({:cancel_termination, session_id}, _from, state) do
    if Map.has_key?(state.pending_terminations, session_id) do
      new_pending = Map.delete(state.pending_terminations, session_id)
      {:reply, :ok, %{state | pending_terminations: new_pending}}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl GenServer
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PVM.Optimizer.EarlyTerminator.handle_call(arg_1, arg_1, %{})
    result

    iex> PVM.Optimizer.EarlyTerminator.handle_call(arg_2, arg_2, %{})
    result

    iex> PVM.Optimizer.EarlyTerminator.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.termination_stats, %{
        policy: state.config.policy,
        pending_count: map_size(state.pending_terminations),
        adaptation_accuracy: calculate_adaptation_accuracy(state.adaptation_data)
      })

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call({:update_thresholds, new_thresholds}, _from, state) do
    updated = Map.merge(state.config.thresholds, new_thresholds)
    new_config = %{state.config | thresholds: updated}
    Logger.info("[PVM.Optimizer.EarlyTerminator] Thresholds updated: #{inspect(new_thresholds)}")
    {:reply, :ok, %{state | config: new_config}}
  end

  @impl GenServer
  def handle_call(:get_thresholds, _from, state) do
    {:reply, state.config.thresholds, state}
  end

  @impl GenServer
  def handle_call(:reset, _from, state) do
    new_state = %{
      state
      | pending_terminations: %{},
        termination_stats: %{
          total_checks: 0,
          terminations: 0,
          by_reason: %{}
        },
        adaptation_data: %{
          false_positives: 0,
          true_positives: 0
        }
    }

    Logger.info("[PVM.Optimizer.EarlyTerminator] Reset complete")
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_cast({:request_termination, session_id, reason}, state) do
    pending =
      Map.put(state.pending_terminations, session_id, %{
        reason: reason,
        requested_at: DateTime.utc_now()
      })

    {:noreply, %{state | pending_terminations: pending}}
  end

  @impl GenServer
  def handle_cast({:report_outcome, _session_id, outcome}, state) do
    adaptation =
      case outcome do
        :correct ->
          %{state.adaptation_data | true_positives: state.adaptation_data.true_positives + 1}

        :incorrect ->
          %{state.adaptation_data | false_positives: state.adaptation_data.false_positives + 1}
      end

    # Adjust thresholds based on outcomes if in adaptive mode
    new_state =
      if state.config.policy == :adaptive do
        maybe_adapt_thresholds(%{state | adaptation_data: adaptation})
      else
        %{state | adaptation_data: adaptation}
      end

    {:noreply, new_state}
  end

  # ============================================================================
  # Private Functions - Configuration
  # ============================================================================

  defp build_config(opts) do
    policy = Keyword.get(opts, :policy, @default_config.policy)
    thresholds = Keyword.get(opts, :thresholds, %{})

    %{
      policy: policy,
      thresholds: Map.merge(@default_thresholds, thresholds),
      grace_period_ms: Keyword.get(opts, :grace_period_ms, @default_config.grace_period_ms),
      checkpoint_on_terminate:
        Keyword.get(opts, :checkpoint_on_terminate, @default_config.checkpoint_on_terminate),
      predictor: Keyword.get(opts, :predictor, @default_config.predictor)
    }
  end

  # ============================================================================
  # Private Functions - Evaluation
  # ============================================================================

  defp evaluate_continuation(context, state) do
    # Check for pending explicit termination request
    case Map.get(state.pending_terminations, context.session_id) do
      %{reason: reason} ->
        {:terminate, reason, maybe_checkpoint(context, state)}

      nil ->
        evaluate_termination_conditions(context, state)
    end
  end

  defp evaluate_termination_conditions(context, state) do
    checks = [
      &check_timeout/2,
      &check_budget/2,
      &check_error_rate/2,
      &check_confidence/2
    ]

    Enum.reduce_while(checks, {:continue, context}, fn check, _acc ->
      case check.(context, state) do
        {:continue, _} = result -> {:cont, result}
        {:terminate, _, _} = result -> {:halt, handle_policy(result, state)}
        {:checkpoint_and_continue, _} = result -> {:halt, result}
      end
    end)
  end

  defp check_timeout(context, state) do
    case state.config.thresholds.timeout_ms do
      :unlimited ->
        {:continue, context}

      timeout_ms ->
        elapsed = DateTime.diff(DateTime.utc_now(), context.start_time, :millisecond)

        if elapsed >= timeout_ms do
          {:terminate, :timeout, maybe_checkpoint(context, state)}
        else
          {:continue, context}
        end
    end
  end

  defp check_budget(context, state) do
    case context.cost_budget do
      nil ->
        {:continue, context}

      budget ->
        status = CostBudget.status(budget)

        # Extract remaining percentages from nested status structure
        remaining_financial = get_in(status, [:financial, :remaining_pct]) || 1.0
        remaining_compute = get_in(status, [:compute, :remaining_pct]) || 1.0
        remaining_time = get_in(status, [:time, :remaining_pct]) || 1.0

        cond do
          remaining_financial <= state.config.thresholds.budget_margin and
              remaining_financial != 1.0 ->
            {:terminate, :budget_exhausted, maybe_checkpoint(context, state)}

          remaining_compute <= state.config.thresholds.budget_margin and
              remaining_compute != 1.0 ->
            {:terminate, :budget_exhausted, maybe_checkpoint(context, state)}

          remaining_time <= state.config.thresholds.budget_margin and
              remaining_time != 1.0 ->
            {:terminate, :budget_exhausted, maybe_checkpoint(context, state)}

          true ->
            {:continue, context}
        end
    end
  end

  defp check_error_rate(context, state) do
    if context.total_instructions > 0 do
      error_rate = context.error_count / context.total_instructions

      if error_rate >= state.config.thresholds.max_error_rate do
        {:terminate, :error_threshold, maybe_checkpoint(context, state)}
      else
        {:continue, context}
      end
    else
      {:continue, context}
    end
  end

  defp check_confidence(context, state) do
    case {context.branch_id, state.config.predictor} do
      {nil, _} ->
        {:continue, context}

      {_, nil} ->
        {:continue, context}

      {branch_id, predictor} ->
        case BranchPredictor.get_branch_stats(predictor, branch_id) do
          {:ok, stats} ->
            total = stats.taken_count + stats.not_taken_count

            if total >= 5 do
              # Check if confidence is below threshold
              taken_ratio = stats.taken_count / total
              confidence = max(taken_ratio, 1 - taken_ratio)

              if confidence < state.config.thresholds.min_confidence do
                {:terminate, :low_confidence, maybe_checkpoint(context, state)}
              else
                {:continue, context}
              end
            else
              {:continue, context}
            end

          {:error, :not_found} ->
            {:continue, context}
        end
    end
  end

  defp handle_policy({:terminate, reason, checkpoint} = result, state) do
    case state.config.policy do
      :strict ->
        result

      :lenient ->
        # In lenient mode, suggest checkpoint but continue if possible
        if reason in [:low_confidence, :speculation_failed] do
          {:checkpoint_and_continue, checkpoint || generate_checkpoint_id()}
        else
          result
        end

      :adaptive ->
        # In adaptive mode, use historical accuracy to decide
        accuracy = calculate_adaptation_accuracy(state.adaptation_data)

        if accuracy < 0.7 and reason in [:low_confidence, :speculation_failed] do
          {:checkpoint_and_continue, checkpoint || generate_checkpoint_id()}
        else
          result
        end

      :manual ->
        # In manual mode, only terminate on explicit requests
        if reason == :explicit_request do
          result
        else
          {:checkpoint_and_continue, checkpoint || generate_checkpoint_id()}
        end
    end
  end

  defp maybe_checkpoint(context, state) do
    if state.config.checkpoint_on_terminate do
      "checkpoint_#{context.session_id}_#{System.unique_integer([:positive])}"
    else
      nil
    end
  end

  defp generate_checkpoint_id do
    "checkpoint_#{System.unique_integer([:positive])}"
  end

  defp calculate_adaptation_accuracy(%{true_positives: tp, false_positives: fp}) do
    total = tp + fp

    if total > 0 do
      tp / total
    else
      1.0
    end
  end

  defp maybe_adapt_thresholds(state) do
    %{true_positives: tp, false_positives: fp} = state.adaptation_data
    total = tp + fp

    if total >= 10 do
      accuracy = tp / total

      new_thresholds =
        cond do
          # Too many false positives - relax thresholds
          accuracy < 0.6 ->
            %{
              state.config.thresholds
              | min_confidence: max(state.config.thresholds.min_confidence - 0.05, 0.1),
                max_error_rate: min(state.config.thresholds.max_error_rate + 0.02, 0.5)
            }

          # High accuracy - can tighten thresholds
          accuracy > 0.9 ->
            %{
              state.config.thresholds
              | min_confidence: min(state.config.thresholds.min_confidence + 0.05, 0.5),
                max_error_rate: max(state.config.thresholds.max_error_rate - 0.02, 0.05)
            }

          true ->
            state.config.thresholds
        end

      new_config = %{state.config | thresholds: new_thresholds}
      %{state | config: new_config}
    else
      state
    end
  end
end
