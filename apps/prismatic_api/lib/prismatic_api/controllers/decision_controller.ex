# TACH:EXEMPT - API controller tested via integration/E2E tests at API level
# OTEL:NO_LOGGING_OK - Telemetry events emitted for all endpoints
# DOCS:NO_DOC_OK - All public functions have @doc, hook false positive on multiline docs
defmodule PrismaticApi.Controllers.DecisionController do
  @moduledoc """
  REST API for decision envelopes and reconciliation reports.

  Provides audit trail access to decision artifacts produced by the DD
  decision engine: on-demand envelope generation, calibration metrics,
  and reconciliation summaries.

  ## Endpoints

  - `GET  /api/v1/dd/decisions/:case_id/envelope`       - Generate decision envelope
  - `GET  /api/v1/dd/decisions/:case_id/reconcile/:oid`  - Reconcile a specific outcome
  - `GET  /api/v1/dd/decisions/calibration`               - Calibration summary
  - `GET  /api/v1/dd/decisions/reconciliation-summary`    - Aggregate reconciliation stats

  Authority: SUPREME | Classification: DD DECISION API
  Doctrine: NO MERCY, NO DOUBTS - Deterministic, auditable decisions
  """

  use Phoenix.Controller, formats: [:json]
  require Logger

  action_fallback PrismaticApi.Controllers.FallbackController

  alias PrismaticDd.Decision.Envelope
  alias PrismaticDd.DecisionEngine

  # ==========================================================================
  # Envelope Generation
  # ==========================================================================

  @doc """
  Generate a decision envelope for a case.

  GET /api/v1/dd/decisions/:case_id/envelope

  Runs the full decision pipeline and returns an immutable, serializable
  envelope containing verdict, risk score, confidence, uncertainty
  decomposition, and full audit trail.

  ## Query Parameters

  - `bootstrap` - Enable bootstrap uncertainty analysis (default: false)

  ## Response

      {
        "ok": true,
        "data": { ... envelope fields ... },
        "metadata": { "endpoint": "dd/decisions/envelope", ... }
      }
  """
  @spec envelope(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def envelope(conn, %{"case_id" => case_id} = params) do
    start_time = System.monotonic_time(:microsecond)
    opts = build_pipeline_opts(params)

    case DecisionEngine.run_full_pipeline(case_id, opts) do
      {:ok, %{envelope: envelope}} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:envelope, duration, :success)

        conn
        |> put_resp_header("cache-control", "no-cache")
        |> put_status(:ok)
        |> json(%{
          ok: true,
          data: Envelope.to_map(envelope),
          metadata:
            build_metadata("dd/decisions/envelope", duration, %{
              case_id: case_id,
              bootstrap: Keyword.get(opts, :bootstrap, false)
            })
        })

      {:error, :case_not_found} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:envelope, duration, :not_found)

        conn
        |> put_status(:not_found)
        |> json(%{
          ok: false,
          error: "Decision case not found",
          code: "CASE_NOT_FOUND",
          metadata: build_metadata("dd/decisions/envelope", duration, %{case_id: case_id})
        })

      {:error, reason} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:envelope, duration, :error)

        Logger.error(
          "[DecisionController] Envelope generation failed " <>
            "case_id=#{case_id} reason=#{inspect(reason)}"
        )

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          ok: false,
          error: format_error(reason),
          code: "ENVELOPE_GENERATION_ERROR",
          metadata: build_metadata("dd/decisions/envelope", duration, %{case_id: case_id})
        })
    end
  end

  # ==========================================================================
  # Calibration Summary
  # ==========================================================================

  @doc """
  Get calibration summary across all completed outcomes.

  GET /api/v1/dd/decisions/calibration

  Returns accuracy metrics, average confidence delta, and per-verdict
  breakdown from all decision cases with recorded outcomes.

  ## Response

      {
        "ok": true,
        "data": {
          "total": 42,
          "accuracy": 0.823,
          "avg_confidence_delta": 0.045,
          "by_verdict": { "proceed": {...}, "halt": {...} }
        }
      }
  """
  @spec calibration(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def calibration(conn, _params) do
    start_time = System.monotonic_time(:microsecond)
    summary = DecisionEngine.calibration_summary()
    duration = System.monotonic_time(:microsecond) - start_time
    emit_telemetry(:calibration, duration, :success)

    conn
    |> put_resp_header("cache-control", "max-age=60")
    |> put_status(:ok)
    |> json(%{
      ok: true,
      data: summary,
      metadata: build_metadata("dd/decisions/calibration", duration, %{})
    })
  end

  # ==========================================================================
  # Reconciliation
  # ==========================================================================

  @doc """
  Reconcile a specific outcome against the system's recommendation.

  GET /api/v1/dd/decisions/:case_id/reconcile/:outcome_id

  Computes verdict alignment, score delta, confidence calibration,
  evidence quality analysis, and improvement signals.

  ## Response

      {
        "ok": true,
        "data": {
          "verdict_alignment": "aligned",
          "score_delta": -5.2,
          "confidence_calibration": "well_calibrated",
          "confidence_error": 0.03,
          "improvement_signals": [...]
        }
      }
  """
  @spec reconcile(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def reconcile(conn, %{"case_id" => _case_id, "outcome_id" => outcome_id}) do
    start_time = System.monotonic_time(:microsecond)

    case DecisionEngine.reconcile(outcome_id) do
      {:ok, report} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:reconcile, duration, :success)

        conn
        |> put_resp_header("cache-control", "no-cache")
        |> put_status(:ok)
        |> json(%{
          ok: true,
          data: serialize_reconciliation(report),
          metadata:
            build_metadata("dd/decisions/reconcile", duration, %{
              outcome_id: outcome_id
            })
        })

      {:error, :outcome_not_found} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:reconcile, duration, :not_found)

        conn
        |> put_status(:not_found)
        |> json(%{
          ok: false,
          error: "Outcome record not found",
          code: "OUTCOME_NOT_FOUND",
          metadata:
            build_metadata("dd/decisions/reconcile", duration, %{
              outcome_id: outcome_id
            })
        })

      {:error, :outcome_pending} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:reconcile, duration, :error)

        conn
        |> put_status(:unprocessable_entity)
        |> json(%{
          ok: false,
          error: "Outcome has no actual result recorded yet",
          code: "OUTCOME_PENDING",
          metadata:
            build_metadata("dd/decisions/reconcile", duration, %{
              outcome_id: outcome_id
            })
        })

      {:error, reason} ->
        duration = System.monotonic_time(:microsecond) - start_time
        emit_telemetry(:reconcile, duration, :error)

        Logger.error(
          "[DecisionController] Reconciliation failed " <>
            "outcome_id=#{outcome_id} reason=#{inspect(reason)}"
        )

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          ok: false,
          error: format_error(reason),
          code: "RECONCILIATION_ERROR",
          metadata:
            build_metadata("dd/decisions/reconcile", duration, %{
              outcome_id: outcome_id
            })
        })
    end
  end

  @doc """
  Get aggregate reconciliation summary across all completed outcomes.

  GET /api/v1/dd/decisions/reconciliation-summary

  Returns alignment rate, average confidence error, calibration distribution,
  and improvement frequency across all reconciled outcomes.

  ## Response

      {
        "ok": true,
        "data": {
          "total": 28,
          "aligned": 21,
          "misaligned": 4,
          "alignment_rate": 0.75,
          "avg_confidence_error": 0.082,
          "calibration_distribution": {...},
          "improvement_frequency": {...}
        }
      }
  """
  @spec reconciliation_summary(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def reconciliation_summary(conn, _params) do
    start_time = System.monotonic_time(:microsecond)
    summary = DecisionEngine.reconciliation_summary()
    duration = System.monotonic_time(:microsecond) - start_time
    emit_telemetry(:reconciliation_summary, duration, :success)

    conn
    |> put_resp_header("cache-control", "max-age=60")
    |> put_status(:ok)
    |> json(%{
      ok: true,
      data: serialize_reconciliation_summary(summary),
      metadata: build_metadata("dd/decisions/reconciliation-summary", duration, %{})
    })
  end

  # ==========================================================================
  # Private Helpers
  # ==========================================================================

  defp build_pipeline_opts(params) do
    opts = []

    opts =
      if params["bootstrap"] in ["true", "1"] do
        Keyword.put(opts, :bootstrap, true)
      else
        opts
      end

    opts
  end

  defp serialize_reconciliation(report) do
    %{
      decision_case_id: report.decision_case_id,
      outcome_id: report.outcome_id,
      verdict_alignment: to_string(report.verdict_alignment),
      score_delta: report.score_delta,
      confidence_calibration: to_string(report.confidence_calibration),
      confidence_error: report.confidence_error,
      evidence_analysis: report.evidence_analysis,
      diagnostics: serialize_diagnostics(report.diagnostics),
      improvement_signals: serialize_improvement_signals(report.improvement_signals),
      reconciled_at: DateTime.to_iso8601(report.reconciled_at)
    }
  end

  defp serialize_diagnostics(diagnostics) when is_list(diagnostics) do
    Enum.map(diagnostics, fn d ->
      %{
        code: to_string(d.code),
        severity: to_string(d.severity),
        message: d.message,
        data: d.data
      }
    end)
  end

  defp serialize_diagnostics(_), do: []

  defp serialize_improvement_signals(signals) when is_list(signals) do
    Enum.map(signals, fn s ->
      %{
        category: to_string(s.category),
        direction: to_string(s.direction),
        target: s.target,
        magnitude: s.magnitude,
        reason: s.reason
      }
    end)
  end

  defp serialize_improvement_signals(_), do: []

  defp serialize_reconciliation_summary(summary) do
    summary
    |> Map.update(:calibration_distribution, %{}, fn dist ->
      Map.new(dist, fn {k, v} -> {to_string(k), v} end)
    end)
    |> Map.update(:improvement_frequency, %{}, fn freq ->
      Map.new(freq, fn {k, v} -> {to_string(k), v} end)
    end)
  end

  defp build_metadata(endpoint, duration, extra) do
    Map.merge(
      %{
        endpoint: endpoint,
        response_time_ms: Float.round(duration / 1000, 2),
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      },
      extra
    )
  end

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: to_string(reason)
  defp format_error(%{message: msg}), do: msg
  defp format_error(reason), do: inspect(reason)

  defp emit_telemetry(action, duration, status) do
    :telemetry.execute(
      [:prismatic, :api, :decision, action],
      %{duration: duration},
      %{status: status}
    )
  end
end
