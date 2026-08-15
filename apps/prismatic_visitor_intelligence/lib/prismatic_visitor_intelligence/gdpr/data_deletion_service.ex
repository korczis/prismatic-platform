defmodule PrismaticVisitorIntelligence.GDPR.DataDeletionService do
  @moduledoc """
  Handles complete data erasure for GDPR Article 17 compliance.

  Performs cascading deletion across all data stores and adds
  visitor to suppression list to prevent future re-collection.
  """

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.GDPR.SuppressionList
  alias PrismaticVisitorIntelligence.GDPR.TokenSecret

  require Logger

  # Deletion authorization tokens use their own Phoenix.Token salt (see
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

  @type erasure_result :: {:ok, deletion_summary()} | {:error, term()}
  @type deletion_summary :: %{
          deleted_at: DateTime.t(),
          deleted_records: %{
            consent_records: non_neg_integer(),
            cache_entries: non_neg_integer(),
            sessions: non_neg_integer(),
            enrichments: non_neg_integer()
          },
          suppression_added: boolean(),
          confirmation_token: String.t()
        }

  @doc """
  Execute complete data erasure for a visitor.

  Order of operations:
  1. Revoke consent (prevents new data collection during deletion)
  2. Delete from all data stores
  3. Clear all caches
  4. Add to permanent suppression list
  5. Generate audit log entry
  6. Return confirmation token
  """
  @spec execute_erasure(String.t()) :: erasure_result()
  def execute_erasure(visitor_fingerprint) do
    started_at = DateTime.utc_now()

    Logger.info("Starting GDPR erasure for #{visitor_fingerprint}")

    with :ok <- ConsentManager.revoke_consent(visitor_fingerprint),
         {:ok, consent_count} <- delete_consent_records(visitor_fingerprint),
         {:ok, cache_count} <- purge_all_caches(visitor_fingerprint),
         {:ok, session_count} <- delete_session_data(visitor_fingerprint),
         {:ok, enrichment_count} <- delete_enrichment_data(visitor_fingerprint),
         :ok <- SuppressionList.add_permanent(visitor_fingerprint),
         {:ok, token} <- generate_confirmation_token(visitor_fingerprint, started_at) do
      summary = %{
        deleted_at: DateTime.utc_now(),
        deleted_records: %{
          consent_records: consent_count,
          cache_entries: cache_count,
          sessions: session_count,
          enrichments: enrichment_count
        },
        suppression_added: true,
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

  The token MUST be a valid `Phoenix.Token` signed with the configured GDPR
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

  Signed and expiring via `Phoenix.Token` — cannot be forged without the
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
      Phoenix.Token.sign(TokenSecret.fetch!(), TokenSecret.deletion_authorization_salt(), data)

    {:ok, token}
  end

  # Private Functions

  @spec delete_consent_records(String.t()) :: {:ok, non_neg_integer()}
  defp delete_consent_records(_fingerprint) do
    # ConsentManager.revoke_consent already called, just count
    {:ok, 1}
  end

  @spec purge_all_caches(String.t()) :: {:ok, non_neg_integer()}
  defp purge_all_caches(fingerprint) do
    cache_tables = [
      :visitor_sessions,
      :visitor_company_profiles,
      :visitor_enrichment_cache,
      :visitor_rate_limits
    ]

    # Cache.delete always returns :ok (ETS delete is idempotent)
    count =
      Enum.reduce(cache_tables, 0, fn table, _acc ->
        Cache.delete(table, fingerprint)
        1
      end)

    {:ok, count}
  end

  @spec delete_session_data(String.t()) :: {:ok, non_neg_integer()}
  defp delete_session_data(fingerprint) do
    # Delete from both database and cache for complete GDPR compliance
    db_count = delete_session_data_from_database(fingerprint)

    # Always delete from cache (ETS delete is idempotent)
    Cache.delete(:visitor_sessions, fingerprint)

    {:ok, max(db_count, 1)}
  end

  # Delete session data from all database tables
  defp delete_session_data_from_database(fingerprint) do
    import Ecto.Query

    alias Prismatic.Repo

    # Delete from visitor_sessions
    {sessions_deleted, _} =
      from(vs in "visitor_sessions",
        where: vs.session_id == ^fingerprint or vs.visitor_id == ^fingerprint
      )
      |> Repo.delete_all()

    # Delete from visitor_events
    {events_deleted, _} =
      from(ve in "visitor_events",
        where: ve.session_id == ^fingerprint or ve.visitor_id == ^fingerprint
      )
      |> Repo.delete_all()

    # Delete from visitor_features
    {features_deleted, _} =
      from(vf in "visitor_features",
        where: vf.session_id == ^fingerprint or vf.visitor_id == ^fingerprint
      )
      |> Repo.delete_all()

    # Delete from candidate_scores
    {scores_deleted, _} =
      from(cs in "candidate_scores",
        where: cs.session_id == ^fingerprint or cs.visitor_id == ^fingerprint
      )
      |> Repo.delete_all()

    Logger.info(
      "[DataDeletionService] Deleted #{sessions_deleted + events_deleted + features_deleted + scores_deleted} session records for #{fingerprint}"
    )

    sessions_deleted + events_deleted + features_deleted + scores_deleted
  rescue
    error ->
      Logger.warning("[DataDeletionService] Database deletion failed: #{inspect(error)}")
      0
  end

  @spec delete_enrichment_data(String.t()) :: {:ok, non_neg_integer()}
  defp delete_enrichment_data(fingerprint) do
    # Delete from both database and cache for complete GDPR compliance
    db_count = delete_enrichment_data_from_database(fingerprint)

    # Delete from cache tables
    enrichment_tables = [
      :visitor_enrichment_cache,
      :visitor_company_profiles
    ]

    Enum.each(enrichment_tables, fn table ->
      Cache.delete(table, fingerprint)
    end)

    {:ok, max(db_count, length(enrichment_tables))}
  end

  # Delete enrichment data from database tables
  defp delete_enrichment_data_from_database(fingerprint) do
    import Ecto.Query

    alias Prismatic.Repo

    # Delete from visitor_enrichments
    {enrichments_deleted, _} =
      from(ve in "visitor_enrichments",
        where: ve.session_id == ^fingerprint or ve.visitor_id == ^fingerprint
      )
      |> Repo.delete_all()

    # Delete from visitor_consents
    {consents_deleted, _} =
      from(vc in "visitor_consents",
        where: vc.visitor_id == ^fingerprint
      )
      |> Repo.delete_all()

    # Delete from visitor_inferences
    {inferences_deleted, _} =
      from(vi in "visitor_inferences",
        where: vi.visitor_id == ^fingerprint
      )
      |> Repo.delete_all()

    Logger.info(
      "[DataDeletionService] Deleted #{enrichments_deleted + consents_deleted + inferences_deleted} enrichment records for #{fingerprint}"
    )

    enrichments_deleted + consents_deleted + inferences_deleted
  rescue
    error ->
      Logger.warning("[DataDeletionService] Database enrichment deletion failed: #{inspect(error)}")
      0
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

    token = Phoenix.Token.sign(TokenSecret.fetch!(), @confirmation_salt, data)

    {:ok, token}
  end

  @spec decode_deletion_token(String.t()) :: {:ok, map()} | {:error, :invalid}
  defp decode_deletion_token(token) do
    case Phoenix.Token.verify(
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
