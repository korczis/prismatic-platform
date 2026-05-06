defmodule Prismatic.DecisionPipeline do
  @moduledoc """
  The single canonical entrypoint for decision-making in the Prismatic
  platform.

  ## Doctrine

  Every decision in the platform — DD verdicts, OSINT classifications,
  threat scores, agent fitness — flows through THIS pipeline. Apps that
  need domain-specific shape adapt their inputs/outputs through
  `Prismatic.DecisionPipeline.Adapters.*` modules. There are no parallel
  decision paths.

  ## Pipeline stages (run in order)

    1. `Prismatic.DecisionPipeline.InputNormalizer` — canonicalize input
    2. `Prismatic.DecisionPipeline.FeatureExtractor` — derive features
    3. `Prismatic.DecisionPipeline.ReasoningEngine` — score hypotheses
    4. `Prismatic.DecisionPipeline.UncertaintyEngine` — confidence + bands
    5. `Prismatic.DecisionPipeline.DecisionSynthesizer` — terminal verdict
    6. `Prismatic.DecisionPipeline.ExplanationEngine` — explanation map

  Each stage is a `Prismatic.DecisionPipeline.Stage` behaviour
  implementation. Stages are replaceable via the `:stages` option but the
  default sequence is the canonical one.

  ## Telemetry events

    * `[:prismatic, :decision, :start]` — pipeline start
    * `[:prismatic, :decision, :stage, :start]` — per-stage start
    * `[:prismatic, :decision, :stage, :stop]` — per-stage stop
    * `[:prismatic, :decision, :stage, :exception]` — stage raised
    * `[:prismatic, :decision, :complete]` — pipeline complete

  Measurements include `duration` (monotonic ns), `confidence`, and
  `error_count`. Metadata includes `decision_id`, `stage`, `domain`,
  `decision_type`, `source`.

  ## Failure handling

    * Any stage returning `{:error, decision, reason}` halts the pipeline
      and emits `[:prismatic, :decision, :complete]` with `status: :error`.
    * The partially-populated decision struct is returned wrapped in
      `{:error, decision}`. No exceptions are raised by the orchestrator.
    * If a stage raises, telemetry emits `:exception` and the orchestrator
      converts it to an error tuple — the caller sees `{:error, decision}`.
    * Confidence below `:confidence_threshold` (default `0.4`) sets
      `metadata.escalation? = true` but does NOT halt the pipeline. The
      decision still completes with whatever verdict the synthesizer
      produced.

  ## Usage

      Prismatic.DecisionPipeline.run(%{
        domain: :due_diligence,
        evidence: [%{category: :legal, direction: :supports, strength: 0.8}],
        hypotheses: [%{id: :h1, label: "proceed"}]
      })
      # => {:ok, %Prismatic.Decision{...}}

      Prismatic.DecisionPipeline.run(input,
        stages: [MyApp.CustomStage | Prismatic.DecisionPipeline.default_stages()],
        confidence_threshold: 0.6,
        source: :liveview_dd
      )

  ## Due Diligence dispatch

  When called with a DD-shaped input (a `:subject` string, no
  `:evidence`/`:hypotheses`/`:signals`/`:weights`/`:domain` keys), the
  canonical pipeline delegates to `Prismatic.DueDiligence.Pipeline.run/1`
  and returns a DD-shaped report map (see `t:Prismatic.DueDiligence.report/0`).
  This is the single public DD execution entrypoint — UI code calls
  `Prismatic.DecisionPipeline.run/1` and never the DD pipeline directly.

      Prismatic.DecisionPipeline.run(%{subject: "Acme s.r.o."})
      # => {:ok, %{id: "...", subject: "Acme s.r.o.", risk: %{...}, ...}}
  """

  alias Prismatic.Decision

  alias Prismatic.DecisionPipeline.{
    DecisionSynthesizer,
    ExplanationEngine,
    FeatureExtractor,
    InputNormalizer,
    ReasoningEngine,
    UncertaintyEngine
  }

  require Logger

  @default_stages [
    InputNormalizer,
    FeatureExtractor,
    ReasoningEngine,
    UncertaintyEngine,
    DecisionSynthesizer,
    ExplanationEngine
  ]

  @doc """
  Return the default stage sequence. Use this when extending rather than
  replacing the canonical pipeline.
  """
  @spec default_stages() :: [module()]
  def default_stages, do: @default_stages

  @doc """
  Execute the decision pipeline against the given input.

  Returns `{:ok, %Prismatic.Decision{}}` on success or
  `{:error, %Prismatic.Decision{}}` with errors recorded on the partial
  decision when any stage fails.

  ## Options

    * `:stages` — list of `Prismatic.DecisionPipeline.Stage` modules.
      Defaults to `default_stages/0`.
    * `:confidence_threshold` — float for low-confidence escalation
      (default `0.4`).
    * `:source` — atom describing where the decision was triggered from
      (e.g. `:liveview_dd`). Stored in `decision.metadata.source`.
    * `:metadata` — map merged into `decision.metadata` at construction.
    * Plus any opts the individual stages consume (e.g.
      `:reasoning_method`, `:contradiction_weight`, `:verdict_fn`).
  """
  @spec run(map(), keyword()) ::
          {:ok, Decision.t() | map()} | {:error, Decision.t() | map()}
  def run(input, opts \\ []) when is_map(input) do
    if dd_shape?(input) do
      # DD-shape input → delegate to the DD pipeline. The DD pipeline
      # has its own 9-stage flow and emits its own
      # `[:prismatic, :decision_pipeline, :run, :*]` telemetry, so the
      # canonical pipeline is bypassed here intentionally.
      Prismatic.DueDiligence.Pipeline.run(input)
    else
      run_canonical(input, opts)
    end
  end

  defp dd_shape?(input) when is_map(input) do
    has_subject_key? = Map.has_key?(input, :subject) or Map.has_key?(input, "subject")
    has_subject_key? and not canonical_shape?(input)
  end

  defp dd_shape?(_), do: false

  defp canonical_shape?(input) do
    Map.has_key?(input, :evidence) or Map.has_key?(input, :hypotheses) or
      Map.has_key?(input, :signals) or Map.has_key?(input, :weights) or
      Map.has_key?(input, :domain)
  end

  defp run_canonical(input, opts) do
    stages = Keyword.get(opts, :stages, @default_stages)
    decision = Decision.new(input, opts)

    start_ns = System.monotonic_time()
    emit_start(decision)

    final =
      stages
      |> Enum.reduce_while(decision, &run_stage(&1, &2, opts))
      |> case do
        %Decision{} = d -> {:ok, d}
        {:error, %Decision{} = d} -> {:error, d}
      end

    duration = System.monotonic_time() - start_ns
    emit_complete(final, duration)

    final
  end

  defp run_stage(stage_module, decision, opts) do
    decision = Decision.put_stage(decision, stage_module.name())

    metadata = %{
      decision_id: decision.id,
      stage: stage_module.name(),
      domain: domain_of(decision),
      source: Map.get(decision.metadata, :source, :unspecified)
    }

    try do
      {result, _measurements} =
        PrismaticCore.Utils.Telemetry.span(
          [:prismatic, :decision, :stage],
          metadata,
          fn -> stage_module.run(decision, opts) end
        )

      handle_stage_result(result, stage_module)
    rescue
      # ZERO:RESCUE_OK - Stage isolation: convert raise to {:error, decision}
      # without crashing the orchestrator. We re-record the exception on
      # the partial decision and halt the pipeline cleanly.
      exception ->
        reason = {:exception, exception.__struct__, Exception.message(exception)}
        decision = Decision.put_error(decision, stage_module.name(), reason)
        {:halt, {:error, decision}}
    end
  end

  defp handle_stage_result({:ok, %Decision{} = updated}, _stage), do: {:cont, updated}

  defp handle_stage_result({:error, %Decision{} = updated, reason}, stage) do
    updated = Decision.put_error(updated, stage.name(), reason)

    Logger.warning(
      "DecisionPipeline halted at stage #{inspect(stage.name())}: #{inspect(reason)} " <>
        "(decision_id=#{updated.id})"
    )

    {:halt, {:error, updated}}
  end

  defp handle_stage_result(other, stage) do
    reason = {:invalid_stage_return, stage, other}
    fallback = %Decision{id: "unknown", input: %{}, errors: [{stage.name(), reason}]}
    {:halt, {:error, fallback}}
  end

  defp emit_start(%Decision{} = decision) do
    PrismaticCore.Utils.Telemetry.emit(
      [:prismatic, :decision, :start],
      %{system_time: System.system_time()},
      %{
        decision_id: decision.id,
        domain: domain_of(decision),
        source: Map.get(decision.metadata, :source, :unspecified)
      }
    )
  end

  defp emit_complete({:ok, %Decision{} = d}, duration), do: do_emit_complete(d, duration, :ok)
  defp emit_complete({:error, %Decision{} = d}, duration), do: do_emit_complete(d, duration, :error)

  defp do_emit_complete(%Decision{} = decision, duration, status) do
    PrismaticCore.Utils.Telemetry.emit(
      [:prismatic, :decision, :complete],
      %{
        duration: duration,
        confidence: decision.confidence,
        error_count: length(decision.errors)
      },
      %{
        decision_id: decision.id,
        domain: domain_of(decision),
        decision_type: decision.decision,
        status: status,
        escalation?: Map.get(decision.metadata, :escalation?, false),
        source: Map.get(decision.metadata, :source, :unspecified),
        decision_metadata: decision.metadata
      }
    )
  end

  defp domain_of(%Decision{normalized: %{domain: d}}) when is_atom(d), do: d
  defp domain_of(%Decision{input: %{domain: d}}) when is_atom(d), do: d
  defp domain_of(%Decision{input: %{"domain" => d}}) when is_binary(d), do: String.to_existing_atom(d)
  defp domain_of(_), do: :generic
end
