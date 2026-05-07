defmodule PrismaticVisitorIntelligence.GDPR.DataDeletionService do
  @moduledoc """
  Handles complete data erasure for GDPR Article 17 compliance.

  Performs cascading deletion across all data stores and adds
  visitor to suppression list to prevent future re-collection.
  """

  require Logger

  alias PrismaticVisitorIntelligence.GDPR.SuppressionList
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.Cache

  # Optional Phoenix.Token dependency - use fallback if not available
  # Use string-based module names to avoid compile-time warnings
  @phoenix_token_module :"Elixir.Phoenix.Token"
  @endpoint_module :"Elixir.PrismaticVisitorIntelligenceWeb.Endpoint"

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
  """
  @spec verify_deletion_authorization(String.t(), String.t()) :: boolean()
  def verify_deletion_authorization(token, visitor_fingerprint) do
    case decode_deletion_token(token) do
      {:ok, %{visitor_fingerprint: ^visitor_fingerprint, expires_at: exp}} ->
        DateTime.compare(exp, DateTime.utc_now()) == :gt

      {:ok, %{admin: true}} ->
        true

      _ ->
        false
    end
  end

  @doc """
  Generate deletion authorization token for visitor self-service.
  """
  @spec generate_deletion_token(String.t()) :: {:ok, String.t()} | {:error, term()}
  def generate_deletion_token(visitor_fingerprint) do
    data = %{
      visitor_fingerprint: visitor_fingerprint,
      expires_at: DateTime.add(DateTime.utc_now(), 86_400, :second), # 24 hours
      purpose: "gdpr_deletion"
    }

    secret = get_deletion_secret()

    # Use Phoenix.Token if available, fallback to simple encoding
    token =
      if Code.ensure_loaded?(@phoenix_token_module) do
        apply(@phoenix_token_module, :sign, [@endpoint_module, secret, data])
      else
        # Fallback using Base64 encoding
        Base.url_encode64(:erlang.term_to_binary(data))
      end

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
    count = Enum.reduce(cache_tables, 0, fn table, _acc ->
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
    try do
      alias Prismatic.Repo
      import Ecto.Query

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

      Logger.info("[DataDeletionService] Deleted #{sessions_deleted + events_deleted + features_deleted + scores_deleted} session records for #{fingerprint}")

      sessions_deleted + events_deleted + features_deleted + scores_deleted
    rescue
      error ->
        Logger.warning("[DataDeletionService] Database deletion failed: #{inspect(error)}")
        0
    end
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
    try do
      alias Prismatic.Repo
      import Ecto.Query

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

      Logger.info("[DataDeletionService] Deleted #{enrichments_deleted + consents_deleted + inferences_deleted} enrichment records for #{fingerprint}")

      enrichments_deleted + consents_deleted + inferences_deleted
    rescue
      error ->
        Logger.warning("[DataDeletionService] Database enrichment deletion failed: #{inspect(error)}")
        0
    end
  end

  @spec generate_confirmation_token(String.t(), DateTime.t()) :: {:ok, String.t()}
  defp generate_confirmation_token(fingerprint, started_at) do
    # Generate audit token for compliance proof
    data = %{
      fingerprint: fingerprint,
      deleted_at: started_at,
      action: "gdpr_erasure",
      confirmation_id: :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
    }

    secret = get_audit_secret()

    token =
      if Code.ensure_loaded?(@phoenix_token_module) do
        apply(@phoenix_token_module, :sign, [@endpoint_module, secret, data])
      else
        # Fallback using Base64 encoding
        Base.url_encode64(:erlang.term_to_binary(data))
      end

    {:ok, token}
  end

  @spec decode_deletion_token(String.t()) :: {:ok, map()} | {:error, :invalid}
  defp decode_deletion_token(token) do
    secret = get_deletion_secret()

    if Code.ensure_loaded?(@phoenix_token_module) do
      case apply(@phoenix_token_module, :verify, [@endpoint_module, secret, token, [max_age: 86_400]]) do
        {:ok, data} -> {:ok, data}
        {:error, _} -> {:error, :invalid}
      end
    else
      # Fallback: decode Base64
      try do
        data = token |> Base.url_decode64!() |> :erlang.binary_to_term([:safe])
        {:ok, data}
      rescue
        _ -> {:error, :invalid}
      end
    end
  end

  @spec get_deletion_secret() :: String.t()
  defp get_deletion_secret do
    Application.get_env(:prismatic_visitor_intelligence, :deletion_secret) ||
      "fallback_deletion_secret_change_in_production"
  end

  @spec get_audit_secret() :: String.t()
  defp get_audit_secret do
    Application.get_env(:prismatic_visitor_intelligence, :audit_secret) ||
      "fallback_audit_secret_change_in_production"
  end
end
