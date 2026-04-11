defmodule Prismatic.DecisionBridge do
  @moduledoc """
  Bridges domain-specific pipeline outputs into the unified Decision Engine.

  Converts findings, risk assessments, and evidence from OSINT, DD, and
  Investigation pipelines into `PrismaticIntelligence.Decision.Coordinator`
  inputs, producing auditable `%Decision{}` structs with confidence scores,
  reasoning traces, and evidence summaries.

  ## Architecture

  ```
  Domain Pipeline Output (findings, risk scores)
       ↓
  DecisionBridge.from_osint/2 | from_dd/2 | from_investigation/2
       ↓
  PrismaticIntelligence.Decision.Coordinator.decide/5
       ↓
  %Decision{selected, confidence, reasoning_trace, evidence_summary}
  ```

  ## Strategy Selection

  - **OSINT**: `:bayesian` - evidence accumulation from multiple sources
  - **DD**: `:competing_hypotheses` - multi-criteria entity evaluation
  - **Investigation**: `:monte_carlo` - simulation with uncertainty quantification

  ## Examples

      # OSINT pipeline integration
      {:ok, ctx} = Prismatic.OSINT.Core.run_investigation(:email, "test@example.com")
      {:ok, export} = Prismatic.OSINT.Core.synthesize_results(ctx)
      {:ok, decision} = Prismatic.DecisionBridge.from_osint(ctx, export)

  """

  require Logger

  alias Prismatic.DecisionBridge.DILWrapper
  alias PrismaticIntelligence.Decision.Coordinator
  alias PrismaticIntelligence.Types.Hypothesis

  @spec from_osint(map(), map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Produces a Decision from OSINT investigation results using Bayesian strategy.
  Takes a SessionContext `ctx` and `export_data` map with `:signals` and `:artifacts`.

      iex> {:ok, d} = Prismatic.DecisionBridge.from_osint(%{id: "s1"}, %{signals: [], artifacts: []})
      iex> d.status
      :no_evidence
  """
  def from_osint(ctx, export_data) do
    signals = Map.get(export_data, :signals, [])
    artifacts = Map.get(export_data, :artifacts, [])

    if signals == [] and artifacts == [] do
      {:ok, build_empty_decision("osint", ctx)}
    else
      hypotheses = build_osint_hypotheses(signals)
      evidence = build_osint_evidence(signals, artifacts)
      question = "What is the risk level for #{inspect(Map.get(ctx, :identifier, "unknown"))}?"

      run_decision(question, hypotheses, evidence, :bayesian, %{
        pipeline: :osint,
        investigation_type: Map.get(ctx, :investigation_type),
        session_id: Map.get(ctx, :id),
        signal_count: length(signals),
        artifact_count: length(artifacts)
      })
    end
  end

  @spec from_dd(String.t(), [map()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Produces a Decision from DD findings using Competing Hypotheses strategy.
  Takes `case_id`, list of finding maps, and keyword `opts` (:subject_name, :entity_type).

      iex> {:ok, d} = Prismatic.DecisionBridge.from_dd("case-1", [])
      iex> d.status
      :no_evidence
  """
  def from_dd(case_id, findings, opts \\ []) do
    subject = Keyword.get(opts, :subject_name, "unknown")
    entity_type = Keyword.get(opts, :entity_type, :unknown)

    if findings == [] do
      {:ok, build_empty_decision("dd", %{case_id: case_id})}
    else
      hypotheses = build_dd_hypotheses(findings)
      evidence = build_dd_evidence(findings)

      question =
        "Is #{subject} (#{entity_type}) suitable for transaction based on #{length(findings)} findings?"

      run_decision(question, hypotheses, evidence, :competing_hypotheses, %{
        pipeline: :dd,
        case_id: case_id,
        entity_type: entity_type,
        findings_count: length(findings),
        sources_used: Keyword.get(opts, :sources_used, [])
      })
    end
  end

  @spec from_investigation(String.t(), [map()], map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Produces a Decision from Investigation IR results using Monte Carlo simulation.
  Takes `run_id`, list of IR result maps, and `report_data` with `:confidence_score`.

      iex> {:ok, d} = Prismatic.DecisionBridge.from_investigation("run-1", [], %{})
      iex> d.status
      :no_evidence
  """
  def from_investigation(run_id, ir_results, report_data) do
    if ir_results == [] do
      {:ok, build_empty_decision("investigation", %{run_id: run_id})}
    else
      hypotheses = build_investigation_hypotheses(report_data)
      evidence = build_investigation_evidence(ir_results)
      question = "Should the epistemic report for run #{run_id} be accepted?"

      run_decision(question, hypotheses, evidence, :monte_carlo, %{
        pipeline: :investigation,
        run_id: run_id,
        ir_count: length(ir_results),
        report_confidence: Map.get(report_data, :confidence_score)
      })
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Execute decision
  # ---------------------------------------------------------------------------

  @spec run_decision(String.t(), [Hypothesis.t()], [map()], atom(), map()) ::
          {:ok, map()} | {:error, term()}
  defp run_decision(question, hypotheses, evidence, strategy, context) do
    Logger.info("[DecisionBridge] Running #{strategy} decision",
      question: question,
      hypotheses: length(hypotheses),
      evidence: length(evidence),
      pipeline: Map.get(context, :pipeline)
    )

    start_time = System.monotonic_time(:microsecond)

    case Coordinator.decide(question, hypotheses, evidence, strategy, context: context) do
      {:ok, decision} ->
        duration = System.monotonic_time(:microsecond) - start_time

        :telemetry.execute(
          [:prismatic, :decision_bridge, :decided],
          %{duration_us: duration, confidence: decision.confidence},
          %{pipeline: Map.get(context, :pipeline), strategy: strategy}
        )

        Logger.info("[DecisionBridge] Decision completed",
          pipeline: Map.get(context, :pipeline),
          selected: decision.selected.label,
          confidence: Float.round(decision.confidence, 3),
          duration_us: duration
        )

        # Wrap in Decision Integrity Layer (14 invariants, sealed, auditable)
        pipeline = Map.get(context, :pipeline, :unknown)

        case DILWrapper.wrap_or_passthrough(decision, pipeline) do
          {:ok, %{sealed: true} = wrapped} ->
            {:ok, Map.put(decision, :envelope, wrapped.envelope)}

          {:ok, _not_sealed} ->
            {:ok, decision}
        end

      {:error, reason} = error ->
        Logger.warning("[DecisionBridge] Decision failed",
          pipeline: Map.get(context, :pipeline),
          strategy: strategy,
          error: inspect(reason)
        )

        error
    end
  end

  # ---------------------------------------------------------------------------
  # Private: OSINT hypothesis/evidence builders
  # ---------------------------------------------------------------------------

  defp build_osint_hypotheses(signals) do
    avg_risk = compute_average_risk(signals)

    [
      Hypothesis.new("Entity presents elevated risk",
        confidence: min(avg_risk, 0.95),
        source: :osint_pipeline
      ),
      Hypothesis.new("Entity is low risk",
        confidence: max(1.0 - avg_risk, 0.05),
        source: :osint_pipeline
      )
    ]
  end

  defp build_osint_evidence(signals, artifacts) do
    signal_evidence =
      Enum.map(signals, fn signal ->
        %{
          id: Map.get(signal, :id, UUID.uuid4()),
          type: Map.get(signal, :category, :unknown),
          content: Map.get(signal, :description, "Signal detected"),
          weight: Map.get(signal, :score, 0.5),
          source: Map.get(signal, :source, "osint"),
          timestamp: Map.get(signal, :created_at, DateTime.utc_now())
        }
      end)

    artifact_evidence =
      artifacts
      |> Enum.take(50)
      |> Enum.map(fn artifact ->
        %{
          id: Map.get(artifact, "timestamp", UUID.uuid4()),
          type: :artifact,
          content: Map.get(artifact, "type", "osint_data"),
          weight: 0.5,
          source: Map.get(artifact, "source", "osint"),
          timestamp: DateTime.utc_now()
        }
      end)

    signal_evidence ++ artifact_evidence
  end

  # ---------------------------------------------------------------------------
  # Private: DD hypothesis/evidence builders
  # ---------------------------------------------------------------------------

  defp build_dd_hypotheses(findings) do
    risk_score = compute_dd_risk_score(findings)

    [
      Hypothesis.new("Subject is suitable for transaction",
        confidence: max(1.0 - risk_score, 0.05),
        source: :dd_pipeline
      ),
      Hypothesis.new("Subject presents elevated risk",
        confidence: min(risk_score, 0.95),
        source: :dd_pipeline
      )
    ]
  end

  defp build_dd_evidence(findings) do
    Enum.map(findings, fn finding ->
      %{
        id: Map.get(finding, :id, UUID.uuid4()),
        type: Map.get(finding, :risk_level, :unknown),
        content: Map.get(finding, :title, "DD finding"),
        weight: Map.get(finding, :confidence, 0.5),
        source: Map.get(finding, :source_id, "dd"),
        timestamp: Map.get(finding, :inserted_at, DateTime.utc_now())
      }
    end)
  end

  # ---------------------------------------------------------------------------
  # Private: Investigation hypothesis/evidence builders
  # ---------------------------------------------------------------------------

  defp build_investigation_hypotheses(report_data) do
    confidence = Map.get(report_data, :confidence_score, 0.5)

    [
      Hypothesis.new("Investigation conclusions are reliable",
        confidence: min(confidence, 0.95),
        source: :investigation_pipeline
      ),
      Hypothesis.new("Investigation conclusions are inconclusive",
        confidence: max(1.0 - confidence, 0.05),
        source: :investigation_pipeline
      )
    ]
  end

  defp build_investigation_evidence(ir_results) do
    Enum.map(ir_results, fn result ->
      %{
        id: Map.get(result, :id, UUID.uuid4()),
        type: Map.get(result, :result_type, :analysis),
        content: "#{Map.get(result, :agent_id, "agent")} analysis",
        weight: Map.get(result, :confidence_score, 0.5),
        source: Map.get(result, :agent_id, "unknown_agent"),
        timestamp: Map.get(result, :timestamp, DateTime.utc_now())
      }
    end)
  end

  # ---------------------------------------------------------------------------
  # Private: Risk computation helpers
  # ---------------------------------------------------------------------------

  defp compute_average_risk(signals) when signals == [], do: 0.5

  defp compute_average_risk(signals) do
    total =
      Enum.reduce(signals, 0.0, fn signal, acc ->
        acc + Map.get(signal, :score, 0.5)
      end)

    total / length(signals)
  end

  defp compute_dd_risk_score(findings) when findings == [], do: 0.5

  defp compute_dd_risk_score(findings) do
    risk_weights = %{critical: 1.0, high: 0.8, medium: 0.5, low: 0.2}

    weighted_sum =
      Enum.reduce(findings, 0.0, fn finding, acc ->
        level = Map.get(finding, :risk_level, :medium)
        weight = Map.get(risk_weights, level, 0.5)
        confidence = Map.get(finding, :confidence, 0.5)
        acc + weight * confidence
      end)

    max_possible = length(findings) * 1.0
    if max_possible > 0, do: weighted_sum / max_possible, else: 0.5
  end

  defp build_empty_decision(pipeline, context) do
    %{
      id: UUID.uuid4(),
      pipeline: pipeline,
      status: :no_evidence,
      confidence: 0.0,
      selected: %{label: "Insufficient evidence for decision"},
      reasoning_trace: [%{step: 0, operation: :no_evidence, input: context, output: :skipped}],
      evidence_summary: %{total_items: 0},
      context: context
    }
  end
end
