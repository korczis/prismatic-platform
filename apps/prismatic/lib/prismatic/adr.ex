defmodule Prismatic.ADR do
  @moduledoc """
  Context module for Architecture Decision Records (ADRs).

  Provides comprehensive CRUD operations, decision impact tracking,
  and intelligence analysis for architectural decisions.
  """

  import Ecto.Query, warn: false
  alias Prismatic.ADR.{ADR, DecisionImpact}
  alias Prismatic.Repo

  require Logger

  ## ADR CRUD Operations

  @doc """
  Returns the list of ADRs with optional filtering.

  ## Options

    * `:status` - Filter by status
    * `:category` - Filter by category
    * `:impact` - Filter by impact level
    * `:tags` - Filter by tags (any match)
    * `:limit` - Limit results
    * `:order_by` - Order by field (default: [:desc, :number])

  ## Examples

      iex> list_adrs()
      [%ADR{}, ...]

      iex> list_adrs(status: :accepted, category: :security)
      [%ADR{}, ...]

  """
  @spec list_adrs(keyword()) :: [ADR.t()]
  def list_adrs(opts \\ []) do
    query = from(a in ADR)

    query
    |> apply_filters(opts)
    |> apply_order(opts)
    |> apply_limit(opts)
    |> Repo.all()
  end

  @doc """
  Gets a single ADR by ID.

  Raises `Ecto.NoResultsError` if not found.
  """
  @spec get_adr!(binary()) :: ADR.t()
  def get_adr!(id), do: Repo.get!(ADR, id)

  @doc """
  Gets a single ADR by ID, returns nil if not found.
  """
  @spec get_adr(binary()) :: ADR.t() | nil
  def get_adr(id), do: Repo.get(ADR, id)

  @doc """
  Gets a single ADR by number.
  """
  @spec get_adr_by_number(integer()) :: ADR.t() | nil
  def get_adr_by_number(number) do
    Repo.get_by(ADR, number: number)
  end

  @doc """
  Gets ADR with preloaded decision impacts.
  """
  @spec get_adr_with_impacts(binary()) :: ADR.t() | nil
  def get_adr_with_impacts(id) do
    ADR
    |> Repo.get(id)
    |> Repo.preload(:decision_impacts)
  end

  @doc """
  Creates a new ADR.

  ## Examples

      iex> create_adr(%{number: 33, title: "...", ...})
      {:ok, %ADR{}}

      iex> create_adr(%{invalid: "data"})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_adr(map()) :: {:ok, ADR.t()} | {:error, Ecto.Changeset.t()}
  def create_adr(attrs) do
    %ADR{}
    |> ADR.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, adr} = result ->
        Logger.info("Created ADR-#{adr.number}: #{adr.title}")
        result

      error ->
        error
    end
  end

  @doc """
  Updates an existing ADR.

  ## Examples

      iex> update_adr(adr, %{status: :accepted})
      {:ok, %ADR{}}

      iex> update_adr(adr, %{invalid: "data"})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_adr(ADR.t(), map()) :: {:ok, ADR.t()} | {:error, Ecto.Changeset.t()}
  def update_adr(adr, attrs) do
    adr
    |> ADR.update_changeset(attrs)
    |> Repo.update()
    |> case do
      {:ok, adr} = result ->
        Logger.info("Updated ADR-#{adr.number}: status=#{adr.status}")
        result

      error ->
        error
    end
  end

  @doc """
  Deletes an ADR.

  ## Examples

      iex> delete_adr(adr)
      {:ok, %ADR{}}

  """
  @spec delete_adr(ADR.t()) :: {:ok, ADR.t()} | {:error, Ecto.Changeset.t()}
  def delete_adr(adr) do
    Repo.delete(adr)
  end

  @doc """
  Transitions ADR status with validation.

  ## Examples

      iex> transition_status(adr, :accepted)
      {:ok, %ADR{}}

      iex> transition_status(adr, :invalid_status)
      {:error, :invalid_transition}

  """
  @spec transition_status(ADR.t(), ADR.status()) ::
          {:ok, ADR.t()} | {:error, :invalid_transition | Ecto.Changeset.t()}
  @spec transition_status(term(), term()) :: term()
  def transition_status(adr, new_status) do
    if ADR.can_transition?(adr.status, new_status) do
      update_adr(adr, %{status: new_status})
    else
      {:error, :invalid_transition}
    end
  end

  @doc """
  Gets next available ADR number.

  Takes the maximum of the database sequence and the ids already present as
  files in `docs/adrs/`. The database alone is not authoritative: ADR files are
  committed by hand and by other tooling, so a database that has not seen them
  hands out an id that already names a decision on disk. That is how 26 ids
  came to be used by more than one ADR before the directories were consolidated.

  This read is not locked against a concurrent call computing the same
  number - that race is closed one layer up, not here: `unique_index(:adrs,
  [:number])` rejects the losing insert, and
  `Mix.Tasks.Adr.Create.create_adr_record_and_file/3` retries with a fresh
  call to this function when that specific constraint fires. Serializing the
  read itself would only move the race to whichever step still isn't locked
  (the file write), so the retry is the actual fix; this function staying
  unlocked is deliberate, not an oversight.
  """
  @spec next_adr_number() :: integer()
  def next_adr_number do
    query = from a in ADR, select: max(a.number)

    db_max =
      case Repo.one(query) do
        nil -> 0
        max_number -> max_number
      end

    max(db_max, max_adr_number_on_disk()) + 1
  end

  @adr_dir "docs/adrs"

  # dir parameter exists so the disk-scan regex/capture logic is directly
  # testable against a temp fixture directory, not just source-grepped.
  @doc false
  @spec max_adr_number_on_disk(String.t()) :: non_neg_integer()
  def max_adr_number_on_disk(dir \\ @adr_dir) do
    dir
    |> Path.join("*.md")
    |> Path.wildcard()
    |> Enum.map(&Path.basename/1)
    |> Enum.map(&Regex.run(~r/^ADR-0*(\d+)-/i, &1, capture: :all_but_first))
    |> Enum.reject(&is_nil/1)
    |> Enum.map(fn [n] -> String.to_integer(n) end)
    |> Enum.max(fn -> 0 end)
  end

  ## Decision Impact Operations

  @doc """
  Creates a decision impact snapshot for an ADR.
  """
  @spec create_impact_snapshot(binary(), map()) ::
          {:ok, DecisionImpact.t()} | {:error, Ecto.Changeset.t()}
  @spec create_impact_snapshot(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_impact_snapshot(adr_id, attrs) do
    attrs = Map.put(attrs, :adr_id, adr_id)

    %DecisionImpact{}
    |> DecisionImpact.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Lists all impact snapshots for an ADR.
  """
  @spec list_impact_snapshots(binary()) :: [DecisionImpact.t()]
  def list_impact_snapshots(adr_id) do
    DecisionImpact
    |> where([i], i.adr_id == ^adr_id)
    |> order_by([i], desc: i.snapshot_timestamp)
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets latest impact snapshot for an ADR.
  """
  @spec latest_impact_snapshot(binary()) :: DecisionImpact.t() | nil
  def latest_impact_snapshot(adr_id) do
    DecisionImpact
    |> where([i], i.adr_id == ^adr_id)
    |> order_by([i], desc: i.snapshot_timestamp)
    |> limit(1)
    |> Repo.one()
  end

  ## Search and Analytics

  @doc """
  Search ADRs by text query (title, summary, content).
  """
  @spec search_adrs(String.t(), keyword()) :: [ADR.t()]
  def search_adrs(query_text, opts \\ []) do
    query_pattern = "%#{query_text}%"

    from(a in ADR,
      where:
        ilike(a.title, ^query_pattern) or
          ilike(a.summary, ^query_pattern) or
          ilike(a.content, ^query_pattern)
    )
    |> apply_filters(opts)
    |> apply_limit(opts)
    |> Repo.all()
  end

  @doc """
  Gets ADRs related to specific module.
  """
  @spec get_adrs_by_module(String.t()) :: [ADR.t()]
  def get_adrs_by_module(module_name) do
    from(a in ADR,
      where: ^module_name in a.affected_modules,
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Gets ADRs related to specific agent.
  """
  @spec get_adrs_by_agent(String.t()) :: [ADR.t()]
  def get_adrs_by_agent(agent_id) do
    from(a in ADR,
      where: ^agent_id in a.related_agent_ids,
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Gets ADRs related to specific command.
  """
  @spec get_adrs_by_command(String.t()) :: [ADR.t()]
  def get_adrs_by_command(command_id) do
    from(a in ADR,
      where: ^command_id in a.related_command_ids,
      limit: 1000
    )
    |> Repo.all()
  end

  @doc """
  Gets statistics about ADRs.

  Returns map with counts by status, category, impact, and other metrics.
  """
  @spec get_adr_statistics() :: map()
  def get_adr_statistics do
    total = Repo.aggregate(ADR, :count)

    status_counts =
      from(a in ADR,
        group_by: a.status,
        select: {a.status, count(a.id)},
        limit: 1000
      )
      |> Repo.all()
      |> Enum.into(%{})

    category_counts =
      from(a in ADR,
        group_by: a.category,
        select: {a.category, count(a.id)},
        limit: 1000
      )
      |> Repo.all()
      |> Enum.into(%{})

    impact_counts =
      from(a in ADR,
        group_by: a.impact,
        select: {a.impact, count(a.id)},
        limit: 1000
      )
      |> Repo.all()
      |> Enum.into(%{})

    %{
      total: total,
      by_status: status_counts,
      by_category: category_counts,
      by_impact: impact_counts,
      completeness_avg: calculate_average_completeness()
    }
  end

  @doc """
  Gets ADRs needing review (review_date in past or null).
  """
  @spec get_adrs_needing_review() :: [ADR.t()]
  def get_adrs_needing_review do
    today = Date.utc_today()

    from(a in ADR,
      where:
        a.status == :accepted and
          (is_nil(a.review_date) or a.review_date <= ^today),
      limit: 1000
    )
    |> Repo.all()
  end

  ## Private Helpers

  defp apply_filters(query, opts) do
    Enum.reduce(opts, query, fn
      {:status, status}, q ->
        where(q, [a], a.status == ^status)

      {:category, category}, q ->
        where(q, [a], a.category == ^category)

      {:impact, impact}, q ->
        where(q, [a], a.impact == ^impact)

      {:tags, tags}, q when is_list(tags) ->
        where(q, [a], fragment("? && ?", a.tags, ^tags))

      _, q ->
        q
    end)
  end

  defp apply_order(query, opts) do
    case Keyword.get(opts, :order_by, [:desc, :number]) do
      [direction, field] ->
        order_by(query, [a], [{^direction, field(a, ^field)}])

      field ->
        order_by(query, [a], asc: field(a, ^field))
    end
  end

  defp apply_limit(query, opts) do
    case Keyword.get(opts, :limit) do
      nil -> limit(query, 1000)
      limit -> limit(query, ^limit)
    end
  end

  defp calculate_average_completeness do
    adrs = Repo.all(from(a in ADR, limit: 10_000))

    if Enum.empty?(adrs) do
      0
    else
      scores = Enum.map(adrs, &ADR.completeness_score/1)
      scores_count = Enum.count(scores)
      (Enum.sum(scores) / scores_count) |> trunc()
    end
  end
end
