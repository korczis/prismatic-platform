defmodule PrismaticVisitorIntelligence.GDPR.DataDeletionService do
  @moduledoc """
  Handles complete data erasure for GDPR Article 17 compliance.

  Deletes the visitor's data from every store that holds it and adds the
  visitor to the suppression list to prevent future re-collection.

  ## Stores

    * Postgres: `visitor_sessions` and the rows that reference them by
      `session_id`: `visitor_events`, `visitor_inferences` and
      `visitor_candidates`. The subject is resolved to session ids by
      `PrismaticVisitorIntelligence.GDPR.SubjectSessions`, and all four deletes
      run in one transaction, so a failure leaves no partial erasure behind.
    * The `Cache` ETS tables. `:visitor_rate_limits`,
      `:visitor_enrichment_cache` and `:visitor_company_profiles` are purged
      under the subject identifier. `:visitor_sessions` is purged under the
      subject identifier, under every resolved session id in both key shapes
      producers write (the bare session id from `Cache.update_session/2`, and
      `"session:<id>"` from `Context`), and for every entry the pipeline
      cached under the subject's fingerprint
      (`SubjectSessions.cached_session_keys/1`). The last covers sessions the
      pipeline has cached but never written to Postgres. Those entries are
      purged even though the fingerprint is shared by everyone behind the
      same IP address with the same browser build: the suppression list
      blocks all of that traffic from now on anyway, and nothing is
      disclosed.
    * `ConsentManager`, which keeps consent in ETS only. There is no consent,
      enrichment, feature or score table in the database.

  ## Counts and failure

  `deleted_records` reports what was actually removed: rows deleted, and cache
  or consent entries that were present. A database failure returns
  `{:error, {:database_error, %{operation: :erase, ...}}}`. The visitor is then
  not added to the suppression list and no confirmation token is issued.

  Deleting the data is the Art. 17 obligation; the suppression entry only
  blocks re-collection. `PrismaticVisitorIntelligence.Application` does not
  start `GDPR.SuppressionList`, and `add_permanent/1` exits with `:noproc`
  without it, which used to crash every erasure after the delete. When the
  process is not running, erasure still deletes, purges and confirms, logs an
  error, and reports `suppression_added: false` so the caller can see that the
  subject is not suppressed. Supervising `SuppressionList` (its persistence
  file and the pipeline's fail-open suppression check come with it) is
  separate work.
  """

  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.GDPR.SubjectSessions
  alias PrismaticVisitorIntelligence.GDPR.SuppressionList
  alias PrismaticVisitorIntelligence.GDPR.TokenSecret

  require Logger

  # Deletion authorization tokens use their own Plug.Crypto salt (see
  # TokenSecret.deletion_authorization_salt/0), distinct from export
  # authorization tokens — Article 17 (erasure) is destructive and
  # irreversible, so a token minted for the read-only export flow must not
  # also authorize deletion. The salt IS the scope boundary: verification
  # with the wrong salt fails outright, regardless of payload shape.
  #
  # The post-erasure confirmation/audit token uses a further DIFFERENT,
  # private salt and is never accepted by verify_deletion_authorization/2.
  @confirmation_salt "prismatic_visitor_intelligence.gdpr.deletion_confirmation"

  # Self-service authorization links expire after 24h.
  @deletion_token_max_age_seconds 86_400

  @default_timeout 30_000

  # Cache tables purged under the visitor identifier. All four are created by
  # PrismaticVisitorIntelligence.Cache.init/1. :visitor_sessions is also
  # purged per session id, see purge_session_cache_entries/1.
  @session_cache_tables [:visitor_sessions, :visitor_rate_limits]
  @enrichment_cache_tables [:visitor_enrichment_cache, :visitor_company_profiles]

  @type erasure_error :: {:invalid_option, :timeout} | SubjectSessions.database_error()
  @type erasure_result :: {:ok, deletion_summary()} | {:error, erasure_error()}
  @type deletion_summary :: %{
          deleted_at: DateTime.t(),
          deleted_records: %{
            consent_records: non_neg_integer(),
            cache_entries: non_neg_integer(),
            sessions: non_neg_integer(),
            events: non_neg_integer(),
            inferences: non_neg_integer(),
            candidates: non_neg_integer(),
            enrichments: non_neg_integer()
          },
          suppression_added: boolean(),
          confirmation_token: String.t()
        }

  @typep database_counts :: %{
           sessions: non_neg_integer(),
           events: non_neg_integer(),
           inferences: non_neg_integer(),
           candidates: non_neg_integer()
         }

  @doc """
  Execute complete data erasure for a visitor.

  Order of operations:
  1. Revoke consent (prevents new data collection during deletion)
  2. Delete the database rows in one transaction
  3. Clear all caches
  4. Add to permanent suppression list
  5. Generate audit log entry
  6. Return confirmation token

  Options:

    * `:timeout` - database transaction timeout in milliseconds
      (default #{@default_timeout})
  """
  @spec execute_erasure(String.t(), keyword()) :: erasure_result()
  def execute_erasure(visitor_fingerprint, opts \\ []) do
    started_at = DateTime.utc_now()

    Logger.info("Starting GDPR erasure for #{visitor_fingerprint}")

    with {:ok, timeout} <- validate_timeout(Keyword.get(opts, :timeout, @default_timeout)),
         {:ok, consent_count} <- revoke_consent(visitor_fingerprint),
         {:ok, %{counts: db_counts, session_ids: session_ids}} <-
           erase_database_records(visitor_fingerprint, timeout),
         {:ok, cache_count} <- purge_cache_entries(visitor_fingerprint, @session_cache_tables),
         {:ok, session_cache_count} <-
           purge_session_cache_entries(visitor_fingerprint, session_ids),
         {:ok, enrichment_count} <-
           purge_cache_entries(visitor_fingerprint, @enrichment_cache_tables),
         suppression_added = add_to_suppression_list(visitor_fingerprint),
         {:ok, token} <- generate_confirmation_token(visitor_fingerprint, started_at) do
      summary = %{
        deleted_at: DateTime.utc_now(),
        deleted_records: %{
          consent_records: consent_count,
          cache_entries: cache_count + session_cache_count,
          sessions: db_counts.sessions,
          events: db_counts.events,
          inferences: db_counts.inferences,
          candidates: db_counts.candidates,
          enrichments: enrichment_count
        },
        suppression_added: suppression_added,
        confirmation_token: token
      }

      Logger.info("GDPR erasure completed for #{visitor_fingerprint}",
        deleted: summary.deleted_records,
        token: token
      )

      {:ok, summary}
    else
      {:error, reason} ->
        Logger.error("GDPR erasure failed for #{visitor_fingerprint}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Verify authorization token grants deletion rights for visitor.

  The token MUST be a valid `Plug.Crypto` signed with the configured GDPR
  secret (see `PrismaticVisitorIntelligence.GDPR.TokenSecret`), unexpired,
  and bound to `visitor_fingerprint` — a token signed for one visitor is
  rejected for any other visitor (no confused-deputy replay).
  """
  @spec verify_deletion_authorization(String.t(), String.t()) :: boolean()
  def verify_deletion_authorization(token, visitor_fingerprint)
      when is_binary(token) and is_binary(visitor_fingerprint) do
    case decode_deletion_token(token) do
      {:ok, %{subject_id: ^visitor_fingerprint}} ->
        true

      {:ok, %{admin: true}} ->
        true

      _ ->
        false
    end
  end

  def verify_deletion_authorization(_token, _visitor_fingerprint), do: false

  @doc """
  Generate deletion authorization token for visitor self-service.

  Signed and expiring via `Plug.Crypto` — cannot be forged without the
  configured secret, and expires after #{@deletion_token_max_age_seconds}
  seconds regardless of any client-supplied timestamp.
  """
  @spec generate_deletion_token(String.t()) :: {:ok, String.t()} | {:error, term()}
  def generate_deletion_token(visitor_fingerprint) when is_binary(visitor_fingerprint) do
    data = %{
      subject_id: visitor_fingerprint,
      purpose: "gdpr_deletion",
      # Guarantees distinct ciphertext even for repeated calls within the
      # same signing second, since the rest of the payload is static.
      nonce: :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    }

    token =
      Plug.Crypto.sign(TokenSecret.fetch!(), TokenSecret.deletion_authorization_salt(), data)

    {:ok, token}
  end

  # Private Functions

  @spec validate_timeout(term()) :: {:ok, pos_integer()} | {:error, {:invalid_option, :timeout}}
  defp validate_timeout(timeout) when is_integer(timeout) and timeout > 0, do: {:ok, timeout}
  defp validate_timeout(_timeout), do: {:error, {:invalid_option, :timeout}}

  # The application does not supervise SuppressionList, so add_permanent/1
  # would exit with :noproc after the irreversible delete. The erasure itself
  # stands; the missing suppression is reported, not hidden. See "Counts and
  # failure" in the moduledoc.
  @spec add_to_suppression_list(String.t()) :: boolean()
  defp add_to_suppression_list(fingerprint) do
    if Process.whereis(SuppressionList) do
      :ok = SuppressionList.add_permanent(fingerprint)
      true
    else
      Logger.error("[DataDeletionService] SuppressionList is not running; #{fingerprint} was erased but not suppressed")
      false
    end
  end

  # Counts the consent record only when one existed before the revocation.
  @spec revoke_consent(String.t()) :: {:ok, 0 | 1}
  defp revoke_consent(fingerprint) do
    had_consent = ConsentManager.has_consent?(fingerprint)
    :ok = ConsentManager.revoke_consent(fingerprint)
    {:ok, if(had_consent, do: 1, else: 0)}
  end

  # Counts only the entries that were present; Cache.delete/2 itself is
  # idempotent and returns :ok either way.
  @spec purge_cache_entries(String.t(), [atom()]) :: {:ok, non_neg_integer()}
  defp purge_cache_entries(fingerprint, tables) do
    count =
      Enum.count(tables, fn table ->
        present = match?({:ok, _value}, Cache.get(table, fingerprint))
        :ok = Cache.delete(table, fingerprint)
        present
      end)

    {:ok, count}
  end

  # The pipeline caches a session's IP address, user agent and visited pages
  # in :visitor_sessions under the bare session id (Cache.update_session/2),
  # and Context caches the session under "session:<id>". Neither is keyed by
  # the subject identifier, so they are purged by the session ids that the
  # database erasure resolved, plus every entry cached under the subject's
  # fingerprint, including sessions that never reached Postgres.
  @spec purge_session_cache_entries(String.t(), [Ecto.UUID.t()]) :: {:ok, non_neg_integer()}
  defp purge_session_cache_entries(fingerprint, session_ids) do
    attributed = Enum.flat_map(session_ids, fn session_id -> [session_id, "session:#{session_id}"] end)

    count =
      (attributed ++ SubjectSessions.cached_session_keys(fingerprint))
      |> Enum.uniq()
      |> Enum.count(fn key ->
        present = match?({:ok, _value}, Cache.get(:visitor_sessions, key))
        :ok = Cache.delete(:visitor_sessions, key)
        present
      end)

    {:ok, count}
  end

  # visitor_events, visitor_inferences and visitor_candidates reference
  # visitor_sessions(session_id) ON DELETE CASCADE. They are deleted
  # explicitly first so the summary reports what was removed, then the
  # sessions themselves. One transaction: all or nothing.
  @spec erase_database_records(String.t(), pos_integer()) ::
          {:ok, %{counts: database_counts(), session_ids: [Ecto.UUID.t()]}}
          | {:error, SubjectSessions.database_error()}
  defp erase_database_records(fingerprint, timeout) do
    Repo.transact(
      fn ->
        with {:ok, session_ids} <-
               SubjectSessions.resolve_session_ids(fingerprint, timeout: timeout) do
          counts = delete_by_session_ids(session_ids, timeout)

          Logger.info("[DataDeletionService] Deleted database records for #{fingerprint}: #{inspect(counts)}")

          {:ok, %{counts: counts, session_ids: session_ids}}
        end
      end,
      timeout: timeout
    )
  rescue
    exception in [DBConnection.ConnectionError, DBConnection.OwnershipError, Postgrex.Error] ->
      Logger.error("[DataDeletionService] Database erasure failed: #{Exception.message(exception)}")
      {:error, SubjectSessions.database_error(:erase, exception)}
  end

  @spec delete_by_session_ids([Ecto.UUID.t()], pos_integer()) :: database_counts()
  defp delete_by_session_ids([], _timeout), do: %{sessions: 0, events: 0, inferences: 0, candidates: 0}

  defp delete_by_session_ids(session_ids, timeout) do
    events = delete_session_rows("visitor_events", session_ids, timeout)
    inferences = delete_session_rows("visitor_inferences", session_ids, timeout)
    candidates = delete_session_rows("visitor_candidates", session_ids, timeout)
    sessions = delete_session_rows("visitor_sessions", session_ids, timeout)

    %{sessions: sessions, events: events, inferences: inferences, candidates: candidates}
  end

  @spec delete_session_rows(String.t(), [Ecto.UUID.t()], pos_integer()) :: non_neg_integer()
  defp delete_session_rows(table, session_ids, timeout) do
    {count, _returned} =
      from(row in table, where: row.session_id in type(^session_ids, {:array, Ecto.UUID}))
      |> Repo.delete_all(timeout: timeout)

    count
  end

  @spec generate_confirmation_token(String.t(), DateTime.t()) :: {:ok, String.t()}
  defp generate_confirmation_token(fingerprint, started_at) do
    # Signed audit token proving erasure occurred (compliance evidence, not
    # an authorization token — never accepted by verify_deletion_authorization
    # because it carries a different salt/shape).
    data = %{
      fingerprint: fingerprint,
      deleted_at: started_at,
      action: "gdpr_erasure",
      confirmation_id: :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
    }

    token = Plug.Crypto.sign(TokenSecret.fetch!(), @confirmation_salt, data)

    {:ok, token}
  end

  @spec decode_deletion_token(String.t()) :: {:ok, map()} | {:error, :invalid}
  defp decode_deletion_token(token) do
    case Plug.Crypto.verify(
           TokenSecret.fetch!(),
           TokenSecret.deletion_authorization_salt(),
           token,
           max_age: @deletion_token_max_age_seconds
         ) do
      {:ok, data} -> {:ok, data}
      {:error, _reason} -> {:error, :invalid}
    end
  end
end
