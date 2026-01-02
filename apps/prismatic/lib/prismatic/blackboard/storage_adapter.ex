defmodule Prismatic.Blackboard.StorageAdapter do
  @moduledoc """
  Storage adapter that bridges PrismaticStorage API to Ecto repository.

  This adapter allows the blackboard persistence module to use standard
  PrismaticStorage.put/get/delete operations while writing to PostgreSQL
  via Ecto.

  ## Key Pattern

  Keys follow the format: `blackboard:frame:{frame_id}`

  ## Usage

      # Create adapter
      adapter = Prismatic.Blackboard.StorageAdapter.new(repo: Prismatic.Repo)

      # Store a frame
      :ok = Prismatic.Blackboard.StorageAdapter.put(adapter, "blackboard:frame:hyp-001", frame_data, [])

      # Retrieve a frame
      {:ok, frame_json} = Prismatic.Blackboard.StorageAdapter.get(adapter, "blackboard:frame:hyp-001", [])

      # Delete a frame
      :ok = Prismatic.Blackboard.StorageAdapter.delete(adapter, "blackboard:frame:hyp-001", [])

  ## Registration

  Register this adapter with PrismaticStorage.Registry:

      adapter = Prismatic.Blackboard.StorageAdapter.new(repo: Prismatic.Repo)
      PrismaticStorage.Registry.register(:blackboard_database, adapter)
  """

  alias Prismatic.Blackboard.FrameSchema

  require Logger

  defstruct [:repo]

  @type t :: %__MODULE__{repo: module()}
  @type key :: String.t()
  @type value :: map() | binary()
  @type opts :: keyword()

  @key_prefix "blackboard:frame:"

  @doc """
  Creates a new storage adapter instance.

  ## Options

  - `:repo` - Ecto repository module (default: Prismatic.Repo)
  """
  @spec new(opts()) :: t()
  def new(opts \\ []) do
    repo = Keyword.get(opts, :repo, Prismatic.Repo)
    %__MODULE__{repo: repo}
  end

  @doc """
  Stores a frame in the database.

  The key should follow the pattern `blackboard:frame:{frame_id}`.
  The value can be a map or JSON-encoded string.
  """
  @spec put(t(), key(), value(), opts()) :: :ok | {:error, term()}
  def put(%__MODULE__{repo: repo}, key, value, _opts) do
    frame_id = extract_frame_id(key)

    frame_data =
      value
      |> ensure_map()
      |> Map.put(:id, frame_id)

    attrs = FrameSchema.from_frame_map(frame_data)
    changeset = FrameSchema.changeset(%FrameSchema{}, attrs)

    case repo.insert(changeset,
           on_conflict: {:replace_all_except, [:id, :inserted_at]},
           conflict_target: :id,
           returning: true
         ) do
      {:ok, _frame} ->
        Logger.debug("[Blackboard.StorageAdapter] Stored frame: #{frame_id}")
        :ok

      {:error, changeset} ->
        Logger.warning("[Blackboard.StorageAdapter] Failed to store frame: #{frame_id}",
          errors: inspect(changeset.errors)
        )

        {:error, {:changeset_invalid, changeset.errors}}
    end
  rescue
    error ->
      Logger.error("[Blackboard.StorageAdapter] Store exception: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Retrieves a frame from the database.

  Returns the frame as a JSON-encoded string for compatibility with
  the blackboard system.
  """
  @spec get(t(), key(), opts()) :: {:ok, binary()} | {:error, :not_found | term()}
  def get(%__MODULE__{repo: repo}, key, _opts) do
    frame_id = extract_frame_id(key)

    case repo.get(FrameSchema, frame_id) do
      nil ->
        {:error, :not_found}

      frame ->
        frame_map = FrameSchema.to_frame_map(frame)
        {:ok, Jason.encode!(frame_map)}
    end
  rescue
    error ->
      Logger.error("[Blackboard.StorageAdapter] Get exception: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Deletes a frame from the database.

  This operation is idempotent - deleting a non-existent frame returns :ok.
  """
  @spec delete(t(), key(), opts()) :: :ok | {:error, term()}
  def delete(%__MODULE__{repo: repo}, key, _opts) do
    frame_id = extract_frame_id(key)

    case repo.get(FrameSchema, frame_id) do
      nil ->
        # Already deleted, idempotent
        :ok

      frame ->
        case repo.delete(frame) do
          {:ok, _deleted} ->
            Logger.debug("[Blackboard.StorageAdapter] Deleted frame: #{frame_id}")
            :ok

          {:error, changeset} ->
            {:error, {:delete_failed, changeset.errors}}
        end
    end
  rescue
    error ->
      Logger.error("[Blackboard.StorageAdapter] Delete exception: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Lists all frames of a specific type.
  """
  @spec list_by_type(t(), String.t(), opts()) :: {:ok, [map()]} | {:error, term()}
  def list_by_type(%__MODULE__{repo: repo}, frame_type, opts) do
    import Ecto.Query

    limit = Keyword.get(opts, :limit, 100)

    query =
      from f in FrameSchema,
        where: f.frame_type == ^frame_type,
        order_by: [desc: f.inserted_at],
        limit: ^limit

    frames =
      repo.all(query)
      |> Enum.map(&FrameSchema.to_frame_map/1)

    {:ok, frames}
  rescue
    error ->
      {:error, error}
  end

  @doc """
  Counts frames by type.
  """
  @spec count_by_type(t(), String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count_by_type(%__MODULE__{repo: repo}, frame_type) do
    import Ecto.Query

    query =
      from f in FrameSchema,
        where: f.frame_type == ^frame_type,
        select: count(f.id)

    {:ok, repo.one(query)}
  rescue
    error ->
      {:error, error}
  end

  @doc """
  Performs a health check on the storage adapter.
  """
  @spec health_check(t()) :: :ok | {:error, term()}
  def health_check(%__MODULE__{repo: repo}) do
    case repo.query("SELECT 1", [], timeout: 5_000) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, {:connection_failed, reason}}
    end
  rescue
    error -> {:error, {:health_check_exception, error}}
  end

  # Private helpers

  defp extract_frame_id(key) do
    String.replace_prefix(key, @key_prefix, "")
  end

  defp ensure_map(value) when is_map(value), do: value

  defp ensure_map(value) when is_binary(value) do
    case Jason.decode(value, keys: :atoms) do
      {:ok, map} -> map
      {:error, _} -> %{raw: value}
    end
  end

  defp ensure_map(_), do: %{}
end
