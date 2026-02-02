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
  alias PrismaticPerimeterWeb.Discovery.Repository
  alias PrismaticPerimeterWeb.Discovery.NetworkAnalyzer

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

    Logger.info("[Discovery.Orchestrator] Starting STRICT discovery for #{domain}")

    # Step 1: Perform ALL network analysis in memory
    with {:ok, network_data} <- analyze_network_in_memory(domain, opts),
         :ok <- validate_network_data(network_data) do

      # Step 2: Build complete discovery result in memory
      discovery = build_discovery_result(
        discovery_id,
        domain,
        network_data,
        started_at,
        DateTime.utc_now()
      )

      # Step 3: Atomic persistence - ALL or NOTHING
      case Repository.persist_atomic(discovery) do
        {:ok, persisted_discovery} ->
          Logger.info("[Discovery.Orchestrator] Successfully persisted discovery #{discovery_id}")
          emit_telemetry(:success, discovery_id, domain)
          {:ok, persisted_discovery}

        {:error, db_error} ->
          # Database failure - return 503
          Logger.error("[Discovery.Orchestrator] Database failure: #{inspect(db_error)}")
          emit_telemetry(:db_failure, discovery_id, domain)
          {:error, :service_unavailable}
      end
    else
      {:error, :dns_failed} ->
        # DNS analysis failed - return 424, persist NOTHING
        Logger.warning("[Discovery.Orchestrator] DNS analysis failed for #{domain}")
        emit_telemetry(:dependency_failed, discovery_id, domain)
        {:error, :dependency_failed}

      {:error, :tls_failed} ->
        # TLS analysis failed - return 424, persist NOTHING
        Logger.warning("[Discovery.Orchestrator] TLS analysis failed for #{domain}")
        emit_telemetry(:dependency_failed, discovery_id, domain)
        {:error, :dependency_failed}

      {:error, :http_failed} ->
        # HTTP analysis failed - return 424, persist NOTHING
        Logger.warning("[Discovery.Orchestrator] HTTP analysis failed for #{domain}")
        emit_telemetry(:dependency_failed, discovery_id, domain)
        {:error, :dependency_failed}

      {:error, :validation_failed} ->
        # Invalid network data - return 424, persist NOTHING
        Logger.warning("[Discovery.Orchestrator] Network data validation failed for #{domain}")
        emit_telemetry(:dependency_failed, discovery_id, domain)
        {:error, :dependency_failed}
    end
  end

  @doc """
  Retrieves a discovery by ID. Only returns COMPLETED discoveries.
  """
  @spec get_discovery(String.t()) :: {:ok, discovery_result()} | {:error, :not_found}
  def get_discovery(discovery_id) do
    case Repository.get_discovery(discovery_id) do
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
    Repository.list_completed_discoveries(domain, opts)
  end

  # Private Functions

  @spec analyze_network_in_memory(String.t(), keyword()) ::
    {:ok, map()} | {:error, atom()}
  defp analyze_network_in_memory(domain, opts) do
    depth = Keyword.get(opts, :depth, :standard)

    # Perform ALL analysis in memory without any persistence
    with {:ok, dns_data} <- NetworkAnalyzer.analyze_dns(domain, depth),
         {:ok, tls_data} <- NetworkAnalyzer.analyze_tls(domain, dns_data),
         {:ok, http_data} <- NetworkAnalyzer.analyze_http(domain, dns_data) do

      {:ok, %{
        dns: dns_data,
        tls: tls_data,
        http: http_data
      }}
    end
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

  @spec build_discovery_result(String.t(), String.t(), map(), DateTime.t(), DateTime.t()) ::
    discovery_result()
  defp build_discovery_result(discovery_id, domain, network_data, started_at, completed_at) do
    # Extract assets from network data
    assets = extract_assets(network_data)

    %{
      discovery_id: discovery_id,
      domain: domain,
      status: :completed,
      dns_analysis: network_data.dns,
      tls_analysis: network_data.tls,
      http_analysis: network_data.http,
      assets: assets,
      started_at: started_at,
      completed_at: completed_at,
      error: nil
    }
  end

  @spec extract_assets(map()) :: [map()]
  defp extract_assets(%{dns: dns_data, tls: tls_data, http: http_data}) do
    # Asset 1: DNS records
    dns_asset = %{
      type: "dns",
      data: %{
        a_records: Map.get(dns_data, :a_records, []),
        mx_records: Map.get(dns_data, :mx_records, []),
        txt_records: Map.get(dns_data, :txt_records, [])
      },
      confidence: 1.0
    }

    # Asset 2: TLS certificate
    tls_asset = %{
      type: "tls",
      data: %{
        cipher_suite: Map.get(tls_data, :cipher_suite),
        protocol_version: Map.get(tls_data, :protocol_version),
        certificate: Map.get(tls_data, :certificate)
      },
      confidence: 0.95
    }

    # Asset 3: HTTP headers
    http_asset = %{
      type: "http",
      data: %{
        status_code: Map.get(http_data, :status_code),
        headers: Map.get(http_data, :headers, %{}),
        server: Map.get(http_data, :server)
      },
      confidence: 0.9
    }

    [dns_asset, tls_asset, http_asset]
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