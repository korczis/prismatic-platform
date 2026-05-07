defmodule Prismatic.Perimeter.DiscoveryRepository do
  @moduledoc """
  STRICT atomic persistence layer for Discovery data.

  ## Guarantees

  - ALL-OR-NOTHING: Either all data is persisted or none
  - Single atomic transaction for discovery + assets
  - No partial writes allowed
  - Only completed discoveries are retrievable
  """

  # Suppress unused function warnings for MVP-ready functions
  @compile {:no_warn_unused_function, []}

  require Logger
  alias Ecto.Multi
  alias Prismatic.Perimeter.Asset
  alias Prismatic.Perimeter.Discovery
  alias Prismatic.Repo

  @doc """
  Persists a complete discovery result atomically using Ecto.Multi.

  Creates:
  1. Discovery record
  2. All asset records (3 minimum: DNS, TLS, HTTP)

  Either ALL succeed or NONE are persisted.

  STRICT semantics: Only persists :completed discoveries, returns proper error codes.
  """
  @spec persist_atomic(map()) ::
          {:ok, map()} | {:error, :service_unavailable | :incomplete_discovery}
  def persist_atomic(discovery_data) do
    Logger.debug(
      "[Repository] Starting atomic persistence for discovery #{discovery_data.discovery_id}"
    )

    # STRICT: Only persist completed discoveries
    if discovery_data.status == :completed do
      do_persist_atomic(discovery_data)
    else
      Logger.warning("[Repository] Cannot persist incomplete discovery: #{discovery_data.status}")
      {:error, :incomplete_discovery}
    end
  end

  @spec do_persist_atomic(map()) :: {:ok, map()} | {:error, :service_unavailable}
  defp do_persist_atomic(discovery_data) do
    Logger.info(
      "[Repository] Starting atomic persistence for discovery #{discovery_data.discovery_id}"
    )

    Logger.debug("[Repository] DEBUG: discovery_data = #{inspect(discovery_data, pretty: true)}")

    # PHASE 2: Real Ecto.Multi atomic transaction
    multi =
      Multi.new()
      |> Multi.insert(:discovery, build_discovery_changeset(discovery_data))
      |> Multi.run(:assets, fn repo, %{discovery: discovery} ->
        insert_assets_for_discovery(repo, discovery, discovery_data.assets)
      end)

    case Repo.transaction(multi) do
      {:ok, %{discovery: discovery, assets: assets}} ->
        Logger.info(
          "[Repository] ✅ Persisted discovery #{discovery.discovery_id} with #{length(assets)} assets"
        )

        # Return formatted discovery data matching the orchestrator's expectations
        persisted = format_persisted_discovery(discovery, assets, discovery_data)
        {:ok, persisted}

      {:error, operation, changeset_or_value, _changes} ->
        Logger.error(
          "[Repository] ❌ Transaction failed at #{operation}: #{inspect(changeset_or_value)}"
        )

        {:error, :service_unavailable}
    end
  rescue
    exception ->
      Logger.error("[Repository] ❌ Persistence exception: #{inspect(exception)}")
      {:error, :service_unavailable}
  end

  @doc """
  Retrieves a discovery by ID.
  Only returns COMPLETED discoveries.
  """
  @spec get_discovery(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_discovery(discovery_id) do
    # PHASE 2: Real database query
    import Ecto.Query

    query =
      from d in Discovery,
        where: d.discovery_id == ^discovery_id and d.status == "completed",
        preload: [:assets]

    case Repo.one(query) do
      nil ->
        {:error, :not_found}

      discovery ->
        formatted = format_persisted_discovery(discovery, discovery.assets, %{})
        {:ok, formatted}
    end
  end

  @doc """
  Lists completed discoveries for a domain.
  """
  @spec list_completed_discoveries(String.t(), keyword()) :: {:ok, [map()]}
  def list_completed_discoveries(domain, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)

    # PHASE 2: Real database query
    import Ecto.Query

    query =
      from d in Discovery,
        where: d.domain == ^domain and d.status == "completed",
        order_by: [desc: d.completed_at],
        limit: ^limit,
        preload: [:assets]

    discoveries =
      Repo.all(query)
      |> Enum.map(fn discovery ->
        format_persisted_discovery(discovery, discovery.assets, %{})
      end)

    {:ok, discoveries}
  end

  # Private Functions

  @spec build_discovery_changeset(map()) :: Ecto.Changeset.t()
  defp build_discovery_changeset(discovery_data) do
    # Map our internal format to the database schema format
    attrs = %{
      discovery_id: discovery_data.discovery_id,
      domain: discovery_data.domain,
      # Convert atom to string for database
      status: Atom.to_string(discovery_data.status),
      error_message: Map.get(discovery_data, :error),
      started_at: discovery_data.started_at,
      completed_at: discovery_data.completed_at
    }

    Discovery.changeset(%Discovery{}, attrs)
  end

  @spec insert_assets_for_discovery(Ecto.Repo.t(), Discovery.t(), list()) ::
          {:ok, [Asset.t()]} | {:error, term()}
  defp insert_assets_for_discovery(repo, discovery, assets_data) do
    # Insert all assets in a batch
    inserted_assets =
      assets_data
      |> Enum.map(fn asset_data ->
        attrs = %{
          discovery_id: discovery.id,
          # Convert atom to string for database
          type: Atom.to_string(asset_data.type),
          data: asset_data.data,
          confidence: Map.get(asset_data, :confidence),
          discovered_at: DateTime.utc_now()
        }

        changeset = Asset.changeset(%Asset{}, attrs)

        case repo.insert(changeset) do
          {:ok, asset} ->
            asset

          {:error, changeset_error} ->
            Logger.error("[Repository] Failed to insert asset: #{inspect(changeset_error)}")
            throw({:asset_insert_failed, changeset_error})
        end
      end)

    {:ok, inserted_assets}
  catch
    {:asset_insert_failed, error} -> {:error, error}
  end

  # @spec insert_all_assets(Ecto.Repo.t(), [Ecto.Changeset.t()]) :: {:ok, [Asset.t()]} | {:error, term()}
  # defp insert_all_assets(repo, asset_changesets) do
  #   try do
  #     inserted_assets =
  #       asset_changesets
  #       |> Enum.map(fn changeset ->
  #         case repo.insert(changeset) do
  #           {:ok, asset} -> asset
  #           {:error, changeset_error} -> throw({:asset_insert_failed, changeset_error})
  #         end
  #       end)
  #
  #     {:ok, inserted_assets}
  #   catch
  #     {:asset_insert_failed, error} -> {:error, error}
  #   end
  # end

  @spec format_persisted_discovery(Discovery.t(), [Asset.t()], map()) :: map()
  defp format_persisted_discovery(discovery, assets, original_data) do
    # Convert back to our internal format, matching the Orchestrator expectation
    %{
      discovery_id: discovery.discovery_id,
      domain: discovery.domain,
      # Safe conversion with fallback
      status: safe_string_to_atom(discovery.status),
      started_at: discovery.started_at,
      completed_at: discovery.completed_at,
      error: discovery.error_message,
      assets: Enum.map(assets, &format_asset/1),
      # Include the original analysis data
      dns_analysis: Map.get(original_data, :dns_analysis),
      tls_analysis: Map.get(original_data, :tls_analysis),
      http_analysis: Map.get(original_data, :http_analysis),
      assets_discovered: length(assets)
    }
  end

  @spec format_asset(Asset.t()) :: map()
  defp format_asset(asset) do
    %{
      # Safe conversion with fallback
      type: safe_string_to_atom(asset.type),
      data: asset.data,
      confidence: asset.confidence,
      discovered_at: asset.discovered_at
    }
  end

  # Helper function for safe string to atom conversion - SECURITY: DoS prevention
  # P0-1 FIX: Whitelist mapping prevents unbounded atom creation
  @spec safe_string_to_atom(String.t()) :: atom()
  defp safe_string_to_atom(string_value) do
    # Known valid atoms - whitelisted to prevent atom memory DoS
    case string_value do
      "completed" -> :completed
      "failed" -> :failed
      "cancelled" -> :cancelled
      "dns" -> :dns
      "tls" -> :tls
      "http" -> :http
      "ssl" -> :ssl
      "tcp" -> :tcp
      "certificate" -> :certificate
      "subdomain" -> :subdomain
      "service" -> :service
      # Fallback for unknown values - safe default
      _ -> :unknown
    end
  end
end
