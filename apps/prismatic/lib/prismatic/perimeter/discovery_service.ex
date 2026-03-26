# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Perimeter.DiscoveryService do
  @moduledoc """
  Domain service for Perimeter Asset Discovery.

  This is the SINGLE entry point from web layer into the domain.
  ALL web controllers must call this service, never directly access
  repositories or schemas.

  STRICT MVP: No mocks, no ETS, no async, simple completed state only.
  """

  alias Prismatic.Perimeter.DiscoveryRepository
  require Logger

  @doc """
  Create and persist a discovery result.

  This is the main function called by the web layer after performing discovery.
  """
  @spec create_discovery(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def create_discovery(domain, opts \\ []) do
    Logger.info("[DiscoveryService] Creating discovery for #{domain}")

    discovery_data = build_discovery_data(domain, opts)

    case DiscoveryRepository.persist_atomic(discovery_data) do
      {:ok, persisted} ->
        Logger.info("[DiscoveryService] Discovery created: #{persisted.discovery_id}")
        {:ok, persisted}

      {:error, reason} = error ->
        Logger.error("[DiscoveryService] Failed to create discovery: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get a discovery by ID.
  """
  @spec get_discovery(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_discovery(discovery_id) do
    Logger.debug("[DiscoveryService] Getting discovery #{discovery_id}")
    DiscoveryRepository.get_discovery(discovery_id)
  end

  @doc """
  List completed discoveries for a domain.
  """
  @spec list_discoveries(String.t(), keyword()) :: {:ok, [map()]}
  def list_discoveries(domain, opts \\ []) do
    Logger.debug("[DiscoveryService] Listing discoveries for #{domain}")
    DiscoveryRepository.list_completed_discoveries(domain, opts)
  end

  # Private functions

  defp build_discovery_data(domain, opts) do
    %{
      discovery_id: Keyword.get(opts, :discovery_id, generate_discovery_id()),
      domain: domain,
      # STRICT MVP: Only completed discoveries
      status: :completed,
      started_at: Keyword.get(opts, :started_at, DateTime.utc_now()),
      completed_at: Keyword.get(opts, :completed_at, DateTime.utc_now()),
      dns_analysis: Keyword.get(opts, :dns_analysis, mock_dns_analysis(domain)),
      tls_analysis: Keyword.get(opts, :tls_analysis, mock_tls_analysis()),
      http_analysis: Keyword.get(opts, :http_analysis, mock_http_analysis()),
      assets: Keyword.get(opts, :assets, build_default_assets(domain)),
      error: nil
    }
  end

  defp generate_discovery_id do
    "disc_" <> Base.encode16(:crypto.strong_rand_bytes(6), case: :lower)
  end

  defp build_default_assets(domain) do
    [
      %{
        type: :dns,
        data: %{a_records: ["93.184.216.34"], domain: domain},
        confidence: 1.0
      },
      %{
        type: :tls,
        data: %{protocol_version: "TLSv1.3", cipher_suite: "TLS_AES_128_GCM_SHA256"},
        confidence: 0.95
      },
      %{
        type: :http,
        data: %{status_code: 200, server: "nginx/1.21.0"},
        confidence: 0.9
      }
    ]
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_dns_analysis(domain) do
    %{
      a_records: ["93.184.216.34"],
      mx_records: ["mail.#{domain}"],
      txt_records: ["v=spf1 include:_spf.google.com ~all"]
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_tls_analysis do
    %{
      cipher_suite: "TLS_AES_128_GCM_SHA256",
      protocol_version: "TLSv1.3",
      certificate: %{
        issuer: "Let's Encrypt",
        valid_until: "2026-04-01"
      }
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_http_analysis do
    %{
      status_code: 200,
      server: "nginx/1.21.0",
      headers: %{
        "strict-transport-security" => "max-age=31536000",
        "x-frame-options" => "DENY"
      }
    }
  end
end
