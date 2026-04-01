defmodule PrismaticIntelligence.Types.Hypothesis do
  @moduledoc """
  A hypothesis represents a possible outcome or explanation being evaluated
  by the intelligence system.

  Each hypothesis carries evidence for and against it, a confidence score
  computed from that evidence, and a reasoning trace explaining how the
  confidence was derived.

  ## Fields

  - `id` - Unique identifier (UUID)
  - `label` - Human-readable description of the hypothesis
  - `confidence` - Current confidence score (0.0 - 1.0)
  - `supporting_evidence` - Evidence items supporting this hypothesis
  - `contradicting_evidence` - Evidence items contradicting this hypothesis
  - `reasoning_trace` - Steps explaining how confidence was computed
  - `source` - Origin of this hypothesis (agent_id, system, user)
  - `metadata` - Additional context

  ## Examples

      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h = Hypothesis.new("Entity is high-risk", confidence: 0.7)
      iex> h.confidence
      0.7
      iex> is_binary(h.id)
      true

  """

  @enforce_keys [:id, :label, :confidence, :created_at]
  defstruct [
    :id,
    :label,
    :confidence,
    :created_at,
    supporting_evidence: [],
    contradicting_evidence: [],
    reasoning_trace: [],
    source: :system,
    metadata: %{}
  ]

  @type evidence_item :: %{
          id: String.t(),
          type: atom(),
          content: term(),
          weight: float(),
          source: String.t(),
          timestamp: DateTime.t()
        }

  @type trace_step :: %{
          step: non_neg_integer(),
          operation: atom(),
          input: term(),
          output: term(),
          timestamp: DateTime.t()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          label: String.t(),
          confidence: float(),
          supporting_evidence: [evidence_item()],
          contradicting_evidence: [evidence_item()],
          reasoning_trace: [trace_step()],
          source: atom() | String.t(),
          metadata: map(),
          created_at: DateTime.t()
        }

  @doc """
  Creates a new hypothesis with the given label and options.

  ## Options

  - `:confidence` - Initial confidence (default: 0.5)
  - `:source` - Origin of this hypothesis (default: :system)
  - `:metadata` - Additional context (default: %{})

  ## Examples

      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h = Hypothesis.new("Target is legitimate business")
      iex> h.confidence
      0.5
      iex> h.label
      "Target is legitimate business"

  """
  @spec new(String.t(), keyword()) :: t()
  def new(label, opts \\ []) when is_binary(label) do
    confidence = Keyword.get(opts, :confidence, 0.5)
    true = confidence >= 0.0 and confidence <= 1.0

    %__MODULE__{
      id: UUID.uuid4(),
      label: label,
      confidence: confidence,
      source: Keyword.get(opts, :source, :system),
      metadata: Keyword.get(opts, :metadata, %{}),
      created_at: DateTime.utc_now()
    }
  end

  @doc """
  Adds supporting evidence to the hypothesis.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h = Hypothesis.new("Test")
      iex> evidence = %{id: "e1", type: :osint, content: "found", weight: 0.8, source: "agent-1", timestamp: DateTime.utc_now()}
      iex> updated = Hypothesis.add_support(h, evidence)
      iex> length(updated.supporting_evidence)
      1

  """
  @spec add_support(t(), evidence_item()) :: t()
  def add_support(%__MODULE__{} = hypothesis, evidence) when is_map(evidence) do
    %{hypothesis | supporting_evidence: [evidence | hypothesis.supporting_evidence]}
  end

  @doc """
  Adds contradicting evidence to the hypothesis.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h = Hypothesis.new("Test")
      iex> evidence = %{id: "e2", type: :osint, content: "negative", weight: 0.6, source: "agent-2", timestamp: DateTime.utc_now()}
      iex> updated = Hypothesis.add_contradiction(h, evidence)
      iex> length(updated.contradicting_evidence)
      1

  """
  @spec add_contradiction(t(), evidence_item()) :: t()
  def add_contradiction(%__MODULE__{} = hypothesis, evidence) when is_map(evidence) do
    %{hypothesis | contradicting_evidence: [evidence | hypothesis.contradicting_evidence]}
  end

  @doc """
  Updates the confidence score and appends a trace step.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h = Hypothesis.new("Test", confidence: 0.5)
      iex> updated = Hypothesis.update_confidence(h, 0.8, :bayesian_update)
      iex> updated.confidence
      0.8
      iex> length(updated.reasoning_trace)
      1

  """
  @spec update_confidence(t(), float(), atom()) :: t()
  def update_confidence(%__MODULE__{} = hypothesis, new_confidence, operation)
      when new_confidence >= 0.0 and new_confidence <= 1.0 and is_atom(operation) do
    trace_step = %{
      step: length(hypothesis.reasoning_trace),
      operation: operation,
      input: hypothesis.confidence,
      output: new_confidence,
      timestamp: DateTime.utc_now()
    }

    %{hypothesis |
      confidence: new_confidence,
      reasoning_trace: hypothesis.reasoning_trace ++ [trace_step]
    }
  end

  @doc """
  Computes evidence strength as the weighted ratio of support vs contradiction.

  Returns a value in [0.0, 1.0] where 0.5 means balanced evidence.

  ## Examples

      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h = Hypothesis.new("Test")
      iex> Hypothesis.evidence_strength(h)
      0.5

  """
  @spec evidence_strength(t()) :: float()
  def evidence_strength(%__MODULE__{} = hypothesis) do
    support_weight =
      hypothesis.supporting_evidence
      |> Enum.map(&Map.get(&1, :weight, 1.0))
      |> Enum.sum()

    contra_weight =
      hypothesis.contradicting_evidence
      |> Enum.map(&Map.get(&1, :weight, 1.0))
      |> Enum.sum()

    total = support_weight + contra_weight

    if total == 0.0 do
      0.5
    else
      support_weight / total
    end
  end
end
