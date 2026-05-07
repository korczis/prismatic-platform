defmodule Prismatic.Accounts.TrackingKeys do
  @moduledoc """
  Context module for managing workspace tracking keys.
  Provides functions for creating, validating, and managing API keys
  used for visitor intelligence beacon authentication.
  """

  import Ecto.Query
  alias Prismatic.Accounts.WorkspaceTrackingKey
  alias Prismatic.Repo

  @doc """
  Validates a tracking key and returns the associated workspace_id.
  Also updates the last_used_at timestamp for active monitoring.

  Returns {:ok, workspace_id} if valid, {:error, :invalid_key} otherwise.
  """
  @spec validate_and_track(String.t()) :: {:ok, String.t()} | {:error, :invalid_key}
  def validate_and_track(tracking_key) when is_binary(tracking_key) do
    case get_active_key(tracking_key) do
      nil ->
        {:error, :invalid_key}

      key ->
        # Update last_used_at asynchronously to avoid blocking the request
        Task.start(fn ->
          key
          |> WorkspaceTrackingKey.touch()
          |> Repo.update()
        end)

        {:ok, key.workspace_id}
    end
  end

  def validate_and_track(_), do: {:error, :invalid_key}

  @doc """
  Gets an active tracking key by its value.
  """
  @spec get_active_key(String.t()) :: WorkspaceTrackingKey.t() | nil
  def get_active_key(tracking_key) do
    Repo.one(
      from k in WorkspaceTrackingKey,
        where: k.tracking_key == ^tracking_key and k.active == true
    )
  end

  @doc """
  Creates a new tracking key for a workspace.
  """
  @spec create_tracking_key(map()) ::
          {:ok, WorkspaceTrackingKey.t()} | {:error, Ecto.Changeset.t()}
  def create_tracking_key(attrs \\ %{}) do
    attrs_with_key =
      if Map.has_key?(attrs, :tracking_key) do
        attrs
      else
        Map.put(attrs, :tracking_key, WorkspaceTrackingKey.generate_tracking_key())
      end

    %WorkspaceTrackingKey{}
    |> WorkspaceTrackingKey.changeset(attrs_with_key)
    |> Repo.insert()
  end

  @doc """
  Lists all tracking keys for a workspace.
  """
  @spec list_workspace_keys(String.t()) :: [WorkspaceTrackingKey.t()]
  def list_workspace_keys(workspace_id) do
    Repo.all(
      from k in WorkspaceTrackingKey,
        where: k.workspace_id == ^workspace_id,
        order_by: [desc: k.inserted_at],
        limit: 1000
    )
  end

  @doc """
  Deactivates a tracking key.
  """
  @spec deactivate_key(integer()) ::
          {:ok, WorkspaceTrackingKey.t()} | {:error, Ecto.Changeset.t()}
  def deactivate_key(key_id) do
    case Repo.get(WorkspaceTrackingKey, key_id) do
      nil ->
        {:error, :not_found}

      key ->
        key
        |> Ecto.Changeset.change(active: false)
        |> Repo.update()
    end
  end

  @doc """
  Gets tracking key usage statistics for a workspace.
  """
  @spec get_workspace_key_stats(String.t()) :: map()
  def get_workspace_key_stats(workspace_id) do
    keys = list_workspace_keys(workspace_id)

    %{
      total_keys: length(keys),
      active_keys: Enum.count(keys, & &1.active),
      inactive_keys: Enum.count(keys, &(not &1.active)),
      recently_used:
        Enum.count(keys, fn k ->
          k.last_used_at && DateTime.diff(DateTime.utc_now(), k.last_used_at, :hour) < 24
        end)
    }
  end

  @doc """
  Rotates a tracking key by creating a new one and optionally deactivating the old one.
  """
  @spec rotate_key(integer(), boolean()) :: {:ok, WorkspaceTrackingKey.t()} | {:error, term()}
  def rotate_key(old_key_id, deactivate_old \\ true) do
    with {:ok, old_key} <- get_key(old_key_id),
         {:ok, new_key} <-
           create_tracking_key(%{
             workspace_id: old_key.workspace_id,
             name: "Rotated from #{old_key.name || "key-#{old_key.id}"}"
           }),
         {:ok, _} <- if(deactivate_old, do: deactivate_key(old_key_id), else: {:ok, old_key}) do
      {:ok, new_key}
    end
  end

  @doc """
  Gets a tracking key by ID.
  """
  @spec get_key(integer()) :: {:ok, WorkspaceTrackingKey.t()} | {:error, :not_found}
  def get_key(key_id) do
    case Repo.get(WorkspaceTrackingKey, key_id) do
      nil -> {:error, :not_found}
      key -> {:ok, key}
    end
  end

  @doc """
  Cleans up unused tracking keys (not used in the last N days).
  """
  @spec cleanup_unused_keys(integer()) :: {integer(), nil | [term()]}
  def cleanup_unused_keys(days_unused \\ 90) do
    cutoff_date = DateTime.add(DateTime.utc_now(), -days_unused * 24 * 60 * 60, :second)

    Repo.delete_all(
      from k in WorkspaceTrackingKey,
        where: k.active == false and (is_nil(k.last_used_at) or k.last_used_at < ^cutoff_date)
    )
  end
end
