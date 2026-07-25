defmodule Prismatic.Observability.Queries do
  @moduledoc """
  Read-side query API for the observability event store. Used by the
  LiveView UI explorer, mix tasks, and `AutohealBridge`.

  Every query is parameterised, scoped to recent time windows where
  appropriate, and returns plain `LogEvent` structs (not Ecto query
  builder values) so callers don't need Ecto knowledge.
  """

  import Ecto.Query, warn: false

  alias Prismatic.Observability.LogEvent

  @default_limit 200

  @type filter ::
          {:level, atom()}
          | {:min_level, atom()}
          | {:subsystem, String.t()}
          | {:event_type, String.t()}
          | {:request_id, String.t()}
          | {:trace_id, String.t()}
          | {:case_id, String.t()}
          | {:fingerprint, String.t()}
          | {:autoheal_only, boolean()}
          | {:min_severity, integer()}
          | {:since, DateTime.t()}
          | {:until, DateTime.t()}
          | {:search, String.t()}
          | {:tags, [String.t()]}

  @doc """
  Return up to `limit` most-recent events matching `filters`. Default
  ordering: timestamp DESC.

  Filters are AND-combined.
  """
  @spec list(repo :: module(), [filter()], keyword()) :: [LogEvent.t()]
  def list(repo \\ Prismatic.Repo, filters \\ [], opts \\ []) do
    limit = Keyword.get(opts, :limit, @default_limit) |> min(2_000)
    offset = Keyword.get(opts, :offset, 0)

    LogEvent
    |> apply_filters(filters)
    |> order_by([e], desc: e.timestamp)
    |> limit(^limit)
    |> offset(^offset)
    |> repo.all()
  rescue
    _e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
      []
  end

  @doc "Total count for the same filter set (used for pagination)."
  @spec count(repo :: module(), [filter()]) :: non_neg_integer()
  def count(repo \\ Prismatic.Repo, filters \\ []) do
    LogEvent
    |> apply_filters(filters)
    |> select([e], count(e.id))
    |> repo.one()
    |> Kernel.||(0)
  rescue
    _e in [
      Ecto.QueryError,
      Ecto.Query.CastError,
      Ecto.MultipleResultsError,
      DBConnection.ConnectionError,
      Postgrex.Error
    ] ->
      0
  end

  @doc "Fetch a single event by id, or nil."
  @spec get(repo :: module(), Ecto.UUID.t()) :: LogEvent.t() | nil
  def get(repo \\ Prismatic.Repo, id) when is_binary(id) do
    repo.get(LogEvent, id)
  rescue
    _e in [
      Ecto.QueryError,
      Ecto.Query.CastError,
      Ecto.MultipleResultsError,
      DBConnection.ConnectionError,
      Postgrex.Error
    ] ->
      nil
  end

  @doc """
  Returns events sharing a request_id, ordered by timestamp ASC for
  timeline display.
  """
  @spec correlated_by_request(repo :: module(), String.t(), pos_integer()) :: [LogEvent.t()]
  def correlated_by_request(repo \\ Prismatic.Repo, request_id, limit \\ 200)
      when is_binary(request_id) do
    LogEvent
    |> where([e], e.request_id == ^request_id)
    |> order_by([e], asc: e.timestamp)
    |> limit(^limit)
    |> repo.all()
  rescue
    _e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
      []
  end

  @doc "Returns events sharing a trace_id."
  @spec correlated_by_trace(repo :: module(), String.t(), pos_integer()) :: [LogEvent.t()]
  def correlated_by_trace(repo \\ Prismatic.Repo, trace_id, limit \\ 200)
      when is_binary(trace_id) do
    LogEvent
    |> where([e], e.trace_id == ^trace_id)
    |> order_by([e], asc: e.timestamp)
    |> limit(^limit)
    |> repo.all()
  rescue
    _e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
      []
  end

  @doc "Returns events sharing a case_id."
  @spec correlated_by_case(repo :: module(), String.t(), pos_integer()) :: [LogEvent.t()]
  def correlated_by_case(repo \\ Prismatic.Repo, case_id, limit \\ 200)
      when is_binary(case_id) do
    LogEvent
    |> where([e], e.case_id == ^case_id)
    |> order_by([e], asc: e.timestamp)
    |> limit(^limit)
    |> repo.all()
  rescue
    _e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
      []
  end

  @doc """
  Recent occurrences of a fingerprint cluster, plus aggregate stats:

      %{
        count: integer,
        first_seen: DateTime.t(),
        last_seen: DateTime.t(),
        max_severity: integer,
        unique_modules: integer,
        sample: [LogEvent.t()]
      }
  """
  @spec fingerprint_cluster(repo :: module(), String.t(), pos_integer()) :: map()
  def fingerprint_cluster(repo \\ Prismatic.Repo, fingerprint, sample_limit \\ 10)
      when is_binary(fingerprint) do
    base = from(e in LogEvent, where: e.fingerprint == ^fingerprint)

    stats =
      base
      |> select([e], %{
        count: count(e.id),
        first_seen: min(e.timestamp),
        last_seen: max(e.timestamp),
        max_severity: max(e.severity_score)
      })
      |> repo.one() || %{count: 0, first_seen: nil, last_seen: nil, max_severity: 0}

    sample =
      base
      |> order_by([e], desc: e.timestamp)
      |> limit(^sample_limit)
      |> repo.all()

    Map.put(stats, :sample, sample)
  rescue
    _e in [
      Ecto.QueryError,
      Ecto.Query.CastError,
      Ecto.MultipleResultsError,
      DBConnection.ConnectionError,
      Postgrex.Error
    ] ->
      %{count: 0, first_seen: nil, last_seen: nil, max_severity: 0, sample: []}
  end

  @doc """
  Top fingerprints in a time window, ordered by occurrence count desc.
  Returns list of `%{fingerprint: ..., count: ..., last_seen: ..., level: ...}`.
  """
  @spec top_fingerprints(repo :: module(), DateTime.t(), pos_integer()) :: [map()]
  def top_fingerprints(repo \\ Prismatic.Repo, since, limit \\ 25) do
    from(e in LogEvent,
      where: e.timestamp >= ^since and not is_nil(e.fingerprint),
      group_by: [e.fingerprint, e.level],
      select: %{
        fingerprint: e.fingerprint,
        level: e.level,
        count: count(e.id),
        last_seen: max(e.timestamp),
        max_severity: max(e.severity_score)
      },
      order_by: [desc: count(e.id)],
      limit: ^limit
    )
    |> repo.all()
  rescue
    _e in [Ecto.QueryError, Ecto.Query.CastError, DBConnection.ConnectionError, Postgrex.Error] ->
      []
  end

  # ---- private filter helpers

  defp apply_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:level, level}, q when is_atom(level) ->
        from(e in q, where: e.level == ^level)

      {:min_level, level}, q when is_atom(level) ->
        levels = levels_at_least(level)
        from(e in q, where: e.level in ^levels)

      {:subsystem, sub}, q when is_binary(sub) ->
        from(e in q, where: e.subsystem == ^sub)

      {:event_type, et}, q when is_binary(et) ->
        from(e in q, where: e.event_type == ^et)

      {:request_id, id}, q when is_binary(id) ->
        from(e in q, where: e.request_id == ^id)

      {:trace_id, id}, q when is_binary(id) ->
        from(e in q, where: e.trace_id == ^id)

      {:case_id, id}, q when is_binary(id) ->
        from(e in q, where: e.case_id == ^id)

      {:fingerprint, fp}, q when is_binary(fp) ->
        from(e in q, where: e.fingerprint == ^fp)

      {:autoheal_only, true}, q ->
        from(e in q, where: e.autoheal_candidate == true)

      {:min_severity, n}, q when is_integer(n) ->
        from(e in q, where: e.severity_score >= ^n)

      {:since, %DateTime{} = ts}, q ->
        from(e in q, where: e.timestamp >= ^ts)

      {:until, %DateTime{} = ts}, q ->
        from(e in q, where: e.timestamp <= ^ts)

      {:search, term}, q when is_binary(term) and term != "" ->
        pat = "%" <> term <> "%"
        from(e in q, where: ilike(e.message, ^pat))

      {:tags, tags}, q when is_list(tags) and tags != [] ->
        from(e in q, where: fragment("? && ?", e.tags, ^tags))

      _, q ->
        q
    end)
  end

  @level_order [
    debug: 0,
    info: 10,
    notice: 20,
    warning: 30,
    error: 40,
    critical: 50,
    alert: 60,
    emergency: 70
  ]

  defp levels_at_least(level) do
    threshold = Keyword.get(@level_order, level, 0)

    @level_order
    |> Enum.filter(fn {_l, n} -> n >= threshold end)
    |> Enum.map(fn {l, _} -> l end)
  end
end
