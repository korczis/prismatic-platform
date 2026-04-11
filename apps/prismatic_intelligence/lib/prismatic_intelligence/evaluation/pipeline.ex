defmodule PrismaticIntelligence.Evaluation.Pipeline do
  @moduledoc """
  GenServer that evaluates decision outcomes against actual results.

  The Evaluation Pipeline receives decisions and their actual outcomes,
  computes deviation metrics, classifies failures, and publishes
  evaluation results for the feedback loop.

  ## Pipeline

  1. Subscribe to `"intelligence:decision:completed"` for auto-evaluation
  2. Wait for actual outcome via `evaluate/3`
  3. Compute deviation between expected (decision) and actual outcome
  4. Classify failure type if deviation exceeds tolerance
  5. Compute confidence delta for agent calibration
  6. Publish evaluation to feedback loop

  ## PubSub Topics

  - `"intelligence:evaluation:completed"` - Evaluation completed
  - `"intelligence:evaluation:pass"` - Decision was correct
  - `"intelligence:evaluation:fail"` - Decision was incorrect

  ## Examples

      alias PrismaticIntelligence.Evaluation.Pipeline

      # Evaluate a decision against actual outcome
      {:ok, evaluation} = Pipeline.evaluate(
        "decision-id-123",
        %{risk: :high, confidence: 0.85},
        tolerance: 0.2
      )

  """

  use GenServer

  alias PrismaticIntelligence.Decision.Coordinator
  alias PrismaticIntelligence.Types.{Decision, Evaluation, Feedback}

  require Logger

  @ets_table :intelligence_evaluations
  @pubsub PrismaticIntelligence.PubSub

  # Client API

  @doc """
  Starts the Evaluation Pipeline.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Evaluates a decision against its actual outcome.

  Computes the deviation between the decision's selected hypothesis and
  the actual result, determines pass/fail, and generates feedback.

  ## Arguments

  - `decision_id` - ID of the decision to evaluate
  - `actual_outcome` - The observed actual outcome
  - `opts` - Options including `:tolerance` (default: 0.15)

  ## Returns

  - `{:ok, evaluation}` - Evaluation completed
  - `{:error, reason}` - Decision not found or evaluation failed

  ## Examples

      {:ok, eval} = Pipeline.evaluate("dec-123", %{risk: :medium})
      eval.pass    # => true or false
      eval.deviation  # => 0.0 - 1.0

  """
  @spec evaluate(String.t(), term(), keyword()) ::
          {:ok, Evaluation.t()} | {:error, term()}
  def evaluate(decision_id, actual_outcome, opts \\ []) do
    GenServer.call(__MODULE__, {:evaluate, decision_id, actual_outcome, opts}, 30_000)
  end

  @doc """
  Retrieves an evaluation by ID.
  """
  @spec get_evaluation(String.t()) :: {:ok, Evaluation.t()} | {:error, :not_found}
  def get_evaluation(evaluation_id) do
    case :ets.lookup(@ets_table, evaluation_id) do
      [{^evaluation_id, evaluation}] -> {:ok, evaluation}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists evaluations for a specific decision.
  """
  @spec evaluations_for_decision(String.t()) :: [Evaluation.t()]
  def evaluations_for_decision(decision_id) do
    @ets_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, eval} -> eval end)
    |> Enum.filter(&(&1.decision_id == decision_id))
  end

  @doc """
  Returns aggregated statistics across all evaluations.

  ## Examples

      stats = Pipeline.statistics()
      stats.total       # => 42
      stats.pass_rate   # => 0.85
      stats.avg_deviation # => 0.12

  """
  @spec statistics() :: map()
  def statistics do
    GenServer.call(__MODULE__, :statistics, 15_000)
  end

  # Server Callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table = :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Subscribe to completed decisions for awareness (not auto-evaluation)
    if Process.whereis(@pubsub) do
      Phoenix.PubSub.subscribe(@pubsub, "intelligence:decision:completed")
    end

    Logger.info("[Intelligence.Evaluation.Pipeline] Started")

    :telemetry.execute(
      [:prismatic_intelligence, :evaluation, :started],
      %{},
      %{module: __MODULE__}
    )

    {:ok,
     %{
       table: table,
       evaluation_count: 0,
       pass_count: 0,
       fail_count: 0,
       total_deviation: 0.0
     }}
  end

  @impl true
  def handle_call({:evaluate, decision_id, actual_outcome, opts}, _from, state) do
    case Coordinator.get_decision(decision_id) do
      {:ok, %Decision{status: :decided} = decision} ->
        tolerance = Keyword.get(opts, :tolerance, 0.15)

        # Compute deviation between decision and actual
        expected = extract_expected(decision)
        deviation = compute_deviation(expected, actual_outcome)

        # Create evaluation
        evaluation =
          Evaluation.new(
            decision_id,
            expected,
            actual_outcome,
            deviation,
            tolerance: tolerance,
            decision_confidence: decision.confidence
          )

        # Store evaluation
        :ets.insert(@ets_table, {evaluation.id, evaluation})

        # Update decision status
        eval_metadata = %{
          evaluation_id: evaluation.id,
          pass: evaluation.pass,
          deviation: evaluation.deviation,
          failure_class: evaluation.failure_class
        }

        updated_decision = Decision.mark_evaluated(decision, eval_metadata)
        :ets.insert(:intelligence_decisions, {decision.id, updated_decision})

        # Generate feedback for the feedback loop
        feedback = generate_feedback(evaluation, decision)

        # Publish results
        topic = if evaluation.pass, do: "intelligence:evaluation:pass", else: "intelligence:evaluation:fail"
        broadcast(topic, %{evaluation: evaluation, feedback: feedback})
        broadcast("intelligence:evaluation:completed", %{evaluation: evaluation, feedback: feedback})

        # Telemetry
        :telemetry.execute(
          [:prismatic_intelligence, :evaluation, :completed],
          %{
            deviation: deviation,
            confidence_delta: evaluation.confidence_delta,
            pass: if(evaluation.pass, do: 1, else: 0)
          },
          %{
            decision_id: decision_id,
            evaluation_id: evaluation.id,
            strategy: decision.strategy,
            failure_class: evaluation.failure_class
          }
        )

        Logger.info(
          "[Intelligence.Evaluation] Decision '#{decision.question}' " <>
            "#{if evaluation.pass, do: "PASSED", else: "FAILED"} " <>
            "(deviation=#{Float.round(deviation, 3)}, " <>
            "class=#{evaluation.failure_class || :none})"
        )

        new_state = %{
          state
          | evaluation_count: state.evaluation_count + 1,
            pass_count: state.pass_count + if(evaluation.pass, do: 1, else: 0),
            fail_count: state.fail_count + if(evaluation.pass, do: 0, else: 1),
            total_deviation: state.total_deviation + deviation
        }

        {:reply, {:ok, evaluation}, new_state}

      {:ok, %Decision{status: status}} ->
        {:reply, {:error, {:invalid_status, status}}, state}

      {:error, :not_found} ->
        {:reply, {:error, :decision_not_found}, state}
    end
  end

  @impl true
  def handle_call(:statistics, _from, state) do
    total = state.evaluation_count

    stats = %{
      total: total,
      passed: state.pass_count,
      failed: state.fail_count,
      pass_rate: if(total > 0, do: state.pass_count / total, else: 0.0),
      avg_deviation: if(total > 0, do: state.total_deviation / total, else: 0.0),
      failure_breakdown: compute_failure_breakdown()
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_info({:decision, _decision}, state) do
    # Received a completed decision notification - just log for awareness
    # Actual evaluation happens when evaluate/3 is called with actual outcome
    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[Intelligence.Evaluation.Pipeline] Unexpected: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private

  @spec extract_expected(Decision.t()) :: map()
  defp extract_expected(decision) do
    selected = decision.selected

    %{
      hypothesis_id: selected && selected.id,
      hypothesis_label: selected && selected.label,
      confidence: decision.confidence,
      strategy: decision.strategy
    }
  end

  @spec compute_deviation(map(), term()) :: float()
  defp compute_deviation(expected, actual) when is_map(actual) do
    # Compare expected and actual on available fields
    expected_conf = Map.get(expected, :confidence, 0.5)

    actual_conf = Map.get(actual, :confidence, Map.get(actual, :score, Map.get(actual, :risk_score, 0.5)))

    conf_deviation = abs(expected_conf - actual_conf)

    # Check if the categorical outcome matches
    expected_label = Map.get(expected, :hypothesis_label, "")
    actual_label = Map.get(actual, :label, Map.get(actual, :outcome, ""))

    label_match =
      if expected_label != "" and actual_label != "" do
        if String.downcase(to_string(expected_label)) == String.downcase(to_string(actual_label)) do
          0.0
        else
          0.5
        end
      else
        0.0
      end

    # Combined deviation (weighted)
    min(1.0, conf_deviation * 0.6 + label_match * 0.4)
  end

  defp compute_deviation(_expected, _actual), do: 0.5

  @spec generate_feedback(Evaluation.t(), Decision.t()) :: Feedback.t() | nil
  defp generate_feedback(evaluation, decision) do
    # Determine which agent was primarily responsible
    agent_id = determine_responsible_agent(decision)

    Feedback.from_evaluation(
      evaluation.id,
      decision.id,
      agent_id,
      evaluation.failure_class,
      evaluation.confidence_delta
    )
  end

  @spec determine_responsible_agent(Decision.t()) :: String.t()
  defp determine_responsible_agent(decision) do
    # Check context for agent_id, fall back to strategy name
    Map.get(decision.context, :agent_id, Map.get(decision.context, "agent_id", "strategy:#{decision.strategy}"))
  end

  @spec compute_failure_breakdown() :: map()
  defp compute_failure_breakdown do
    @ets_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, eval} -> eval end)
    |> Enum.filter(&(not &1.pass))
    |> Enum.group_by(& &1.failure_class)
    |> Map.new(fn {class, evals} -> {class, length(evals)} end)
  end

  @spec broadcast(String.t(), map()) :: :ok
  defp broadcast(topic, payload) do
    if Process.whereis(@pubsub) do
      Phoenix.PubSub.broadcast(@pubsub, topic, {:evaluation, payload})
    end

    :ok
  end
end
