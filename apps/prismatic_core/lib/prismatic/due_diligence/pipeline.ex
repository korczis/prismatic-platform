defmodule Prismatic.DueDiligence.Pipeline do
  @moduledoc """
  9-stage Due Diligence pipeline orchestrator.

  Stages (executed in order):

    1. `:validate_input`         — required fields, defaults, type checks
    2. `:normalize_subject`      — trim, infer subject_type when unset
    3. `:ingest_context`         — jurisdiction/language/notes
    4. `:collect_signals`        — delegate to SignalCollector adapter
    5. `:extract_features`       — derive feature map from signals
    6. `:reason_about_risk`      — structured reasoning entries
    7. `:score_risk`             — deterministic risk score + level
    8. `:calibrate_confidence`   — confidence + level
    9. `:assemble_report`        — final DD-shaped output

  Each stage transforms the pipeline context map. Stage failures return
  `{:error, error_map}` and halt the pipeline cleanly. Unexpected
  exceptions are caught, telemetry-logged, and converted to errors.

  This module is internal — callers use `Prismatic.DueDiligence.run/1`.
  """

  alias Prismatic.DueDiligence.{Context, SignalCollector}
  alias PrismaticCore.Utils.Telemetry, as: Telem

  require Logger

  @stages [
    :validate_input,
    :normalize_subject,
    :ingest_context,
    :collect_signals,
    :extract_features,
    :reason_about_risk,
    :score_risk,
    :calibrate_confidence,
    :assemble_report
  ]

  # ── Risk score → level thresholds (deterministic, business-meaningful) ──
  @risk_critical_threshold 0.80
  @risk_high_threshold 0.55
  @risk_medium_threshold 0.25

  # ── Confidence base + penalties (calibrate_confidence/1) ──
  @confidence_base_with_evidence 0.7
  @confidence_base_no_evidence 0.2
  @confidence_penalty_no_external 0.3
  @confidence_penalty_unavailable 0.15
  @confidence_penalty_thin_evidence 0.2
  @confidence_penalty_conflicting 0.1
  @confidence_high_threshold 0.74
  @confidence_medium_threshold 0.34
  @thin_evidence_count 3

  # ── Per-signal contributions for compute_risk/2 ──
  @signal_negative_risk 0.8
  @signal_positive_risk 0.2
  @signal_neutral_risk 0.5
  @fallback_risk_with_negatives 0.6
  @fallback_risk_clean 0.25
  @insufficient_evidence_score 0.5

  # ── Reasoning confidence defaults ──
  @reasoning_confidence_with_evidence 0.6
  @reasoning_confidence_without_evidence 0.25
  @reasoning_confidence_inferred 0.5
  @reasoning_confidence_no_external 0.2
  @reasoning_confidence_unavailable 0.4

  # ── Internal-source identifier (used by fallback signals + filter) ──
  @internal_source "decision_pipeline"

  @company_suffixes [
    "s.r.o.",
    "a.s.",
    "k.s.",
    "v.o.s.",
    "spol. s r.o.",
    "ltd",
    "ltd.",
    "limited",
    "llc",
    "inc",
    "inc.",
    "corp",
    "corp.",
    "corporation",
    "gmbh",
    "ag",
    "se",
    "sa",
    "plc",
    "n.v.",
    "b.v."
  ]

  @doc """
  Run the pipeline against the given input map.
  """
  @spec run(map()) ::
          {:ok, Prismatic.DueDiligence.report()}
          | {:error, Prismatic.DueDiligence.error()}
  def run(input) when is_map(input) do
    ctx = Context.new(input)
    start_ns = System.monotonic_time()

    Telem.emit(
      [:prismatic, :decision_pipeline, :run, :start],
      %{system_time: System.system_time()},
      %{run_id: ctx.run_id, source: :due_diligence}
    )

    result =
      try do
        execute_stages(ctx, @stages)
      rescue
        # ZERO:RESCUE_OK - Stage isolation: convert any raise into a
        # structured error and emit exception telemetry. The pipeline
        # must never crash the LiveView caller.
        exception ->
          stacktrace = __STACKTRACE__

          Telem.emit(
            [:prismatic, :decision_pipeline, :run, :exception],
            %{},
            %{
              run_id: ctx.run_id,
              kind: :error,
              reason: exception.__struct__,
              stacktrace: Exception.format_stacktrace(stacktrace)
            }
          )

          Logger.error(
            "DueDiligence.Pipeline crashed (run_id=#{ctx.run_id}): " <>
              Exception.format(:error, exception, stacktrace)
          )

          {:error,
           %{
             code: :pipeline_exception,
             message: Exception.message(exception),
             details: %{kind: exception.__struct__},
             stage: ctx.stage
           }}
      end

    duration_ms = duration_ms(start_ns)
    emit_run_stop(ctx, result, duration_ms)
    result
  end

  defp execute_stages(ctx, stages) do
    Enum.reduce_while(stages, {:ok, ctx}, fn stage, {:ok, ctx} ->
      case run_stage(stage, ctx) do
        {:ok, ctx} -> {:cont, {:ok, ctx}}
        {:error, _} = err -> {:halt, err}
      end
    end)
    |> case do
      {:ok, ctx} -> {:ok, finalize_report(ctx)}
      {:error, _} = err -> err
    end
  end

  defp run_stage(stage, ctx) do
    ctx = Context.put_stage(ctx, stage)
    start_ns = System.monotonic_time()
    result = dispatch_stage(stage, ctx)
    duration_ms = duration_ms(start_ns)
    emit_stage_stop(stage, ctx, result, duration_ms)
    result
  end

  defp dispatch_stage(:validate_input, ctx), do: validate_input(ctx)
  defp dispatch_stage(:normalize_subject, ctx), do: normalize_subject(ctx)
  defp dispatch_stage(:ingest_context, ctx), do: ingest_context(ctx)
  defp dispatch_stage(:collect_signals, ctx), do: collect_signals(ctx)
  defp dispatch_stage(:extract_features, ctx), do: extract_features(ctx)
  defp dispatch_stage(:reason_about_risk, ctx), do: reason_about_risk(ctx)
  defp dispatch_stage(:score_risk, ctx), do: score_risk(ctx)
  defp dispatch_stage(:calibrate_confidence, ctx), do: calibrate_confidence(ctx)
  defp dispatch_stage(:assemble_report, ctx), do: assemble_report(ctx)

  # Stage 1
  defp validate_input(ctx) do
    case Map.get(ctx.input, :subject) || Map.get(ctx.input, "subject") do
      subject when is_binary(subject) ->
        case String.trim(subject) do
          "" ->
            {:error, invalid_input("subject must not be empty", %{field: :subject})}

          trimmed ->
            options =
              ctx.input
              |> Map.get(:options, Map.get(ctx.input, "options", %{}))
              |> normalize_options()

            ctx =
              ctx
              |> Map.put(:subject, trimmed)
              |> Map.put(:options, options)
              |> Context.put_stage_output(:validate_input, %{
                subject: trimmed,
                options: options
              })

            {:ok, ctx}
        end

      nil ->
        {:error, invalid_input("subject is required", %{field: :subject})}

      _ ->
        {:error, invalid_input("subject must be a string", %{field: :subject})}
    end
  end

  # Stage 2
  defp normalize_subject(ctx) do
    declared = Map.get(ctx.input, :subject_type) || Map.get(ctx.input, "subject_type")
    declared_atom = to_subject_type(declared)

    {subject_type, inferred?} =
      case declared_atom do
        :unknown -> {infer_subject_type(ctx.subject), true}
        atom -> {atom, false}
      end

    ctx =
      ctx
      |> Map.put(:subject_type, subject_type)
      |> maybe_add_reasoning(inferred?, %{
        stage: :normalize_subject,
        conclusion: "Inferred subject_type=#{subject_type} from subject string",
        confidence: @reasoning_confidence_inferred,
        evidence_refs: []
      })
      |> Context.put_stage_output(:normalize_subject, %{
        subject_type: subject_type,
        inferred?: inferred?
      })

    {:ok, ctx}
  end

  # Stage 3
  defp ingest_context(ctx) do
    raw = Map.get(ctx.input, :context) || Map.get(ctx.input, "context") || %{}

    normalized = %{
      jurisdiction: get_string(raw, [:jurisdiction, "jurisdiction"]),
      language: get_string(raw, [:language, "language"]) || "cs",
      notes: get_string(raw, [:notes, "notes"])
    }

    ctx =
      ctx
      |> Map.put(:context_payload, normalized)
      |> Context.put_stage_output(:ingest_context, normalized)

    {:ok, ctx}
  end

  # Stage 4
  defp collect_signals(ctx) do
    case SignalCollector.collect(ctx) do
      {:ok, %{signals: [], sources: sources, flags: flags}} ->
        fallback = fallback_signal()

        ctx =
          ctx
          |> Map.put(:signals, [fallback])
          |> Map.put(:sources, sources)
          |> Context.merge_flags(flags ++ [no_data_flag()])
          |> Context.put_stage_output(:collect_signals, %{
            signal_count: 1,
            source_count: length(sources),
            fallback?: true
          })

        {:ok, ctx}

      {:ok, %{signals: signals, sources: sources, flags: flags}} ->
        ctx =
          ctx
          |> Map.put(:signals, signals)
          |> Map.put(:sources, sources)
          |> Context.merge_flags(flags)
          |> Context.put_stage_output(:collect_signals, %{
            signal_count: length(signals),
            source_count: length(sources)
          })

        {:ok, ctx}

      {:error, reason} ->
        flag = %{
          severity: :warning,
          code: :collector_error,
          message: "Signal collector errored: #{inspect(reason)}"
        }

        fallback = fallback_signal()

        ctx =
          ctx
          |> Map.put(:signals, [fallback])
          |> Map.put(:sources, [])
          |> Context.merge_flags([flag, no_data_flag()])
          |> Context.put_stage_output(:collect_signals, %{
            signal_count: 1,
            source_count: 0,
            collector_error: inspect(reason)
          })

        {:ok, ctx}
    end
  end

  # Stage 5
  defp extract_features(ctx) do
    signals = ctx.signals
    sources = ctx.sources

    features = %{
      signal_count: length(signals),
      source_count: length(sources),
      negative_signal_count: Enum.count(signals, &(:negative in Map.get(&1, :flags, []))),
      positive_signal_count: Enum.count(signals, &(:positive in Map.get(&1, :flags, []))),
      unavailable_source_count:
        Enum.count(sources, &(Map.get(&1, :status) in [:unavailable, :error])),
      evidence_count:
        Enum.reduce(signals, 0, fn s, acc -> acc + length(Map.get(s, :evidence, [])) end),
      has_external_evidence:
        Enum.any?(signals, fn s ->
          Map.get(s, :source) not in [nil, "", @internal_source]
        end)
    }

    ctx =
      ctx
      |> Map.put(:features, features)
      |> Context.put_stage_output(:extract_features, features)

    {:ok, ctx}
  end

  # Stage 6
  defp reason_about_risk(ctx) do
    f = ctx.features

    base = [
      %{
        stage: :reason_about_risk,
        conclusion: "Evaluated #{f.signal_count} signal(s) across #{f.source_count} source(s)",
        confidence: confidence_from_features(f),
        evidence_refs: signal_ids(ctx.signals)
      }
    ]

    limitations =
      cond do
        not f.has_external_evidence ->
          [
            %{
              stage: :reason_about_risk,
              conclusion: "No external evidence collected; conclusions are heuristic only",
              confidence: @reasoning_confidence_no_external,
              evidence_refs: []
            }
          ]

        f.unavailable_source_count > 0 ->
          [
            %{
              stage: :reason_about_risk,
              conclusion:
                "#{f.unavailable_source_count} source(s) unavailable; coverage incomplete",
              confidence: @reasoning_confidence_unavailable,
              evidence_refs: []
            }
          ]

        true ->
          []
      end

    reasoning = Map.get(ctx, :reasoning, []) ++ base ++ limitations

    ctx =
      ctx
      |> Map.put(:reasoning, reasoning)
      |> Context.put_stage_output(:reason_about_risk, %{entries: length(reasoning)})

    {:ok, ctx}
  end

  # Stage 7
  defp score_risk(ctx) do
    f = ctx.features
    signals = ctx.signals

    {score, level, drivers} =
      if f.evidence_count == 0 and not f.has_external_evidence do
        {@insufficient_evidence_score, :unknown,
         [
           %{
             code: :insufficient_evidence,
             label: "Insufficient evidence",
             contribution: 0.0,
             explanation: "No external evidence available; risk cannot be assessed"
           }
         ]}
      else
        compute_risk(signals, f)
      end

    risk = %{score: clamp01(score), level: level, drivers: drivers}

    ctx =
      ctx
      |> Map.put(:risk, risk)
      |> Context.put_stage_output(:score_risk, risk)

    {:ok, ctx}
  end

  # Stage 8
  defp calibrate_confidence(ctx) do
    f = ctx.features

    base =
      if f.has_external_evidence,
        do: @confidence_base_with_evidence,
        else: @confidence_base_no_evidence

    penalties = [
      {:no_external_data, not f.has_external_evidence, @confidence_penalty_no_external,
       "No external data collected"},
      {:unavailable_sources, f.unavailable_source_count > 0, @confidence_penalty_unavailable,
       "#{f.unavailable_source_count} source(s) unavailable"},
      {:thin_evidence, f.evidence_count < @thin_evidence_count, @confidence_penalty_thin_evidence,
       "Evidence count below threshold (#{f.evidence_count})"},
      {:conflicting_signals, conflicting?(ctx.signals), @confidence_penalty_conflicting,
       "Conflicting signals detected"}
    ]

    {score, reasons} =
      Enum.reduce(penalties, {base, []}, fn {_code, applies?, penalty, reason}, {acc, rs} ->
        if applies?, do: {acc - penalty, [reason | rs]}, else: {acc, rs}
      end)

    score = clamp01(score)

    level =
      cond do
        score > @confidence_high_threshold -> :high
        score > @confidence_medium_threshold -> :medium
        true -> :low
      end

    confidence = %{score: score, level: level, reasons: Enum.reverse(reasons)}

    ctx =
      ctx
      |> Map.put(:confidence, confidence)
      |> Context.put_stage_output(:calibrate_confidence, confidence)

    {:ok, ctx}
  end

  # Stage 9
  defp assemble_report(ctx) do
    {:ok, ctx}
  end

  # Final assembly is invoked once after all stages succeed.
  defp finalize_report(ctx) do
    completed_at = DateTime.utc_now()
    duration_ms = DateTime.diff(completed_at, ctx.started_at, :millisecond)

    status = determine_status(ctx)
    summary = build_summary(ctx, status)

    %{
      id: ctx.run_id,
      subject: ctx.subject,
      subject_type: ctx.subject_type,
      status: status,
      started_at: ctx.started_at,
      completed_at: completed_at,
      duration_ms: max(duration_ms, 0),
      summary: summary,
      risk: ctx.risk,
      confidence: ctx.confidence,
      signals: ctx.signals,
      sources: ctx.sources,
      reasoning: ctx.reasoning,
      flags: ctx.flags,
      raw: %{stage_outputs: ctx.stage_outputs}
    }
  end

  # ── helpers ────────────────────────────────────────────────────────

  defp normalize_options(%{} = opts) do
    %{
      depth: to_depth(Map.get(opts, :depth) || Map.get(opts, "depth")),
      sources: to_sources(Map.get(opts, :sources) || Map.get(opts, "sources")),
      timeout_ms: to_int(Map.get(opts, :timeout_ms) || Map.get(opts, "timeout_ms"), 30_000)
    }
  end

  defp normalize_options(_), do: normalize_options(%{})

  defp to_depth(d) when d in [:basic, :standard, :deep], do: d
  defp to_depth("basic"), do: :basic
  defp to_depth("standard"), do: :standard
  defp to_depth("deep"), do: :deep
  defp to_depth(_), do: :standard

  defp to_sources(list) when is_list(list) do
    Enum.map(list, fn
      :internal -> :internal
      :osint -> :osint
      "internal" -> :internal
      "osint" -> :osint
      other -> other
    end)
    |> Enum.uniq()
  end

  defp to_sources(_), do: [:internal, :osint]

  defp to_int(n, _default) when is_integer(n) and n > 0, do: n
  defp to_int(_, default), do: default

  defp to_subject_type(:company), do: :company
  defp to_subject_type(:person), do: :person
  defp to_subject_type(:unknown), do: :unknown
  defp to_subject_type("company"), do: :company
  defp to_subject_type("person"), do: :person
  defp to_subject_type("unknown"), do: :unknown
  defp to_subject_type(_), do: :unknown

  defp infer_subject_type(subject) when is_binary(subject) do
    lower = String.downcase(subject)

    if Enum.any?(@company_suffixes, fn suffix -> String.contains?(lower, suffix) end) do
      :company
    else
      :unknown
    end
  end

  defp get_string(map, keys) do
    Enum.find_value(keys, fn k ->
      case Map.get(map, k) do
        v when is_binary(v) and v != "" -> v
        _ -> nil
      end
    end)
  end

  defp invalid_input(message, details) do
    %{
      code: :invalid_input,
      message: message,
      details: details,
      stage: :validate_input
    }
  end

  defp fallback_signal do
    %{
      id: "signal-fallback-" <> short_id(),
      type: :unknown,
      label: "No verified signals collected",
      value: nil,
      weight: 0.0,
      confidence: 0.1,
      source: @internal_source,
      evidence: [],
      flags: [:no_external_data]
    }
  end

  defp no_data_flag do
    %{
      severity: :warning,
      code: :no_external_data,
      message: "No external data collected; report is degraded"
    }
  end

  defp confidence_from_features(%{has_external_evidence: true}),
    do: @reasoning_confidence_with_evidence

  defp confidence_from_features(_), do: @reasoning_confidence_without_evidence

  defp signal_ids(signals) do
    signals
    |> Enum.map(&Map.get(&1, :id))
    |> Enum.reject(&is_nil/1)
  end

  defp compute_risk(signals, f) do
    {weighted, total_weight} =
      Enum.reduce(signals, {0.0, 0.0}, fn s, {acc, tw} ->
        weight = clamp01(Map.get(s, :weight, 0.0))
        risk_contribution = signal_risk(s)
        {acc + weight * risk_contribution, tw + weight}
      end)

    score =
      cond do
        total_weight > 0.0 -> weighted / total_weight
        f.negative_signal_count > 0 -> @fallback_risk_with_negatives
        true -> @fallback_risk_clean
      end

    level = level_from_score(score)
    drivers = drivers_from_signals(signals)
    {score, level, drivers}
  end

  defp signal_risk(signal) do
    flags = Map.get(signal, :flags, [])

    cond do
      :negative in flags -> @signal_negative_risk
      :positive in flags -> @signal_positive_risk
      true -> @signal_neutral_risk
    end
  end

  defp level_from_score(score) when score > @risk_critical_threshold, do: :critical
  defp level_from_score(score) when score > @risk_high_threshold, do: :high
  defp level_from_score(score) when score > @risk_medium_threshold, do: :medium
  defp level_from_score(_score), do: :low

  defp drivers_from_signals(signals) do
    signals
    |> Enum.take(5)
    |> Enum.map(fn s ->
      %{
        code: Map.get(s, :type, :unknown),
        label: Map.get(s, :label, "Signal"),
        contribution: clamp01(Map.get(s, :weight, 0.0)),
        explanation: "From source #{inspect(Map.get(s, :source, "unknown"))}"
      }
    end)
  end

  defp conflicting?(signals) do
    has_pos? = Enum.any?(signals, &(:positive in Map.get(&1, :flags, [])))
    has_neg? = Enum.any?(signals, &(:negative in Map.get(&1, :flags, [])))
    has_pos? and has_neg?
  end

  defp determine_status(ctx) do
    cond do
      ctx.risk.level == :unknown -> :degraded
      Enum.any?(ctx.flags, &(&1.code == :no_external_data)) -> :degraded
      Enum.any?(ctx.flags, &(&1.severity == :critical)) -> :degraded
      true -> :completed
    end
  end

  defp build_summary(ctx, status) do
    headline =
      case status do
        :completed -> "Due Diligence completed for #{ctx.subject}"
        :degraded -> "Due Diligence completed with limited data for #{ctx.subject}"
        :failed -> "Due Diligence failed for #{ctx.subject}"
      end

    risk_phrase =
      case ctx.risk.level do
        :unknown -> "risk could not be assessed"
        level -> "risk is #{level} (score #{Float.round(ctx.risk.score, 2)})"
      end

    confidence_phrase =
      "confidence is #{ctx.confidence.level} (#{Float.round(ctx.confidence.score, 2)})"

    executive_summary =
      "Evaluated #{length(ctx.signals)} signal(s) from #{length(ctx.sources)} source(s); " <>
        "#{risk_phrase}; #{confidence_phrase}."

    key_findings =
      ctx.signals
      |> Enum.take(5)
      |> Enum.map(fn s -> Map.get(s, :label, "Unnamed signal") end)

    %{
      headline: headline,
      executive_summary: executive_summary,
      key_findings: key_findings
    }
  end

  defp maybe_add_reasoning(ctx, false, _entry), do: ctx

  defp maybe_add_reasoning(ctx, true, entry) do
    Map.update(ctx, :reasoning, [entry], fn existing -> existing ++ [entry] end)
  end

  defp clamp01(n) when is_number(n) do
    n
    |> max(0.0)
    |> min(1.0)
    |> Kernel./(1)
  end

  defp clamp01(_), do: 0.0

  defp duration_ms(start_ns) do
    System.convert_time_unit(System.monotonic_time() - start_ns, :native, :millisecond)
  end

  defp short_id do
    16
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
    |> binary_part(0, 8)
  end

  defp emit_stage_stop(stage, ctx, result, duration_ms) do
    {status, signal_count, confidence} =
      case result do
        {:ok, new_ctx} ->
          conf =
            case Map.get(new_ctx, :confidence) do
              %{score: s} -> s
              _ -> nil
            end

          {:ok, length(Map.get(new_ctx, :signals, [])), conf}

        {:error, _} ->
          {:error, length(Map.get(ctx, :signals, [])), nil}
      end

    Telem.emit(
      [:prismatic, :decision_pipeline, :stage, :stop],
      %{duration_ms: duration_ms},
      %{
        run_id: ctx.run_id,
        stage: stage,
        status: status,
        signal_count: signal_count,
        confidence: confidence
      }
    )
  end

  defp emit_run_stop(ctx, result, duration_ms) do
    {status, report_status} =
      case result do
        {:ok, %{status: s}} -> {:ok, s}
        {:error, _} -> {:error, :failed}
      end

    Telem.emit(
      [:prismatic, :decision_pipeline, :run, :stop],
      %{duration_ms: duration_ms},
      %{
        run_id: ctx.run_id,
        status: status,
        report_status: report_status,
        subject_type: Map.get(ctx, :subject_type)
      }
    )
  end
end
