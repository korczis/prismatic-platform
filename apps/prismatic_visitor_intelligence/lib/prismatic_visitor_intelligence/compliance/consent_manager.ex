defmodule PrismaticVisitorIntelligence.Compliance.ConsentManager do
  @moduledoc """
  Manages visitor consent preferences.
  """

  use GenServer

  require Logger

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Schemas.ComplianceConsent

  @cache_table :visitor_enrichment_cache
  @cache_ttl :timer.hours(24 * 365)

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get consent for a visitor.
  """
  @spec get_consent(String.t()) :: {:ok, ComplianceConsent.t()} | {:error, :not_found}
  def get_consent(fingerprint) do
    cache_key = "consent:#{fingerprint}"

    case Cache.get(@cache_table, cache_key) do
      {:ok, consent} -> {:ok, consent}
      _ -> {:error, :not_found}
    end
  end

  @doc """
  Store consent for a visitor.
  """
  @spec store_consent(String.t(), map()) :: {:ok, ComplianceConsent.t()} | {:error, term()}
  def store_consent(fingerprint, consent_data) do
    GenServer.call(__MODULE__, {:store_consent, fingerprint, consent_data})
  end

  @doc """
  Update consent for a visitor.
  """
  @spec update_consent(String.t(), map()) :: {:ok, ComplianceConsent.t()} | {:error, term()}
  def update_consent(fingerprint, updates) do
    GenServer.call(__MODULE__, {:update_consent, fingerprint, updates})
  end

  @doc """
  Revoke all consent for a visitor (GDPR right to erasure).
  """
  @spec revoke_consent(String.t()) :: :ok | {:error, term()}
  def revoke_consent(fingerprint) do
    GenServer.call(__MODULE__, {:revoke_consent, fingerprint})
  end

  @impl true
  def init(_opts) do
    Logger.info("[ConsentManager] Starting...")
    {:ok, %{}}
  end

  @impl true
  def handle_call({:store_consent, fingerprint, consent_data}, _from, state) do
    cache_key = "consent:#{fingerprint}"

    consent = %ComplianceConsent{
      visitor_fingerprint: fingerprint,
      ip_address: Map.get(consent_data, :ip_address, "0.0.0.0"),
      consent_analytics: Map.get(consent_data, :analytics, false),
      consent_marketing: Map.get(consent_data, :marketing, false),
      consent_personalization: Map.get(consent_data, :personalization, false),
      consent_essential: true,
      consent_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      consent_source: Map.get(consent_data, :source, :banner),
      geo_region: Map.get(consent_data, :geo_region)
    }

    Cache.put(@cache_table, cache_key, consent, ttl: @cache_ttl)

    {:reply, {:ok, consent}, state}
  end

  @impl true
  def handle_call({:update_consent, fingerprint, updates}, _from, state) do
    cache_key = "consent:#{fingerprint}"

    case Cache.get(@cache_table, cache_key) do
      {:ok, existing} ->
        updated =
          existing
          |> Map.merge(updates)
          |> Map.put(:consent_timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

        Cache.put(@cache_table, cache_key, updated, ttl: @cache_ttl)
        {:reply, {:ok, updated}, state}

      {:error, :not_found} ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:revoke_consent, fingerprint}, _from, state) do
    cache_key = "consent:#{fingerprint}"
    Cache.delete(@cache_table, cache_key)
    {:reply, :ok, state}
  end
end
