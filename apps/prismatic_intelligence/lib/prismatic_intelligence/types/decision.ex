defmodule PrismaticIntelligence.Types.Decision do
  @moduledoc """
  A Decision represents the complete output of the intelligence system's
  decision-making process.

  Every decision carries its competing hypotheses, the evidence evaluated,
  confidence scores, a full reasoning trace, and the selected outcome.
  This makes every decision auditable, reproducible, and evaluable.

  ## Fields

  - `id` - Unique decision identifier (UUID)
  - `question` - The question or problem being decided
  - `hypotheses` - Competing hypotheses evaluated
  - `selected` - The hypothesis selected as the outcome
  - `confidence` - Overall decision confidence (0.0 - 1.0)
  - `strategy` - The reasoning strategy used
  - `reasoning_trace` - Full trace of how the decision was reached
  - `evidence_summary` - Aggregated evidence considered
  - `context` - The input context that triggered the decision
  - `duration_us` - Time taken to reach the decision (microseconds)
  - `metadata` - Additional context

  ## Examples

      iex> alias PrismaticIntelligence.Types.Decision
      iex> d = Decision.new("Is entity high-risk?", :bayesian)
      iex> d.strategy
      :bayesian
      iex> d.status
      :pending

  """

  alias PrismaticIntelligence.Types.Hypothesis

  @enforce_keys [:id, :question, :strategy, :status, :created_at]
  defstruct [
    :id,
    :question,
    :strategy,
    :status,
    :created_at,
    :selected,
    :confidence,
    :duration_us,
    :decided_at,
    hypotheses: [],
    reasoning_trace: [],
    evidence_summary: %{},
    context: %{},
    metadata: %{}
  ]

  @type status :: :pending | :evaluating | :decided | :evaluated | :failed

  @type t :: %__MODULE__{
          id: String.t(),
          question: String.t(),
          strategy: atom(),
          status: status(),
          hypotheses: [Hypothesis.t()],
          selected: Hypothesis.t() | nil,
          confidence: float() | nil,
          reasoning_trace: [map()],
          evidence_summary: map(),
          context: map(),
          duration_us: non_neg_integer() | nil,
          decided_at: DateTime.t() | nil,
          created_at: DateTime.t(),
          metadata: map()
        }

  @doc """
  Creates a new pending decision.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Decision
      iex> d = Decision.new("Should we flag this entity?", :competing_hypotheses)
      iex> d.status
      :pending
      iex> d.strategy
      :competing_hypotheses

  """
  @spec new(String.t(), atom(), keyword()) :: t()
  def new(question, strategy, opts \\ []) when is_binary(question) and is_atom(strategy) do
    %__MODULE__{
      id: UUID.uuid4(),
      question: question,
      strategy: strategy,
      status: :pending,
      context: Keyword.get(opts, :context, %{}),
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Adds hypotheses to the decision for evaluation.

  ## Examples

      iex> alias PrismaticIntelligence.Types.{Decision, Hypothesis}
      iex> d = Decision.new("Test", :bayesian)
      iex> h = Hypothesis.new("Option A", confidence: 0.7)
      iex> updated = Decision.add_hypotheses(d, [h])
      iex> length(updated.hypotheses)
      1

  """
  @spec add_hypotheses(t(), [Hypothesis.t()]) :: t()
  def add_hypotheses(%__MODULE__{status: :pending} = decision, hypotheses)
      when is_list(hypotheses) do
    %{decision |
      hypotheses: decision.hypotheses ++ hypotheses,
      status: :evaluating
    }
  end

  @doc """
  Resolves the decision by selecting a hypothesis.

  Records the selected hypothesis, overall confidence, duration, and
  transitions the status to `:decided`.

  ## Examples

      iex> alias PrismaticIntelligence.Types.{Decision, Hypothesis}
      iex> d = Decision.new("Test", :bayesian)
      iex> h = Hypothesis.new("Winner", confidence: 0.9)
      iex> d = Decision.add_hypotheses(d, [h])
      iex> resolved = Decision.resolve(d, h, 0.85, 1500)
      iex> resolved.status
      :decided
      iex> resolved.confidence
      0.85

  """
  @spec resolve(t(), Hypothesis.t(), float(), non_neg_integer()) :: t()
  def resolve(%__MODULE__{} = decision, selected, confidence, duration_us)
      when confidence >= 0.0 and confidence <= 1.0 and is_integer(duration_us) do
    %{decision |
      selected: selected,
      confidence: confidence,
      duration_us: duration_us,
      status: :decided,
      decided_at: DateTime.utc_now()
    }
  end

  @doc """
  Marks the decision as evaluated (post-evaluation feedback received).

  ## Examples

      iex> alias PrismaticIntelligence.Types.{Decision, Hypothesis}
      iex> d = Decision.new("Test", :bayesian)
      iex> h = Hypothesis.new("Winner", confidence: 0.9)
      iex> d = Decision.add_hypotheses(d, [h])
      iex> d = Decision.resolve(d, h, 0.85, 1500)
      iex> evaluated = Decision.mark_evaluated(d, %{accuracy: 0.9})
      iex> evaluated.status
      :evaluated

  """
  @spec mark_evaluated(t(), map()) :: t()
  def mark_evaluated(%__MODULE__{status: :decided} = decision, eval_metadata) do
    %{decision |
      status: :evaluated,
      metadata: Map.put(decision.metadata, :evaluation, eval_metadata)
    }
  end

  @doc """
  Marks the decision as failed with a reason.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Decision
      iex> d = Decision.new("Test", :bayesian)
      iex> failed = Decision.fail(d, :timeout)
      iex> failed.status
      :failed

  """
  @spec fail(t(), term()) :: t()
  def fail(%__MODULE__{} = decision, reason) do
    %{decision |
      status: :failed,
      metadata: Map.put(decision.metadata, :failure_reason, reason)
    }
  end

  @doc """
  Appends a reasoning trace step to the decision.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Decision
      iex> d = Decision.new("Test", :bayesian)
      iex> d = Decision.append_trace(d, :evidence_gathered, %{count: 5})
      iex> length(d.reasoning_trace)
      1

  """
  @spec append_trace(t(), atom(), map()) :: t()
  def append_trace(%__MODULE__{} = decision, operation, data)
      when is_atom(operation) and is_map(data) do
    step = %{
      step: length(decision.reasoning_trace),
      operation: operation,
      data: data,
      timestamp: DateTime.utc_now()
    }

    %{decision | reasoning_trace: decision.reasoning_trace ++ [step]}
  end
end
