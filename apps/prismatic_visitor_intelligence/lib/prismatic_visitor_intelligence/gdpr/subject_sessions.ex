defmodule PrismaticVisitorIntelligence.GDPR.SubjectSessions do
  @moduledoc """
  Maps a GDPR data subject identifier to the `visitor_sessions` rows that hold
  that subject's data.

  ## Why the mapping exists

  The visitor tables are created by
  `apps/prismatic/priv/repo/migrations/20251216195134_add_visitor_intelligence_tables.exs`.
  `visitor_sessions` is keyed by `session_id` and carries the subject identifiers
  (`fingerprint`, `visitor_id`). `visitor_events`, `visitor_inferences` and
  `visitor_candidates` reference a session through `session_id` only. None of
  them has a `visitor_id` column. Every export (Art. 15/20) and erasure (Art. 17)
  therefore resolves the subject to session ids first, then reads or deletes the
  child rows by `session_id`.

  ## Matching rule

  The GDPR API receives the identifier that `ConsentManager` and `SuppressionList`
  key on, the visitor fingerprint. A session belongs to the subject when:

    * its `fingerprint` equals the identifier, or
    * the identifier is a canonical 36-character UUID and the session's
      `visitor_id` or `session_id` equals it.

  Only the canonical text form counts as a UUID. `Ecto.UUID.cast/1` also accepts
  any 16-byte binary as a raw UUID, and fingerprints are exactly 16 characters
  long. Without the length check, a fingerprint would also match an unrelated
  `visitor_id` that happens to have the same bytes.

  ## Attribution is by stored identifier only

  A session is never attributed to a subject by recomputing a fingerprint from
  its `ip_address` and `user_agent`. Every visitor behind one NAT or proxy with
  the same browser build shares that hash, so such a match would export other
  people's `person_*` and company fields in an Art. 15 answer and delete their
  rows in an Art. 17 erasure.

  `Pipeline.DatabaseStorage` would store a hash of
  `"<ip>:<user agent>:<screen resolution>"`, which differs from the consent
  fingerprint (`visitor_fingerprint/2`). It writes no rows on the current
  schema: its `VisitorSession` schema selects a `person_verified` column that
  the migration does not create, so `store_batch/1` raises before inserting.
  Aligning the stored identifier with the consent fingerprint belongs with
  fixing that writer. Until then a pipeline subject is resolved from the
  `:visitor_sessions` cache, see `cached_session_keys/1`.

  ## Failure

  A database failure is returned as a typed `t:database_error/0`. It is never
  turned into an empty result, because an unreadable store must not look like a
  subject with no data.
  """

  import Ecto.Query

  alias Prismatic.Repo

  @default_timeout 30_000

  @typedoc "A database failure, tagged with the GDPR operation that hit it."
  @type database_error ::
          {:database_error, %{operation: atom(), exception: module(), message: String.t()}}

  @doc """
  Returns the ids (canonical UUID strings) of every session that belongs to `subject_id`.

  Options:

    * `:timeout` - query timeout in milliseconds (default #{@default_timeout})
  """
  @spec resolve_session_ids(String.t(), keyword()) ::
          {:ok, [Ecto.UUID.t()]} | {:error, database_error()}
  def resolve_session_ids(subject_id, opts \\ []) when is_binary(subject_id) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    query =
      from(vs in "visitor_sessions",
        where: ^subject_filter(subject_id),
        order_by: [asc: vs.session_id],
        select: type(vs.session_id, Ecto.UUID)
      )

    # PERF:UNBOUNDED_OK - every session of the subject must be returned; a cap
    # would silently truncate an Art. 15 export or an Art. 17 erasure.
    {:ok, Repo.all(query, timeout: timeout)}
  rescue
    exception in [DBConnection.ConnectionError, DBConnection.OwnershipError, Postgrex.Error] ->
      {:error, database_error(:resolve_sessions, exception)}
  end

  @doc """
  Returns true only for the canonical 36-character text form of a UUID.
  """
  @spec canonical_uuid?(String.t()) :: boolean()
  def canonical_uuid?(value) when is_binary(value) and byte_size(value) == 36 do
    match?({:ok, _}, Ecto.UUID.cast(value))
  end

  def canonical_uuid?(_value), do: false

  @doc """
  Builds the typed error for a database exception raised during `operation`.
  """
  @spec database_error(atom(), Exception.t()) :: database_error()
  def database_error(operation, %module{} = exception) when is_atom(operation) do
    {:database_error, %{operation: operation, exception: module, message: Exception.message(exception)}}
  end

  @doc """
  Computes the visitor fingerprint from an IP address and a user agent:
  the first 16 lowercase hex characters of `sha256("<ip>:<user agent>")`. This is
  how `Pipeline.BroadwayPipeline` derives `:visitor_fingerprint`, the key of its
  suppression check, from the event fields it then caches. A nil value counts
  as the empty string.
  """
  @spec visitor_fingerprint(term(), term()) :: String.t()
  def visitor_fingerprint(ip_address, user_agent) do
    :sha256
    |> :crypto.hash("#{ip_address}:#{user_agent}")
    |> Base.encode16(case: :lower)
    |> binary_part(0, 16)
  end

  @doc """
  Returns the keys of the `:visitor_sessions` cache entries that the pipeline
  cached for `subject_id`.

  `Cache.update_session/2` keys an entry by the event's session id and stores
  the event's raw `ip_address` and `user_agent` in it. The pipeline computed
  the subject's fingerprint from exactly those two values, so recomputing it
  from the entry identifies the entries collected under that fingerprint.
  Erasure purges them. Export does not disclose them unless the session is
  attributed in the database, because the fingerprint does not tell apart
  people who share an IP address and a browser build.
  """
  @spec cached_session_keys(String.t()) :: [term()]
  def cached_session_keys(subject_id) when is_binary(subject_id) do
    :ets.foldl(
      fn
        {key, %{ip_address: ip, user_agent: ua}, _expires_at}, acc
        when (is_binary(ip) or is_nil(ip)) and (is_binary(ua) or is_nil(ua)) ->
          if visitor_fingerprint(ip, ua) == subject_id, do: [key | acc], else: acc

        _entry, acc ->
          acc
      end,
      [],
      :visitor_sessions
    )
  end

  @spec subject_filter(String.t()) :: Ecto.Query.dynamic_expr()
  defp subject_filter(subject_id) do
    by_fingerprint = dynamic([vs], vs.fingerprint == ^subject_id)

    if canonical_uuid?(subject_id) do
      dynamic(
        [vs],
        ^by_fingerprint or vs.visitor_id == type(^subject_id, Ecto.UUID) or
          vs.session_id == type(^subject_id, Ecto.UUID)
      )
    else
      by_fingerprint
    end
  end
end
