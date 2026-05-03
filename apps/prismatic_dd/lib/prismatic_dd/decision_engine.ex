defmodule PrismaticDd.DecisionEngine do
  @moduledoc """
  Evidence-based decision engine for Due Diligence.

  This is the primary API for the decision support system. It orchestrates
  the full decision pipeline: case creation, evidence collection, hypothesis
  generation, scoring, recommendation, and outcome tracking.

  ## Pipeline

      create_case/1
      → add_evidence/2 (manual or from findings)
      → generate_hypotheses/1
      → score/1
      → recommend/1
      → record_decision/2 (human records their actual decision)
      → record_outcome/2 (actual outcome + auto-reconciliation)

  ## Design Principles

  - **Deterministic core**: Same evidence → same score → same recommendation
  - **No black-box LLM decisions**: Scoring is algorithmic and inspectable
  - **Epistemic honesty**: Confidence reflects actual evidence quality
  - **Auditability**: Every recommendation traceable to evidence
  - **Feedback loop**: Outcomes enable calibration over time
  """

  import Ecto.Query

  alias PrismaticDd.Decision.Envelope
  alias PrismaticDd.Decision.Explanation
  alias PrismaticDd.Decision.HypothesisEngine
  alias PrismaticDd.Decision.OutcomeProcessor
  alias PrismaticDd.Decision.Pipeline
  alias PrismaticDd.Decision.RecommendationEngine
  alias PrismaticDd.Decision.Reconciliation
  alias PrismaticDd.Decision.RuntimePipeline
  alias PrismaticDd.Decision.ScoringEngine
  alias PrismaticDd.Decision.UncertaintyEstimator
  alias PrismaticDd.Decision.WeightUpdater
  alias PrismaticDd.Schemas.DecisionCase
  alias PrismaticDd.Schemas.DecisionEnvelopeRecord
  alias PrismaticDd.Schemas.EvidenceItem
  alias PrismaticDd.Schemas.HypothesisRecord
  alias PrismaticDd.Schemas.OutcomeRecord
  alias PrismaticDd.Schemas.Recommendation
  alias PrismaticDd.Schemas.ReconciliationReportRecord
  alias PrismaticDd.Schemas.ScoreCard
  alias PrismaticDd.Schemas.ScoringWeightProfile

  require Logger

  # Use the configured repo module via PrismaticDd.Repo.repo()
  defp repo, do: PrismaticDd.Repo.repo()

  # ==========================================================================
  # Case Management
  # ==========================================================================

  @doc """
  Creates a new decision case.

  ## Params

  - `title` - The decision question (required)
  - `subject_name` - Entity/company being evaluated (required)
  - `subject_type` - Type: "company", "person", "deal", "asset" (default: "company")
  - `case_id` - Optional link to existing DD CaseRecord
  - `description` - Optional longer description

  ## Examples

      {:ok, case} = DecisionEngine.create_case(%{
        title: "Should we invest in Acme Corp?",
        subject_name: "Acme Corp",
        subject_type: "company"
      })

  """
  @spec create_case(map()) :: {:ok, DecisionCase.t()} | {:error, Ecto.Changeset.t()}
  def create_case(attrs) do
    %DecisionCase{}
    |> DecisionCase.changeset(attrs)
    |> repo().insert()
    |> case do
      {:ok, dc} = result ->
        :telemetry.execute(
          [:prismatic, :dd, :decision, :case_created],
          %{},
          %{decision_case_id: dc.id, subject_type: dc.subject_type}
        )

        broadcast(dc.id, {:case_created, dc})
        result

      {:error, _} = error ->
        :telemetry.execute(
          [:prismatic, :dd, :decision, :case_create_failed],
          %{},
          %{reason: :validation_error}
        )

        error
    end
  end

  @doc """
  Gets a decision case by ID with all associations preloaded.
  """
  @spec get_case(Ecto.UUID.t()) :: DecisionCase.t() | nil
  def get_case(id) do
    DecisionCase
    |> repo().get(id)
    |> case do
      nil -> nil
      dc -> repo().preload(dc, [:evidence_items, :hypotheses, :score_cards, :recommendations, :outcome_records])
    end
  end

  @doc """
  Lists decision cases with optional filtering.
  """
  @spec list_cases(keyword()) :: [DecisionCase.t()]
  def list_cases(opts \\ []) do
    status = Keyword.get(opts, :status)
    limit = Keyword.get(opts, :limit, 50)

    query =
      from(dc in DecisionCase,
        order_by: [desc: dc.inserted_at],
        limit: ^limit
      )

    query =
      if status do
        from(dc in query, where: dc.status == ^status)
      else
        query
      end

    query
    |> repo().all()
    |> repo().preload([:recommendations])
  end

  @doc """
  Updates the status of a decision case.
  """
  @spec update_case_status(DecisionCase.t(), String.t()) :: {:ok, DecisionCase.t()} | {:error, term()}
  def update_case_status(%DecisionCase{} = dc, new_status) do
    if DecisionCase.can_transition?(dc, new_status) do
      dc
      |> DecisionCase.changeset(%{status: new_status})
      |> repo().update()
    else
      {:error, :invalid_transition}
    end
  end

  # ==========================================================================
  # Evidence Management
  # ==========================================================================

  @doc """
  Adds a manual evidence item to a decision case.
  """
  @spec add_evidence(Ecto.UUID.t(), map()) :: {:ok, EvidenceItem.t()} | {:error, Ecto.Changeset.t()}
  def add_evidence(decision_case_id, attrs) do
    attrs = Map.put(attrs, :decision_case_id, decision_case_id)

    %EvidenceItem{}
    |> EvidenceItem.changeset(attrs)
    |> repo().insert()
    |> case do
      {:ok, evidence} = result ->
        :telemetry.execute(
          [:prismatic, :dd, :decision, :evidence_added],
          %{},
          %{decision_case_id: decision_case_id, category: evidence.category, direction: evidence.direction}
        )

        broadcast(decision_case_id, {:evidence_added, evidence})
        result

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Imports evidence from existing DD findings for an investigation.

  Queries FindingRecords linked to the case's investigations and
  creates EvidenceItems from them.
  """
  @spec import_findings(Ecto.UUID.t()) :: {:ok, integer()} | {:error, term()}
  def import_findings(decision_case_id) do
    case get_case(decision_case_id) do
      nil ->
        {:error, :case_not_found}

      dc ->
        case_id = dc.case_id

        if case_id do
          import_findings_from_case(decision_case_id, case_id)
        else
          {:ok, 0}
        end
    end
  end

  @doc """
  Lists evidence items for a decision case.
  """
  @spec list_evidence(Ecto.UUID.t()) :: [EvidenceItem.t()]
  def list_evidence(decision_case_id) do
    repo().all(
      from(e in EvidenceItem,
        where: e.decision_case_id == ^decision_case_id,
        order_by: [desc: e.inserted_at],
        limit: 1000
      )
    )
  end

  # ==========================================================================
  # Hypothesis Management
  # ==========================================================================

  @doc """
  Generates standard hypotheses for a decision case based on subject type.
  """
  @spec generate_hypotheses(Ecto.UUID.t()) :: {:ok, [HypothesisRecord.t()]} | {:error, term()}
  def generate_hypotheses(decision_case_id) do
    case get_case(decision_case_id) do
      nil ->
        {:error, :case_not_found}

      dc ->
        hypothesis_attrs = HypothesisEngine.generate_standard(dc.subject_type, decision_case_id)

        results =
          Enum.map(hypothesis_attrs, fn attrs ->
            %HypothesisRecord{}
            |> HypothesisRecord.changeset(attrs)
            |> repo().insert()
          end)

        successes = results |> Enum.filter(&match?({:ok, _}, &1)) |> Enum.map(&elem(&1, 1))

        :telemetry.execute(
          [:prismatic, :dd, :decision, :hypotheses_generated],
          %{count: length(successes)},
          %{decision_case_id: decision_case_id, subject_type: dc.subject_type}
        )

        {:ok, successes}
    end
  end

  @doc """
  Adds a custom hypothesis to a decision case.
  """
  @spec add_hypothesis(Ecto.UUID.t(), map()) :: {:ok, HypothesisRecord.t()} | {:error, Ecto.Changeset.t()}
  def add_hypothesis(decision_case_id, attrs) do
    attrs = Map.put(attrs, :decision_case_id, decision_case_id)

    %HypothesisRecord{}
    |> HypothesisRecord.changeset(attrs)
    |> repo().insert()
  end

  @doc """
  Lists hypotheses for a decision case.
  """
  @spec list_hypotheses(Ecto.UUID.t()) :: [HypothesisRecord.t()]
  def list_hypotheses(decision_case_id) do
    repo().all(
      from(h in HypothesisRecord,
        where: h.decision_case_id == ^decision_case_id,
        order_by: [desc: h.posterior_confidence, desc: h.prior_confidence],
        limit: 1000
      )
    )
  end

  # ==========================================================================
  # Scoring
  # ==========================================================================

  @doc """
  Scores a decision case by evaluating evidence and hypotheses.

  Creates a new ScoreCard version and evaluates all active hypotheses.
  Returns the scorecard and updated hypotheses.
  """
  @spec score(Ecto.UUID.t()) :: {:ok, ScoreCard.t()} | {:error, term()}
  def score(decision_case_id) do
    evidence = list_evidence(decision_case_id)
    hypotheses = list_hypotheses(decision_case_id)

    # Compute scorecard using the current active weight profile — this is
    # what makes the adaptive loop observable: every time a new outcome
    # updates the weights, subsequent scoring picks them up automatically.
    score_attrs = ScoringEngine.compute(evidence, current_weights("default"))

    # Determine version
    current_version =
      repo().one(from(sc in ScoreCard, where: sc.decision_case_id == ^decision_case_id, select: max(sc.version))) || 0

    score_attrs =
      score_attrs
      |> Map.put(:decision_case_id, decision_case_id)
      |> Map.put(:version, current_version + 1)

    # Insert scorecard
    %ScoreCard{}
    |> ScoreCard.changeset(score_attrs)
    |> repo().insert()
    |> case do
      {:ok, scorecard} ->
        # Evaluate hypotheses against evidence
        hypothesis_updates = HypothesisEngine.evaluate(hypotheses, evidence)

        Enum.each(hypothesis_updates, fn {hypothesis_id, updates} ->
          repo().update_all(from(h in HypothesisRecord, where: h.id == ^hypothesis_id),
            set: [
              supporting_evidence_ids: updates.supporting_evidence_ids,
              contradicting_evidence_ids: updates.contradicting_evidence_ids,
              posterior_confidence: updates.posterior_confidence,
              status: updates.status,
              updated_at: DateTime.utc_now()
            ]
          )
        end)

        # Update case status
        case_record = repo().get(DecisionCase, decision_case_id)

        if case_record && case_record.status in ["open", "evidence_gathering"] do
          case_record |> DecisionCase.changeset(%{status: "scoring"}) |> repo().update()
        end

        :telemetry.execute(
          [:prismatic, :dd, :decision, :scored],
          %{overall_score: scorecard.overall_score, confidence: scorecard.confidence},
          %{decision_case_id: decision_case_id, version: scorecard.version}
        )

        broadcast(decision_case_id, {:scored, scorecard})
        {:ok, repo().preload(scorecard, [])}

      {:error, changeset} ->
        :telemetry.execute(
          [:prismatic, :dd, :decision, :score_failed],
          %{},
          %{decision_case_id: decision_case_id, reason: :changeset_error}
        )

        {:error, changeset}
    end
  end

  # ==========================================================================
  # Pipeline-routed scoring (Task 1 migration target)
  # ==========================================================================

  @doc """
  Score via the canonical `Prismatic.DecisionPipeline`.

  Loads evidence + hypotheses + active weight profile from the database,
  hands them to `Prismatic.DecisionPipeline.Adapters.DueDiligence.score_via_pipeline/1`,
  and returns the adapter's normalized `%{decision, scorecard, recommendation}`
  map without touching the database.

  This function is **read-only** — it does NOT persist a `ScoreCard` row,
  update hypotheses, or change case status. It exists so callers can
  preview a pipeline-derived scorecard alongside the legacy `score/1`
  for parity validation. Persistence + side effects remain the
  responsibility of `score/1` until a future migration moves them
  inside this path.

  ## Example

      iex> PrismaticDd.DecisionEngine.score_via_pipeline(case_id)
      {:ok, %{
        decision: %Prismatic.Decision{...},
        scorecard: %{overall_score: 35, confidence: 0.65, ...},
        recommendation: %{verdict: "proceed_with_conditions", ...}
      }}

  Returns `{:error, reason}` when no case data is available.
  """
  @spec score_via_pipeline(Ecto.UUID.t()) :: {:ok, map()} | {:error, term()}
  def score_via_pipeline(decision_case_id) when is_binary(decision_case_id) do
    evidence = list_evidence(decision_case_id)
    hypotheses = list_hypotheses(decision_case_id)
    weights = current_weights("default")

    dd_input = %{
      decision_case_id: decision_case_id,
      evidence: Enum.map(evidence, &evidence_to_adapter_input/1),
      hypotheses: Enum.map(hypotheses, &hypothesis_to_adapter_input/1),
      weights: weights_to_adapter_input(weights)
    }

    case Prismatic.DecisionPipeline.Adapters.DueDiligence.score_via_pipeline(dd_input,
           source: :dd_decision_engine
         ) do
      {:ok, result} -> {:ok, result}
      {:error, decision} -> {:error, {:pipeline_failed, decision}}
    end
  end

  defp evidence_to_adapter_input(%EvidenceItem{} = item) do
    %{
      # ZERO: category and direction are bounded enum strings persisted by
      # changeset validation (Ecto.Enum); to_existing_atom safe — atoms are
      # always loaded by EvidenceItem schema compilation before this runs.
      category: item.category && safe_to_existing_atom(item.category),
      direction: item.direction && safe_to_existing_atom(item.direction),
      reliability: item.reliability,
      summary: item.title || item.content
    }
  end

  defp evidence_to_adapter_input(item) when is_map(item), do: item

  defp safe_to_existing_atom(s) when is_binary(s) do
    String.to_existing_atom(s)
  rescue
    ArgumentError -> nil
  end

  defp safe_to_existing_atom(_), do: nil

  defp hypothesis_to_adapter_input(%HypothesisRecord{} = h) do
    %{
      id: h.id,
      label: h.label,
      prior_confidence: h.prior_confidence
    }
  end

  defp hypothesis_to_adapter_input(h) when is_map(h), do: h

  # `current_weights/1` returns a keyword list of scoring opts. Translate
  # to the adapter's expected map.
  defp weights_to_adapter_input(opts) when is_list(opts) do
    %{
      legal: Keyword.get(opts, :legal_weight, Keyword.get(opts, :legal, 0.3)),
      financial: Keyword.get(opts, :financial_weight, Keyword.get(opts, :financial, 0.25)),
      integrity: Keyword.get(opts, :integrity_weight, Keyword.get(opts, :integrity, 0.25)),
      evidence: Keyword.get(opts, :evidence_weight, Keyword.get(opts, :evidence, 0.2))
    }
  end

  defp weights_to_adapter_input(_),
    do: %{legal: 0.3, financial: 0.25, integrity: 0.25, evidence: 0.2}

  @doc """
  Generate a recommendation via the canonical `Prismatic.DecisionPipeline`.

  Mirrors `score_via_pipeline/1` — read-only, returns the adapter's
  normalized `%{decision, scorecard, recommendation}` map without
  inserting a `Recommendation` row or transitioning case status.

  Used to preview what the pipeline would recommend alongside the legacy
  `recommend/1` for parity validation. When `decision_case_id` has no
  evidence/hypotheses, returns the `:insufficient_input` verdict the
  synthesizer would emit.

  ## Example

      iex> PrismaticDd.DecisionEngine.recommend_via_pipeline(case_id)
      {:ok, %{
        decision: %Prismatic.Decision{decision: :proceed_with_conditions, ...},
        scorecard: %{overall_score: 35, ...},
        recommendation: %{
          verdict: "proceed_with_conditions",
          confidence: 0.62,
          risk_level: "medium",
          summary: "Proceed with conditions — confidence 62%.",
          ...
        }
      }}

  Returns `{:error, {:pipeline_failed, decision}}` on stage failure.
  """
  @spec recommend_via_pipeline(Ecto.UUID.t()) :: {:ok, map()} | {:error, term()}
  def recommend_via_pipeline(decision_case_id) when is_binary(decision_case_id) do
    score_via_pipeline(decision_case_id)
  end

  # ==========================================================================
  # Recommendation
  # ==========================================================================

  @doc """
  Generates a recommendation for a decision case.

  Uses the latest scorecard and evaluated hypotheses to produce
  a clear verdict with explanation.
  """
  @spec recommend(Ecto.UUID.t()) :: {:ok, Recommendation.t()} | {:error, term()}
  def recommend(decision_case_id) do
    scorecard =
      repo().one(
        from(sc in ScoreCard, where: sc.decision_case_id == ^decision_case_id, order_by: [desc: sc.version], limit: 1)
      )

    case scorecard do
      nil ->
        {:error, :no_scorecard}

      sc ->
        hypotheses = list_hypotheses(decision_case_id)
        evidence = list_evidence(decision_case_id)

        rec_attrs = RecommendationEngine.generate(sc, hypotheses, evidence)

        %Recommendation{}
        |> Recommendation.changeset(rec_attrs)
        |> repo().insert()
        |> case do
          {:ok, recommendation} ->
            # Update case status
            case_record = repo().get(DecisionCase, decision_case_id)

            if case_record && case_record.status in ["scoring", "evidence_gathering"] do
              case_record |> DecisionCase.changeset(%{status: "decided"}) |> repo().update()
            end

            :telemetry.execute(
              [:prismatic, :dd, :decision, :recommended],
              %{confidence: recommendation.confidence},
              %{
                decision_case_id: decision_case_id,
                verdict: recommendation.verdict,
                risk_level: recommendation.risk_level
              }
            )

            broadcast(decision_case_id, {:recommended, recommendation})
            {:ok, recommendation}

          {:error, changeset} ->
            :telemetry.execute(
              [:prismatic, :dd, :decision, :recommend_failed],
              %{},
              %{decision_case_id: decision_case_id, reason: :changeset_error}
            )

            {:error, changeset}
        end
    end
  end

  # ==========================================================================
  # Outcome Tracking (Feedback Loop)
  # ==========================================================================

  @doc """
  Records the human's actual decision (accepted/rejected/modified/deferred).
  """
  @spec record_decision(Ecto.UUID.t(), map()) :: {:ok, OutcomeRecord.t()} | {:error, term()}
  def record_decision(decision_case_id, attrs) do
    # Get the latest recommendation for calibration data
    recommendation =
      repo().one(
        from(r in Recommendation,
          where: r.decision_case_id == ^decision_case_id,
          order_by: [desc: r.inserted_at],
          limit: 1
        )
      )

    outcome_attrs =
      attrs
      |> Map.put(:decision_case_id, decision_case_id)
      |> Map.put(:recommendation_id, recommendation && recommendation.id)
      |> Map.put(:recommended_verdict, recommendation && recommendation.verdict)
      |> Map.put(:recommended_confidence, recommendation && recommendation.confidence)
      |> then(fn a ->
        if recommendation do
          scorecard =
            repo().one(
              from(sc in ScoreCard,
                where: sc.decision_case_id == ^decision_case_id,
                order_by: [desc: sc.version],
                limit: 1
              )
            )

          Map.put(a, :score_at_decision, scorecard && scorecard.overall_score)
        else
          a
        end
      end)

    %OutcomeRecord{}
    |> OutcomeRecord.changeset(outcome_attrs)
    |> repo().insert()
    |> case do
      {:ok, outcome} ->
        case_record = repo().get(DecisionCase, decision_case_id)

        if case_record && case_record.status == "decided" do
          case_record |> DecisionCase.changeset(%{status: "outcome_recorded"}) |> repo().update()
        end

        :telemetry.execute(
          [:prismatic, :dd, :decision, :decision_recorded],
          %{},
          %{
            decision_case_id: decision_case_id,
            decision_taken: outcome.decision_taken,
            recommended_verdict: outcome.recommended_verdict
          }
        )

        {:ok, outcome}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Records the actual outcome after time has passed.
  """
  @spec record_outcome(Ecto.UUID.t(), map()) ::
          {:ok, OutcomeRecord.t(), map()} | {:ok, OutcomeRecord.t()} | {:error, term()}
  def record_outcome(outcome_id, attrs) do
    case repo().get(OutcomeRecord, outcome_id) do
      nil ->
        {:error, :outcome_not_found}

      outcome ->
        # Compute confidence delta if we have both recommended and actual
        attrs =
          if outcome.recommended_confidence && Map.get(attrs, :correctness) do
            delta =
              case Map.get(attrs, :correctness) do
                "correct" -> 0.0
                "partially_correct" -> abs(outcome.recommended_confidence - 0.7)
                "incorrect" -> abs(outcome.recommended_confidence - (1.0 - outcome.recommended_confidence))
                _ -> nil
              end

            Map.put(attrs, :confidence_delta, delta)
          else
            attrs
          end

        outcome
        |> OutcomeRecord.outcome_changeset(attrs)
        |> repo().update()
        |> case do
          {:ok, updated} ->
            :telemetry.execute(
              [:prismatic, :dd, :decision, :outcome_recorded],
              %{},
              %{
                decision_case_id: updated.decision_case_id,
                actual_outcome: updated.actual_outcome,
                correctness: updated.correctness,
                confidence_delta: updated.confidence_delta
              }
            )

            # Auto-reconciliation: best-effort processing via OutcomeProcessor
            auto_reconcile(updated)

          {:error, _} = error ->
            error
        end
    end
  end

  # Best-effort reconciliation via OutcomeProcessor.
  # Fetches the latest scorecard, recommendation, and evidence for the case,
  # then runs OutcomeProcessor.process/4. If reconciliation fails for any
  # reason, the outcome recording still succeeds.
  defp auto_reconcile(%OutcomeRecord{} = updated) do
    dc_id = updated.decision_case_id

    try do
      scorecard =
        repo().one(
          from(sc in ScoreCard,
            where: sc.decision_case_id == ^dc_id,
            order_by: [desc: sc.version],
            limit: 1
          )
        )

      recommendation =
        repo().one(
          from(r in Recommendation,
            where: r.decision_case_id == ^dc_id,
            order_by: [desc: r.inserted_at],
            limit: 1
          )
        )

      evidence =
        repo().all(
          from(e in EvidenceItem,
            where: e.decision_case_id == ^dc_id,
            limit: 10_000
          )
        )

      case OutcomeProcessor.process(updated, scorecard, recommendation, evidence) do
        {:ok, report} ->
          # Best-effort persistence — never blocks the outcome flow
          _ = persist_reconciliation(updated, report)

          Logger.info(
            "[DecisionEngine] Auto-reconciliation complete case=#{dc_id} alignment=#{report.verdict_alignment}"
          )

          {:ok, updated, report}

        {:error, reason} ->
          Logger.warning("[DecisionEngine] Auto-reconciliation failed case=#{dc_id} reason=#{inspect(reason)}")

          {:ok, updated}
      end
    rescue
      e in [RuntimeError, ArgumentError, FunctionClauseError, Ecto.QueryError, DBConnection.ConnectionError] ->
        Logger.warning("[DecisionEngine] Auto-reconciliation error case=#{dc_id} error=#{Exception.message(e)}")

        {:ok, updated}
    end
  end

  # ==========================================================================
  # Full Pipeline (convenience)
  # ==========================================================================

  @doc """
  Runs the full scoring + recommendation pipeline for a decision case.

  Shortcut that calls score/1 followed by recommend/1.
  """
  @spec run_pipeline(Ecto.UUID.t()) ::
          {:ok, %{scorecard: ScoreCard.t(), recommendation: Recommendation.t()}} | {:error, term()}
  def run_pipeline(decision_case_id) do
    with {:ok, scorecard} <- score(decision_case_id),
         {:ok, recommendation} <- recommend(decision_case_id) do
      {:ok, %{scorecard: scorecard, recommendation: recommendation}}
    end
  end

  @doc """
  Runs the complete decision pipeline with uncertainty estimation.

  This is the primary entry point for producing a full decision artifact
  including scorecard, uncertainty decomposition, hypothesis evaluation,
  recommendation, and explanation.

  Unlike `run_pipeline/1` which only chains score+recommend, this runs
  all pipeline stages with telemetry at every step.

  ## Options

  - `:bootstrap` - Run bootstrap uncertainty analysis (default: false)
  - `:bootstrap_iterations` - Number of bootstrap iterations (default: 200)
  - `:skip_explanation` - Skip explanation generation (default: false)

  ## Examples

      {:ok, artifact} = DecisionEngine.run_full_pipeline(case_id)
      artifact.scorecard.overall_score    # 35
      artifact.uncertainty.epistemic      # 0.12
      artifact.recommendation.verdict     # "proceed_with_conditions"
      artifact.explanation.summary        # "Based on 8 evidence items..."

  """
  @spec run_full_pipeline(Ecto.UUID.t(), keyword()) :: {:ok, Pipeline.pipeline_result()} | {:error, term()}
  def run_full_pipeline(decision_case_id, opts \\ []) do
    case get_case(decision_case_id) do
      nil ->
        {:error, :case_not_found}

      dc ->
        evidence = dc.evidence_items || []
        hypotheses = dc.hypotheses || []

        # Inject adaptive weights from the current active profile unless
        # the caller passed explicit :scoring_opts. This is the bridge
        # that actually makes the feedback loop observable on new runs:
        # every outcome that updated the weights now affects the next
        # pipeline invocation without the caller having to remember.
        opts =
          if Keyword.has_key?(opts, :scoring_opts) do
            opts
          else
            profile = Keyword.get(opts, :weight_profile, "default")
            Keyword.put(opts, :scoring_opts, current_weights(profile))
          end

        pipeline_fn =
          if Keyword.get(opts, :bootstrap, false) do
            &Pipeline.run_with_bootstrap/4
          else
            &Pipeline.run/4
          end

        with {:ok, pipeline_result} <- pipeline_fn.(dc, evidence, hypotheses, opts),
             {:ok, envelope} <- Envelope.from_pipeline_result(dc, evidence, pipeline_result) do
          # Best-effort persistence — never blocks the pipeline
          _ = persist_envelope(envelope)
          {:ok, Map.put(pipeline_result, :envelope, envelope)}
        end
    end
  end

  @doc """
  Runs the 10-stage Decision Engine runtime pipeline on raw multi-source input.

  Unlike `run_full_pipeline/2` which requires a persisted `DecisionCase` with DB-stored
  evidence, this function accepts raw inputs directly — text, OSINT signals, structured
  data — and processes them through the full pipeline:

  normalize → signals → sources → anomalies → actors → score → uncertainty →
  hypotheses → recommend → explain

  ## Parameters

    * `input` - Map with `:raw_inputs`, `:actors`, `:case_metadata`, `:options`
    * `opts` - Keyword options forwarded to `RuntimePipeline.run/2`

  ## Examples

      input = %{
        raw_inputs: [
          %{type: :text, content: "Company faces regulatory investigation."},
          %{type: :structured, content: %{"revenue" => 50_000_000}}
        ],
        actors: [%{id: "a1", name: "CEO", type: "executive"}],
        case_metadata: %{subject_type: "company", subject_id: "xyz"},
        options: []
      }

      {:ok, output} = DecisionEngine.run_runtime_pipeline(input)
      output.recommendation.verdict  # "caution"
      output.decision_confidence     # 0.1573

  """
  @spec run_runtime_pipeline(RuntimePipeline.pipeline_input(), keyword()) ::
          {:ok, RuntimePipeline.pipeline_output()} | {:error, {atom(), term()}}
  def run_runtime_pipeline(input, opts \\ []) do
    # Inject adaptive weights from the current active profile
    opts =
      if Keyword.has_key?(opts, :scoring_opts) do
        opts
      else
        profile = Keyword.get(opts, :weight_profile, "default")
        Keyword.put(opts, :scoring_opts, current_weights(profile))
      end

    :telemetry.execute(
      [:prismatic, :dd, :decision, :runtime_pipeline, :start],
      %{system_time: System.system_time()},
      %{subject_type: get_in(input, [:case_metadata, :subject_type]) || "unknown"}
    )

    RuntimePipeline.run(input, opts)
  end

  @doc """
  Estimates uncertainty for a decision case without generating a recommendation.

  Useful for quick risk assessment to determine if more evidence is needed.

  ## Examples

      {:ok, uncertainty} = DecisionEngine.estimate_uncertainty(case_id)
      uncertainty.epistemic       # 0.45 (high - need more evidence)
      uncertainty.limiting_factors  # [%{factor: :low_coverage, ...}]

  """
  @spec estimate_uncertainty(Ecto.UUID.t()) :: {:ok, UncertaintyEstimator.uncertainty_estimate()} | {:error, term()}
  def estimate_uncertainty(decision_case_id) do
    evidence = list_evidence(decision_case_id)
    scorecard = ScoringEngine.compute(evidence)
    {:ok, UncertaintyEstimator.estimate(evidence, scorecard)}
  end

  # ==========================================================================
  # Calibration Metrics
  # ==========================================================================

  @doc """
  Computes calibration metrics from all completed outcome records.

  Returns accuracy, average confidence delta, and per-verdict breakdown.
  """
  @spec calibration_summary() :: map()
  def calibration_summary do
    outcomes =
      repo().all(
        from(o in OutcomeRecord, where: not is_nil(o.correctness), where: o.correctness != "indeterminate", limit: 1000)
      )

    total = length(outcomes)

    if total == 0 do
      %{total: 0, accuracy: nil, avg_confidence_delta: nil, by_verdict: %{}}
    else
      correct = Enum.count(outcomes, &(&1.correctness == "correct"))
      partial = Enum.count(outcomes, &(&1.correctness == "partially_correct"))

      accuracy = (correct + partial * 0.5) / total

      deltas =
        outcomes
        |> Enum.map(&(&1.confidence_delta || 0.0))
        |> then(fn ds -> if ds == [], do: [0.0], else: ds end)

      avg_delta = Enum.sum(deltas) / length(deltas)

      by_verdict =
        outcomes
        |> Enum.group_by(&(&1.recommended_verdict || "unknown"))
        |> Map.new(fn {v, items} ->
          {v,
           %{
             total: length(items),
             correct: Enum.count(items, &(&1.correctness == "correct")),
             incorrect: Enum.count(items, &(&1.correctness == "incorrect"))
           }}
        end)

      %{
        total: total,
        accuracy: Float.round(accuracy, 3),
        avg_confidence_delta: Float.round(avg_delta, 3),
        by_verdict: by_verdict
      }
    end
  end

  # ==========================================================================
  # Reconciliation (Outcome Feedback Loop)
  # ==========================================================================

  @doc """
  Reconciles a completed outcome against the system's recommendation.

  Produces a structured reconciliation report comparing the predicted
  decision against what actually happened, with diagnostics and
  improvement signals.

  Requires the outcome to have `actual_outcome` and `correctness` set.

  ## Examples

      {:ok, report} = DecisionEngine.reconcile(outcome_id)
      report.verdict_alignment  # :aligned | :misaligned | ...

  """
  @spec reconcile(Ecto.UUID.t()) :: {:ok, Reconciliation.reconciliation_report()} | {:error, term()}
  def reconcile(outcome_id) do
    case repo().get(OutcomeRecord, outcome_id) do
      nil ->
        {:error, :outcome_not_found}

      %{actual_outcome: nil} ->
        {:error, :outcome_pending}

      outcome ->
        outcome = repo().preload(outcome, [:decision_case, :recommendation])
        dc_id = outcome.decision_case_id

        scorecard =
          repo().one(
            from(sc in ScoreCard,
              where: sc.decision_case_id == ^dc_id,
              order_by: [desc: sc.version],
              limit: 1
            )
          )

        recommendation =
          repo().one(
            from(r in Recommendation,
              where: r.decision_case_id == ^dc_id,
              order_by: [desc: r.inserted_at],
              limit: 1
            )
          )

        evidence =
          repo().all(
            from(e in EvidenceItem,
              where: e.decision_case_id == ^dc_id,
              limit: 10_000
            )
          )

        # Look up the envelope that was *active when the outcome was
        # recorded* — not blindly the most recent one. Under a re-decision
        # sequence (case decided, outcome recorded, then a new envelope
        # generated against fresh evidence), the original "most recent"
        # query would have linked the outcome to a verdict that did not
        # exist when the outcome was observed. We anchor on the outcome's
        # inserted_at and walk backwards.
        outcome_time = outcome.inserted_at

        latest_trace_id =
          repo().one(
            from(env in PrismaticDd.Schemas.DecisionEnvelopeRecord,
              where: env.case_id == ^dc_id and env.inserted_at <= ^outcome_time,
              order_by: [desc: env.inserted_at],
              limit: 1,
              select: env.trace_id
            )
          )

        report =
          Reconciliation.reconcile(outcome, scorecard, recommendation, evidence, trace_id: latest_trace_id)

        :telemetry.execute(
          [:prismatic, :dd, :decision, :reconciled],
          %{},
          %{
            decision_case_id: dc_id,
            outcome_id: outcome_id,
            trace_id: latest_trace_id,
            verdict_alignment: report.verdict_alignment,
            structural_alignment: report.structural_alignment,
            alignment_disagreement: report.alignment_disagreement?,
            confidence_calibration: report.confidence_calibration
          }
        )

        broadcast(dc_id, {:reconciled, report})

        {:ok, report}
    end
  end

  @doc """
  Computes aggregate reconciliation statistics across all persisted
  reconciliation reports.

  ## Convergence note (2026-04-09)

  This function previously re-ran `Reconciliation.reconcile/4` per
  outcome inside `Enum.map`, executing 3 additional queries each
  (scorecard, recommendation, evidence). For N outcomes that's 3N+1
  queries — a textbook N+1 that scaled quadratically with deal volume.

  It also had a subtle correctness bug: re-running reconciliation at
  read time means the reported alignment can drift away from what was
  persisted at decision time if the scoring engine or policy changes.
  An audit dashboard must show what was *actually graded*, not a fresh
  re-grading.

  The new implementation reads `dd_reconciliation_reports` directly via
  a single aggregate query and surfaces the new `alignment_disagreement`
  signal added in this convergence pass.
  """
  @spec reconciliation_summary() :: map()
  def reconciliation_summary do
    rows =
      repo().all(
        from(r in PrismaticDd.Schemas.ReconciliationReportRecord,
          select: %{
            verdict_alignment: r.verdict_alignment,
            structural_alignment: r.structural_alignment,
            alignment_disagreement: r.alignment_disagreement,
            confidence_calibration: r.confidence_calibration,
            confidence_error: r.confidence_error,
            score_delta: r.score_delta
          }
        )
      )

    summarize_reconciliation_rows(rows)
  end

  @doc false
  # Public for testability only — pure aggregate over reconciliation rows.
  # Not part of the supported API; subject to change.
  def summarize_reconciliation_rows([]) do
    %{
      total: 0,
      aligned: 0,
      misaligned: 0,
      indeterminate: 0,
      alignment_rate: nil,
      disagreement_count: 0,
      disagreement_rate: nil,
      avg_confidence_error: nil,
      avg_score_delta: nil,
      structural_alignment_distribution: %{},
      calibration_distribution: %{}
    }
  end

  def summarize_reconciliation_rows(rows) do
    total = length(rows)

    aligned = Enum.count(rows, &(&1.verdict_alignment in ["aligned", "partial"]))
    misaligned = Enum.count(rows, &(&1.verdict_alignment == "misaligned"))
    indeterminate = total - aligned - misaligned

    disagreement_count = Enum.count(rows, &(&1.alignment_disagreement == true))

    confidence_errors = rows |> Enum.map(& &1.confidence_error) |> Enum.reject(&is_nil/1)
    score_deltas = rows |> Enum.map(& &1.score_delta) |> Enum.reject(&is_nil/1)

    structural_distribution =
      rows
      |> Enum.map(& &1.structural_alignment)
      |> Enum.reject(&is_nil/1)
      |> Enum.frequencies()

    calibration_distribution =
      rows
      |> Enum.map(& &1.confidence_calibration)
      |> Enum.reject(&is_nil/1)
      |> Enum.frequencies()

    %{
      total: total,
      aligned: aligned,
      misaligned: misaligned,
      indeterminate: indeterminate,
      alignment_rate: Float.round(aligned / total, 4),
      disagreement_count: disagreement_count,
      disagreement_rate: Float.round(disagreement_count / total, 4),
      avg_confidence_error: average(confidence_errors, 4),
      avg_score_delta: average(score_deltas, 2),
      structural_alignment_distribution: structural_distribution,
      calibration_distribution: calibration_distribution
    }
  end

  defp average([], _precision), do: nil

  defp average(values, precision) do
    Float.round(Enum.sum(values) / length(values), precision)
  end

  @doc """
  Lists reconciliation reports where structural alignment disagrees with
  the operator-supplied label.

  This is the canonical query for finding operator miscategorization or
  verdict-mapping bugs. The convergence-era `alignment_disagreement`
  column is indexed, so this query is O(disagreement count), not
  O(total reports).

  ## Options

  - `:limit` — max rows to return (default: 50)

  ## Examples

      DecisionEngine.list_alignment_disagreements(limit: 20)
      # => [%{case_id: ..., trace_id: ..., verdict_alignment: "aligned",
      #       structural_alignment: "misaligned", ...}, ...]

  """
  @spec list_alignment_disagreements(keyword()) :: [map()]
  def list_alignment_disagreements(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    repo().all(
      from(r in PrismaticDd.Schemas.ReconciliationReportRecord,
        where: r.alignment_disagreement == true,
        order_by: [desc: r.inserted_at],
        limit: ^limit,
        select: %{
          id: r.id,
          case_id: r.case_id,
          outcome_id: r.outcome_id,
          trace_id: r.trace_id,
          verdict_alignment: r.verdict_alignment,
          structural_alignment: r.structural_alignment,
          confidence_calibration: r.confidence_calibration,
          confidence_error: r.confidence_error,
          score_delta: r.score_delta,
          inserted_at: r.inserted_at
        }
      )
    )
  end

  # ==========================================================================
  # Structured Explanation
  # ==========================================================================

  @doc """
  Generates a structured, traceable explanation for a decision case.

  Every claim in the explanation is linked back to specific evidence items
  and scoring rules. The explanation is both machine-readable (map) and
  human-readable (via `Explanation.to_text/1`).

  ## Examples

      {:ok, explanation} = DecisionEngine.explain(decision_case_id)
      explanation.verdict            # "proceed"
      explanation.evidence_chain     # [%{evidence_id: ..., impact: :high, ...}]
      explanation.counterfactuals    # [%{scenario: ..., ...}]

      # Human-readable version
      text = PrismaticDd.Decision.Explanation.to_text(explanation)

  """
  @spec explain(Ecto.UUID.t()) :: {:ok, Explanation.explanation()} | {:error, term()}
  def explain(decision_case_id) do
    case get_case(decision_case_id) do
      nil ->
        {:error, :case_not_found}

      dc ->
        scorecard =
          repo().one(
            from(sc in ScoreCard,
              where: sc.decision_case_id == ^decision_case_id,
              order_by: [desc: sc.version],
              limit: 1
            )
          )

        recommendation =
          repo().one(
            from(r in Recommendation,
              where: r.decision_case_id == ^decision_case_id,
              order_by: [desc: r.inserted_at],
              limit: 1
            )
          )

        evidence = dc.evidence_items || []
        hypotheses = dc.hypotheses || []

        explanation = Explanation.explain(dc, scorecard, recommendation, evidence, hypotheses)

        :telemetry.execute(
          [:prismatic, :dd, :decision, :explained],
          %{},
          %{
            decision_case_id: decision_case_id,
            verdict: explanation.verdict,
            evidence_count: length(explanation.evidence_chain)
          }
        )

        {:ok, explanation}
    end
  end

  # ==========================================================================
  # Nabla Epistemic Confidence Enhancement
  # ==========================================================================

  @doc """
  Computes enhanced epistemic confidence using PrismaticNabla.

  Maps decision engine evidence into Nabla's signal format, then uses
  the 3-factor confidence model (time persistence, modal convergence,
  contradiction density) for a more rigorous confidence assessment.

  Returns `{:ok, nabla_confidence}` or `{:error, reason}` if Nabla is unavailable.
  """
  @spec compute_nabla_confidence(Ecto.UUID.t()) :: {:ok, map()} | {:error, term()}
  def compute_nabla_confidence(decision_case_id) do
    evidence = list_evidence(decision_case_id)

    if evidence == [] do
      {:ok, %{level: :low, score: 0.1, factors: %{}, source: :nabla}}
    else
      signals =
        Enum.map(evidence, fn e ->
          modality =
            case Map.get(e, :source_type, "manual") do
              "osint_finding" -> :digital
              "public_record" -> :documentary
              "investigation" -> :investigative
              "stakeholder_input" -> :testimonial
              _ -> :manual
            end

          %{
            timestamp: Map.get(e, :inserted_at, DateTime.utc_now()),
            modality: modality,
            weight: Map.get(e, :reliability, 0.5)
          }
        end)

      contradictory_count = Enum.count(evidence, &(Map.get(&1, :direction) == "contradictory"))
      negative_count = Enum.count(evidence, &(Map.get(&1, :direction) == "negative"))
      positive_count = Enum.count(evidence, &(Map.get(&1, :direction) == "positive"))
      total = length(evidence)

      contradiction_density =
        if total > 0 do
          conflict =
            if positive_count > 0 and negative_count > 0, do: min(positive_count, negative_count) / total, else: 0.0

          (contradictory_count / total + conflict) / 2.0
        else
          0.0
        end

      # Build a Nabla-compatible hypothesis struct
      hypothesis = %{
        supporting_signals: signals,
        contradiction_density: Float.round(contradiction_density, 3)
      }

      try do
        confidence = PrismaticNabla.Confidence.calculate(hypothesis)

        {:ok,
         %{
           level: confidence.level,
           score: confidence.score,
           factors: confidence.factors,
           boundaries: confidence.boundaries,
           source: :nabla
         }}
      rescue
        e in [RuntimeError, UndefinedFunctionError, FunctionClauseError, ArgumentError] ->
          Logger.warning("Nabla confidence computation failed: #{inspect(e)}")
          {:error, :nabla_unavailable}
      end
    end
  end

  # ==========================================================================
  # Intelligence Strategy Integration
  # ==========================================================================

  @doc """
  Runs the PrismaticIntelligence competing hypotheses strategy.

  Converts decision engine hypotheses and evidence into Intelligence types,
  runs the ACH (Analysis of Competing Hypotheses) strategy, and returns
  the intelligence decision result alongside the standard scorecard.

  This provides a second opinion using a different analytical methodology.
  """
  @spec run_intelligence_strategy(Ecto.UUID.t(), atom()) :: {:ok, map()} | {:error, term()}
  def run_intelligence_strategy(decision_case_id, strategy \\ :competing_hypotheses) do
    dc = get_case(decision_case_id)

    if dc == nil do
      {:error, :case_not_found}
    else
      hypotheses = dc.hypotheses
      evidence = dc.evidence_items

      if hypotheses == [] or evidence == [] do
        {:error, :insufficient_data}
      else
        # Convert to Intelligence types
        intel_hypotheses =
          Enum.map(hypotheses, fn h ->
            PrismaticIntelligence.Types.Hypothesis.new(h.label,
              confidence: h.posterior_confidence || h.prior_confidence,
              source: :decision_engine,
              metadata: %{
                "category" => h.category,
                "decision_case_id" => decision_case_id
              }
            )
          end)

        intel_evidence =
          Enum.map(evidence, fn e ->
            %{
              id: e.id || Ecto.UUID.generate(),
              type: String.to_existing_atom(e.category),
              content: e.title,
              weight: e.reliability,
              source: e.source_type || "manual",
              timestamp: e.inserted_at || DateTime.utc_now()
            }
          end)

        try do
          case PrismaticIntelligence.Decision.Coordinator.decide(
                 dc.title,
                 intel_hypotheses,
                 intel_evidence,
                 strategy,
                 timeout: 30_000
               ) do
            {:ok, decision} ->
              {:ok,
               %{
                 selected_label: decision.selected && decision.selected.label,
                 confidence: decision.confidence,
                 strategy: decision.strategy,
                 status: decision.status,
                 reasoning_trace: decision.reasoning_trace,
                 evidence_summary: decision.evidence_summary,
                 duration_us: decision.duration_us
               }}

            {:error, reason} ->
              {:error, reason}
          end
        rescue
          e in [RuntimeError, UndefinedFunctionError, FunctionClauseError, ArgumentError] ->
            Logger.warning("Intelligence strategy failed: #{inspect(e)}")
            {:error, :intelligence_unavailable}
        end
      end
    end
  end

  # ==========================================================================
  # Envelope & Reconciliation Queries
  # ==========================================================================

  @doc """
  Lists all decision envelopes for a case, most recent first.

  ## Examples

      iex> envelopes = DecisionEngine.list_envelopes(case_id)
      iex> is_list(envelopes)
      true

  """
  @spec list_envelopes(Ecto.UUID.t()) :: [DecisionEnvelopeRecord.t()]
  def list_envelopes(case_id) do
    repo().all(
      from(e in DecisionEnvelopeRecord,
        where: e.case_id == ^case_id,
        order_by: [desc: e.inserted_at],
        limit: 100
      )
    )
  end

  @doc """
  Lists reconciliation reports for a case, most recent first.

  ## Examples

      iex> reports = DecisionEngine.list_reconciliations(case_id)
      iex> is_list(reports)
      true

  """
  @spec list_reconciliations(Ecto.UUID.t()) :: [ReconciliationReportRecord.t()]
  def list_reconciliations(case_id) do
    repo().all(
      from(r in ReconciliationReportRecord,
        where: r.case_id == ^case_id,
        order_by: [desc: r.inserted_at],
        limit: 100
      )
    )
  end

  # ==========================================================================
  # PubSub Broadcasting
  # ==========================================================================

  @decision_topic "dd:decisions"

  @doc """
  Returns the PubSub topic for a specific decision case.
  """
  @spec topic(Ecto.UUID.t()) :: String.t()
  def topic(decision_case_id), do: "#{@decision_topic}:#{decision_case_id}"

  @doc """
  Returns the global decision topic for list-level updates.
  """
  @spec global_topic() :: String.t()
  def global_topic, do: @decision_topic

  defp broadcast(decision_case_id, message) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, topic(decision_case_id), message)
    Phoenix.PubSub.broadcast(Prismatic.PubSub, @decision_topic, message)
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.warning("[DecisionEngine] Broadcast failed: #{Exception.message(e)}")
      :ok
  end

  # ==========================================================================
  # Private Helpers
  # ==========================================================================

  defp persist_envelope(%Envelope{} = envelope) do
    attrs = %{
      case_id: envelope.case_id,
      trace_id: envelope.trace_id,
      subject_id: envelope.subject_id,
      subject_type: envelope.subject_type,
      verdict: to_string(envelope.verdict),
      risk_score: envelope.risk_score,
      confidence: envelope.confidence,
      risk_level: to_string(envelope.risk_level),
      reasons: envelope.reasons || [],
      counter_evidence: envelope.counter_evidence || [],
      evidence_refs: Enum.reject(envelope.evidence_refs || [], &is_nil/1),
      uncertainty: serialize_map(envelope.uncertainty),
      hypotheses: envelope.hypotheses || [],
      explanation: envelope.explanation,
      policy_version: envelope.policy_version,
      pipeline_telemetry: envelope.pipeline_telemetry || %{}
    }

    %DecisionEnvelopeRecord{}
    |> DecisionEnvelopeRecord.changeset(attrs)
    |> repo().insert()
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, RuntimeError] ->
      Logger.warning("[DecisionEngine] Failed to persist envelope: #{inspect(e)}")
      {:error, e}
  end

  defp persist_reconciliation(%OutcomeRecord{} = outcome, report) do
    # Reconciliation module produces atom alignments that do NOT match the
    # schema's allowed string set. Normalize at the persistence boundary
    # rather than weakening either side.
    attrs = %{
      case_id: report.case_id,
      outcome_id: outcome.id,
      trace_id: Map.get(report, :trace_id),
      verdict_alignment: persistable_alignment(report.verdict_alignment),
      structural_alignment:
        report
        |> Map.get(:structural_alignment)
        |> persistable_alignment(),
      alignment_disagreement: Map.get(report, :alignment_disagreement?, false),
      score_delta: report.score_delta || 0.0,
      confidence_calibration: to_string(report.confidence_calibration),
      confidence_error: report.confidence_error || 0.0,
      evidence_analysis: report.evidence_analysis || %{},
      diagnostics: report.diagnostics || [],
      improvement_signals: report.improvement_signals || []
    }

    result =
      %ReconciliationReportRecord{}
      |> ReconciliationReportRecord.changeset(attrs)
      |> repo().insert()

    # Adaptive weight update: translate improvement_signals into a new
    # ScoringWeightProfile row. Best-effort — if this fails the
    # reconciliation itself still persists.
    with {:ok, %ReconciliationReportRecord{id: reconciliation_id}} <- result do
      _ = adaptive_weight_update(report, reconciliation_id)
    end

    result
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, RuntimeError] ->
      Logger.warning("[DecisionEngine] Failed to persist reconciliation: #{inspect(e)}")
      {:error, e}
  end

  @doc """
  Returns the currently active scoring weights for a profile, as the
  keyword list shape expected by `ScoringEngine.compute/2`.

  Reads the most recent `ScoringWeightProfile` row for `profile_name`.
  Falls back to `WeightUpdater.default_weights/0` if no row exists or
  the lookup fails.

  Intended as the primary entry point for the scoring pipeline to pick
  up adaptive weights automatically:

      scoring_opts = DecisionEngine.current_weights("default")
      Pipeline.run(case, evidence, hypotheses, scoring_opts: scoring_opts)

  ## Examples

      iex> opts = PrismaticDd.DecisionEngine.current_weights("nonexistent_profile")
      iex> is_list(opts) and Keyword.has_key?(opts, :legal_weight)
      true

  """
  @spec current_weights(String.t()) :: keyword()
  def current_weights(profile_name \\ "default") when is_binary(profile_name) do
    WeightUpdater.to_scoring_opts(load_current_weights_map(profile_name))
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, ArgumentError] ->
      Logger.warning(
        "[DecisionEngine] current_weights lookup failed for profile=#{profile_name} error=#{Exception.message(e)} — falling back to defaults"
      )

      WeightUpdater.to_scoring_opts(WeightUpdater.default_weights())
  end

  # Loads the raw weight map (atom-keyed) for a profile, falling back to
  # the canonical defaults if no row exists.
  defp load_current_weights_map(profile_name) do
    row =
      repo().one(
        from(p in ScoringWeightProfile,
          where: p.profile_name == ^profile_name,
          order_by: [desc: p.inserted_at],
          limit: 1
        )
      )

    case row do
      %ScoringWeightProfile{weights: weights} when is_map(weights) ->
        normalize_weight_keys(weights)

      _ ->
        WeightUpdater.default_weights()
    end
  end

  # JSONB round-trip gives us string keys; WeightUpdater wants atom keys.
  defp normalize_weight_keys(weights) do
    %{
      legal: fetch_weight(weights, "legal", :legal),
      financial: fetch_weight(weights, "financial", :financial),
      integrity: fetch_weight(weights, "integrity", :integrity),
      evidence: fetch_weight(weights, "evidence", :evidence)
    }
  end

  defp fetch_weight(weights, string_key, atom_key) do
    case Map.get(weights, string_key) do
      nil -> Map.get(weights, atom_key, 0.25)
      v when is_number(v) -> v * 1.0
      _ -> 0.25
    end
  end

  # Drives the adaptive weight update after a reconciliation is persisted.
  # Reads the current default profile, applies improvement_signals via the
  # pure WeightUpdater, and inserts a new profile row only if the signals
  # actually changed anything. Zero signals → no row (noise reduction).
  defp adaptive_weight_update(%{improvement_signals: signals} = report, reconciliation_id)
       when is_list(signals) and signals != [] do
    profile_name = "default"
    current = load_current_weights_map(profile_name)

    result = WeightUpdater.apply_signals(current, signals, 0.10)

    if result.changes == [] do
      # No dimension actually moved — skip the row to avoid history spam.
      :noop
    else
      attrs = %{
        profile_name: profile_name,
        weights: stringify_weight_keys(result.weights),
        source_reconciliation_id: reconciliation_id,
        learning_rate: 0.10,
        changes: Enum.map(result.changes, &stringify_change/1),
        reason:
          "Adaptive update from reconciliation #{inspect(reconciliation_id)} — alignment=#{inspect(Map.get(report, :verdict_alignment))}"
      }

      %ScoringWeightProfile{}
      |> ScoringWeightProfile.changeset(attrs)
      |> repo().insert()
      |> case do
        {:ok, _row} = ok ->
          :telemetry.execute(
            [:prismatic, :dd, :decision, :weights_updated],
            %{change_count: length(result.changes)},
            %{
              profile_name: profile_name,
              reconciliation_id: reconciliation_id,
              unmapped_count: length(result.unmapped_signals)
            }
          )

          Logger.info(
            "[DecisionEngine] Adaptive weights updated profile=#{profile_name} changes=#{length(result.changes)} reconciliation=#{inspect(reconciliation_id)}"
          )

          ok

        {:error, changeset} ->
          Logger.warning("[DecisionEngine] Adaptive weight update rejected by changeset: #{inspect(changeset.errors)}")

          {:error, changeset}
      end
    end
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, ArgumentError] ->
      Logger.warning("[DecisionEngine] Adaptive weight update failed: #{Exception.message(e)}")

      {:error, e}
  end

  defp adaptive_weight_update(_report, _reconciliation_id), do: :noop

  # JSONB wants string keys in the DB representation.
  defp stringify_weight_keys(weights) when is_map(weights) do
    Map.new(weights, fn {k, v} -> {to_string(k), v} end)
  end

  defp stringify_change(%{dimension: dim, before: b, after: a, delta: d, reason: r}) do
    %{
      "dimension" => to_string(dim),
      "before" => b,
      "after" => a,
      "delta" => d,
      "reason" => r
    }
  end

  defp stringify_change(other) when is_map(other), do: other

  # Maps Reconciliation verdict_alignment atoms to the canonical strings
  # accepted by ReconciliationReportRecord. Schema allows: aligned | misaligned
  # | partial | unknown. Module produces: :aligned | :partially_aligned |
  # :misaligned | :indeterminate.
  defp persistable_alignment(:aligned), do: "aligned"
  defp persistable_alignment(:partially_aligned), do: "partial"
  defp persistable_alignment(:misaligned), do: "misaligned"
  defp persistable_alignment(:indeterminate), do: "unknown"
  defp persistable_alignment(other) when is_binary(other), do: other

  defp persistable_alignment(other) do
    # An unknown alignment value reaching the persistence layer means a
    # new atom was added to Reconciliation.verdict_alignment without
    # updating this mapping. Emit telemetry so monitors catch the drift
    # before it accumulates as silent "unknown" rows.
    :telemetry.execute(
      [:prismatic, :dd, :decision, :alignment_taxonomy_drift],
      %{count: 1},
      %{value: inspect(other)}
    )

    "unknown"
  end

  # Converts tuple values in maps to lists for JSONB serialization.
  # Example: %{confidence_interval: {0.3, 0.8}} → %{confidence_interval: [0.3, 0.8]}
  defp serialize_map(%{} = map) do
    Map.new(map, fn
      {k, v} when is_tuple(v) -> {k, Tuple.to_list(v)}
      {k, %{} = v} -> {k, serialize_map(v)}
      {k, v} -> {k, v}
    end)
  end

  defp serialize_map(other), do: other

  defp import_findings_from_case(decision_case_id, case_id) do
    findings =
      repo().all(
        from(f in PrismaticDd.Schemas.FindingRecord,
          join: i in PrismaticDd.Schemas.InvestigationRecord,
          on: f.investigation_id == i.id,
          where: i.case_id == ^case_id,
          select: f,
          limit: 10_000
        )
      )

    results =
      Enum.map(findings, fn finding ->
        finding
        |> Map.from_struct()
        |> EvidenceItem.from_finding(decision_case_id)
        |> repo().insert()
      end)

    count = Enum.count(results, &match?({:ok, _}, &1))

    Logger.info("Imported #{count} findings as evidence for decision case #{decision_case_id}")
    {:ok, count}
  end
end
