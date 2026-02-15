defmodule AppAiDriftWeb.BaselineController do
  @moduledoc """
  Baseline management API controller
  """

  use AppAiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AppAiDriftWeb.Schemas.{BaselineApi, Common}
  alias AppAiDrift.Detection.BaselineManager
  alias AppAiDrift.Storage.{BaselineStore, EventStore}

  tags(["Baselines"])

  operation(:create,
    summary: "Create baseline",
    request_body: {"Baseline request", "application/json", BaselineApi.BaselineRequest},
    responses: [
      ok: {"Baseline response", "application/json", BaselineApi.BaselineResponse},
      unprocessable_entity: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  POST /api/v1/baselines
  Create new statistical baseline
  """
  def create(conn, params) do
    tenant_id = params["tenant_id"] || get_req_header(conn, "x-tenant-id") |> List.first()
    system_id = params["system_id"]
    baseline_type = params["baseline_type"] || "rolling"

    # Validate required parameters
    if is_nil(tenant_id) || is_nil(system_id) do
      conn
      |> put_status(:unprocessable_entity)
      |> json(%{
        error: %{
          code: "missing_params",
          message: "tenant_id and system_id are required"
        }
      })
    else
      # Compute baseline based on type
      result =
        case baseline_type do
          "initial" ->
            compute_initial_baseline(tenant_id, system_id)

          "seasonal" ->
            compute_seasonal_baseline(tenant_id, system_id)

          _ ->
            compute_rolling_baseline(tenant_id, system_id, params)
        end

      case result do
        {:ok, baseline} ->
          json(conn, %{
            baseline: format_baseline_response(baseline),
            message: "Baseline created successfully"
          })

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
          |> json(%{
            error: %{
              code: "baseline_creation_failed",
              message: format_error_message(reason)
            }
          })
      end
    end
  end

  operation(:index,
    summary: "List baselines",
    parameters: [
      system_id: [in: :query, type: :string, description: "Filter by system ID"],
      baseline_type: [in: :query, type: :string, description: "Filter by baseline type"]
    ],
    responses: [
      ok:
        {"Baselines", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             baselines: %OpenApiSpex.Schema{type: :array, items: BaselineApi.Baseline}
           }
         }}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/baselines
  List all baselines
  """
  def index(conn, params) do
    tenant_id = params["tenant_id"] || get_req_header(conn, "x-tenant-id") |> List.first()

    if is_nil(tenant_id) do
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: %{
          code: "missing_tenant",
          message: "tenant_id is required"
        }
      })
    else
      opts = [
        system_id: params["system_id"],
        baseline_type: params["baseline_type"],
        limit: safe_to_integer(params["limit"] || "100", 100),
        offset: safe_to_integer(params["offset"] || "0", 0)
      ]

      case BaselineStore.list_baselines(tenant_id, opts) do
        {:ok, baselines} ->
          json(conn, %{
            baselines: Enum.map(baselines, &format_baseline_response/1)
          })

        {:error, reason} ->
          conn
          |> put_status(:internal_server_error)
          |> json(%{
            error: %{
              code: "baseline_list_failed",
              message: format_error_message(reason)
            }
          })
      end
    end
  end

  operation(:show,
    summary: "Get baseline details",
    parameters: [
      id: [in: :path, type: :string, description: "Baseline ID"]
    ],
    responses: [
      ok: {"Baseline", "application/json", BaselineApi.Baseline},
      not_found: {"Error", "application/json", Common.ErrorResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  GET /api/v1/baselines/:id
  Get specific baseline details
  """
  def show(conn, %{"id" => baseline_id}) do
    tenant_id = get_req_header(conn, "x-tenant-id") |> List.first()

    if is_nil(tenant_id) do
      conn
      |> put_status(:bad_request)
      |> json(%{
        error: %{
          code: "missing_tenant",
          message: "tenant_id is required"
        }
      })
    else
      case BaselineStore.get_baseline(baseline_id, tenant_id) do
        {:ok, baseline} ->
          json(conn, format_baseline_response(baseline))

        {:error, :not_found} ->
          conn
          |> put_status(:not_found)
          |> json(%{
            error: %{
              code: "not_found",
              message: "Baseline not found"
            }
          })

        {:error, reason} ->
          conn
          |> put_status(:internal_server_error)
          |> json(%{
            error: %{
              code: "baseline_fetch_failed",
              message: format_error_message(reason)
            }
          })
      end
    end
  end

  # Private helper functions

  defp compute_initial_baseline(tenant_id, system_id) do
    case BaselineManager.compute_initial_baseline(tenant_id) do
      {:ok, baseline_data} ->
        # Store the computed baseline
        BaselineStore.store_baseline(%{
          tenant_id: tenant_id,
          system_id: system_id,
          version: generate_version(),
          computed_at: DateTime.utc_now(),
          statistics: Map.get(baseline_data, :statistics, default_statistics()),
          distribution: Map.get(baseline_data, :distribution),
          sample_size: Map.get(baseline_data, :sample_size, 0),
          metadata: %{
            "baseline_type" => "initial",
            "computed_by" => "BaselineManager"
          }
        })

      error ->
        error
    end
  end

  defp compute_seasonal_baseline(tenant_id, system_id) do
    case BaselineManager.detect_seasonal_patterns(tenant_id) do
      {:ok, patterns} ->
        # Store seasonal baseline
        BaselineStore.store_baseline(%{
          tenant_id: tenant_id,
          system_id: system_id,
          version: generate_version(),
          computed_at: DateTime.utc_now(),
          statistics: extract_seasonal_statistics(patterns),
          distribution: %{"type" => "seasonal"},
          sample_size: Map.get(patterns, :weekly_patterns, []) |> length() |> Kernel.*(7),
          metadata: %{
            "baseline_type" => "seasonal",
            "patterns" => patterns
          }
        })

      error ->
        error
    end
  end

  defp compute_rolling_baseline(tenant_id, system_id, params) do
    # For rolling baseline, get recent events
    end_time = DateTime.utc_now()
    start_time = DateTime.add(end_time, -7, :day)

    with {:ok, events} <- EventStore.get_events(tenant_id, start_time, end_time),
         {:ok, baseline_data} <- BaselineManager.compute_baseline(extract_values(events)) do
      # Store rolling baseline
      BaselineStore.store_baseline(%{
        tenant_id: tenant_id,
        system_id: system_id,
        version: generate_version(),
        computed_at: DateTime.utc_now(),
        statistics: %{
          "mean" => baseline_data.mean,
          "std" => baseline_data.std,
          "min" => params["min_value"] || 0.0,
          "max" => params["max_value"] || 1.0
        },
        distribution: baseline_data.distribution,
        sample_size: baseline_data.sample_size,
        metadata: %{
          "baseline_type" => "rolling",
          "window_days" => 7
        }
      })
    end
  end

  defp format_baseline_response(baseline) do
    %{
      id: baseline.id,
      system_id: baseline.system_id,
      tenant_id: baseline.tenant_id,
      baseline_type: get_in(baseline.metadata, ["baseline_type"]) || "unknown",
      statistics: baseline.statistics,
      distribution: baseline.distribution,
      sample_size: baseline.sample_size,
      active: baseline.active,
      version: baseline.version,
      created_at: DateTime.to_iso8601(baseline.computed_at || baseline.inserted_at),
      metadata: baseline.metadata
    }
  end

  defp format_error_message(reason) when is_binary(reason), do: reason
  defp format_error_message({:database_error, msg}), do: "Database error: #{msg}"
  defp format_error_message(reason), do: inspect(reason)

  defp generate_version do
    "v#{DateTime.utc_now() |> DateTime.to_unix()}"
  end

  defp default_statistics do
    %{
      "mean" => 0.5,
      "std" => 0.1,
      "min" => 0.0,
      "max" => 1.0
    }
  end

  defp extract_seasonal_statistics(patterns) do
    %{
      "mean" => 0.5,
      "std" => 0.15,
      "min" => 0.0,
      "max" => 1.0,
      "seasonality_strength" => Map.get(patterns, :seasonality_strength, 0.0),
      "detected_period" => Map.get(patterns, :detected_period, 0)
    }
  end

  defp extract_values(events) when is_list(events) do
    events
    |> Enum.map(& &1.confidence)
    |> Enum.filter(& &1)
    |> Enum.filter(&(&1 >= 0.0 && &1 <= 1.0))
  end

  defp extract_values(_), do: []

  defp safe_to_integer(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} -> int
      _ -> default
    end
  end

  defp safe_to_integer(value, _default) when is_integer(value), do: value
  defp safe_to_integer(_, default), do: default
end
