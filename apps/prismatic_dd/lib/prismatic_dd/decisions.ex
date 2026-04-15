defmodule PrismaticDd.Decisions do
  @moduledoc """
  Context module for the generic Decision Core closed-loop pipeline.

  Provides the full decision lifecycle:

      create_decision_input/1
      → generate_hypotheses/1
      → evaluate_hypotheses/1
      → select_decision/1
      → attach_outcome/2
      → compute_calibration/1

  Or use `run_pipeline/1` for the full INPUT→DECISION flow in one call.

  ## Design Principles

  - Deterministic: same input + same calibration state → same decision
  - Traceable: every step persisted and inspectable
  - No LLM: pure algorithmic scoring
  - Closed-loop: outcomes feed back into calibration

  ## Examples

      # Full pipeline
      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Should we invest in Acme Corp?",
        problem_statement: "Evaluate investment opportunity...",
        structured_data: %{"revenue" => 1_000_000, "employees" => 50}
      })

      # Later, attach outcome
      {:ok, _} = Decisions.attach_outcome(trace.decision.id, %{
        outcome_label: "success",
        success_score: 0.85,
        measured_at: DateTime.utc_now()
      })

  """

  import Ecto.Query

  alias PrismaticDd.Core.CalibrationEvent
  alias PrismaticDd.Core.Calibrator
  alias PrismaticDd.Core.Decision
  alias PrismaticDd.Core.DecisionInput
  alias PrismaticDd.Core.Evaluation
  alias PrismaticDd.Core.Hypothesis
  alias PrismaticDd.Core.HypothesisGenerator
  alias PrismaticDd.Core.Outcome
  alias PrismaticDd.Core.Scorer

  require Logger

  defp repo, do: PrismaticDd.Repo.repo()

  # ============================================================================
  # Pipeline
  # ============================================================================

  @doc """
  Runs the full decision pipeline: input → hypotheses → evaluation → selection.

  Returns `{:ok, trace}` where trace contains:
  - `:input` - The created DecisionInput
  - `:hypotheses` - List of generated Hypothesis records
  - `:evaluations` - List of Evaluation records (one per hypothesis)
  - `:decision` - The selected Decision record
  - `:duration_us` - Pipeline duration in microseconds

  ## Options

  - `:profile` - Scoring profile name (default: `"default"`). Passed through
    to `evaluate_hypotheses/3` and `select_decision/4`.

  ## Examples

      {:ok, trace} = Decisions.run_pipeline(%{
        title: "Invest in X?",
        problem_statement: "Should we invest in X given current data?"
      })

      # With scoring profile
      {:ok, trace} = Decisions.run_pipeline(
        %{title: "Invest in X?", problem_statement: "..."},
        profile: "finance"
      )

  """
  @spec run_pipeline(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def run_pipeline(attrs, opts \\ []) do
    with :ok <- validate_pipeline_input(attrs) do
      run_pipeline_validated(attrs, opts)
    end
  end

  defp run_pipeline_validated(attrs, opts) do
    profile = Keyword.get(opts, :profile, "default")
    pipeline_start = System.monotonic_time(:microsecond)

    with {:ok, input} <- create_decision_input(attrs),
         {:ok, hypotheses} <- generate_hypotheses(input),
         {:ok, evaluations} <- evaluate_hypotheses(input, hypotheses, profile: profile),
         {:ok, decision} <- select_decision(input, hypotheses, evaluations, profile: profile) do
      duration_us = System.monotonic_time(:microsecond) - pipeline_start
      updated_input = repo().get(DecisionInput, input.id) || input

      :telemetry.execute(
        [:prismatic, :decision_core, :pipeline, :completed],
        %{duration_us: duration_us, hypothesis_count: length(hypotheses)},
        %{decision_input_id: input.id, engine_version: Scorer.engine_version()}
      )

      {:ok,
       %{
         input: updated_input,
         hypotheses: hypotheses,
         evaluations: evaluations,
         decision: decision,
         duration_us: duration_us
       }}
    end
  end

  @doc false
  @spec validate_pipeline_input(term()) :: :ok | {:error, atom()}
  defp validate_pipeline_input(attrs) do
    cond do
      not is_map(attrs) -> {:error, :invalid_input_type}
      byte_size(:erlang.term_to_binary(attrs)) > 10_000_000 -> {:error, :input_too_large}
      true -> :ok
    end
  end

  # ============================================================================
  # Decision Input
  # ============================================================================

  @doc """
  Creates a new decision input.

  ## Examples

      {:ok, input} = Decisions.create_decision_input(%{
        title: "Hire candidate?",
        problem_statement: "Should we hire this candidate?"
      })

  """
  @spec create_decision_input(map()) :: {:ok, DecisionInput.t()} | {:error, Ecto.Changeset.t()}
  def create_decision_input(attrs) do
    %DecisionInput{}
    |> DecisionInput.changeset(attrs)
    |> repo().insert()
    |> case do
      {:ok, input} = result ->
        :telemetry.execute(
          [:prismatic, :decision_core, :input, :created],
          %{},
          %{decision_input_id: input.id, source_type: input.source_type}
        )

        result

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Gets a decision input by ID.
  """
  @spec get_decision_input(Ecto.UUID.t()) :: DecisionInput.t() | nil
  def get_decision_input(id) do
    repo().get(DecisionInput, id)
  end

  @doc """
  Gets a decision input by ID, raises if not found.
  """
  @spec get_decision_input!(Ecto.UUID.t()) :: DecisionInput.t()
  def get_decision_input!(id) do
    repo().get!(DecisionInput, id)
  end

  # ============================================================================
  # Hypothesis Generation
  # ============================================================================

  @doc """
  Generates competing hypotheses for a decision input.

  Uses `HypothesisGenerator` for deterministic generation, then persists
  each hypothesis. Returns `{:ok, hypotheses}` with the persisted records.
  """
  @spec generate_hypotheses(DecisionInput.t()) ::
          {:ok, [Hypothesis.t()]} | {:error, term()}
  def generate_hypotheses(%DecisionInput{} = input) do
    input_map = %{
      title: input.title,
      problem_statement: input.problem_statement,
      structured_data: input.structured_data || %{},
      constraints: input.constraints || %{}
    }

    hypothesis_attrs = HypothesisGenerator.generate(input_map)

    results =
      Enum.map(hypothesis_attrs, fn attrs ->
        attrs
        |> Map.put(:decision_input_id, input.id)
        |> then(&(%Hypothesis{} |> Hypothesis.changeset(&1) |> repo().insert()))
      end)

    successes = results |> Enum.filter(&match?({:ok, _}, &1)) |> Enum.map(&elem(&1, 1))
    count = length(successes)

    if count >= 2 do
      :telemetry.execute(
        [:prismatic, :decision_core, :hypotheses, :generated],
        %{count: count},
        %{decision_input_id: input.id}
      )

      {:ok, successes}
    else
      {:error, :insufficient_hypotheses}
    end
  end

  # ============================================================================
  # Evaluation
  # ============================================================================

  @doc """
  Evaluates all hypotheses for a decision input.

  Computes confidence, uncertainty, and risk scores for each hypothesis.
  Uses historical calibration data to adjust confidence scores.

  ## Options

  - `:profile` - Scoring profile name (default: `"default"`). Passed to `Scorer.evaluate/3`.
  """
  @spec evaluate_hypotheses(DecisionInput.t(), [Hypothesis.t()], keyword()) ::
          {:ok, [Evaluation.t()]} | {:error, term()}
  def evaluate_hypotheses(%DecisionInput{} = input, hypotheses, opts \\ []) when is_list(hypotheses) do
    profile = Keyword.get(opts, :profile, "default")
    calibration_events = list_calibration_events()
    input_map = Map.from_struct(input)

    results =
      Enum.map(hypotheses, fn hypothesis ->
        hyp_map = Map.from_struct(hypothesis)
        cal_adj = Calibrator.adjustment(0.5, calibration_events)

        eval_attrs =
          Scorer.evaluate(hyp_map, input_map,
            calibration_adjustment: cal_adj,
            profile: profile
          )
          |> Map.put(:hypothesis_id, hypothesis.id)

        %Evaluation{} |> Evaluation.changeset(eval_attrs) |> repo().insert()
      end)

    successes = results |> Enum.filter(&match?({:ok, _}, &1)) |> Enum.map(&elem(&1, 1))

    :telemetry.execute(
      [:prismatic, :decision_core, :hypotheses, :evaluated],
      %{count: length(successes)},
      %{decision_input_id: input.id}
    )

    {:ok, successes}
  end

  # ============================================================================
  # Decision Selection
  # ============================================================================

  @doc """
  Selects the best hypothesis deterministically.

  Selection rule:
      decision_score = confidence - (risk × 0.4) - (uncertainty × 0.3)

  Tie-breakers:
  1. Lower risk_score
  2. Lower uncertainty_score
  3. Lower ordinal (via hypothesis)

  ## Options

  - `:profile` - Scoring profile name (default: `"default"`). Passed to
    `Scorer.decision_score/4`.
  """
  @spec select_decision(DecisionInput.t(), [Hypothesis.t()], [Evaluation.t()], keyword()) ::
          {:ok, Decision.t()} | {:error, term()}
  def select_decision(%DecisionInput{} = input, hypotheses, evaluations, opts \\ []) do
    profile = Keyword.get(opts, :profile, "default")

    # Build hypothesis lookup for ordinal tie-breaking
    hyp_map = Map.new(hypotheses, &{&1.id, &1})

    # Score each evaluation
    scored =
      evaluations
      |> Enum.map(fn eval ->
        score =
          Scorer.decision_score(
            eval.confidence_score,
            eval.risk_score,
            eval.uncertainty_score,
            profile: profile
          )

        hypothesis = Map.get(hyp_map, eval.hypothesis_id)
        ordinal = if hypothesis, do: hypothesis.ordinal, else: 999

        {eval, score, ordinal}
      end)
      |> Enum.sort_by(fn {eval, score, ordinal} ->
        {-score, eval.risk_score, eval.uncertainty_score, ordinal}
      end)

    case scored do
      [] ->
        {:error, :no_evaluations}

      [{best_eval, best_score, _ordinal} | _] ->
        hypothesis = Map.get(hyp_map, best_eval.hypothesis_id)
        stability = Scorer.analyze_decision_stability(best_score)

        rationale =
          "Selected hypothesis ##{hypothesis.ordinal} with decision_score=#{best_score}. " <>
            "Confidence=#{best_eval.confidence_score}, Risk=#{best_eval.risk_score}, " <>
            "Uncertainty=#{best_eval.uncertainty_score}. " <>
            "Stability=#{stability.stability_level}. " <>
            "#{length(scored)} hypotheses evaluated."

        trace = %{
          "all_scores" =>
            Enum.map(scored, fn {eval, score, ord} ->
              %{
                "hypothesis_ordinal" => ord,
                "hypothesis_id" => eval.hypothesis_id,
                "decision_score" => score,
                "confidence" => eval.confidence_score,
                "risk" => eval.risk_score,
                "uncertainty" => eval.uncertainty_score
              }
            end),
          "selection_rule" => "max(confidence - risk*0.4 - uncertainty*0.3)",
          "tie_breakers" => ["lower_risk", "lower_uncertainty", "lower_ordinal"],
          "stability" => %{
            "level" => to_string(stability.stability_level),
            "margin" => stability.margin,
            "flip_probability" => stability.flip_probability
          },
          "profile" => profile
        }

        fingerprint = Scorer.fingerprint(Map.from_struct(input), profile: profile)

        decision_attrs = %{
          decision_input_id: input.id,
          selected_hypothesis_id: best_eval.hypothesis_id,
          decision_score: best_score,
          confidence_score: best_eval.confidence_score,
          uncertainty_score: best_eval.uncertainty_score,
          risk_score: best_eval.risk_score,
          selection_rationale: rationale,
          reasoning_trace: trace,
          engine_version: Scorer.engine_version(),
          deterministic_fingerprint: fingerprint
        }

        %Decision{}
        |> Decision.changeset(decision_attrs)
        |> repo().insert()
        |> case do
          {:ok, decision} = result ->
            # Update input status
            input |> DecisionInput.changeset(%{status: "decided"}) |> repo().update()

            :telemetry.execute(
              [:prismatic, :decision_core, :decision, :selected],
              %{decision_score: best_score},
              %{
                decision_input_id: input.id,
                decision_id: decision.id,
                engine_version: Scorer.engine_version()
              }
            )

            result

          {:error, _} = error ->
            error
        end
    end
  end

  # ============================================================================
  # Outcome Recording
  # ============================================================================

  @doc """
  Attaches a real-world outcome to a decision.

  Automatically computes and persists a calibration event.

  ## Examples

      {:ok, %{outcome: outcome, calibration: calibration}} =
        Decisions.attach_outcome(decision_id, %{
          outcome_label: "success",
          success_score: 0.9,
          measured_at: DateTime.utc_now()
        })

  """
  @spec attach_outcome(Ecto.UUID.t(), map()) :: {:ok, map()} | {:error, term()}
  def attach_outcome(decision_id, attrs) do
    case repo().get(Decision, decision_id) do
      nil ->
        {:error, :decision_not_found}

      decision ->
        outcome_attrs = Map.put(attrs, :decision_id, decision_id)

        with {:ok, outcome} <- %Outcome{} |> Outcome.changeset(outcome_attrs) |> repo().insert(),
             {:ok, calibration} <- compute_calibration(decision, outcome) do
          mark_input_outcome_recorded(decision.decision_input_id)
          emit_outcome_telemetry(decision_id, outcome)
          {:ok, %{outcome: outcome, calibration: calibration}}
        end
    end
  end

  @spec mark_input_outcome_recorded(String.t() | nil) :: :ok
  defp mark_input_outcome_recorded(nil), do: :ok

  defp mark_input_outcome_recorded(input_id) do
    case repo().get(DecisionInput, input_id) do
      nil ->
        :ok

      input ->
        input |> DecisionInput.changeset(%{status: "outcome_recorded"}) |> repo().update()
        :ok
    end
  end

  @spec emit_outcome_telemetry(String.t(), map()) :: :ok
  defp emit_outcome_telemetry(decision_id, outcome) do
    :telemetry.execute(
      [:prismatic, :decision_core, :outcome, :recorded],
      %{success_score: outcome.success_score},
      %{decision_id: decision_id}
    )

    :ok
  end

  # ============================================================================
  # Calibration
  # ============================================================================

  @doc """
  Computes and persists a calibration event from a decision and outcome.
  """
  @spec compute_calibration(Decision.t(), Outcome.t()) ::
          {:ok, CalibrationEvent.t()} | {:error, term()}
  def compute_calibration(%Decision{} = decision, %Outcome{} = outcome) do
    event_attrs =
      Calibrator.compute_event(
        decision.confidence_score,
        outcome.success_score,
        decision.engine_version
      )
      |> Map.put(:decision_id, decision.id)

    %CalibrationEvent{}
    |> CalibrationEvent.changeset(event_attrs)
    |> repo().insert()
    |> case do
      {:ok, event} = result ->
        :telemetry.execute(
          [:prismatic, :decision_core, :calibration, :computed],
          %{
            calibration_delta: event.calibration_delta,
            absolute_error: event.absolute_error
          },
          %{decision_id: decision.id, bucket: event.bucket}
        )

        result

      {:error, _} = error ->
        error
    end
  end

  # ============================================================================
  # Query / Trace
  # ============================================================================

  @doc """
  Returns the full decision trace for a given decision input ID.

  Includes: input, hypotheses, evaluations, decision, outcome, calibration events.
  """
  @spec get_decision_trace(Ecto.UUID.t()) :: map() | nil
  def get_decision_trace(decision_input_id) do
    case repo().get(DecisionInput, decision_input_id) do
      nil ->
        nil

      input ->
        hypotheses =
          repo().all(
            from(h in Hypothesis,
              where: h.decision_input_id == ^decision_input_id,
              order_by: [asc: h.ordinal],
              preload: [:evaluation],
              limit: 100
            )
          )

        decision =
          repo().one(
            from(d in Decision,
              where: d.decision_input_id == ^decision_input_id,
              preload: [:outcome],
              limit: 1
            )
          )

        calibration_events =
          if decision do
            repo().all(
              from(c in CalibrationEvent,
                where: c.decision_id == ^decision.id,
                order_by: [desc: c.inserted_at],
                limit: 100
              )
            )
          else
            []
          end

        %{
          input: input,
          hypotheses: hypotheses,
          decision: decision,
          calibration_events: calibration_events
        }
    end
  end

  @doc """
  Gets a decision by ID with associations preloaded.
  """
  @spec get_decision!(Ecto.UUID.t()) :: Decision.t()
  def get_decision!(id) do
    Decision
    |> repo().get!(id)
    |> repo().preload([:decision_input, :selected_hypothesis, :outcome])
  end

  @doc """
  Lists decision inputs with optional filtering.
  """
  @spec list_decision_inputs(keyword()) :: [DecisionInput.t()]
  def list_decision_inputs(opts \\ []) do
    status = Keyword.get(opts, :status)
    limit = Keyword.get(opts, :limit, 50)

    query =
      from(di in DecisionInput,
        order_by: [desc: di.inserted_at],
        limit: ^limit
      )

    query =
      if status do
        from(di in query, where: di.status == ^status)
      else
        query
      end

    query
    |> repo().all()
    |> repo().preload([:decision])
  end

  @doc """
  Lists all calibration events, optionally filtered by model version.
  """
  @spec list_calibration_events(keyword()) :: [CalibrationEvent.t()]
  def list_calibration_events(opts \\ []) do
    version = Keyword.get(opts, :model_version)
    limit = Keyword.get(opts, :limit, 500)

    query =
      from(c in CalibrationEvent,
        order_by: [desc: c.inserted_at],
        limit: ^limit
      )

    query =
      if version do
        from(c in query, where: c.model_version == ^version)
      else
        query
      end

    repo().all(query)
  end

  @doc """
  Returns a calibration summary across all events.
  """
  @spec calibration_summary(keyword()) :: map()
  def calibration_summary(opts \\ []) do
    events =
      list_calibration_events(opts)
      |> Enum.map(&Map.from_struct/1)

    Calibrator.summary(events)
  end
end
