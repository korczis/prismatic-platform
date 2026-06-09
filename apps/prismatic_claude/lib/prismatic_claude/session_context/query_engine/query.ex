defmodule PrismaticClaude.SessionContext.QueryEngine.Query do
  @moduledoc """
  Fluent query builder for session context queries.

  Provides a chainable API for building complex queries without SQL syntax.

  ## Usage

      iex> import QueryEngine.Query
      iex> new()
      ...> |> where_tag("security")
      ...> |> where_agent("ARCHER SUPREME")
      ...> |> where_date_range(~D[2025-11-01], ~D[2025-11-30])
      ...> |> order_by(:created_at, :desc)
      ...> |> limit(10)
      ...> |> execute()

  ## Builder Methods

  - `new/0` - Create new query
  - `where_tag/2` - Filter by tag
  - `where_agent/2` - Filter by agent
  - `where_status/2` - Filter by status
  - `where_file_changed/2` - Filter by file path
  - `where_date_range/3` - Filter by date range
  - `where_field/3` - Generic field filter
  - `order_by/3` - Set ordering
  - `limit/2` - Set result limit
  - `offset/2` - Set result offset
  - `execute/1` - Execute query and return results
  """

  import Ecto.Query, except: [limit: 2, offset: 2, order_by: 3]

  alias PrismaticClaude.SessionContext.Metadata

  @type t :: %__MODULE__{
          base_query: Ecto.Query.t(),
          filters: [filter()],
          ordering: {atom(), :asc | :desc} | nil,
          limit_value: pos_integer() | nil,
          offset_value: non_neg_integer() | nil
        }

  @type filter ::
          {:tag, String.t()}
          | {:agent, String.t()}
          | {:status, String.t()}
          | {:file_changed, String.t()}
          | {:date_range, Date.t(), Date.t()}
          | {:field, atom(), any()}

  defstruct base_query: nil,
            filters: [],
            ordering: nil,
            limit_value: nil,
            offset_value: nil

  @doc """
  Create new query builder.

  ## Examples

      iex> Query.new()
      %Query{base_query: #Ecto.Query<...>, filters: []}
  """
  @spec new() :: t()
  def new do
    %__MODULE__{
      base_query: from(s in Metadata),
      filters: [],
      ordering: nil,
      limit_value: nil,
      offset_value: nil
    }
  end

  @doc """
  Filter by tag.

  ## Examples

      iex> Query.new() |> Query.where_tag("security")
      %Query{filters: [{:tag, "security"}]}
  """
  @spec where_tag(t(), String.t()) :: t()
  def where_tag(%__MODULE__{} = query, tag) when is_binary(tag) do
    add_filter(query, {:tag, tag})
  end

  @doc """
  Filter by agent.

  ## Examples

      iex> Query.new() |> Query.where_agent("ARCHER SUPREME")
      %Query{filters: [{:agent, "ARCHER SUPREME"}]}
  """
  @spec where_agent(t(), String.t()) :: t()
  def where_agent(%__MODULE__{} = query, agent) when is_binary(agent) do
    add_filter(query, {:agent, agent})
  end

  @doc """
  Filter by status.

  ## Examples

      iex> Query.new() |> Query.where_status("complete")
      %Query{filters: [{:status, "complete"}]}
  """
  @spec where_status(t(), String.t()) :: t()
  def where_status(%__MODULE__{} = query, status) when is_binary(status) do
    add_filter(query, {:status, status})
  end

  @doc """
  Filter by file changed.

  ## Examples

      iex> Query.new() |> Query.where_file_changed(".gitlab-ci.yml")
      %Query{filters: [{:file_changed, ".gitlab-ci.yml"}]}
  """
  @spec where_file_changed(t(), String.t()) :: t()
  def where_file_changed(%__MODULE__{} = query, path) when is_binary(path) do
    add_filter(query, {:file_changed, path})
  end

  @doc """
  Filter by date range.

  ## Examples

      iex> Query.new() |> Query.where_date_range(~D[2025-11-01], ~D[2025-11-30])
      %Query{filters: [{:date_range, ~D[2025-11-01], ~D[2025-11-30]}]}
  """
  @spec where_date_range(t(), Date.t(), Date.t()) :: t()
  def where_date_range(%__MODULE__{} = query, from, to) do
    add_filter(query, {:date_range, from, to})
  end

  @doc """
  Generic field filter.

  ## Examples

      iex> Query.new() |> Query.where_field(:mission, "PLAT-104")
      %Query{filters: [{:field, :mission, "PLAT-104"}]}
  """
  @spec where_field(t(), atom(), any()) :: t()
  def where_field(%__MODULE__{} = query, field, value) when is_atom(field) do
    add_filter(query, {:field, field, value})
  end

  @doc """
  Set ordering.

  ## Examples

      iex> Query.new() |> Query.order_by(:created_at, :desc)
      %Query{ordering: {:created_at, :desc}}
  """
  @spec order_by(t(), atom(), :asc | :desc) :: t()
  def order_by(%__MODULE__{} = query, field, direction \\ :asc)
      when is_atom(field) and direction in [:asc, :desc] do
    %{query | ordering: {field, direction}}
  end

  @doc """
  Set result limit.

  ## Examples

      iex> Query.new() |> Query.limit(10)
      %Query{limit_value: 10}
  """
  @spec limit(t(), pos_integer()) :: t()
  def limit(%__MODULE__{} = query, count) when is_integer(count) and count > 0 do
    %{query | limit_value: count}
  end

  @doc """
  Set result offset.

  ## Examples

      iex> Query.new() |> Query.offset(20)
      %Query{offset_value: 20}
  """
  @spec offset(t(), non_neg_integer()) :: t()
  def offset(%__MODULE__{} = query, count) when is_integer(count) and count >= 0 do
    %{query | offset_value: count}
  end

  @doc """
  Execute query and return results.

  ## Examples

      iex> results = Query.new() |> Query.where_agent("ARCHER SUPREME") |> Query.execute()
      iex> is_list(results)
      true
  """
  @spec execute(t()) :: [Metadata.t()]
  def execute(%__MODULE__{} = query) do
    ecto_query =
      query.base_query
      |> apply_filters(query.filters)
      |> apply_ordering(query.ordering)
      |> apply_limit(query.limit_value)
      |> apply_offset(query.offset_value)

    PrismaticClaude.Repo.all(ecto_query)
  end

  @doc """
  Count results without fetching.

  ## Examples

      iex> count = Query.new() |> Query.where_agent("ARCHER SUPREME") |> Query.count()
      iex> is_integer(count)
      true
  """
  @spec count(t()) :: non_neg_integer()
  def count(%__MODULE__{} = query) do
    ecto_query =
      query.base_query
      |> apply_filters(query.filters)

    # Ecto.Repo.aggregate/3 can return nil (e.g. :sum/:avg/:max/:min on an empty
    # set, and historically :count pre-Ecto 3.9). Coerce nil to 0 so count/1
    # always honours its non_neg_integer() contract regardless of the backing repo.
    PrismaticClaude.Repo.aggregate(ecto_query, :count) || 0
  end

  @doc """
  Check if any results exist.

  ## Examples

      iex> Query.new() |> Query.where_agent("ARCHER SUPREME") |> Query.exists?()
      true
  """
  @spec exists?(t()) :: boolean()
  def exists?(%__MODULE__{} = query) do
    # count/1 now always returns a non-negative integer
    count(query) > 0
  rescue
    _ -> false
  end

  # === Private Functions ===

  defp add_filter(%__MODULE__{filters: filters} = query, filter) do
    %{query | filters: filters ++ [filter]}
  end

  defp apply_filters(ecto_query, []), do: ecto_query

  defp apply_filters(ecto_query, [filter | rest]) do
    ecto_query
    |> apply_single_filter(filter)
    |> apply_filters(rest)
  end

  defp apply_single_filter(ecto_query, {:tag, tag}) do
    where(ecto_query, [s], fragment("? @> ?::jsonb", s.tags, ^[tag]))
  end

  defp apply_single_filter(ecto_query, {:agent, agent}) do
    where(ecto_query, [s], s.agent == ^agent)
  end

  defp apply_single_filter(ecto_query, {:status, status}) do
    where(ecto_query, [s], s.status == ^status)
  end

  defp apply_single_filter(ecto_query, {:file_changed, path}) do
    where(
      ecto_query,
      [s],
      fragment("? @> ?::jsonb", s.files_modified, ^[path]) or
        fragment("? @> ?::jsonb", s.files_created, ^[path])
    )
  end

  defp apply_single_filter(ecto_query, {:date_range, from, to}) do
    from_datetime = DateTime.new!(from, ~T[00:00:00])
    to_datetime = DateTime.new!(to, ~T[23:59:59])

    where(ecto_query, [s], s.created_at >= ^from_datetime and s.created_at <= ^to_datetime)
  end

  defp apply_single_filter(ecto_query, {:field, field, value}) do
    where(ecto_query, [s], field(s, ^field) == ^value)
  end

  defp apply_ordering(ecto_query, nil), do: Ecto.Query.order_by(ecto_query, [s], desc: s.created_at)

  defp apply_ordering(ecto_query, {field, direction}) do
    Ecto.Query.order_by(ecto_query, [s], [{^direction, field(s, ^field)}])
  end

  defp apply_limit(ecto_query, nil), do: Ecto.Query.limit(ecto_query, 1000)
  defp apply_limit(ecto_query, limit_value), do: Ecto.Query.limit(ecto_query, ^limit_value)

  defp apply_offset(ecto_query, nil), do: ecto_query
  defp apply_offset(ecto_query, offset_value), do: Ecto.Query.offset(ecto_query, ^offset_value)
end
