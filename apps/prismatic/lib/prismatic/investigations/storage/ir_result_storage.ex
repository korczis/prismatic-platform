defmodule Prismatic.Investigations.Storage.IRResultStorage do
  @moduledoc """
  Storage operations for IRResults with batch processing.

  Provides unified interface for IRResult CRUD operations with efficient
  batch processing for high-volume agent artifacts.
  """

  alias Prismatic.{Investigations.IRResult, Repo}
  alias PrismaticStorage

  @type result_id :: Ecto.UUID.t()
  @type run_id :: Ecto.UUID.t()
  @type artifact_type :: IRResult.artifact_type()

  @doc """
  Create single IR result.

  ## Examples

      iex> IRResultStorage.create(%{
      ...>   run_id: run_id,
      ...>   agent_id: "osint-1",
      ...>   artifact_type: :osint_data,
      ...>   confidence: 0.9,
      ...>   data: %{result: "value"}
      ...> })
      {:ok, %IRResult{}}
  """
  @spec create(map()) :: {:ok, IRResult.t()} | {:error, Ecto.Changeset.t()}
  def create(attrs) do
    %IRResult{}
    |> IRResult.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Batch create multiple IR results efficiently.

  ## Examples

      iex> IRResultStorage.batch_create([
      ...>   %{run_id: run_id, agent_id: "osint-1", artifact_type: :osint_data, confidence: 0.9, data: %{}},
      ...>   %{run_id: run_id, agent_id: "osint-2", artifact_type: :analysis, confidence: 0.8, data: %{}}
      ...> ])
      {:ok, 2}

      iex> IRResultStorage.batch_create([%{invalid: "data"}])
      {:error, [%Ecto.Changeset{}]}
  """
  @spec batch_create([map()]) :: {:ok, integer()} | {:error, [Ecto.Changeset.t()]}
  def batch_create(result_attrs_list) when is_list(result_attrs_list) do
    changesets =
      Enum.map(result_attrs_list, fn attrs ->
        %IRResult{}
        |> IRResult.changeset(attrs)
      end)

    # Check all changesets are valid
    {valid_changesets, invalid_changesets} =
      Enum.split_with(changesets, fn changeset -> changeset.valid? end)

    case invalid_changesets do
      [] ->
        # All valid - proceed with batch insert
        results =
          Enum.map(valid_changesets, fn changeset ->
            Map.merge(changeset.changes, %{
              id: Ecto.UUID.generate(),
              inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
              updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
            })
          end)

        {count, _} = Repo.insert_all(IRResult, results)
        {:ok, count}

      errors ->
        {:error, errors}
    end
  end

  @doc """
  Get IR result by ID.

  ## Examples

      iex> IRResultStorage.get("uuid")
      {:ok, %IRResult{}}

      iex> IRResultStorage.get("nonexistent")
      {:error, :not_found}
  """
  @spec get(result_id()) :: {:ok, IRResult.t()} | {:error, :not_found}
  def get(id) do
    case Repo.get(IRResult, id) do
      nil -> {:error, :not_found}
      result -> {:ok, result}
    end
  end

  @doc """
  List results for run with filtering.

  ## Examples

      iex> IRResultStorage.list_for_run(run_id)
      [%IRResult{}, ...]

      iex> IRResultStorage.list_for_run(run_id, artifact_type: :osint_data)
      [%IRResult{}, ...]

      iex> IRResultStorage.list_for_run(run_id, agent_id: "osint-1")
      [%IRResult{}, ...]
  """
  @spec list_for_run(run_id(), keyword()) :: [IRResult.t()]
  def list_for_run(run_id, opts \\ []) do
    import Ecto.Query

    query =
      from(r in IRResult,
        where: r.run_id == ^run_id,
        order_by: [desc: r.inserted_at]
      )

    query =
      if artifact_type = Keyword.get(opts, :artifact_type) do
        where(query, [r], r.artifact_type == ^artifact_type)
      else
        query
      end

    query =
      if agent_id = Keyword.get(opts, :agent_id) do
        where(query, [r], r.agent_id == ^agent_id)
      else
        query
      end

    query =
      if limit = Keyword.get(opts, :limit) do
        limit(query, ^limit)
      else
        limit(query, 1000)
      end

    Repo.all(query)
  end

  @doc """
  Get aggregate statistics for run.

  ## Examples

      iex> IRResultStorage.get_run_stats(run_id)
      %{
        total_artifacts: 42,
        by_type: %{osint_data: 20, analysis: 15, evidence: 7},
        avg_confidence: 0.85,
        agents_count: 5
      }
  """
  @spec get_run_stats(run_id()) :: map()
  def get_run_stats(run_id) do
    import Ecto.Query

    # Total count and confidence stats
    base_query = from(r in IRResult, where: r.run_id == ^run_id)

    total_count = Repo.aggregate(base_query, :count)
    avg_confidence = Repo.aggregate(base_query, :avg, :confidence) || 0.0

    # Count by artifact type
    type_counts =
      from(r in IRResult,
        where: r.run_id == ^run_id,
        group_by: r.artifact_type,
        select: {r.artifact_type, count()}
      )
      |> limit(1000)
      |> Repo.all()
      |> Enum.into(%{})

    # Unique agents count
    agents_count =
      from(r in IRResult,
        where: r.run_id == ^run_id,
        select: r.agent_id,
        distinct: true
      )
      |> Repo.aggregate(:count)

    %{
      total_artifacts: total_count,
      by_type: type_counts,
      avg_confidence: Float.round(avg_confidence, 3),
      agents_count: agents_count
    }
  end

  @doc """
  Search results by content.

  ## Examples

      iex> IRResultStorage.search_by_content(run_id, "email breach")
      [%IRResult{}, ...]
  """
  @spec search_by_content(run_id(), String.t()) :: [IRResult.t()]
  def search_by_content(run_id, search_term) do
    # Use PostgreSQL full-text search on JSON data
    import Ecto.Query

    search_query = "%#{search_term}%"

    from(r in IRResult,
      where:
        r.run_id == ^run_id and
          (fragment("?::text ILIKE ?", r.data, ^search_query) or
             ilike(r.agent_id, ^search_query) or
             ilike(r.source, ^search_query)),
      order_by: [desc: r.confidence, desc: r.inserted_at],
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Get high confidence results only.

  ## Examples

      iex> IRResultStorage.get_high_confidence(run_id, min_confidence: 0.8)
      [%IRResult{}, ...]
  """
  @spec get_high_confidence(run_id(), keyword()) :: [IRResult.t()]
  def get_high_confidence(run_id, opts \\ []) do
    min_confidence = Keyword.get(opts, :min_confidence, 0.8)

    import Ecto.Query

    from(r in IRResult,
      where: r.run_id == ^run_id and r.confidence >= ^min_confidence,
      order_by: [desc: r.confidence],
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Delete results for run (cleanup).

  ## Examples

      iex> IRResultStorage.delete_for_run(run_id)
      {:ok, 42}  # number of deleted records
  """
  @spec delete_for_run(run_id()) :: {:ok, integer()}
  def delete_for_run(run_id) do
    import Ecto.Query

    {count, _} =
      from(r in IRResult, where: r.run_id == ^run_id)
      |> Repo.delete_all()

    {:ok, count}
  end
end
