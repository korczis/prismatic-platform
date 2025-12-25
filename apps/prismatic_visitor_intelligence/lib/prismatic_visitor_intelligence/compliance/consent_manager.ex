defmodule PrismaticVisitorIntelligence.Compliance.ConsentManager do
  @moduledoc """
  Manages visitor consent preferences.

  Provides storage and retrieval of consent records with
  ETS-based caching for fast access.
  """

  alias PrismaticVisitorIntelligence.Schemas.ComplianceConsent
  alias PrismaticVisitorIntelligence.Cache

  @consent_table :visitor_consent

  @doc """
  Get consent record for a fingerprint.
  """
  @spec get_consent(String.t()) :: {:ok, ComplianceConsent.t()} | {:error, :not_found}
  def get_consent(fingerprint) when is_binary(fingerprint) do
    Cache.get(@consent_table, fingerprint)
  end

  @doc """
  Store consent record.
  """
  @spec store_consent(ComplianceConsent.t()) :: :ok
  def store_consent(%ComplianceConsent{} = consent) do
    Cache.put(@consent_table, consent.fingerprint, consent, ttl: :timer.hours(8760))
    :ok
  end

  @doc """
  Create and store consent from attributes.
  """
  @spec record_consent(map()) :: {:ok, ComplianceConsent.t()}
  def record_consent(attrs) when is_map(attrs) do
    consent = ComplianceConsent.new(attrs)
    store_consent(consent)
    {:ok, consent}
  end

  @doc """
  Check if we have consent for a fingerprint.
  """
  @spec has_consent?(String.t()) :: boolean()
  def has_consent?(fingerprint) when is_binary(fingerprint) do
    case get_consent(fingerprint) do
      {:ok, _} -> true
      {:error, :not_found} -> false
    end
  end

  @doc """
  Revoke consent for a fingerprint.
  """
  @spec revoke_consent(String.t()) :: :ok
  def revoke_consent(fingerprint) when is_binary(fingerprint) do
    Cache.delete(@consent_table, fingerprint)
    :ok
  end
end
