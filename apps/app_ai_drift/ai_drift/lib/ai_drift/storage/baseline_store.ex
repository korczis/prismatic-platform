defmodule AppAiDrift.Storage.BaselineStore do
  @moduledoc """
  Storage interface for baseline management.

  Handles persistence and retrieval of statistical baselines
  used for drift detection.
  """

  require Logger
  alias AppAiDrift.Core.Baseline
  alias AppAiDrift.Repo
  import Ecto.Query

  @doc """
  Stores a baseline in the database.
  """
  @spec store_baseline(map()) :: {:ok, Baseline.t()} | {:error, term()}
  def store_baseline(attrs) do
    # Deactivate previous baselines for the same system/tenant
    if Map.get(attrs, :active, true) do
      deactivate_previous_baselines(attrs[:tenant_id], attrs[:system_id])
    end

    changeset = Baseline.changeset(%Baseline{}, attrs)
    Repo.insert(changeset)
  end

  @doc """
  Retrieves active baseline for a system.
  """
  @spec get_active_baseline(String.t(), String.t()) :: {:ok, Baseline.t() | nil}
  def get_active_baseline(tenant_id, system_id) do
    query =
      from(b in Baseline,
        where: b.tenant_id == ^tenant_id,
        where: b.system_id == ^system_id,
        where: b.active == true,
        order_by: [desc: b.computed_at],
        limit: 1
      )

    {:ok, Repo.one(query)}
  end

  @doc """
  Retrieves baseline by ID.
  """
  @spec get_baseline(String.t(), String.t()) :: {:ok, Baseline.t()} | {:error, :not_found}
  def get_baseline(baseline_id, tenant_id) do
    query =
      from(b in Baseline,
        where: b.id == ^baseline_id,
        where: b.tenant_id == ^tenant_id
      )

    case Repo.one(query) do
      nil -> {:error, :not_found}
      baseline -> {:ok, baseline}
    end
  end

  @doc """
  Lists baselines for a tenant with filtering.
  """
  @spec list_baselines(String.t(), keyword()) :: {:ok, [Baseline.t()]}
  def list_baselines(tenant_id, opts \\ []) do
    system_id = Keyword.get(opts, :system_id)
    baseline_type = Keyword.get(opts, :baseline_type)
    active_only = Keyword.get(opts, :active_only, false)
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    query = from(b in Baseline, where: b.tenant_id == ^tenant_id)

    query =
      query
      |> filter_by_system_id(system_id)
      |> filter_by_baseline_type(baseline_type)
      |> filter_by_active(active_only)
      |> order_by([b], desc: b.computed_at)
      |> limit(^limit)
      |> offset(^offset)

    baselines = Repo.all(query)
    {:ok, baselines}
  rescue
    e ->
      Logger.error("Failed to list baselines: #{inspect(e)}")
      {:error, {:database_error, Exception.message(e)}}
  end

  @doc """
  Updates baseline activation status.
  """
  @spec update_baseline_status(String.t(), String.t(), boolean()) ::
          {:ok, Baseline.t()} | {:error, term()}
  def update_baseline_status(baseline_id, tenant_id, active) do
    with {:ok, baseline} <- get_baseline(baseline_id, tenant_id) do
      changeset = Baseline.changeset(baseline, %{active: active})
      Repo.update(changeset)
    end
  end

  @doc """
  Gets baseline statistics for a tenant.
  """
  @spec get_statistics(String.t(), keyword()) :: {:ok, map()}
  def get_statistics(tenant_id, opts \\ []) do
    system_id = Keyword.get(opts, :system_id)

    query = from(b in Baseline, where: b.tenant_id == ^tenant_id)

    query =
      if system_id do
        where(query, [b], b.system_id == ^system_id)
      else
        query
      end

    stats_query =
      from(b in query,
        select: %{
          total_baselines: count(b.id),
          active_count: fragment("COUNT(CASE WHEN ? = true THEN 1 END)", b.active),
          avg_sample_size: avg(b.sample_size) |> coalesce(0),
          systems_count: count(fragment("DISTINCT ?", b.system_id))
        }
      )

    case Repo.one(stats_query) do
      nil -> {:ok, default_statistics()}
      stats -> {:ok, format_statistics(stats)}
    end
  rescue
    e ->
      Logger.error("Failed to get baseline statistics: #{inspect(e)}")
      {:error, {:database_error, Exception.message(e)}}
  end

  # Private Functions

  defp deactivate_previous_baselines(tenant_id, system_id) do
    query =
      from(b in Baseline,
        where: b.tenant_id == ^tenant_id,
        where: b.system_id == ^system_id,
        where: b.active == true
      )

    Repo.update_all(query, set: [active: false, updated_at: DateTime.utc_now()])
  end

  defp filter_by_system_id(query, nil), do: query

  defp filter_by_system_id(query, system_id) do
    where(query, [b], b.system_id == ^system_id)
  end

  defp filter_by_baseline_type(query, nil), do: query

  defp filter_by_baseline_type(query, baseline_type) do
    # Baseline type is stored in metadata
    where(query, [b], fragment("?->>'baseline_type' = ?", b.metadata, ^baseline_type))
  end

  defp filter_by_active(query, false), do: query

  defp filter_by_active(query, true) do
    where(query, [b], b.active == true)
  end

  defp default_statistics do
    %{
      total_baselines: 0,
      active_count: 0,
      avg_sample_size: 0,
      systems_count: 0
    }
  end

  defp format_statistics(stats) do
    avg_size =
      case stats.avg_sample_size do
        nil -> 0
        val when is_float(val) -> round(val)
        val when is_integer(val) -> val
        _ -> 0
      end

    total = stats.total_baselines || 0
    active = stats.active_count || 0

    %{
      total_baselines: total,
      active_count: active,
      avg_sample_size: avg_size,
      systems_count: stats.systems_count || 0,
      active_rate:
        if total > 0 do
          Float.round(active / total * 100, 1)
        else
          0.0
        end
    }
  end
end
