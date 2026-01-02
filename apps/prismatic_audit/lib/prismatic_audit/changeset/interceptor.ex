defmodule PrismaticAudit.Changeset.Interceptor do
  @moduledoc """
  Changeset interceptor for wrapping Ecto operations with version tracking.

  ## Absorption Origin

  Absorbed from paper_trail's core pattern of intercepting Ecto operations
  and wrapping them in transactions with automatic version creation.

  ## Transaction Pattern

  All operations are wrapped in database transactions:
  1. Start transaction
  2. Execute the main operation (insert/update/delete)
  3. Create version record
  4. Commit or rollback atomically

  This ensures that if either operation fails, both are rolled back.
  """

  alias PrismaticAudit.Version
  alias Ecto.Multi

  @type result :: {:ok, %{model: Ecto.Schema.t(), version: Version.t()}} | {:error, term()}

  @doc """
  Insert a record with version tracking in a transaction.
  """
  @spec insert(Ecto.Changeset.t(), keyword()) :: result()
  @doc """
  Executes insert.

iex> PrismaticAudit.Changeset.Interceptor.insert(changeset, arg_1)
    result

iex> PrismaticAudit.Changeset.Interceptor.insert(changeset, arg_2)
    result

iex> PrismaticAudit.Changeset.Interceptor.insert(changeset, arg_3)
    result
  """
  def insert(changeset, opts \\ []) do
    repo = get_repo(opts)

    Multi.new()
    |> Multi.insert(:model, changeset)
    |> Multi.insert(:version, fn %{model: model} ->
      # Rebuild changeset with actual model (has ID now)
      version_changeset = Ecto.Changeset.change(model)
      version_attrs = Version.build(version_changeset, "insert", opts)
      version_attrs = Map.put(version_attrs, :item_id, get_id(model))
      Version.changeset(%Version{}, version_attrs)
    end)
    |> repo.transaction()
    |> handle_result()
  end

  @doc """
  Update a record with version tracking in a transaction.
  """
  @spec update(Ecto.Changeset.t(), keyword()) :: result()
  @doc """
  Executes update.

iex> PrismaticAudit.Changeset.Interceptor.update(changeset, arg_1)
    result

iex> PrismaticAudit.Changeset.Interceptor.update(changeset, arg_2)
    result

iex> PrismaticAudit.Changeset.Interceptor.update(changeset, arg_3)
    result
  """
  def update(changeset, opts \\ []) do
    repo = get_repo(opts)

    if changeset.changes == %{} do
      # No changes, return existing model without creating version
      {:ok, %{model: changeset.data, version: nil}}
    else
      Multi.new()
      |> Multi.update(:model, changeset)
      |> Multi.insert(:version, fn %{model: model} ->
        version_attrs = Version.build(changeset, "update", opts)
        version_attrs = Map.put(version_attrs, :item_id, get_id(model))
        Version.changeset(%Version{}, version_attrs)
      end)
      |> repo.transaction()
      |> handle_result()
    end
  end

  @doc """
  Delete a record with version tracking in a transaction.
  """
  @spec delete(Ecto.Schema.t() | Ecto.Changeset.t(), keyword()) :: result()
  @doc """
  Executes delete.

iex> PrismaticAudit.Changeset.Interceptor.delete(match_1, [])
    result

iex> PrismaticAudit.Changeset.Interceptor.delete(match_2, [])
    result

iex> PrismaticAudit.Changeset.Interceptor.delete(match_3, [])
    result
  """
  def delete(%Ecto.Changeset{} = changeset, opts) do
    delete(changeset.data, opts)
  end

  def delete(model, opts) do
    repo = get_repo(opts)

    Multi.new()
    |> Multi.insert(:version, fn _ ->
      version_attrs = Version.build_delete(model, opts)
      Version.changeset(%Version{}, version_attrs)
    end)
    |> Multi.delete(:model, model)
    |> repo.transaction()
    |> handle_result()
  end

  @doc """
  Restore a record to a specific version.
  """
  @spec restore(Ecto.Schema.t(), String.t() | integer(), keyword()) ::
          {:ok, Ecto.Schema.t()} | {:error, term()}
  def restore(model, version_id, opts \\ []) do
    repo = get_repo(opts)

    with %Version{} = version <- Version.get_version(version_id),
         true <- version.item_type == to_string(model.__struct__),
         true <- version.item_id == get_id(model) do
      # Get the changes from the version
      restore_data = version.item_changes

      # Build changeset with restored data
      changeset =
        model
        |> Ecto.Changeset.change()
        |> apply_restore_changes(restore_data)

      # Create restore version and update model
      Multi.new()
      |> Multi.update(:model, changeset)
      |> Multi.insert(:version, fn %{model: updated_model} ->
        version_attrs = %{
          event: "restore",
          item_type: to_string(model.__struct__),
          item_id: get_id(updated_model),
          item_changes: restore_data,
          originator_id: get_originator_id(opts),
          origin: Keyword.get(opts, :origin),
          meta: Map.merge(
            Keyword.get(opts, :meta, %{}),
            %{"restored_from_version_id" => version.id}
          )
        }

        Version.changeset(%Version{}, version_attrs)
      end)
      |> repo.transaction()
      |> case do
        {:ok, %{model: model}} -> {:ok, model}
        {:error, _, reason, _} -> {:error, reason}
      end
    else
      nil -> {:error, :version_not_found}
      false -> {:error, :version_mismatch}
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_repo(opts) do
    Keyword.get(opts, :repo, Application.get_env(:prismatic_audit, :repo, Prismatic.Repo))
  end

  defp get_id(model) do
    case Map.get(model, :id) do
      nil -> nil
      id when is_binary(id) -> id
      id -> to_string(id)
    end
  end

  defp get_originator_id(opts) do
    case Keyword.get(opts, :originator) do
      nil -> nil
      %{id: id} when is_binary(id) -> id
      %{id: id} -> to_string(id)
      id when is_binary(id) -> id
      _ -> nil
    end
  end

  defp handle_result({:ok, %{model: model, version: version}}) do
    {:ok, %{model: model, version: version}}
  end

  defp handle_result({:error, :model, changeset, _}) do
    {:error, changeset}
  end

  defp handle_result({:error, :version, changeset, _}) do
    {:error, {:version_error, changeset}}
  end

  defp handle_result({:error, reason}) do
    {:error, reason}
  end

  defp apply_restore_changes(changeset, restore_data) when is_map(restore_data) do
    # Convert string keys to atoms for changeset
    atomized_data =
      restore_data
      |> Enum.map(fn {k, v} -> {atomize_key(k), v} end)
      |> Enum.into(%{})

    Ecto.Changeset.change(changeset, atomized_data)
  end

  defp atomize_key(key) when is_binary(key) do
    String.to_existing_atom(key)
  rescue
    ArgumentError -> String.to_atom(key)
  end

  defp atomize_key(key) when is_atom(key), do: key
end
