defmodule PrismaticIntelligence.Decision.Coordinator do
  @moduledoc """
  GenServer that orchestrates the decision-making pipeline.

  The Coordinator receives decision requests, routes them to the appropriate
  strategy, records the full reasoning trace, and publishes results via
  PubSub for downstream evaluation.

  ## Lifecycle

  1. Receives `{:decide, question, hypotheses, evidence, strategy, opts}`
  2. Validates inputs and creates a Decision struct
  3. Delegates to the selected Strategy behaviour implementation
  4. Records timing, trace, and result
  5. Publishes the completed decision via PubSub
  6. Stores the decision in ETS for later evaluation

  ## PubSub Topics

  - `"intelligence:decision:completed"` - Decision completed successfully
  - `"intelligence:decision:failed"` - Decision failed

  ## Examples

      iex> alias PrismaticIntelligence.Decision.Coordinator
      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h1 = Hypothesis.new("High risk", confidence: 0.7)
      iex> h2 = Hypothesis.new("Low risk", confidence: 0.3)
      iex> {:ok, decision} = Coordinator.decide("Risk level?", [h1, h2], [], :bayesian)
      iex> decision.status
      :decided

  """

  use GenServer

  require Logger

  alias PrismaticIntelligence.Decision.Strategies
  alias PrismaticIntelligence.Types.Decision

  @ets_table :intelligence_decisions
  @pubsub PrismaticIntelligence.PubSub

  @strategies %{
    bayesian: Strategies.Bayesian,
    competing_hypotheses: Strategies.CompetingHypotheses,
    monte_carlo: Strategies.MonteCarlo
  }

  # Client API

  @doc """
  Starts the Decision Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Makes a decision by evaluating hypotheses against evidence using the
  specified strategy.

  Returns `{:ok, decision}` with the completed decision including the
  selected hypothesis, confidence score, and full reasoning trace.

  ## Options

  - Strategy-specific options are passed through to the strategy module
  - `:timeout` - GenServer call timeout (default: 30_000)

  ## Examples

      alias PrismaticIntelligence.Decision.Coordinator
      alias PrismaticIntelligence.Types.Hypothesis

      h1 = Hypothesis.new("Entity is legitimate", confidence: 0.6)
      h2 = Hypothesis.new("Entity is shell company", confidence: 0.4)

      evidence = [
        %{id: "e1", type: :registry, content: "registered 2020", weight: 0.7,
          source: "ares", timestamp: DateTime.utc_now()},
        %{id: "e2", type: :financial, content: "no revenue", weight: 0.8,
          source: "justice", timestamp: DateTime.utc_now()}
      ]

      {:ok, decision} = Coordinator.decide(
        "Is entity legitimate?",
        [h1, h2],
        evidence,
        :bayesian
      )

  """
  @spec decide(String.t(), [map()], list(), atom(), keyword()) ::
          {:ok, Decision.t()} | {:error, term()}
  def decide(question, hypotheses, evidence, strategy, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 30_000)

    GenServer.call(
      __MODULE__,
      {:decide, question, hypotheses, evidence, strategy, opts},
      timeout
    )
  end

  @doc """
  Retrieves a stored decision by ID.

  ## Examples

      {:ok, decision} = Coordinator.get_decision("dec-abc-123")

  """
  @spec get_decision(String.t()) :: {:ok, Decision.t()} | {:error, :not_found}
  def get_decision(decision_id) do
    case :ets.lookup(@ets_table, decision_id) do
      [{^decision_id, decision}] -> {:ok, decision}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists recent decisions, most recent first.

  ## Options

  - `:limit` - Maximum number to return (default: 50)
  - `:status` - Filter by status

  """
  @spec list_decisions(keyword()) :: [Decision.t()]
  def list_decisions(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    status_filter = Keyword.get(opts, :status, nil)

    @ets_table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, decision} -> decision end)
    |> then(fn decisions ->
      if status_filter do
        Enum.filter(decisions, &(&1.status == status_filter))
      else
        decisions
      end
    end)
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
    |> Enum.take(limit)
  end

  @doc """
  Returns the list of available strategy names.

  ## Examples

      iex> alias PrismaticIntelligence.Decision.Coordinator
      iex> strategies = Coordinator.available_strategies()
      iex> :bayesian in strategies
      true

  """
  @spec available_strategies() :: [atom()]
  def available_strategies, do: Map.keys(@strategies)

  # Server Callbacks

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table = :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    Logger.info("[Intelligence.Decision.Coordinator] Started with strategies: #{inspect(Map.keys(@strategies))}")

    :telemetry.execute(
      [:prismatic_intelligence, :coordinator, :started],
      %{strategies: map_size(@strategies)},
      %{module: __MODULE__}
    )

    {:ok, %{table: table, decision_count: 0}}
  end

  @impl true
  def handle_call({:decide, question, hypotheses, evidence, strategy_name, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    case resolve_strategy(strategy_name) do
      {:ok, strategy_module} ->
        decision = Decision.new(question, strategy_name, context: Keyword.get(opts, :context, %{}))
        decision = Decision.add_hypotheses(decision, hypotheses)

        decision = Decision.append_trace(decision, :strategy_selected, %{
          strategy: strategy_name,
          module: strategy_module,
          hypotheses_count: length(hypotheses),
          evidence_count: length(evidence)
        })

        case strategy_module.evaluate(hypotheses, evidence, opts) do
          {:ok, selected, confidence, trace} ->
            duration = System.monotonic_time(:microsecond) - start_time

            completed = Decision.resolve(decision, selected, confidence, duration)
            completed = %{completed | reasoning_trace: decision.reasoning_trace ++ trace}
            completed = %{completed | evidence_summary: summarize_evidence(evidence)}

            # Store in ETS
            :ets.insert(@ets_table, {completed.id, completed})

            # Publish via PubSub
            broadcast("intelligence:decision:completed", completed)

            :telemetry.execute(
              [:prismatic_intelligence, :decision, :completed],
              %{duration_us: duration, confidence: confidence},
              %{strategy: strategy_name, decision_id: completed.id}
            )

            Logger.info(
              "[Intelligence.Decision] Decided '#{question}' -> '#{selected.label}' " <>
              "(confidence=#{Float.round(confidence, 3)}, strategy=#{strategy_name}, " <>
              "duration=#{duration}us)"
            )

            new_state = %{state | decision_count: state.decision_count + 1}
            {:reply, {:ok, completed}, new_state}

          {:error, reason} ->
            duration = System.monotonic_time(:microsecond) - start_time
            failed = Decision.fail(decision, reason)
            failed = %{failed | duration_us: duration}

            :ets.insert(@ets_table, {failed.id, failed})
            broadcast("intelligence:decision:failed", failed)

            :telemetry.execute(
              [:prismatic_intelligence, :decision, :failed],
              %{duration_us: duration},
              %{strategy: strategy_name, reason: reason}
            )

            Logger.warning("[Intelligence.Decision] Failed: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end

      {:error, :unknown_strategy} ->
        {:reply, {:error, {:unknown_strategy, strategy_name}}, state}
    end
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[Intelligence.Decision.Coordinator] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private

  @spec resolve_strategy(atom()) :: {:ok, module()} | {:error, :unknown_strategy}
  defp resolve_strategy(name) do
    case Map.get(@strategies, name) do
      nil -> {:error, :unknown_strategy}
      module -> {:ok, module}
    end
  end

  @spec summarize_evidence(list()) :: map()
  defp summarize_evidence(evidence) do
    %{
      total_items: length(evidence),
      by_type: evidence |> Enum.group_by(&Map.get(&1, :type, :unknown)) |> Enum.map(fn {k, v} -> {k, length(v)} end) |> Map.new(),
      avg_weight: if(evidence == [], do: 0.0, else: evidence |> Enum.map(&Map.get(&1, :weight, 0.5)) |> then(&(Enum.sum(&1) / length(&1))))
    }
  end

  @spec broadcast(String.t(), Decision.t()) :: :ok
  defp broadcast(topic, decision) do
    if Process.whereis(@pubsub) do
      Phoenix.PubSub.broadcast(@pubsub, topic, {:decision, decision})
    end

    :ok
  end
end
