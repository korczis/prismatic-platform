defmodule PrismaticDd.Persistence do
  @moduledoc """
  PostgreSQL write-through persistence for DD investigations.

  Writes investigation session results and findings to the database
  for historical querying, audit trails, and analytics.

  Uses `Prismatic.Repo` for database access (the main umbrella Ecto repo).
  """

  import Ecto.Query

  alias PrismaticDd.Schemas.{FindingRecord, InvestigationRecord}

  require Logger

  @doc """
  Persists a completed investigation session and its findings to PostgreSQL.

  Called when a session completes (either successfully or with partial results).

  ## Parameters

  - `session_state` - The final session state map from `Session.get_state/1`

  ## Returns

  - `{:ok, investigation_record}` - Successfully persisted
  - `{:error, changeset}` - Validation or database error
  """
  @spec persist_session(map()) :: {:ok, InvestigationRecord.t()} | {:error, Ecto.Changeset.t()}
  def persist_session(session_state) do
    repo = repo()

    repo.transaction(fn ->
      investigation_changeset = InvestigationRecord.from_session_state(session_state)

      case repo.insert(investigation_changeset) do
        {:ok, investigation} ->
          findings = Map.get(session_state, :findings, [])

          findings_count =
            findings
            |> Enum.map(fn finding ->
              finding_changeset = FindingRecord.from_osint_finding(finding, investigation.id)

              case repo.insert(finding_changeset) do
                {:ok, _record} ->
                  :ok

                {:error, changeset} ->
                  Logger.warning(
                    "[DD.Persistence] Failed to persist finding: #{inspect(changeset.errors)}"
                  )

                  :error
              end
            end)
            |> Enum.count(&(&1 == :ok))

          # Update investigation with actual persisted findings count
          investigation_changeset =
            InvestigationRecord.changeset(investigation, %{total_findings: findings_count})

          case repo.update(investigation_changeset) do
            {:ok, updated} ->
              Logger.info(
                "[DD.Persistence] Persisted investigation #{updated.id} with #{findings_count}/#{length(findings)} findings"
              )

              updated

            {:error, _} ->
              investigation
          end

        {:error, changeset} ->
          Logger.error(
            "[DD.Persistence] Failed to persist investigation: #{inspect(changeset.errors)}"
          )

          repo.rollback(changeset)
      end
    end)
  end

  @doc """
  Lists investigation records with optional filtering.

  ## Options

  - `:status` - Filter by status (e.g., "completed")
  - `:target_type` - Filter by target type (e.g., "company")
  - `:limit` - Max records to return (default: 50)
  - `:offset` - Records to skip (default: 0)
  """
  @spec list_investigations(keyword()) :: [InvestigationRecord.t()]
  def list_investigations(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    query =
      from(i in InvestigationRecord,
        order_by: [desc: i.inserted_at],
        limit: ^limit,
        offset: ^offset
      )

    query =
      case Keyword.get(opts, :status) do
        nil -> query
        status -> where(query, [i], i.status == ^to_string(status))
      end

    query =
      case Keyword.get(opts, :target_type) do
        nil -> query
        type -> where(query, [i], i.target_type == ^to_string(type))
      end

    repo().all(query)
  end

  @doc """
  Lists investigations for a specific DD case.
  """
  @spec list_investigations_for_case(String.t()) :: [InvestigationRecord.t()]
  def list_investigations_for_case(case_id) do
    from(i in InvestigationRecord,
      where: i.case_id == ^case_id,
      order_by: [desc: i.inserted_at],
      preload: [:findings]
    )
    |> repo().all()
  end

  @doc """
  Lists investigations for a specific entity.
  """
  @spec list_investigations_for_entity(String.t()) :: [InvestigationRecord.t()]
  def list_investigations_for_entity(entity_id) do
    from(i in InvestigationRecord,
      where: i.entity_id == ^entity_id,
      order_by: [desc: i.inserted_at],
      preload: [:findings]
    )
    |> repo().all()
  end

  @doc """
  Gets an investigation record by ID with preloaded findings.
  """
  @spec get_investigation(String.t()) :: {:ok, InvestigationRecord.t()} | {:error, :not_found}
  def get_investigation(investigation_id) do
    query =
      from(i in InvestigationRecord,
        where: i.id == ^investigation_id,
        preload: [:findings]
      )

    case repo().one(query) do
      nil -> {:error, :not_found}
      record -> {:ok, record}
    end
  end

  @doc """
  Gets findings for an investigation, optionally filtered.

  ## Options

  - `:category` - Filter by category
  - `:risk_level` - Filter by risk level
  - `:min_confidence` - Minimum confidence threshold
  """
  @spec get_findings(String.t(), keyword()) :: [FindingRecord.t()]
  def get_findings(investigation_id, opts \\ []) do
    query =
      from(f in FindingRecord,
        where: f.investigation_id == ^investigation_id,
        order_by: [desc: f.confidence, asc: f.risk_level]
      )

    query =
      case Keyword.get(opts, :category) do
        nil -> query
        cat -> where(query, [f], f.category == ^to_string(cat))
      end

    query =
      case Keyword.get(opts, :risk_level) do
        nil -> query
        risk -> where(query, [f], f.risk_level == ^to_string(risk))
      end

    query =
      case Keyword.get(opts, :min_confidence) do
        nil -> query
        min -> where(query, [f], f.confidence >= ^min)
      end

    repo().all(query)
  end

  @doc """
  Returns investigation statistics.
  """
  @spec stats() :: map()
  def stats do
    total =
      from(i in InvestigationRecord, select: count(i.id))
      |> repo().one()

    by_status =
      from(i in InvestigationRecord,
        group_by: i.status,
        select: {i.status, count(i.id)}
      )
      |> repo().all()
      |> Enum.into(%{})

    by_type =
      from(i in InvestigationRecord,
        group_by: i.target_type,
        select: {i.target_type, count(i.id)}
      )
      |> repo().all()
      |> Enum.into(%{})

    total_findings =
      from(f in FindingRecord, select: count(f.id))
      |> repo().one()

    %{
      total_investigations: total,
      by_status: by_status,
      by_type: by_type,
      total_findings: total_findings
    }
  end

  # Use the main Prismatic Repo for database access
  @spec repo() :: module()
  defp repo do
    Application.get_env(:prismatic_dd, :repo, Prismatic.Repo)
  end
end
