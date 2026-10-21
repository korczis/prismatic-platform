defmodule PrismaticVisitorIntelligence.GDPR.API do
  @moduledoc """
  GDPR compliance API functions.

  Implements:
  - Article 17: Right to Erasure (DELETE /gdpr/data/:visitor_id)
  - Article 15/20: Right to Access/Portability (GET /gdpr/data/:visitor_id)
  - Consent management endpoints

  All endpoints require valid authorization (HMAC or admin token).
  """

  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.Schemas.ComplianceConsent

  alias PrismaticVisitorIntelligence.GDPR.{
    DataDeletionService,
    DataExportService
  }

  require Logger

  @type deletion_result :: %{
          visitor_id: String.t(),
          deleted_at: DateTime.t(),
          deleted_records: map(),
          suppression_added: boolean(),
          confirmation_token: String.t()
        }

  @doc """
  Completely erases all personal data for the specified visitor.
  Adds visitor to permanent suppression list to prevent re-collection.

  Returns deletion confirmation with audit token.
  """
  @spec delete_data(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def delete_data(visitor_id, auth_token) do
    with :ok <- validate_deletion_request(auth_token, visitor_id),
         {:ok, result} <- DataDeletionService.execute_erasure(visitor_id) do
      Logger.info("GDPR erasure completed for #{visitor_id}",
        deleted_records: result.deleted_records,
        confirmation_token: result.confirmation_token
      )

      {:ok,
       %{
         success: true,
         visitor_id: visitor_id,
         deleted_at: DateTime.to_iso8601(result.deleted_at),
         deleted_records: result.deleted_records,
         suppression_added: result.suppression_added,
         confirmation_token: result.confirmation_token,
         message: "All personal data has been permanently erased"
       }}
    else
      {:error, :not_found} ->
        {:error, :not_found}

      {:error, :unauthorized} ->
        {:error, :unauthorized}

      {:error, reason} ->
        Logger.error("GDPR deletion failed for #{visitor_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Returns all personal data for the visitor in portable format.
  Implements GDPR Article 15 (Access) and Article 20 (Portability).

  Formats: :json (default), :csv, :pdf
  """
  @spec export_data(String.t(), atom(), String.t()) :: {:ok, map()} | {:error, term()}
  def export_data(visitor_id, format \\ :json, auth_token) do
    with :ok <- validate_export_request(auth_token, visitor_id),
         {:ok, package} <- DataExportService.export_all(visitor_id, format) do
      Logger.info("GDPR export completed for #{visitor_id}", format: format)
      {:ok, package}
    else
      {:error, :no_data_found} ->
        {:error, :no_data_found}

      {:error, :unauthorized} ->
        {:error, :unauthorized}

      {:error, reason} ->
        Logger.error("GDPR export failed for #{visitor_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Grant consent for specific processing categories.
  """
  # Unrelated pre-existing bug found while fixing a doctrine compile-gate
  # block on this function's dead {:error, reason} clause (see git history)
  # — Article 7 consent management, not Article 15/17/20 tokens, but fixed
  # here anyway since the compile gate already forced touching this
  # function and it crashed on every real call:
  #
  # %ComplianceConsent{} has no :categories or :created_at field — it has
  # discrete :essential/:analytics/:enrichment/:marketing booleans and a
  # :consent_timestamp — so ComplianceConsent.new/1 silently ignored both
  # the requested `categories` list (every category defaulted to false,
  # regardless of what the caller asked for — the opposite of Article 7's
  # "specific consent" requirement) and the `created_at` timestamp, and
  # this function then crashed reading the nonexistent fields back out.
  @spec grant_consent(String.t(), list(String.t())) :: {:ok, map()}
  def grant_consent(visitor_id, categories) do
    consent_data =
      %{fingerprint: visitor_id, consent_timestamp: DateTime.utc_now()}
      |> Map.merge(category_flags(categories))

    {:ok, consent} = ConsentManager.record_consent(consent_data)

    Logger.info("Consent granted for #{visitor_id}", categories: categories)

    {:ok,
     %{
       success: true,
       visitor_id: visitor_id,
       consent_granted: granted_categories(consent),
       granted_at: DateTime.to_iso8601(consent.consent_timestamp)
     }}
  end

  # essential is intentionally NOT settable via the requested category
  # list — it defaults to true in ComplianceConsent.new/1, matching the
  # "strictly necessary" cookie category that does not require consent.
  @spec category_flags(list(String.t())) :: map()
  defp category_flags(categories) do
    %{
      analytics: "analytics" in categories,
      enrichment: "enrichment" in categories,
      marketing: "marketing" in categories
    }
  end

  @spec granted_categories(ComplianceConsent.t()) :: list(String.t())
  defp granted_categories(%ComplianceConsent{} = consent) do
    [:essential, :analytics, :enrichment, :marketing]
    |> Enum.filter(&Map.get(consent, &1))
    |> Enum.map(&Atom.to_string/1)
  end

  @doc """
  Revoke consent for all or specific processing categories.
  """
  @spec revoke_consent(String.t()) :: {:ok, map()}
  def revoke_consent(visitor_id) do
    # ConsentManager.revoke_consent/1 always returns :ok
    :ok = ConsentManager.revoke_consent(visitor_id)
    Logger.info("Consent revoked for #{visitor_id}")

    {:ok,
     %{
       success: true,
       visitor_id: visitor_id,
       message: "Consent has been revoked",
       revoked_at: DateTime.utc_now() |> DateTime.to_iso8601()
     }}
  end

  @doc """
  Get current consent status for visitor.
  """
  # Same field-mismatch bug class as grant_consent/2 above, same root cause:
  # %ComplianceConsent{} has no :categories/:created_at/:version fields — it
  # has :essential/:analytics/:enrichment/:marketing booleans,
  # :consent_timestamp, and :consent_version. This crashed with a KeyError
  # on every real call. Reuses granted_categories/1 for the category list
  # and reads the actual field names for the rest.
  @spec get_consent_status(String.t()) :: {:ok, map()}
  def get_consent_status(visitor_id) do
    case ConsentManager.get_consent(visitor_id) do
      {:ok, consent} ->
        {:ok,
         %{
           visitor_id: visitor_id,
           has_consent: true,
           categories: granted_categories(consent),
           granted_at: DateTime.to_iso8601(consent.consent_timestamp),
           version: consent.consent_version
         }}

      {:error, :not_found} ->
        {:ok,
         %{
           visitor_id: visitor_id,
           has_consent: false,
           categories: [],
           message: "No consent on record"
         }}
    end
  end

  # Private Functions

  @spec validate_deletion_request(String.t(), String.t()) :: :ok | {:error, atom()}
  defp validate_deletion_request(auth_token, visitor_id) do
    cond do
      DataDeletionService.verify_deletion_authorization(auth_token, visitor_id) ->
        :ok

      valid_admin_token?(auth_token) ->
        :ok

      true ->
        {:error, :unauthorized}
    end
  end

  @spec validate_export_request(String.t(), String.t()) :: :ok | {:error, atom()}
  defp validate_export_request(auth_token, visitor_id) do
    # Regression: this used to delegate straight to validate_deletion_request/2
    # ("same validation as deletion, for now"), so export requests were
    # actually authorized against Article 17 deletion tokens — a leaked
    # export link doubled as an erasure authorization, and (after
    # DataExportService/DataDeletionService were split onto distinct
    # Plug.Crypto salts) a real export token was rejected here entirely,
    # since this still checked the deletion verifier. Export now checks
    # its own verifier.
    cond do
      DataExportService.verify_export_authorization(auth_token, visitor_id) ->
        :ok

      valid_admin_token?(auth_token) ->
        :ok

      true ->
        {:error, :unauthorized}
    end
  end

  @spec valid_admin_token?(String.t()) :: boolean()
  defp valid_admin_token?(token) do
    admin_token = Application.get_env(:prismatic_visitor_intelligence, :admin_token)
    admin_token && Plug.Crypto.secure_compare(token, admin_token)
  end
end
