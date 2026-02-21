defmodule AppAiDriftWeb.DriftController do
  @moduledoc """
  Drift detection API controller
  """

  use AppAiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AppAiDriftWeb.Schemas.{DriftApi, Common}
  alias AppAiDriftWeb.Utils.MultipleComparisons
  alias AppAiDrift.Detection.DriftDetector
  alias AppAiDrift.Storage.{EventStore, DriftDetectionStore, BaselineStore}

  tags(["Drift Detection"])

  operation(:analyze,
    summary: "Analyze drift",
    request_body: {"Drift analysis request", "application/json", DriftApi.DriftAnalysisRequest},
    responses: [
      ok: {"Drift analysis response", "application/json", DriftApi.DriftAnalysisResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  operation(:detect,
    summary: "Stateless drift detection",
    request_body:
      {"Stateless drift detection request", "application/json",
       DriftApi.StatelessDetectionRequest},
    responses: [
      ok: {"Drift detection result", "application/json", DriftApi.StatelessDetectionResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  POST /api/v1/drift/analyze
  Analyze drift for given system
  """
  def analyze(conn, params) do
    IO.puts("\n=== analyze ENTRY ===")
    IO.inspect(params, label: "params")

    with {:ok, validated_params} <-
           (
             result = validate_analyze_params(params)
             IO.inspect(result, label: "validate_analyze_params")
             result
           ),
         {:ok, events} <-
           (
             result = fetch_events_for_analysis(validated_params)
             IO.inspect(result, label: "fetch_events_for_analysis")
             result
           ),
         {:ok, baseline} <-
           (
             result = ensure_baseline(validated_params)
             IO.inspect(result, label: "ensure_baseline")
             result
           ),
         {:ok, detection_result} <-
           (
             result = perform_drift_detection(events, baseline, validated_params)
             IO.inspect(result, label: "perform_drift_detection")
             result
           ) do
      # Format response according to OpenAPI spec
      response = %{
        detection: %{
          id: Map.get(detection_result, :detection_id, Ecto.UUID.generate()),
          system_id: validated_params.system_id,
          tenant_id: validated_params.tenant_id,
          detected: detection_result.drift_detected,
          magnitude: detection_result.confidence,
          confidence: detection_result.confidence,
          algorithm: to_string(detection_result.drift_type),
          detected_at: DateTime.to_iso8601(detection_result.timestamp)
        },
        recommendations: generate_recommendations(detection_result)
      }

      json(conn, response)
    else
      {:error, :no_baseline} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "No baseline available for system. Please establish a baseline first."})

      {:error, :insufficient_data} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: "Insufficient data for drift analysis. Minimum 100 events required."})

      {:error, {:db_unavailable, reason}} ->
        # Database unavailable - return 503 per ARCHER SUPREME Phase A requirements
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          error: %{
            code: "service_unavailable",
            message: "Database service is temporarily unavailable: #{reason}"
          }
        })

      {:error, {:internal_error, reason}} ->
        # Programming/logic error - return 500
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            code: "internal_error",
            message: "Internal system error: #{reason}"
          }
        })

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: format_error(reason)})
    end
  end

  @doc """
  POST /api/v1/drift/detect
  Stateless drift detection accepting baseline and current values directly
  """
  def detect(conn, params) do
    IO.puts("\n=== detect ENTRY ===")
    IO.inspect(params, label: "params")

    with {:ok, validated_params} <- validate_detect_params(params),
         {:ok, detection_result} <- perform_stateless_detection(validated_params) do
      response = %{
        detection: %{
          detected: detection_result.drift_detected,
          confidence: detection_result.confidence,
          magnitude: detection_result.confidence,
          combined_p_value: Map.get(detection_result, :combined_p_value, 1.0),
          algorithm: to_string(detection_result.drift_type),
          details: %{
            baseline_size: length(validated_params.baseline_values),
            current_size: length(validated_params.current_values),
            algorithms: detection_result.algorithms_used,
            metrics: detection_result.metrics
          }
        }
      }

      json(conn, response)
    else
      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: format_error(reason)})
    end
  end

  defp validate_detect_params(params) do
    required_fields = ["baseline_values", "current_values"]

    if Enum.all?(required_fields, &Map.has_key?(params, &1)) do
      baseline_values = params["baseline_values"]
      current_values = params["current_values"]

      cond do
        not is_list(baseline_values) ->
          {:error, "baseline_values must be an array"}

        length(baseline_values) == 0 ->
          {:error, "baseline_values array is empty - minimum 3 values required"}

        length(baseline_values) < 3 ->
          {:error, "baseline_values has insufficient length - minimum 3 values required"}

        not is_list(current_values) ->
          {:error, "current_values must be an array"}

        length(current_values) == 0 ->
          {:error, "current_values array is empty - minimum 3 values required"}

        length(current_values) < 3 ->
          {:error, "current_values has insufficient length - minimum 3 values required"}

        not Enum.all?(baseline_values, &is_number/1) ->
          {:error, "baseline_values must contain only numeric values"}

        not Enum.all?(current_values, &is_number/1) ->
          {:error, "current_values must contain only numeric values"}

        true ->
          {:ok,
           %{
             baseline_values: Enum.map(baseline_values, &(&1 * 1.0)) |> Enum.sort(),
             current_values: Enum.map(current_values, &(&1 * 1.0)) |> Enum.sort(),
             significance_level: Map.get(params, "significance_level", 0.05),
             algorithms: parse_algorithms(params["algorithms"]),
             profile: parse_profile(params["profile"])
           }}
      end
    else
      {:error, :missing_required_fields}
    end
  end

  defp parse_algorithms(nil), do: [:ks_test, :anderson_darling, :cramer_von_mises]

  defp parse_algorithms(algorithms) when is_list(algorithms) do
    # Whitelist mapping - NO ATOM CREATION to prevent atom table exhaustion
    allowed = %{
      "ks_test" => :ks_test,
      "kolmogorov_smirnov" => :ks_test,
      "anderson_darling" => :anderson_darling,
      "cramer_von_mises" => :cramer_von_mises,
      "psi" => :psi,
      "js_divergence" => :js_divergence
    }

    Enum.flat_map(algorithms, fn algo_str ->
      case Map.fetch(allowed, algo_str) do
        {:ok, atom} -> [atom]
        :error -> []
      end
    end)
  end

  defp parse_algorithms(_), do: [:ks_test, :anderson_darling, :cramer_von_mises]

  # Parse statistical profile for multiple comparison correction.
  # Defaults to 'balanced' profile for enterprise usage.
  defp parse_profile(nil), do: :balanced
  defp parse_profile("balanced"), do: :balanced
  defp parse_profile("strict"), do: :strict
  defp parse_profile("lenient"), do: :lenient
  # Unknown profiles default to balanced
  defp parse_profile(_), do: :balanced

  defp perform_stateless_detection(params) do
    # Create config for detection
    config = %{
      algorithms: params.algorithms,
      significance_level: params.significance_level,
      profile: params.profile,
      min_samples: 10
    }

    # Create mock baseline structure for compatibility
    _baseline = %{
      distribution: %{"values" => params.baseline_values},
      statistics: %{
        "mean" => Enum.sum(params.baseline_values) / length(params.baseline_values),
        "std" => calculate_std(params.baseline_values)
      }
    }

    # Run detection algorithms directly
    detection_results =
      Enum.map(config.algorithms, fn algorithm ->
        result =
          run_detection_algorithm(
            algorithm,
            params.current_values,
            params.baseline_values,
            config
          )

        {algorithm, result}
      end)

    # Aggregate results
    aggregate_detection_results(detection_results, config)
  end

  defp calculate_std(values) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.sum(Enum.map(values, fn x -> (x - mean) * (x - mean) end)) / length(values)
    :math.sqrt(variance)
  end

  defp run_detection_algorithm(:ks_test, current_values, baseline_values, config) do
    alias AppAiDrift.Statistics.KolmogorovSmirnov

    case KolmogorovSmirnov.test(baseline_values, current_values,
           significance_level: config.significance_level
         ) do
      {:ok, result} ->
        %{
          score: result.statistic,
          drift: result.drift_detected,
          p_value: result.p_value,
          confidence: 1.0 - result.p_value
        }

      {:error, _reason} ->
        %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
    end
  end

  defp run_detection_algorithm(:anderson_darling, current_values, baseline_values, config) do
    alias AppAiDrift.Statistics.AndersonDarling

    case AndersonDarling.test(baseline_values, current_values,
           significance_level: config.significance_level
         ) do
      {:ok, result} ->
        %{
          score: result.statistic,
          drift: result.drift_detected,
          p_value: result.p_value,
          confidence: 1.0 - result.p_value
        }

      {:error, _reason} ->
        %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
    end
  end

  defp run_detection_algorithm(:cramer_von_mises, current_values, baseline_values, config) do
    alias AppAiDrift.Statistics.CramerVonMises

    case CramerVonMises.test(baseline_values, current_values,
           significance_level: config.significance_level
         ) do
      {:ok, result} ->
        %{
          score: result.statistic,
          drift: result.drift_detected,
          p_value: result.p_value,
          confidence: 1.0 - result.p_value
        }

      {:error, _reason} ->
        %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
    end
  end

  defp run_detection_algorithm(algorithm, _current_values, _baseline_values, _config) do
    # Fallback for unsupported algorithms
    IO.puts("Warning: Unsupported algorithm #{algorithm}")
    %{score: 0.0, drift: false, p_value: 1.0, confidence: 0.0}
  end

  defp aggregate_detection_results(detection_results, config) do
    # Extract algorithm results
    algorithms_used = Enum.map(detection_results, fn {alg, _} -> alg end)
    profile = Map.get(config, :profile, :balanced)

    # Extract p-values for multiple comparison correction
    p_value_pairs =
      Enum.map(detection_results, fn {alg, result} ->
        p_value = Map.get(result, :p_value, 1.0)
        {alg, p_value}
      end)

    # Apply multiple comparison correction based on profile
    correction_result = MultipleComparisons.correct_by_profile(p_value_pairs, profile)

    # Build adjusted results map with both raw and adjusted p-values
    adjusted_metrics =
      Enum.reduce(correction_result.adjusted_results, %{}, fn adj_result, acc ->
        algorithm = adj_result.algorithm

        # Find original raw result
        {^algorithm, raw_result} =
          Enum.find(detection_results, fn {alg, _} -> alg == algorithm end)

        # Merge raw result with adjusted information
        enhanced_result =
          Map.merge(raw_result, %{
            p_value_adjusted: adj_result.p_value_adjusted,
            threshold: adj_result.threshold,
            # Use adjusted significance
            drift: adj_result.significant,
            # Preserve raw drift flag
            drift_raw: Map.get(raw_result, :drift, false)
          })

        Map.put(acc, algorithm, enhanced_result)
      end)

    # Overall drift detection based on adjusted results (FWER controlled)
    drift_detected = correction_result.overall_significant

    # Calculate confidence metrics
    confidences =
      Enum.map(detection_results, fn {_, result} ->
        Map.get(result, :confidence, 0.0)
      end)

    avg_confidence =
      case confidences do
        [] -> 0.0
        _ -> Enum.sum(confidences) / length(confidences)
      end

    # Determine primary algorithm among significant ones (post-correction)
    primary_algorithm =
      if drift_detected do
        # Find algorithm with highest confidence among significant (adjusted) results
        significant_algorithms =
          correction_result.adjusted_results
          |> Enum.filter(fn adj_result -> adj_result.significant end)

        case significant_algorithms do
          [] ->
            :none

          _ ->
            significant_algorithms
            |> Enum.max_by(fn adj_result ->
              {_, raw_result} =
                Enum.find(detection_results, fn {alg, _} -> alg == adj_result.algorithm end)

              Map.get(raw_result, :confidence, 0.0)
            end)
            |> Map.get(:algorithm)
        end
      else
        :none
      end

    {:ok,
     %{
       drift_detected: drift_detected,
       drift_type: primary_algorithm,
       confidence: avg_confidence,
       algorithms_used: algorithms_used,
       metrics: adjusted_metrics,
       # Additional metadata for debugging and transparency
       multiple_comparison: %{
         profile: profile,
         method: correction_result.method,
         alpha: correction_result.alpha,
         overall_significant: correction_result.overall_significant
       }
     }}
  end

  defp validate_analyze_params(params) do
    required_fields = ["system_id", "tenant_id"]

    if Enum.all?(required_fields, &Map.has_key?(params, &1)) do
      {:ok,
       %{
         system_id: params["system_id"],
         tenant_id: params["tenant_id"],
         algorithm: params["algorithm"] || "auto",
         start_time: parse_time(params["start_time"]),
         end_time: parse_time(params["end_time"]) || DateTime.utc_now(),
         min_confidence: Map.get(params, "min_confidence", 0.0)
       }}
    else
      {:error, :missing_required_fields}
    end
  end

  defp fetch_events_for_analysis(%{
         tenant_id: tenant_id,
         start_time: start_time,
         end_time: end_time
       }) do
    # Default to last 24 hours if no start_time specified
    actual_start = start_time || DateTime.add(end_time, -24 * 3600, :second)

    case EventStore.get_events(tenant_id, actual_start, end_time, limit: 1000) do
      {:ok, events} when length(events) >= 100 ->
        {:ok, events}

      {:ok, _events} ->
        {:error, :insufficient_data}

      error ->
        error
    end
  end

  defp ensure_baseline(%{system_id: system_id, tenant_id: tenant_id}) do
    # Check if active baseline exists for this specific system
    IO.puts("\n=== ensure_baseline DEBUG ===")
    IO.inspect(tenant_id, label: "tenant_id")
    IO.inspect(system_id, label: "system_id")

    result = BaselineStore.get_active_baseline(tenant_id, system_id)
    IO.inspect(result, label: "BaselineStore.get_active_baseline result")

    case result do
      {:ok, nil} ->
        IO.puts("❌ Baseline not found - returning :no_baseline error")
        {:error, :no_baseline}

      {:ok, baseline} ->
        IO.puts("✅ Baseline found!")
        IO.inspect(baseline.id, label: "baseline.id")
        {:ok, baseline}

      error ->
        IO.inspect(error, label: "ERROR from BaselineStore")
        error
    end
  end

  defp perform_drift_detection(events, baseline, %{system_id: system_id, tenant_id: tenant_id}) do
    # Load pre-computed baseline into DriftDetector's in-memory state
    baseline_map = %{
      mean: baseline.statistics["mean"],
      std: baseline.statistics["std"],
      distribution: baseline.distribution,
      computed_at: baseline.computed_at,
      sample_size: baseline.sample_size
    }

    :ok = DriftDetector.load_baseline(system_id, tenant_id, baseline_map)

    # Now perform detection
    DriftDetector.detect(events, system_id, tenant_id)
  end

  defp generate_recommendations(detection_result) do
    cond do
      not detection_result.drift_detected ->
        ["Continue monitoring", "No immediate action required"]

      detection_result.confidence >= 0.9 ->
        [
          "Critical drift detected - immediate investigation required",
          "Review recent system changes",
          "Consider rolling back to previous baseline",
          "Alert stakeholders"
        ]

      detection_result.confidence >= 0.7 ->
        [
          "Significant drift detected - investigation recommended",
          "Compare with historical patterns",
          "Monitor closely for continued drift",
          "Prepare mitigation strategy"
        ]

      detection_result.confidence >= 0.5 ->
        [
          "Moderate drift detected - enhanced monitoring advised",
          "Review feature distributions",
          "Check for data quality issues"
        ]

      true ->
        [
          "Minor drift detected - continue monitoring",
          "Document for trend analysis"
        ]
    end
  end

  defp parse_time(nil), do: nil

  defp parse_time(time_string) when is_binary(time_string) do
    case DateTime.from_iso8601(time_string) do
      {:ok, datetime, _offset} -> datetime
      _ -> nil
    end
  end

  defp parse_time(datetime), do: datetime

  defp format_error(reason) when is_binary(reason), do: %{message: reason, details: %{}}
  defp format_error(reason) when is_atom(reason), do: %{message: to_string(reason), details: %{}}
  defp format_error({:database_error, msg}), do: %{message: "Database error: #{msg}", details: %{}}
  defp format_error(_reason), do: %{message: "An unexpected error occurred", details: %{}}

  operation(:index,
    summary: "List drift detections",
    parameters: [
      system_id: [in: :query, type: :string, description: "Filter by system ID"],
      detected: [in: :query, type: :boolean, description: "Filter by detection status"]
    ],
    responses: [
      ok:
        {"Drift detections", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             detections: %OpenApiSpex.Schema{type: :array, items: DriftApi.DriftDetection}
           }
         }}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/drift/detections
  List drift detection history
  """
  def index(conn, params) do
    # Extract tenant_id from auth context or params
    # For now, using from params - should come from auth middleware in production
    tenant_id = params["tenant_id"] || get_tenant_from_auth(conn)

    if tenant_id do
      # Build filter options from query params
      opts = build_filter_options(params)

      case DriftDetectionStore.get_detections(tenant_id, opts) do
        {:ok, detections} ->
          # Format detections for API response
          formatted_detections = Enum.map(detections, &format_detection/1)
          json(conn, %{detections: formatted_detections})

        {:error, reason} ->
          conn
          |> put_status(:internal_server_error)
          |> json(%{error: format_error(reason)})
      end
    else
      conn
      |> put_status(:bad_request)
      |> json(%{error: "tenant_id is required"})
    end
  end

  defp get_tenant_from_auth(conn) do
    # In production, extract from JWT or session
    # For now, check header or return nil
    case get_req_header(conn, "x-tenant-id") do
      [tenant_id | _] -> tenant_id
      _ -> nil
    end
  end

  defp build_filter_options(params) do
    opts = []

    opts = if params["system_id"], do: [{:system_id, params["system_id"]} | opts], else: opts

    opts =
      case params["detected"] do
        "true" -> [{:drift_detected, true} | opts]
        "false" -> [{:drift_detected, false} | opts]
        _ -> opts
      end

    opts = if params["severity"], do: [{:severity, params["severity"]} | opts], else: opts

    opts =
      case parse_time(params["start_time"]) do
        nil -> opts
        time -> [{:start_time, time} | opts]
      end

    opts =
      case parse_time(params["end_time"]) do
        nil -> opts
        time -> [{:end_time, time} | opts]
      end

    opts =
      case Integer.parse(params["limit"] || "100") do
        {limit, _} when limit > 0 and limit <= 1000 -> [{:limit, limit} | opts]
        _ -> [{:limit, 100} | opts]
      end

    opts =
      case Integer.parse(params["offset"] || "0") do
        {offset, _} when offset >= 0 -> [{:offset, offset} | opts]
        _ -> opts
      end

    opts
  end

  defp format_detection(detection) do
    %{
      id: detection.id,
      system_id: detection.system_id,
      tenant_id: detection.tenant_id,
      detected: detection.drift_type != "none",
      drift_type: detection.drift_type,
      confidence: detection.confidence,
      severity: detection.severity,
      detected_at: DateTime.to_iso8601(detection.detected_at),
      metrics: detection.metrics,
      acknowledged: detection.acknowledged,
      acknowledged_by: detection.acknowledged_by,
      acknowledged_at: format_datetime(detection.acknowledged_at)
    }
  end

  defp format_datetime(nil), do: nil
  defp format_datetime(datetime), do: DateTime.to_iso8601(datetime)
end
