defmodule PerimeterStandalone.DiscoveryRepository do
  @moduledoc """
  Repository for discovery persistence operations.

  Implements atomic persistence for complete discovery results with assets.
  """

  import Ecto.Query
  alias PerimeterStandalone.{Repo, Discovery, Asset}
  require Logger

  @doc """
  Atomically persist a discovery with all its assets.

  Uses database transaction to ensure all-or-nothing semantics.
  """
  def persist_atomic(discovery_data) do
    Repo.transaction(fn ->
      # Create discovery record
      discovery_changeset = Discovery.changeset(%Discovery{}, %{
        discovery_id: discovery_data.discovery_id,
        domain: discovery_data.domain,
        status: to_string(discovery_data.status),
        started_at: discovery_data.started_at,
        completed_at: discovery_data.completed_at,
        error_message: discovery_data[:error],
        dns_analysis: discovery_data[:dns_analysis] || %{},
        tls_analysis: discovery_data[:tls_analysis] || %{},
        http_analysis: discovery_data[:http_analysis] || %{}
      })

      case Repo.insert(discovery_changeset) do
        {:ok, discovery} ->
          # Create asset records
          assets = Enum.map(discovery_data.assets, fn asset_data ->
            Asset.changeset(%Asset{}, %{
              discovery_id: discovery.id,
              type: to_string(asset_data.type),
              data: asset_data.data,
              confidence: asset_data.confidence,
              discovered_at: discovery_data.completed_at
            })
          end)

          # Insert all assets
          case insert_all_assets(assets) do
            {:ok, asset_count} ->
              Logger.info("[DiscoveryRepository] Persisted discovery #{discovery.discovery_id} with #{asset_count} assets")

              # Return discovery with preloaded assets
              discovery_with_assets =
                discovery
                |> Repo.preload(:assets)
                |> convert_to_map()

              discovery_with_assets

            {:error, reason} ->
              Repo.rollback(reason)
          end

        {:error, changeset} ->
          Repo.rollback(changeset)
      end
    end)
  end

  @doc """
  Get a discovery by discovery_id.
  """
  def get_discovery(discovery_id) do
    case Repo.get_by(Discovery, discovery_id: discovery_id) do
      nil ->
        {:error, :not_found}
      discovery ->
        discovery_map =
          discovery
          |> Repo.preload(:assets)
          |> convert_to_map()

        {:ok, discovery_map}
    end
  end

  @doc """
  List completed discoveries for a domain.
  """
  def list_completed_discoveries(domain, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    discoveries =
      from(d in Discovery,
        where: d.domain == ^domain and d.status == "completed",
        order_by: [desc: d.completed_at],
        limit: ^limit,
        preload: :assets
      )
      |> Repo.all()
      |> Enum.map(&convert_to_map/1)

    {:ok, discoveries}
  end

  # Private helper to insert assets efficiently
  defp insert_all_assets(asset_changesets) do
    case Enum.reduce_while(asset_changesets, {:ok, 0}, fn changeset, {:ok, count} ->
      case Repo.insert(changeset) do
        {:ok, _asset} -> {:cont, {:ok, count + 1}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end) do
      {:ok, count} -> {:ok, count}
      {:error, reason} -> {:error, reason}
    end
  end

  @valid_discovery_statuses ~w(pending running completed failed cancelled)a
  @valid_asset_types ~w(domain ip_address certificate cloud_resource service subdomain email url)a

  # Convert Ecto struct to map format expected by services
  defp convert_to_map(discovery) do
    %{
      discovery_id: discovery.discovery_id,
      domain: discovery.domain,
      status: safe_to_atom(discovery.status, @valid_discovery_statuses, :unknown),
      started_at: discovery.started_at,
      completed_at: discovery.completed_at,
      error: discovery.error_message,
      dns_analysis: discovery.dns_analysis || %{},
      tls_analysis: discovery.tls_analysis || %{},
      http_analysis: discovery.http_analysis || %{},
      assets: Enum.map(discovery.assets || [], fn asset ->
        %{
          type: safe_to_atom(asset.type, @valid_asset_types, :unknown),
          data: asset.data,
          confidence: asset.confidence
        }
      end)
    }
  end

  defp safe_to_atom(value, _valid_atoms, default) when is_atom(value), do: value

  defp safe_to_atom(value, valid_atoms, default) when is_binary(value) do
    atom = String.to_existing_atom(value)
    if atom in valid_atoms, do: atom, else: default
  rescue
    ArgumentError -> default
  end
end