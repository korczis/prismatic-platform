defmodule PerimeterStandalone.DiscoveryService do
  @moduledoc """
  Domain service for Perimeter Asset Discovery - REAL functionality mode.

  This is the standalone version that uses:
  - Real NetworkAnalyzer for DNS/TLS/HTTP analysis
  - PerimeterStandalone.DiscoveryRepository for persistence
  - NO mocks or stubs - everything runs real

  Replaces Prismatic.Perimeter.DiscoveryService for standalone operation.
  """

  alias PerimeterStandalone.DiscoveryRepository
  alias PrismaticPerimeterWeb.Discovery.NetworkAnalyzer
  require Logger

  @doc """
  Create and persist a discovery result using REAL network analysis.

  This function performs actual network analysis and persistence.
  """
  @spec create_discovery(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def create_discovery(domain, opts \\ []) do
    Logger.info("[DiscoveryService] Creating REAL discovery for #{domain}")

    discovery_id = Keyword.get(opts, :discovery_id, generate_discovery_id())
    started_at = Keyword.get(opts, :started_at, DateTime.utc_now())

    # REAL network analysis using NetworkAnalyzer
    case perform_real_network_analysis(domain, opts) do
      {:ok, analysis_data} ->
        discovery_data = %{
          discovery_id: discovery_id,
          domain: domain,
          status: :completed,
          started_at: started_at,
          completed_at: DateTime.utc_now(),
          dns_analysis: analysis_data.dns,
          tls_analysis: analysis_data.tls,
          http_analysis: analysis_data.http,
          assets: extract_assets_from_analysis(analysis_data)
        }

        case DiscoveryRepository.persist_atomic(discovery_data) do
          {:ok, persisted} ->
            Logger.info("[DiscoveryService] REAL discovery created: #{persisted.discovery_id}")
            {:ok, persisted}
          {:error, reason} = error ->
            Logger.error("[DiscoveryService] Failed to persist discovery: #{inspect(reason)}")
            error
        end

      {:error, reason} ->
        # Analysis failed - persist failed discovery
        discovery_data = %{
          discovery_id: discovery_id,
          domain: domain,
          status: :failed,
          started_at: started_at,
          completed_at: DateTime.utc_now(),
          error: "Network analysis failed: #{reason}",
          assets: []
        }

        case DiscoveryRepository.persist_atomic(discovery_data) do
          {:ok, persisted} ->
            Logger.warning("[DiscoveryService] Failed discovery persisted: #{persisted.discovery_id}")
            {:error, :dependency_failed}
          {:error, db_error} ->
            Logger.error("[DiscoveryService] Failed to persist failed discovery: #{inspect(db_error)}")
            {:error, :service_unavailable}
        end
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

  # Perform REAL network analysis using NetworkAnalyzer
  defp perform_real_network_analysis(domain, opts) do
    request_id = Keyword.get(opts, :request_id, "req_#{:erlang.unique_integer([:positive])}")

    with {:ok, dns_data} <- NetworkAnalyzer.analyze_dns(domain, request_id: request_id),
         {:ok, tls_data} <- NetworkAnalyzer.analyze_tls(domain, dns_data, request_id: request_id),
         {:ok, http_data} <- NetworkAnalyzer.analyze_http(domain, dns_data, request_id: request_id) do

      {:ok, %{
        dns: dns_data,
        tls: tls_data,
        http: http_data
      }}
    else
      {:error, reason} ->
        Logger.warning("[DiscoveryService] Network analysis failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Extract assets from real network analysis data
  defp extract_assets_from_analysis(analysis_data) do
    []
    |> maybe_add_dns_asset(analysis_data.dns)
    |> maybe_add_tls_asset(analysis_data.tls)
    |> maybe_add_http_asset(analysis_data.http)
  end

  defp maybe_add_dns_asset(assets, dns_data) when dns_data != %{} do
    if has_dns_records?(dns_data) do
      dns_asset = %{
        type: :dns,
        data: dns_data,
        confidence: calculate_dns_confidence(dns_data)
      }
      [dns_asset | assets]
    else
      assets
    end
  end
  defp maybe_add_dns_asset(assets, _), do: assets

  defp maybe_add_tls_asset(assets, tls_data) when tls_data != %{} do
    if has_tls_data?(tls_data) do
      tls_asset = %{
        type: :tls,
        data: tls_data,
        confidence: calculate_tls_confidence(tls_data)
      }
      [tls_asset | assets]
    else
      assets
    end
  end
  defp maybe_add_tls_asset(assets, _), do: assets

  defp maybe_add_http_asset(assets, http_data) when http_data != %{} do
    if has_http_data?(http_data) do
      http_asset = %{
        type: :http,
        data: http_data,
        confidence: calculate_http_confidence(http_data)
      }
      [http_asset | assets]
    else
      assets
    end
  end
  defp maybe_add_http_asset(assets, _), do: assets

  # Helper functions to determine if data is meaningful (same as in Orchestrator)
  defp has_dns_records?(dns_data) do
    dns_data[:a_records] != [] or
    dns_data[:aaaa_records] != [] or
    dns_data[:mx_records] != [] or
    dns_data[:ns_records] != []
  end

  defp has_tls_data?(tls_data) do
    Map.get(tls_data, :protocol_version) not in [nil, "unknown"] or
    Map.get(tls_data, :cipher_suite) not in [nil, "unknown"] or
    Map.get(tls_data, :certificate) != nil
  end

  defp has_http_data?(http_data) do
    Map.has_key?(http_data, :status_code) and
    http_data[:status_code] != nil
  end

  # Dynamic confidence calculation (same as in Orchestrator)
  defp calculate_dns_confidence(dns_data) do
    base_confidence = 0.7
    record_types = [:a_records, :aaaa_records, :mx_records, :ns_records, :txt_records, :cname_records]

    populated_records = Enum.count(record_types, fn type ->
      dns_data[type] != [] and dns_data[type] != nil
    end)

    min(base_confidence + (populated_records * 0.05), 1.0)
  end

  defp calculate_tls_confidence(tls_data) do
    base_confidence = 0.8

    confidence_boost = 0.0
    confidence_boost = if Map.get(tls_data, :protocol_version) not in [nil, "unknown"], do: confidence_boost + 0.05, else: confidence_boost
    confidence_boost = if Map.get(tls_data, :cipher_suite) not in [nil, "unknown"], do: confidence_boost + 0.05, else: confidence_boost
    confidence_boost = if Map.get(tls_data, :certificate) != nil, do: confidence_boost + 0.10, else: confidence_boost

    min(base_confidence + confidence_boost, 1.0)
  end

  defp calculate_http_confidence(http_data) do
    base_confidence = 0.8

    confidence_boost = 0.0
    confidence_boost = if Map.has_key?(http_data, :status_code), do: confidence_boost + 0.05, else: confidence_boost
    confidence_boost = if Map.get(http_data, :headers) != %{}, do: confidence_boost + 0.10, else: confidence_boost
    confidence_boost = if Map.get(http_data, :server) != nil, do: confidence_boost + 0.05, else: confidence_boost

    min(base_confidence + confidence_boost, 1.0)
  end

  defp generate_discovery_id do
    "disc_" <> Base.encode16(:crypto.strong_rand_bytes(6), case: :lower)
  end
end