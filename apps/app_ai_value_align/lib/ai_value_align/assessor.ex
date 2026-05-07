defmodule AppAiValueAlign.Assessor do
  @moduledoc """
  Value alignment assessor implementing core alignment traits.

  Performs multi-dimensional value assessment against defined value systems,
  producing scored results with confidence levels and violation detection.
  """

  alias AppAiValueAlign.{Dimensions, ValueSystem, Violations}

  use PrismaticAiAlignmentCore.Adapter,
    traits: [
      PrismaticAiAlignmentCore.Traits.Alignable,
      PrismaticAiAlignmentCore.Traits.ValueAssessable,
      PrismaticAiAlignmentCore.Traits.Observable,
      PrismaticAiAlignmentCore.Traits.Configurable
    ]

  defstruct config: %{}, state: %{}

  @spec new(keyword()) :: %__MODULE__{}
  def new(opts \\ []) do
    %__MODULE__{config: Map.new(opts)}
  end

  # Public API

  @spec assess(term(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def assess(subject, system_id, opts \\ []) do
    assessor = new(opts)

    case ValueSystem.get(system_id) do
      {:ok, system} ->
        scores = Dimensions.score(subject, system.dimensions)
        overall = Dimensions.weighted_score(scores, system.dimensions)
        {:ok, violations} = Violations.check(%{scores: scores, system: system})

        {:ok,
         %{
           system_id: system_id,
           subject: subject,
           overall_score: overall,
           dimension_scores: scores,
           violations: violations,
           confidence: compute_confidence(scores),
           timestamp: DateTime.utc_now(),
           assessor: assessor
         }}

      {:error, _} = error ->
        error
    end
  end

  @spec batch_assess([term()], String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def batch_assess(subjects, system_id, opts \\ []) do
    results =
      Enum.map(subjects, fn subject ->
        case assess(subject, system_id, opts) do
          {:ok, result} -> result
          {:error, _} = error -> error
        end
      end)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, results}
    else
      {:error, {:batch_errors, errors}}
    end
  end

  # Alignable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Alignable
  def assess_alignment(_adapter, subject, opts) do
    system_id = Keyword.get(opts, :system_id)

    if system_id do
      assess(subject, system_id, opts)
    else
      {:error, :missing_system_id}
    end
  end

  @impl PrismaticAiAlignmentCore.Traits.Alignable
  def enforce_alignment(_adapter, _subject, _opts) do
    {:ok, :enforcement_pending}
  end

  # ValueAssessable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.ValueAssessable
  def define_value_system(_adapter, spec, _opts) do
    ValueSystem.create(spec)
  end

  @impl PrismaticAiAlignmentCore.Traits.ValueAssessable
  def assess_values(adapter, subject, opts) do
    assess_alignment(adapter, subject, opts)
  end

  # Observable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Observable
  def subscribe(_adapter, _events, _callback) do
    {:ok, make_ref()}
  end

  @impl PrismaticAiAlignmentCore.Traits.Observable
  def emit_event(_adapter, _event_type, _metadata) do
    :ok
  end

  # Configurable trait implementation

  @impl PrismaticAiAlignmentCore.Traits.Configurable
  def configure(adapter, config, _opts) do
    {:ok, %{adapter | config: config}}
  end

  @impl PrismaticAiAlignmentCore.Traits.Configurable
  def get_config(adapter) do
    {:ok, adapter.config}
  end

  # Private

  @spec compute_confidence(map()) :: float()
  defp compute_confidence(scores) do
    values = Map.values(scores)

    if Enum.empty?(values) do
      0.0
    else
      avg = Enum.sum(values) / length(values)

      variance =
        Enum.reduce(values, 0.0, fn v, acc -> acc + (v - avg) * (v - avg) end) / length(values)

      # Higher scores with lower variance = higher confidence
      base_confidence = avg * 0.7 + (1.0 - min(variance, 1.0)) * 0.3
      Float.round(base_confidence, 4)
    end
  end
end
