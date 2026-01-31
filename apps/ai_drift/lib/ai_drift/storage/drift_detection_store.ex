defmodule AiDrift.Storage.DriftDetectionStore do
  @moduledoc """
  Storage interface for drift detection records.

  Handles persistence and retrieval of drift detection results
  with support for filtering, pagination, and analytics.
  """

  require Logger
  alias AiDrift.Core.DriftDetection
  alias AiDrift.Repo
  import Ecto.Query

  @doc """
  Stores a drift detection result.
  """
  @spec store_detection(map()) :: {:ok, DriftDetection.t()} | {:error, term()}
  def store_detection(attrs) do
    changeset = DriftDetection.changeset(%DriftDetection{}, attrs)
    Repo.insert(changeset)
  end

  @doc """
  Retrieves drift detections for a tenant.
  """
  @spec get_detections(String.t(), keyword()) :: {:ok, [DriftDetection.t()]} | {:error, term()}
  def get_detections(tenant_id, opts \\ []) do
    system_id = Keyword.get(opts, :system_id)
    drift_detected = Keyword.get(opts, :drift_detected)
    severity = Keyword.get(opts, :severity)
    start_time = Keyword.get(opts, :start_time)
    end_time = Keyword.get(opts, :end_time)
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    query = from(d in DriftDetection, where: d.tenant_id == ^tenant_id)

    query =
      query
      |> filter_by_system_id(system_id)
      |> filter_by_drift_detected(drift_detected)
      |> filter_by_severity(severity)
      |> filter_by_time_range(start_time, end_time)
      |> order_by([d], desc: d.detected_at)
      |> limit(^limit)
      |> offset(^offset)

    detections = Repo.all(query)
    {:ok, detections}
  rescue
    e ->
      Logger.error("Failed to get drift detections: #{inspect(e)}")
      {:error, {:database_error, Exception.message(e)}}
  end

  @doc """
  Gets a single drift detection by ID.
  """
  @spec get_detection(String.t(), String.t()) :: {:ok, DriftDetection.t()} | {:error, :not_found}
  def get_detection(detection_id, tenant_id) do
    query =
      from(d in DriftDetection,
        where: d.id == ^detection_id and d.tenant_id == ^tenant_id
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      detection -> {:ok, detection}
    end
  end

  @doc """
  Acknowledges a drift detection.
  """
  @spec acknowledge_detection(String.t(), String.t(), String.t()) ::
          {:ok, DriftDetection.t()} | {:error, term()}
  def acknowledge_detection(detection_id, tenant_id, acknowledged_by) do
    with {:ok, detection} <- get_detection(detection_id, tenant_id) do
      changeset =
        DriftDetection.changeset(detection, %{
          acknowledged: true,
          acknowledged_by: acknowledged_by,
          acknowledged_at: DateTime.utc_now()
        })

      Repo.update(changeset)
    end
  end

  @doc """
  Gets drift detection statistics for a tenant.
  """
  @spec get_statistics(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_statistics(tenant_id, opts \\ []) do
    system_id = Keyword.get(opts, :system_id)
    start_time = Keyword.get(opts, :start_time, DateTime.add(DateTime.utc_now(), -30, :day))
    end_time = Keyword.get(opts, :end_time, DateTime.utc_now())

    base_query =
      from(d in DriftDetection,
        where: d.tenant_id == ^tenant_id,
        where: d.detected_at >= ^start_time,
        where: d.detected_at <= ^end_time
      )

    base_query =
      if system_id do
        where(base_query, [d], d.system_id == ^system_id)
      else
        base_query
      end

    stats_query =
      from(d in base_query,
        select: %{
          total_detections: count(d.id),
          drift_detected_count:
            fragment("COUNT(CASE WHEN ? != 'none' THEN 1 END)", d.drift_type),
          avg_confidence: avg(d.confidence) |> coalesce(0.0),
          max_confidence: max(d.confidence) |> coalesce(0.0),
          critical_count:
            fragment("COUNT(CASE WHEN ? = 'critical' THEN 1 END)", d.severity),
          high_count:
            fragment("COUNT(CASE WHEN ? = 'high' THEN 1 END)", d.severity),
          medium_count:
            fragment("COUNT(CASE WHEN ? = 'medium' THEN 1 END)", d.severity),
          low_count:
            fragment("COUNT(CASE WHEN ? = 'low' THEN 1 END)", d.severity)
        }
      )

    case Repo.one(stats_query) do
      nil -> {:ok, default_statistics()}
      stats -> {:ok, format_statistics(stats)}
    end
  rescue
    e ->
      Logger.error("Failed to get drift statistics: #{inspect(e)}")
      {:error, {:database_error, Exception.message(e)}}
  end

  @doc """
  Gets recent drift detections for dashboard display.
  """
  @spec get_recent_detections(String.t(), integer()) :: {:ok, [DriftDetection.t()]} | {:error, term()}
  def get_recent_detections(tenant_id, limit \\ 10) do
    query =
      from(d in DriftDetection,
        where: d.tenant_id == ^tenant_id,
        where: d.drift_type != "none",
        order_by: [desc: d.detected_at],
        limit: ^limit
      )

    detections = Repo.all(query)
    {:ok, detections}
  rescue
    e ->
      Logger.error("Failed to get recent detections: #{inspect(e)}")
      {:error, {:database_error, Exception.message(e)}}
  end

  # Private Functions

  defp filter_by_system_id(query, nil), do: query
  defp filter_by_system_id(query, system_id) do
    where(query, [d], d.system_id == ^system_id)
  end

  defp filter_by_drift_detected(query, nil), do: query
  defp filter_by_drift_detected(query, true) do
    where(query, [d], d.drift_type != "none")
  end
  defp filter_by_drift_detected(query, false) do
    where(query, [d], d.drift_type == "none")
  end

  defp filter_by_severity(query, nil), do: query
  defp filter_by_severity(query, severity) when is_binary(severity) do
    where(query, [d], d.severity == ^severity)
  end
  defp filter_by_severity(query, severity) when is_atom(severity) do
    where(query, [d], d.severity == ^to_string(severity))
  end

  defp filter_by_time_range(query, nil, nil), do: query
  defp filter_by_time_range(query, start_time, nil) do
    where(query, [d], d.detected_at >= ^start_time)
  end
  defp filter_by_time_range(query, nil, end_time) do
    where(query, [d], d.detected_at <= ^end_time)
  end
  defp filter_by_time_range(query, start_time, end_time) do
    where(query, [d], d.detected_at >= ^start_time and d.detected_at <= ^end_time)
  end

  defp default_statistics do
    %{
      total_detections: 0,
      drift_detected_count: 0,
      drift_rate: 0.0,
      avg_confidence: 0.0,
      max_confidence: 0.0,
      severity_breakdown: %{
        critical: 0,
        high: 0,
        medium: 0,
        low: 0,
        negligible: 0
      }
    }
  end

  defp format_statistics(stats) do
    drift_rate =
      if stats.total_detections > 0 do
        Float.round(stats.drift_detected_count / stats.total_detections * 100, 2)
      else
        0.0
      end

    %{
      total_detections: stats.total_detections,
      drift_detected_count: stats.drift_detected_count,
      drift_rate: drift_rate,
      avg_confidence: Float.round(stats.avg_confidence || 0.0, 3),
      max_confidence: Float.round(stats.max_confidence || 0.0, 3),
      severity_breakdown: %{
        critical: stats.critical_count || 0,
        high: stats.high_count || 0,
        medium: stats.medium_count || 0,
        low: stats.low_count || 0,
        negligible: 0  # Calculate if needed
      }
    }
  end
end