defmodule PrismaticPerimeterWeb.Discovery.Orchestrator do
  @moduledoc """
  STRICT Discovery Orchestrator implementing atomic all-or-nothing persistence.

  ## STRICT Mode Requirements (CANONICAL)

  1. ALL network analysis happens in memory first
  2. NO partial persistence allowed
  3. Return 424 for ANY dependency failure (DNS/TLS/HTTP)
  4. Return 503 ONLY for database/infrastructure failures
  5. Single atomic transaction for complete success

  ## Architecture

  ```
  Request → In-Memory Analysis → Success? → Atomic Persist → 201
                               ↓
                             Failure → 424 (no persistence)
  ```
  """

  require Logger
  alias PrismaticPerimeterWeb.Discovery.NetworkAnalyzer
  alias PrismaticPerimeterWeb.Discovery.Enhanced.{CertificateTransparency, RDAP, ASNLookup, GeoIP, ReverseDNS}

  @type discovery_request :: %{
    domain: String.t(),
    depth: :shallow | :standard | :deep,
    options: map()
  }

  @type discovery_result :: %{
    discovery_id: String.t(),
    domain: String.t(),
    status: :completed | :failed,
    dns_analysis: map(),
    tls_analysis: map(),
    http_analysis: map(),
    assets: [map()],
    started_at: DateTime.t(),
    completed_at: DateTime.t() | nil,
    error: String.t() | nil
  }

  @doc """
  Discovers assets for a domain with STRICT atomic persistence.

  Returns:
  - {:ok, discovery} with 201 - Complete success, all persisted
  - {:error, :dependency_failed} with 424 - Network analysis failed, NOTHING persisted
  - {:error, :service_unavailable} with 503 - Database failure, NOTHING persisted
  """
  @spec discover(String.t(), keyword()) ::
    {:ok, discovery_result()} |
    {:error, :dependency_failed} |
    {:error, :service_unavailable}
  def discover(domain, opts \\ []) do
    discovery_id = generate_discovery_id()
    started_at = DateTime.utc_now()
    request_id = Keyword.get(opts, :request_id)

    Logger.info("[Discovery.Orchestrator] Starting STRICT discovery for #{domain}",
      request_id: request_id
    )

    # Step 1: Perform ALL network analysis in memory
    with {:ok, network_data} <- analyze_network_in_memory(domain, opts),
         :ok <- validate_network_data(network_data) do

      # Step 2: Build complete discovery result in memory (no longer needed as service builds it)
      # Note: discovery variable removed as service now handles building the data structure

      # Step 3: Call standalone domain service for persistence
      case PerimeterStandalone.DiscoveryService.create_discovery(domain, [
        discovery_id: discovery_id,
        started_at: started_at,
        completed_at: DateTime.utc_now(),
        dns_analysis: network_data.dns,
        tls_analysis: network_data.tls,
        http_analysis: network_data.http,
        # Phase 5 Enhanced Discovery Data
        certificate_transparency: network_data.certificate_transparency,
        rdap_analysis: network_data.rdap,
        asn_analysis: network_data.asn,
        geoip_analysis: network_data.geoip,
        reverse_dns_analysis: network_data.reverse_dns,
        assets: build_assets_from_network_data(network_data, domain)
      ]) do
        {:ok, persisted_discovery} ->
          Logger.info("[Discovery.Orchestrator] Successfully persisted discovery #{discovery_id}",
            request_id: request_id
          )
          emit_telemetry(:success, discovery_id, domain)
          {:ok, persisted_discovery}

        {:error, db_error} ->
          # Database failure - return 503
          Logger.error("[Discovery.Orchestrator] Database failure: #{inspect(db_error)}",
            request_id: request_id
          )
          emit_telemetry(:db_failure, discovery_id, domain)
          {:error, :service_unavailable}
      end
    else
      {:error, :dns_failed} ->
        # DNS analysis failed - return 424, persist NOTHING
        Logger.warning("[Discovery.Orchestrator] DNS analysis failed for #{domain}",
          request_id: request_id
        )
        emit_telemetry(:dependency_failed, discovery_id, domain)
        {:error, :dependency_failed}

      {:error, :tls_failed} ->
        # TLS analysis failed - return 424, persist NOTHING
        Logger.warning("[Discovery.Orchestrator] TLS analysis failed for #{domain}",
          request_id: request_id
        )
        emit_telemetry(:dependency_failed, discovery_id, domain)
        {:error, :dependency_failed}

      {:error, :http_failed} ->
        # HTTP analysis failed - return 424, persist NOTHING
        Logger.warning("[Discovery.Orchestrator] HTTP analysis failed for #{domain}",
          request_id: request_id
        )
        emit_telemetry(:dependency_failed, discovery_id, domain)
        {:error, :dependency_failed}

      {:error, :validation_failed} ->
        # Invalid network data - return 424, persist NOTHING
        Logger.warning("[Discovery.Orchestrator] Network data validation failed for #{domain}",
          request_id: request_id
        )
        emit_telemetry(:dependency_failed, discovery_id, domain)
        {:error, :dependency_failed}
    end
  end

  @doc """
  Retrieves a discovery by ID. Only returns COMPLETED discoveries.
  """
  @spec get_discovery(String.t()) :: {:ok, discovery_result()} | {:error, :not_found}
  def get_discovery(discovery_id) do
    case PerimeterStandalone.DiscoveryService.get_discovery(discovery_id) do
      {:ok, discovery} when discovery.status == :completed ->
        {:ok, discovery}
      {:ok, _incomplete} ->
        # Never return incomplete discoveries
        {:error, :not_found}
      error ->
        error
    end
  end

  @doc """
  Lists all COMPLETED discoveries for a domain.
  """
  @spec list_discoveries(String.t(), keyword()) :: {:ok, [discovery_result()]}
  def list_discoveries(domain, opts \\ []) do
    PerimeterStandalone.DiscoveryService.list_discoveries(domain, opts)
  end

  # Private Functions

  @spec analyze_network_in_memory(String.t(), keyword()) ::
    {:ok, map()} | {:error, atom()}
  defp analyze_network_in_memory(domain, opts) do
    # Perform ALL analysis in memory without any persistence
    # PHASE 5: Enhanced Discovery with Certificate Transparency, RDAP, ASN, GeoIP, Reverse DNS
    with {:ok, dns_data} <- NetworkAnalyzer.analyze_dns(domain, opts),
         {:ok, tls_data} <- NetworkAnalyzer.analyze_tls(domain, dns_data, opts),
         {:ok, http_data} <- NetworkAnalyzer.analyze_http(domain, dns_data, opts),
         enhanced_data <- perform_enhanced_discovery(domain, dns_data, opts) do

      {:ok, %{
        dns: dns_data,
        tls: tls_data,
        http: http_data,
        # Phase 5 Enhanced Discovery
        certificate_transparency: enhanced_data.ct,
        rdap: enhanced_data.rdap,
        asn: enhanced_data.asn,
        geoip: enhanced_data.geoip,
        reverse_dns: enhanced_data.reverse_dns
      }}
    end
  end

  # Phase 5: Enhanced Discovery Implementation
  defp perform_enhanced_discovery(domain, dns_data, opts) do
    # All Phase 5 modules return :ok or :error, but we collect all results
    # If any individual service fails, we still proceed with others
    ct_result = case CertificateTransparency.analyze_certificate_transparency(domain, opts) do
      {:ok, ct_data} -> ct_data
      {:error, _} -> %{error: "Certificate Transparency lookup failed", analyzed_at: DateTime.utc_now()}
    end

    rdap_result = case RDAP.analyze_rdap(domain, opts) do
      {:ok, rdap_data} -> rdap_data
      {:error, _} -> %{error: "RDAP lookup failed", analyzed_at: DateTime.utc_now()}
    end

    asn_result = case ASNLookup.analyze_asn(dns_data, opts) do
      {:ok, asn_data} -> asn_data
      {:error, _} -> %{error: "ASN lookup failed", analyzed_at: DateTime.utc_now()}
    end

    geoip_result = case GeoIP.analyze_geoip(dns_data, opts) do
      {:ok, geoip_data} -> geoip_data
      {:error, _} -> %{error: "GeoIP lookup failed", analyzed_at: DateTime.utc_now()}
    end

    reverse_dns_result = case ReverseDNS.analyze_reverse_dns(dns_data, opts) do
      {:ok, reverse_dns_data} -> reverse_dns_data
      {:error, _} -> %{error: "Reverse DNS lookup failed", analyzed_at: DateTime.utc_now()}
    end

    %{
      ct: ct_result,
      rdap: rdap_result,
      asn: asn_result,
      geoip: geoip_result,
      reverse_dns: reverse_dns_result
    }
  end

  @spec validate_network_data(map()) :: :ok | {:error, :validation_failed}
  defp validate_network_data(%{dns: dns, tls: tls, http: http}) do
    cond do
      not is_map(dns) or map_size(dns) == 0 ->
        {:error, :validation_failed}
      not is_map(tls) ->
        {:error, :validation_failed}
      not is_map(http) ->
        {:error, :validation_failed}
      true ->
        :ok
    end
  end


  @spec build_assets_from_network_data(map(), String.t()) :: [map()]
  defp build_assets_from_network_data(network_data, _domain) do
    extract_assets(network_data)
  end

  @spec extract_assets(map()) :: [map()]
  defp extract_assets(network_data) do
    # PHASE 3: Data-driven asset creation - only create assets for available data
    []
    |> maybe_add_dns_asset(Map.get(network_data, :dns))
    |> maybe_add_tls_asset(Map.get(network_data, :tls))
    |> maybe_add_http_asset(Map.get(network_data, :http))
  end

  @spec maybe_add_dns_asset(list(), map() | nil) :: list()
  defp maybe_add_dns_asset(assets, nil), do: assets
  defp maybe_add_dns_asset(assets, dns_data) when dns_data == %{}, do: assets
  defp maybe_add_dns_asset(assets, dns_data) do
    # Only create DNS asset if we have meaningful data
    if has_dns_records?(dns_data) do
      dns_asset = %{
        type: :dns,
        data: %{
          a_records: Map.get(dns_data, :a_records, []),
          aaaa_records: Map.get(dns_data, :aaaa_records, []),
          mx_records: Map.get(dns_data, :mx_records, []),
          txt_records: Map.get(dns_data, :txt_records, []),
          ns_records: Map.get(dns_data, :ns_records, []),
          cname_records: Map.get(dns_data, :cname_records, []),
          subdomains: Map.get(dns_data, :subdomains, [])
        },
        confidence: calculate_dns_confidence(dns_data)
      }
      [dns_asset | assets]
    else
      assets
    end
  end

  @spec maybe_add_tls_asset(list(), map() | nil) :: list()
  defp maybe_add_tls_asset(assets, nil), do: assets
  defp maybe_add_tls_asset(assets, tls_data) when tls_data == %{}, do: assets
  defp maybe_add_tls_asset(assets, tls_data) do
    # Only create TLS asset if we have meaningful data
    if has_tls_data?(tls_data) do
      tls_asset = %{
        type: :tls,
        data: %{
          protocol_version: Map.get(tls_data, :protocol_version),
          cipher_suite: Map.get(tls_data, :cipher_suite),
          certificate: Map.get(tls_data, :certificate)
        },
        confidence: calculate_tls_confidence(tls_data)
      }
      [tls_asset | assets]
    else
      assets
    end
  end

  @spec maybe_add_http_asset(list(), map() | nil) :: list()
  defp maybe_add_http_asset(assets, nil), do: assets
  defp maybe_add_http_asset(assets, http_data) when http_data == %{}, do: assets
  defp maybe_add_http_asset(assets, http_data) do
    # Only create HTTP asset if we have meaningful data
    if has_http_data?(http_data) do
      http_asset = %{
        type: :http,
        data: %{
          status_code: Map.get(http_data, :status_code),
          headers: Map.get(http_data, :headers, %{}),
          server: Map.get(http_data, :server),
          content_length: Map.get(http_data, :content_length)
        },
        confidence: calculate_http_confidence(http_data)
      }
      [http_asset | assets]
    else
      assets
    end
  end

  # Helper functions to determine if data is meaningful
  @spec has_dns_records?(map()) :: boolean()
  defp has_dns_records?(dns_data) do
    dns_data[:a_records] != [] or
    dns_data[:aaaa_records] != [] or
    dns_data[:mx_records] != [] or
    dns_data[:ns_records] != []
  end

  @spec has_tls_data?(map()) :: boolean()
  defp has_tls_data?(tls_data) do
    Map.get(tls_data, :protocol_version) not in [nil, "unknown"] or
    Map.get(tls_data, :cipher_suite) not in [nil, "unknown"] or
    Map.get(tls_data, :certificate) != nil
  end

  @spec has_http_data?(map()) :: boolean()
  defp has_http_data?(http_data) do
    Map.has_key?(http_data, :status_code) and
    http_data[:status_code] != nil
  end

  # Dynamic confidence calculation based on data completeness
  @spec calculate_dns_confidence(map()) :: float()
  defp calculate_dns_confidence(dns_data) do
    base_confidence = 0.7
    record_types = [:a_records, :aaaa_records, :mx_records, :ns_records, :txt_records, :cname_records]

    populated_records = Enum.count(record_types, fn type ->
      dns_data[type] != [] and dns_data[type] != nil
    end)

    # Confidence increases with number of populated record types
    min(base_confidence + (populated_records * 0.05), 1.0)
  end

  @spec calculate_tls_confidence(map()) :: float()
  defp calculate_tls_confidence(tls_data) do
    base_confidence = 0.8

    confidence_boost = 0.0
    # Boost for each available piece of TLS data
    confidence_boost = if Map.get(tls_data, :protocol_version) not in [nil, "unknown"], do: confidence_boost + 0.05, else: confidence_boost
    confidence_boost = if Map.get(tls_data, :cipher_suite) not in [nil, "unknown"], do: confidence_boost + 0.05, else: confidence_boost
    confidence_boost = if Map.get(tls_data, :certificate) != nil, do: confidence_boost + 0.10, else: confidence_boost

    min(base_confidence + confidence_boost, 1.0)
  end

  @spec calculate_http_confidence(map()) :: float()
  defp calculate_http_confidence(http_data) do
    base_confidence = 0.8

    confidence_boost = 0.0
    # Boost for each available piece of HTTP data
    confidence_boost = if Map.has_key?(http_data, :status_code), do: confidence_boost + 0.05, else: confidence_boost
    confidence_boost = if Map.get(http_data, :headers) != %{}, do: confidence_boost + 0.10, else: confidence_boost
    confidence_boost = if Map.get(http_data, :server) != nil, do: confidence_boost + 0.05, else: confidence_boost

    min(base_confidence + confidence_boost, 1.0)
  end

  @spec generate_discovery_id() :: String.t()
  defp generate_discovery_id do
    "disc_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  @spec emit_telemetry(atom(), String.t(), String.t()) :: :ok
  defp emit_telemetry(event, discovery_id, domain) do
    :telemetry.execute(
      [:prismatic_perimeter, :discovery, :orchestrator, event],
      %{
        timestamp: System.system_time(:microsecond)
      },
      %{
        discovery_id: discovery_id,
        domain: domain
      }
    )
  end
end