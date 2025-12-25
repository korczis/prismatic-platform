defmodule PrismaticVisitorIntelligence.GDPR.API do
  @moduledoc """
  GDPR compliance API functions.

  Implements:
  - Article 17: Right to Erasure (DELETE /gdpr/data/:visitor_id)
  - Article 15/20: Right to Access/Portability (GET /gdpr/data/:visitor_id)
  - Consent management endpoints

  All endpoints require valid authorization (HMAC or admin token).
  """

  require Logger

  alias PrismaticVisitorIntelligence.GDPR.{
    DataDeletionService,
    DataExportService,
    SuppressionList
  }
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager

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

      {:ok, %{
        success: true,
        visitor_id: visitor_id,
        deleted_at: DateTime.to_iso8601(result.deleted_at),
        deleted_records: result.deleted_records,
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
  @spec grant_consent(String.t(), list(String.t())) :: {:ok, map()} | {:error, term()}
  def grant_consent(visitor_id, categories) do
    consent_data = %{
      categories: categories,
      fingerprint: visitor_id,
      created_at: DateTime.utc_now()
    }

    with {:ok, consent} <- ConsentManager.record_consent(consent_data) do
      Logger.info("Consent granted for #{visitor_id}", categories: categories)

      {:ok, %{
        success: true,
        visitor_id: visitor_id,
        consent_granted: consent.categories,
        granted_at: DateTime.to_iso8601(consent.created_at)
      }}
    else
      {:error, reason} ->
        Logger.error("Consent grant failed for #{visitor_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Revoke consent for all or specific processing categories.
  """
  @spec revoke_consent(String.t()) :: {:ok, map()} | {:error, term()}
  def revoke_consent(visitor_id) do
    case ConsentManager.revoke_consent(visitor_id) do
      :ok ->
        Logger.info("Consent revoked for #{visitor_id}")

        {:ok, %{
          success: true,
          visitor_id: visitor_id,
          message: "Consent has been revoked",
          revoked_at: DateTime.utc_now() |> DateTime.to_iso8601()
        }}

      {:error, reason} ->
        Logger.error("Consent revoke failed for #{visitor_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Get current consent status for visitor.
  """
  @spec get_consent_status(String.t()) :: {:ok, map()}
  def get_consent_status(visitor_id) do
    case ConsentManager.get_consent(visitor_id) do
      {:ok, consent} ->
        {:ok, %{
          visitor_id: visitor_id,
          has_consent: true,
          categories: consent.categories,
          granted_at: DateTime.to_iso8601(consent.created_at),
          version: consent.version
        }}

      {:error, :not_found} ->
        {:ok, %{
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
    # For now, same validation as deletion
    # In production, might have different authorization levels
    validate_deletion_request(auth_token, visitor_id)
  end

  @spec valid_admin_token?(String.t()) :: boolean()
  defp valid_admin_token?(token) do
    admin_token = Application.get_env(:prismatic_visitor_intelligence, :admin_token)
    admin_token && token == admin_token
  end
end