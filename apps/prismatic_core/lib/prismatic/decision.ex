defmodule Prismatic.Decision do
  @moduledoc """
  Canonical data contract for the unified decision pipeline.

  A `%Prismatic.Decision{}` flows through every stage of
  `Prismatic.DecisionPipeline`. Each stage enriches one slot — none
  bypasses the struct or mutates upstream slots. This makes the entire
  pipeline a pure transformation `Decision.t() -> Decision.t()`.

  ## Slots

    * `:id` — UUID v4, generated at construction. Stable for the lifetime
      of the decision and used as the correlation id for telemetry.
    * `:input` — raw caller-supplied map, untouched by every stage.
    * `:normalized` — output of `InputNormalizer`, canonical form.
    * `:features` — output of `FeatureExtractor`, derived signals.
    * `:reasoning` — output of `ReasoningEngine`, hypothesis/score map.
    * `:uncertainty` — output of `UncertaintyEngine`, confidence + bounds.
    * `:decision` — terminal verdict produced by `DecisionSynthesizer`.
    * `:confidence` — float in `[0.0, 1.0]`, set by `UncertaintyEngine`.
    * `:explanation` — output of `ExplanationEngine`, human-readable map.
    * `:metadata` — pipeline-managed bookkeeping (timings, flags).
    * `:errors` — list of `{stage_name, reason}` tuples, append-only.
    * `:stage` — the stage currently executing or `:complete` / `:failed`.

  ## Construction

      iex> d = Prismatic.Decision.new(%{evidence: []})
      iex> is_binary(d.id) and d.input == %{evidence: []} and d.stage == :pending
      true

  ## Invariants

    * `:id` is set exactly once and never changes.
    * `:input` is set exactly once and never changes.
    * `:confidence` is in `[0.0, 1.0]` after `UncertaintyEngine` runs.
    * `:errors` is append-only — earlier errors are never dropped.
  """

  @enforce_keys [:id, :input]
  defstruct [
    :id,
    :input,
    normalized: %{},
    features: %{},
    reasoning: %{},
    uncertainty: %{},
    decision: nil,
    confidence: 0.0,
    explanation: %{},
    metadata: %{},
    errors: [],
    stage: :pending
  ]

  @type id :: String.t()
  @type stage :: :pending | atom()

  @type t :: %__MODULE__{
          id: id(),
          input: map(),
          normalized: map(),
          features: map(),
          reasoning: map(),
          uncertainty: map(),
          decision: any(),
          confidence: float(),
          explanation: map(),
          metadata: map(),
          errors: [{atom(), term()}],
          stage: stage()
        }

  @doc """
  Build a fresh decision from the caller-supplied input.

  The optional `metadata` keyword merges into the `:metadata` slot. Use it
  for ambient context (correlation ids, tenant, source) that callers want
  to flow alongside the decision.
  """
  @spec new(map(), keyword()) :: t()
  def new(input, opts \\ []) when is_map(input) do
    metadata =
      opts
      |> Keyword.get(:metadata, %{})
      |> Map.put(:created_at, DateTime.utc_now())
      |> Map.put(:source, Keyword.get(opts, :source, :unspecified))

    %__MODULE__{
      id: generate_id(),
      input: input,
      metadata: metadata
    }
  end

  @doc """
  Append an error tuple without losing earlier ones.
  """
  @spec put_error(t(), atom(), term()) :: t()
  def put_error(%__MODULE__{errors: errors} = decision, stage, reason) do
    %{decision | errors: [{stage, reason} | errors]}
  end

  @doc """
  Set the confidence after clamping to `[0.0, 1.0]`.

  Out-of-range values are NOT silently truncated — they are clamped to
  the legal range AND a metadata flag `:confidence_clamped` is set so
  downstream auditors can detect it.
  """
  @spec put_confidence(t(), number()) :: t()
  def put_confidence(%__MODULE__{} = decision, value) when is_number(value) do
    {clamped, was_clamped?} = clamp_confidence(value)

    metadata =
      if was_clamped? do
        Map.put(decision.metadata, :confidence_clamped, %{
          requested: value,
          clamped: clamped
        })
      else
        decision.metadata
      end

    %{decision | confidence: clamped, metadata: metadata}
  end

  @doc """
  Mark which stage is currently executing or has terminated.
  """
  @spec put_stage(t(), stage()) :: t()
  def put_stage(%__MODULE__{} = decision, stage) when is_atom(stage) do
    %{decision | stage: stage}
  end

  @doc """
  True when the decision has at least one error recorded.
  """
  @spec failed?(t()) :: boolean()
  def failed?(%__MODULE__{errors: []}), do: false
  def failed?(%__MODULE__{}), do: true

  @doc """
  Convenient summary for logs and dashboards.
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = d) do
    %{
      id: d.id,
      stage: d.stage,
      decision: d.decision,
      confidence: d.confidence,
      error_count: length(d.errors)
    }
  end

  defp generate_id do
    case Code.ensure_loaded(Ecto.UUID) do
      {:module, _} -> Ecto.UUID.generate()
      _ -> uuid_fallback()
    end
  end

  defp uuid_fallback do
    bytes = :crypto.strong_rand_bytes(16)
    <<a::32, b::16, c::16, d::16, e::48>> = bytes
    :io_lib.format("~8.16.0b-~4.16.0b-~4.16.0b-~4.16.0b-~12.16.0b", [a, b, c, d, e])
    |> IO.iodata_to_binary()
  end

  defp clamp_confidence(value) when value < 0.0, do: {0.0, true}
  defp clamp_confidence(value) when value > 1.0, do: {1.0, true}
  defp clamp_confidence(value), do: {value * 1.0, false}
end
