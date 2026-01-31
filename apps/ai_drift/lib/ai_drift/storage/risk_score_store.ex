defmodule AiDrift.Storage.RiskScoreStore do
  @moduledoc """
  Storage interface for risk score management.

  Handles persistence and retrieval of risk assessments
  with support for trends and historical analysis.
  """

  require Logger
  alias AiDrift.Core.RiskScore
  alias AiDrift.Repo
  import Ecto.Query

  @doc """
  Stores a risk score in the database.
  """
  @spec store_risk_score(map()) :: {:ok, RiskScore.t()} | {:error, term()}
  def store_risk_score(attrs) do
    changeset = RiskScore.changeset(%RiskScore{}, attrs)
    Repo.insert(changeset)
  end

  @doc """
  Retrieves current risk score for a system.
  """
  @spec get_current_risk(String.t(), String.t()) :: {:ok, RiskScore.t() | nil}
  def get_current_risk(tenant_id, system_id) do
    query =
      from(r in RiskScore,
        where: r.tenant_id == ^tenant_id,
        where: r.system_id == ^system_id,
        order_by: [desc: r.calculated_at],
        limit: 1
      )

    {:ok, Repo.one(query)}
  end

  @doc """
  Retrieves risk score by ID.
  """
  @spec get_risk_score(String.t(), String.t()) :: {:ok, RiskScore.t()} | {:error, :not_found}
  def get_risk_score(risk_score_id, tenant_id) do
    query =
      from(r in RiskScore,
        where: r.id == ^risk_score_id,
        where: r.tenant_id == ^tenant_id
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      risk_score -> {:ok, risk_score}
    end
  end

  @doc """
  Lists risk scores with filtering.
  """
  @spec list_risk_scores(String.t(), keyword()) :: {:ok, [RiskScore.t()]}
  def list_risk_scores(tenant_id, opts \\ []) do
    system_id = Keyword.get(opts, :system_id)
    severity = Keyword.get(opts, :severity)
    start_time = Keyword.get(opts, :start_time)
    end_time = Keyword.get(opts, :end_time)
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    query = from(r in RiskScore, where: r.tenant_id == ^tenant_id)

    query =
      query
      |> filter_by_system_id(system_id)
      |> filter_by_severity(severity)
      |> filter_by_time_range(start_time, end_time)
      |> order_by([r], desc: r.calculated_at)
      |> limit(^limit)
      |> offset(^offset)

    risk_scores = Repo.all(query)
    {:ok, risk_scores}
  rescue
    e ->
      Logger.error("Failed to list risk scores: #{inspect(e)}")
      {:error, {:database_error, Exception.message(e)}}
  end

  @doc """
  Gets risk score statistics for a tenant.
  """
  @spec get_statistics(String.t(), keyword()) :: {:ok, map()}
  def get_statistics(tenant_id, opts \\ []) do
    system_id = Keyword.get(opts, :system_id)
    start_time = Keyword.get(opts, :start_time, DateTime.add(DateTime.utc_now(), -30, :day))
    end_time = Keyword.get(opts, :end_time, DateTime.utc_now())

    base_query =
      from(r in RiskScore,
        where: r.tenant_id == ^tenant_id,
        where: r.calculated_at >= ^start_time,
        where: r.calculated_at <= ^end_time
      )

    base_query =
      if system_id do
        where(base_query, [r], r.system_id == ^system_id)
      else
        base_query
      end

    stats_query =
      from(r in base_query,
        select: %{
          total_assessments: count(r.id),
          avg_risk_score: avg(r.score) |> coalesce(0.0),
          max_risk_score: max(r.score) |> coalesce(0.0),
          critical_count:
            fragment("COUNT(CASE WHEN ? = 'critical' THEN 1 END)", r.severity),
          high_count:
            fragment("COUNT(CASE WHEN ? = 'high' THEN 1 END)", r.severity),
          medium_count:
            fragment("COUNT(CASE WHEN ? = 'medium' THEN 1 END)", r.severity),
          low_count:
            fragment("COUNT(CASE WHEN ? = 'low' THEN 1 END)", r.severity),
          negligible_count:
            fragment("COUNT(CASE WHEN ? = 'negligible' THEN 1 END)", r.severity)
        }
      )

    case Repo.one(stats_query) do
      nil -> {:ok, default_statistics()}
      stats -> {:ok, format_statistics(stats)}
    end
  rescue
    e ->
      Logger.error("Failed to get risk statistics: #{inspect(e)}")
      {:error, {:database_error, Exception.message(e)}}
  end

  @doc """
  Gets risk trends over time.
  """
  @spec get_trends(String.t(), String.t(), keyword()) :: {:ok, list()}
  def get_trends(tenant_id, system_id, opts \\ []) do
    days_back = Keyword.get(opts, :days_back, 7)
    start_time = DateTime.add(DateTime.utc_now(), -days_back, :day)

    query =
      from(r in RiskScore,
        where: r.tenant_id == ^tenant_id,
        where: r.system_id == ^system_id,
        where: r.calculated_at >= ^start_time,
        order_by: [asc: r.calculated_at],
        select: %{
          timestamp: r.calculated_at,
          score: r.score,
          severity: r.severity
        }
      )

    trends = Repo.all(query)
    {:ok, trends}
  rescue
    e ->
      Logger.error("Failed to get risk trends: #{inspect(e)}")
      {:error, {:database_error, Exception.message(e)}}
  end

  @doc """
  Gets recent high-risk assessments.
  """
  @spec get_high_risk_assessments(String.t(), integer()) :: {:ok, [RiskScore.t()]}
  def get_high_risk_assessments(tenant_id, limit \\ 10) do
    query =
      from(r in RiskScore,
        where: r.tenant_id == ^tenant_id,
        where: r.severity in ["critical", "high"],
        order_by: [desc: r.calculated_at],
        limit: ^limit
      )

    risk_scores = Repo.all(query)
    {:ok, risk_scores}
  rescue
    e ->
      Logger.error("Failed to get high-risk assessments: #{inspect(e)}")
      {:error, {:database_error, Exception.message(e)}}
  end

  # Private Functions

  defp filter_by_system_id(query, nil), do: query
  defp filter_by_system_id(query, system_id) do
    where(query, [r], r.system_id == ^system_id)
  end

  defp filter_by_severity(query, nil), do: query
  defp filter_by_severity(query, severity) when is_binary(severity) do
    where(query, [r], r.severity == ^severity)
  end
  defp filter_by_severity(query, severity) when is_atom(severity) do
    where(query, [r], r.severity == ^to_string(severity))
  end

  defp filter_by_time_range(query, nil, nil), do: query
  defp filter_by_time_range(query, start_time, nil) do
    where(query, [r], r.calculated_at >= ^start_time)
  end
  defp filter_by_time_range(query, nil, end_time) do
    where(query, [r], r.calculated_at <= ^end_time)
  end
  defp filter_by_time_range(query, start_time, end_time) do
    where(query, [r], r.calculated_at >= ^start_time and r.calculated_at <= ^end_time)
  end

  defp default_statistics do
    %{
      total_assessments: 0,
      avg_risk_score: 0.0,
      max_risk_score: 0.0,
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
    %{
      total_assessments: stats.total_assessments || 0,
      avg_risk_score: Float.round(stats.avg_risk_score || 0.0, 3),
      max_risk_score: Float.round(stats.max_risk_score || 0.0, 3),
      severity_breakdown: %{
        critical: stats.critical_count || 0,
        high: stats.high_count || 0,
        medium: stats.medium_count || 0,
        low: stats.low_count || 0,
        negligible: stats.negligible_count || 0
      }
    }
  end
end