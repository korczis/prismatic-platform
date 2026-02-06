defmodule PrismaticApi.AssetDiscovery.Pipeline do
  @moduledoc """
  Synchronous asset discovery pipeline.

  Orchestrates DNS, TLS, and HTTP analysis for a domain and persists
  the results to PostgreSQL. All operations are blocking and complete
  before returning.
  """

  import Ecto.Query, only: [from: 2]

  alias Prismatic.Repo
  alias PrismaticApi.AssetDiscovery.{Discovery, Asset}
  alias PrismaticApi.AssetDiscovery.Analyzers.{DnsAnalyzer, TlsAnalyzer, HttpAnalyzer}

  require Logger

  @doc """
  Executes a complete synchronous discovery pipeline for a domain.

  STRICT MODE (Phase 2 MVP Specification):
  - ALL-OR-NOTHING: If ANY analyzer fails, NOTHING is persisted
  - NO FAILED RECORDS: Database only contains successful discoveries
  - ATOMIC TRANSACTION: Single DB transaction for discovery + assets

  Steps:
  1. Validate domain format
  2. Perform ALL analysis in memory (DNS, TLS, HTTP)
  3. Check PostgreSQL connectivity
  4. Execute single atomic transaction (discovery + assets)
  5. Return full response

  Returns {:ok, discovery_data} or {:error, reason}
  """
  @spec discover(String.t()) :: {:ok, map()} | {:error, atom()}
  def discover(domain) when is_binary(domain) do
    with {:ok, normalized_domain} <- validate_domain(domain),
         {:ok, analysis_results} <- perform_strict_analysis(normalized_domain),
         :ok <- check_database_connectivity(),
         {:ok, {discovery, assets}} <- persist_atomic(normalized_domain, analysis_results) do
      {:ok, format_response(discovery, assets)}
    else
      {:error, :invalid_domain} = error ->
        error

      {:error, :database_unavailable} = error ->
        error

      {:error, :all_analyzers_failed} = error ->
        # Return 424 Failed Dependency for upstream failures
        error

      {:error, reason} ->
        Logger.error("Discovery failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp validate_domain(domain) do
    # Basic domain validation
    domain = String.trim(domain)

    cond do
      String.length(domain) == 0 ->
        {:error, :invalid_domain}

      String.length(domain) > 255 ->
        {:error, :invalid_domain}

      # Remove protocol if present
      String.starts_with?(domain, "http://") ->
        {:ok, String.replace_prefix(domain, "http://", "")}

      String.starts_with?(domain, "https://") ->
        {:ok, String.replace_prefix(domain, "https://", "")}

      # Basic domain format check
      String.contains?(domain, ".") and not String.contains?(domain, " ") ->
        {:ok, domain}

      true ->
        {:error, :invalid_domain}
    end
  end

  defp check_database_connectivity do
    case Ecto.Adapters.SQL.query(Repo, "SELECT 1", []) do
      {:ok, _} ->
        :ok

      {:error, _} ->
        {:error, :database_unavailable}
    end
  rescue
    _ ->
      {:error, :database_unavailable}
  end

  # REMOVED: create_discovery_record - STRICT mode creates in atomic transaction
  # REMOVED: update_discovery_status - STRICT mode has no status transitions

  @doc false
  # STRICT analysis - ALL analyzers must succeed
  defp perform_strict_analysis(domain) do
    Logger.info("Starting STRICT analysis for domain: #{domain}")

    # Execute all analyzers
    dns_result = DnsAnalyzer.analyze(domain)
    tls_result = TlsAnalyzer.analyze(domain)
    http_result = HttpAnalyzer.analyze(domain)

    # STRICT: All must succeed
    with {:ok, dns_data} <- dns_result,
         {:ok, tls_data} <- tls_result,
         {:ok, http_data} <- http_result do
      Logger.info("All analyzers succeeded for domain: #{domain}")

      {:ok,
       [
         {:dns, dns_data},
         {:tls, tls_data},
         {:http, http_data}
       ]}
    else
      {:error, _reason} ->
        # Log which analyzer(s) failed
        if elem(dns_result, 0) == :error do
          Logger.warning("DNS analysis failed: #{inspect(elem(dns_result, 1))}")
        end

        if elem(tls_result, 0) == :error do
          Logger.warning("TLS analysis failed: #{inspect(elem(tls_result, 1))}")
        end

        if elem(http_result, 0) == :error do
          Logger.warning("HTTP analysis failed: #{inspect(elem(http_result, 1))}")
        end

        # STRICT: Return failure, no persistence will occur
        {:error, :all_analyzers_failed}
    end
  end

  @doc false
  # Atomic persistence - single transaction for discovery + assets
  defp persist_atomic(domain, analysis_results) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
    discovery_id = Discovery.generate_discovery_id()

    # Build multi for atomic transaction
    multi =
      Ecto.Multi.new()
      |> Ecto.Multi.insert(:discovery, %Discovery{
        discovery_id: discovery_id,
        domain: domain,
        # STRICT: Only completed discoveries exist
        status: :completed,
        started_at: timestamp,
        completed_at: timestamp
      })
      |> Ecto.Multi.run(:assets, fn repo, %{discovery: discovery} ->
        assets =
          Enum.map(analysis_results, fn {type, data} ->
            %{
              discovery_id: discovery.id,
              type: type,
              data: data,
              discovered_at: timestamp,
              inserted_at: timestamp,
              updated_at: timestamp
            }
          end)

        case repo.insert_all(Asset, assets) do
          {n, _} when n > 0 ->
            # Fetch the inserted assets for response
            inserted_assets =
              repo.all(
                from(a in Asset,
                  where: a.discovery_id == ^discovery.id,
                  order_by: [asc: a.id]
                )
              )

            {:ok, inserted_assets}

          _ ->
            {:error, :asset_insertion_failed}
        end
      end)

    # Execute atomic transaction
    case Repo.transaction(multi) do
      {:ok, %{discovery: discovery, assets: assets}} ->
        Logger.info("Atomic persistence successful for #{domain}")
        {:ok, {discovery, assets}}

      {:error, operation, reason, _changes} ->
        Logger.error("Atomic persistence failed at #{operation}: #{inspect(reason)}")
        {:error, :database_unavailable}
    end
  end

  # REMOVED: persist_assets - STRICT mode uses atomic transaction
  # REMOVED: complete_discovery - STRICT mode completes in atomic transaction
  # REMOVED: fail_discovery - STRICT mode never persists failures

  defp format_response(%Discovery{} = discovery, assets) do
    # Format assets data
    formatted_assets =
      assets
      |> Enum.map(fn %Asset{type: type, data: data} ->
        %{
          "type" => Atom.to_string(type),
          "data" => data
        }
      end)

    %{
      "discovery_id" => discovery.discovery_id,
      "domain" => discovery.domain,
      "status" => Atom.to_string(discovery.status),
      "started_at" => DateTime.to_iso8601(discovery.started_at),
      "completed_at" => DateTime.to_iso8601(discovery.completed_at || discovery.started_at),
      "assets" => formatted_assets
    }
  end

  @doc """
  Retrieves a discovery by ID with all its assets.

  STRICT MODE: Only returns completed discoveries (no failed or pending).
  """
  @spec get_discovery(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_discovery(discovery_id) when is_binary(discovery_id) do
    case Repo.get_by(Discovery, discovery_id: discovery_id, status: :completed) do
      nil ->
        {:error, :not_found}

      discovery ->
        # Preload assets
        discovery = Repo.preload(discovery, :assets)
        {:ok, format_response(discovery, discovery.assets)}
    end
  end
end
