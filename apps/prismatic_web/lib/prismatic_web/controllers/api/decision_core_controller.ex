defmodule PrismaticWeb.API.DecisionCoreController do
  @moduledoc """
  REST API controller for the Decision Core closed-loop pipeline.

  Endpoints:

  - `POST /api/v1/decisions` - Submit decision, run full pipeline, return trace
  - `GET /api/v1/decisions/:id` - Get full decision trace
  - `POST /api/v1/decisions/:id/outcomes` - Attach outcome, trigger calibration
  - `GET /api/v1/decisions` - List decision inputs
  - `GET /api/v1/decisions/calibration` - Get calibration summary
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Schema
  alias PrismaticDd.Decisions
  alias PrismaticWeb.Schemas.DecisionCoreSchemas.CalibrationSummary
  alias PrismaticWeb.Schemas.DecisionCoreSchemas.DecisionListItem
  alias PrismaticWeb.Schemas.DecisionCoreSchemas.DecisionRequest
  alias PrismaticWeb.Schemas.DecisionCoreSchemas.DecisionTrace
  alias PrismaticWeb.Schemas.DecisionCoreSchemas.OutcomeRequest
  alias PrismaticWeb.Schemas.DecisionCoreSchemas.OutcomeResponse

  require Logger

  action_fallback PrismaticWeb.API.FallbackController

  operation(:create,
    summary: "Submit decision and run pipeline",
    description:
      "Accepts a decision input, generates hypotheses, evaluates them, selects a decision deterministically, and returns the full trace.",
    tags: ["Decisions"],
    request_body: {"Decision request", "application/json", DecisionRequest},
    responses: [
      created: {"Decision trace", "application/json", DecisionTrace},
      unprocessable_entity:
        {"Validation error", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}},
      bad_request:
        {"Invalid input", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  POST /api/v1/decisions

  Runs the full decision pipeline and returns the trace.
  """
  @spec create(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def create(conn, params) do
    attrs = %{
      title: params["title"],
      problem_statement: params["problem_statement"],
      context: params["context"],
      structured_data: params["structured_data"] || %{},
      constraints: params["constraints"] || %{},
      source_type: params["source_type"] || "api",
      submitted_by: params["submitted_by"],
      unstructured_data: params["unstructured_data"]
    }

    case Decisions.run_pipeline(attrs) do
      {:ok, trace} ->
        :telemetry.execute(
          [:prismatic, :decision_core, :api, :create],
          %{count: 1},
          %{decision_input_id: trace.input.id}
        )

        conn
        |> put_status(:created)
        |> json(%{data: serialize_trace(trace)})

      {:error, %Ecto.Changeset{} = changeset} ->
        {:error, changeset}

      {:error, reason} ->
        {:error, to_string(reason)}
    end
  end

  operation(:show,
    summary: "Get decision trace",
    description:
      "Returns full decision trace including input, hypotheses, evaluations, decision, outcome, and calibration events.",
    tags: ["Decisions"],
    parameters: [
      id: [in: :path, type: :string, description: "Decision input ID (UUID)", required: true]
    ],
    responses: [
      ok: {"Decision trace", "application/json", DecisionTrace},
      not_found: {"Not found", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  GET /api/v1/decisions/:id

  Returns the full decision trace including hypotheses, evaluations,
  decision, outcome, and calibration events.
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => id}) do
    case Decisions.get_decision_trace(id) do
      nil ->
        {:error, :not_found}

      trace ->
        :telemetry.execute(
          [:prismatic, :decision_core, :api, :show],
          %{count: 1},
          %{decision_input_id: trace.input.id}
        )

        conn
        |> put_status(:ok)
        |> json(%{data: serialize_full_trace(trace)})
    end
  end

  operation(:index,
    summary: "List decision inputs",
    description: "Lists decision inputs with optional status filter.",
    tags: ["Decisions"],
    parameters: [
      status: [
        in: :query,
        type: :string,
        description: "Filter by status (pending, processing, decided, outcome_recorded)",
        required: false
      ],
      limit: [
        in: :query,
        type: :integer,
        description: "Max results (default 50)",
        required: false
      ]
    ],
    responses: [
      ok:
        {"Decision list", "application/json",
         %Schema{
           type: :object,
           properties: %{data: %Schema{type: :array, items: DecisionListItem}}
         }}
    ]
  )

  @doc """
  GET /api/v1/decisions

  Lists decision inputs with optional status filter.
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    opts =
      []
      |> then(fn o -> if params["status"], do: [{:status, params["status"]} | o], else: o end)
      |> then(fn o -> if params["limit"], do: [{:limit, safe_to_integer(params["limit"], 50)} | o], else: o end)

    inputs = Decisions.list_decision_inputs(opts)

    conn
    |> put_status(:ok)
    |> json(%{
      data:
        Enum.map(inputs, fn input ->
          %{
            id: input.id,
            title: input.title,
            status: input.status,
            source_type: input.source_type,
            submitted_by: input.submitted_by,
            has_decision: input.decision != nil,
            inserted_at: input.inserted_at
          }
        end)
    })
  end

  operation(:record_outcome,
    summary: "Attach outcome to decision",
    description: "Records a real-world outcome for a decision and triggers calibration computation.",
    tags: ["Decisions"],
    parameters: [
      id: [in: :path, type: :string, description: "Decision input ID (UUID)", required: true]
    ],
    request_body: {"Outcome data", "application/json", OutcomeRequest},
    responses: [
      created: {"Outcome with calibration", "application/json", OutcomeResponse},
      not_found:
        {"Not found", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}},
      unprocessable_entity:
        {"Validation error", "application/json", %Schema{type: :object, properties: %{error: %Schema{type: :string}}}}
    ]
  )

  @doc """
  POST /api/v1/decisions/:id/outcomes

  Attaches an outcome to a decision and triggers calibration.
  """
  @spec record_outcome(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def record_outcome(conn, %{"id" => decision_input_id} = params) do
    # Find the decision for this input
    case Decisions.get_decision_trace(decision_input_id) do
      nil ->
        {:error, :not_found}

      %{decision: nil} ->
        {:error, "No decision has been made for this input yet"}

      %{decision: decision} ->
        measured_at = parse_datetime(params["measured_at"]) || DateTime.utc_now()

        attrs = %{
          outcome_label: params["outcome_label"],
          success_score: params["success_score"],
          outcome_value: params["outcome_value"],
          observed_facts: params["observed_facts"] || [],
          notes: params["notes"],
          measured_at: measured_at
        }

        case Decisions.attach_outcome(decision.id, attrs) do
          {:ok, %{outcome: outcome, calibration: calibration}} ->
            :telemetry.execute(
              [:prismatic, :decision_core, :api, :record_outcome],
              %{count: 1},
              %{decision_input_id: decision_input_id, decision_id: decision.id}
            )

            conn
            |> put_status(:created)
            |> json(%{
              data: %{
                outcome: serialize_outcome(outcome),
                calibration: serialize_calibration_event(calibration)
              }
            })

          {:error, %Ecto.Changeset{} = changeset} ->
            {:error, changeset}

          {:error, reason} ->
            {:error, to_string(reason)}
        end
    end
  end

  operation(:calibration,
    summary: "Get calibration summary",
    description: "Returns calibration metrics across all decisions with per-bucket breakdown.",
    tags: ["Decisions"],
    responses: [
      ok: {"Calibration summary", "application/json", CalibrationSummary}
    ]
  )

  @doc """
  GET /api/v1/decisions/calibration

  Returns the calibration summary across all decisions.
  """
  @spec calibration(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def calibration(conn, _params) do
    summary = Decisions.calibration_summary()

    conn
    |> put_status(:ok)
    |> json(%{data: summary})
  end

  # -- Serialization --

  defp serialize_trace(trace) do
    %{
      input: serialize_input(trace.input),
      hypotheses:
        Enum.map(trace.hypotheses, fn h ->
          %{
            id: h.id,
            ordinal: h.ordinal,
            claim: h.claim,
            reasoning_summary: h.reasoning_summary,
            assumptions: h.assumptions,
            supporting_signals: h.supporting_signals,
            contradictory_signals: h.contradictory_signals
          }
        end),
      evaluations:
        Enum.map(trace.evaluations, fn e ->
          %{
            id: e.id,
            hypothesis_id: e.hypothesis_id,
            confidence_score: e.confidence_score,
            uncertainty_score: e.uncertainty_score,
            risk_score: e.risk_score,
            missing_data: e.missing_data,
            risk_factors: e.risk_factors,
            evaluator_version: e.evaluator_version,
            evaluation_trace: e.evaluation_trace
          }
        end),
      decision: serialize_decision(trace.decision)
    }
  end

  defp serialize_full_trace(trace) do
    hypotheses =
      Enum.map(trace.hypotheses, fn h ->
        eval = h.evaluation

        %{
          id: h.id,
          ordinal: h.ordinal,
          claim: h.claim,
          reasoning_summary: h.reasoning_summary,
          assumptions: h.assumptions,
          supporting_signals: h.supporting_signals,
          contradictory_signals: h.contradictory_signals,
          evaluation:
            if eval do
              %{
                confidence_score: eval.confidence_score,
                uncertainty_score: eval.uncertainty_score,
                risk_score: eval.risk_score,
                missing_data: eval.missing_data,
                risk_factors: eval.risk_factors,
                evaluation_trace: eval.evaluation_trace
              }
            end
        }
      end)

    result = %{
      input: serialize_input(trace.input),
      hypotheses: hypotheses,
      decision: if(trace.decision, do: serialize_decision(trace.decision)),
      calibration_events: Enum.map(trace.calibration_events, &serialize_calibration_event/1)
    }

    if trace.decision && trace.decision.outcome do
      Map.put(result, :outcome, serialize_outcome(trace.decision.outcome))
    else
      result
    end
  end

  defp serialize_input(input) do
    %{
      id: input.id,
      title: input.title,
      problem_statement: input.problem_statement,
      context: input.context,
      structured_data: input.structured_data,
      constraints: input.constraints,
      source_type: input.source_type,
      submitted_by: input.submitted_by,
      status: input.status,
      inserted_at: input.inserted_at
    }
  end

  defp serialize_decision(decision) do
    %{
      id: decision.id,
      selected_hypothesis_id: decision.selected_hypothesis_id,
      decision_score: decision.decision_score,
      confidence_score: decision.confidence_score,
      uncertainty_score: decision.uncertainty_score,
      risk_score: decision.risk_score,
      selection_rationale: decision.selection_rationale,
      reasoning_trace: decision.reasoning_trace,
      engine_version: decision.engine_version,
      deterministic_fingerprint: decision.deterministic_fingerprint,
      inserted_at: decision.inserted_at
    }
  end

  defp serialize_outcome(outcome) do
    %{
      id: outcome.id,
      outcome_label: outcome.outcome_label,
      outcome_value: outcome.outcome_value,
      success_score: outcome.success_score,
      observed_facts: outcome.observed_facts,
      notes: outcome.notes,
      measured_at: outcome.measured_at
    }
  end

  defp serialize_calibration_event(event) do
    %{
      id: event.id,
      predicted_confidence: event.predicted_confidence,
      observed_success: event.observed_success,
      calibration_delta: event.calibration_delta,
      absolute_error: event.absolute_error,
      bucket: event.bucket,
      model_version: event.model_version,
      inserted_at: event.inserted_at
    }
  end

  defp safe_to_integer(val, default) when is_binary(val) do
    case Integer.parse(val) do
      {n, _} -> n
      :error -> default
    end
  end

  defp safe_to_integer(val, _default) when is_integer(val), do: val
  defp safe_to_integer(_, default), do: default

  defp parse_datetime(nil), do: nil

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end

  defp parse_datetime(_), do: nil
end
