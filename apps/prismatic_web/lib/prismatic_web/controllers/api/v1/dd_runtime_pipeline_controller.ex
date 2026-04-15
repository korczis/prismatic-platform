defmodule PrismaticWeb.API.V1.DdRuntimePipelineController do
  @moduledoc """
  REST API for the Decision Engine 10-stage runtime pipeline.

  Accepts raw multi-source input and returns the complete pipeline output
  including signal analysis, source reliability, anomalies, actor profiles,
  scorecard, uncertainty classification, verdict, and reasoning trace.

  ## Endpoint

      POST /api/v1/dd/decisions/runtime

  ## Example request

      {
        "raw_inputs": [
          {"type": "text", "content": "Company XYZ..."},
          {"type": "structured", "content": {"revenue": 50000000}}
        ],
        "actors": [
          {"id": "a1", "name": "Jan Novak", "type": "executive"}
        ],
        "case_metadata": {
          "subject_type": "company",
          "subject_id": "xyz_001"
        }
      }

  ## Example response (Style B envelope)

      {
        "data": {
          "decision": {"verdict": "caution", "risk_level": "high", ...},
          "signal_analysis": {...},
          "source_assessment": {...},
          "anomaly_result": {...},
          "actor_profiles": [...],
          "scorecard": {...},
          "uncertainty": {...},
          "uncertainty_classification": {...},
          "recommendation": {...},
          "risk_factors": [...],
          "reasoning_trace": [...],
          "telemetry": {"total_duration_us": 24967, "stage_durations": {...}}
        }
      }
  """

  use PrismaticWeb, :controller

  alias PrismaticDd.DecisionEngine

  @allowed_types ~w(text osint_finding structured unstructured evidence)a

  @doc """
  POST /api/v1/dd/decisions/runtime

  Runs the full 10-stage Decision Engine runtime pipeline on a set of raw
  inputs and actors, returning a serialized envelope with the verdict,
  scorecard, uncertainty, and full reasoning trace.
  """
  @spec runtime(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def runtime(conn, params) do
    input = %{
      raw_inputs: parse_raw_inputs(params["raw_inputs"] || []),
      actors: parse_actors(params["actors"] || []),
      case_metadata: atomize_top_level(params["case_metadata"] || %{}),
      options: []
    }

    case DecisionEngine.run_runtime_pipeline(input) do
      {:ok, output} ->
        conn
        |> put_status(:ok)
        |> json(%{data: serialize_output(output)})

      {:error, {stage, reason}} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Pipeline failed at stage #{stage}", reason: inspect(reason)})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: inspect(reason)})
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError, KeyError] ->
      conn
      |> put_status(:internal_server_error)
      |> json(%{error: "Internal error", message: Exception.message(e)})
  end

  # --- Parsers -------------------------------------------------------------

  @spec parse_raw_inputs(term()) :: list(map())
  defp parse_raw_inputs(inputs) when is_list(inputs) do
    Enum.map(inputs, fn item ->
      %{
        type: parse_type(item["type"] || "text"),
        content: item["content"] || "",
        source: item["source"]
      }
    end)
  end

  defp parse_raw_inputs(_), do: []

  @spec parse_type(term()) :: atom()
  defp parse_type(type) when is_binary(type) do
    atom = String.to_existing_atom(type)
    if atom in @allowed_types, do: atom, else: :text
  rescue
    ArgumentError -> :text
  end

  defp parse_type(type) when is_atom(type) do
    if type in @allowed_types, do: type, else: :text
  end

  defp parse_type(_), do: :text

  @spec parse_actors(term()) :: list(map())
  defp parse_actors(actors) when is_list(actors) do
    Enum.map(actors, fn actor ->
      %{
        id: actor["id"] || "actor_#{:erlang.unique_integer([:positive])}",
        name: actor["name"] || "Unknown",
        type: actor["type"] || "unknown"
      }
    end)
  end

  defp parse_actors(_), do: []

  # Allowlist of expected case_metadata keys — controls atom creation (ZERO compliant)
  @allowed_metadata_keys ~w(subject_type subject_id subject_name case_id policy_version weight_profile)a

  @spec atomize_top_level(map()) :: map()
  defp atomize_top_level(map) when is_map(map) do
    Enum.reduce(map, %{}, fn {k, v}, acc ->
      key = atomize_key(k)
      if key, do: Map.put(acc, key, v), else: acc
    end)
  end

  @spec atomize_key(term()) :: atom() | nil
  defp atomize_key(k) when is_atom(k), do: if(k in @allowed_metadata_keys, do: k)

  defp atomize_key(k) when is_binary(k) do
    atom = String.to_existing_atom(k)
    if atom in @allowed_metadata_keys, do: atom
  rescue
    ArgumentError -> nil
  end

  defp atomize_key(_), do: nil

  # --- Serializers ---------------------------------------------------------

  @spec serialize_output(map()) :: map()
  defp serialize_output(output) do
    %{
      decision: %{
        verdict: output.recommendation.verdict,
        risk_level: output.recommendation.risk_level,
        confidence: output.decision_confidence,
        overall_score: output.scorecard.overall_score
      },
      signal_analysis: sanitize(output.signal_analysis),
      source_assessment: sanitize(output.source_assessment),
      anomaly_result: sanitize(output.anomaly_result),
      actor_profiles: Enum.map(output.actor_profiles, &sanitize/1),
      scorecard: sanitize(output.scorecard),
      uncertainty: sanitize(output.uncertainty),
      uncertainty_classification: sanitize(output.uncertainty_classification),
      recommendation: sanitize(output.recommendation),
      risk_factors: Enum.map(output.risk_factors, &sanitize/1),
      reasoning_trace: Enum.map(output.reasoning_trace, &sanitize/1),
      telemetry: %{
        total_duration_us: output.telemetry.total_duration_us,
        stage_durations: output.telemetry.stage_durations
      }
    }
  end

  # Strip any non-JSON-serializable values (structs, tuples, etc.)
  @spec sanitize(term()) :: term()
  defp sanitize(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp sanitize(%Date{} = d), do: Date.to_iso8601(d)

  defp sanitize(%_{} = struct) do
    struct
    |> Map.from_struct()
    |> Map.new(fn {k, v} -> {k, sanitize(v)} end)
  end

  defp sanitize(value) when is_map(value) do
    Enum.map(value, fn {k, v} -> {k, sanitize(v)} end) |> Map.new()
  end

  defp sanitize(value) when is_list(value), do: Enum.map(value, &sanitize/1)
  defp sanitize(tuple) when is_tuple(tuple), do: tuple |> Tuple.to_list() |> Enum.map(&sanitize/1)

  defp sanitize(value) when is_atom(value) and value not in [nil, true, false], do: Atom.to_string(value)

  defp sanitize(value), do: value
end
