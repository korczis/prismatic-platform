defmodule AIAD.BackupManager do
  @moduledoc """
  Manages backups for AIAD deployment and injection operations.

  Provides functionality to create, list, and restore backups of project files
  during deployment and injection operations.
  """

  @backup_dir ".aiad/backups"

  @doc """
  Creates a backup of the target path.

  ## Parameters
    - target_path: The path to backup
    - reason: A string describing why the backup was created

  ## Returns
    - `{:ok, backup_dir}` on success
    - `{:error, reason}` on failure
  """
  @spec create_backup(String.t(), String.t()) :: {:ok, String.t()} | {:error, term()}
  def create_backup(target_path, reason) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    backup_name = "backup_#{timestamp}_#{slugify(reason)}"
    backup_path = Path.join([@backup_dir, backup_name])

    with :ok <- File.mkdir_p(backup_path),
         :ok <- copy_directory(target_path, backup_path) do
      write_metadata(backup_path, %{
        target_path: target_path,
        reason: reason,
        created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        timestamp: timestamp
      })

      {:ok, backup_path}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Lists all backups for a given target path.

  ## Parameters
    - target_path: The original path that was backed up

  ## Returns
    - `{:ok, [backup]}` list of backup metadata maps
    - `{:error, reason}` on failure
  """
  @spec list_backups(String.t()) :: {:ok, [map()]} | {:error, term()}
  def list_backups(target_path) do
    case File.ls(@backup_dir) do
      {:ok, entries} ->
        backups =
          entries
          |> Enum.map(&Path.join(@backup_dir, &1))
          |> Enum.filter(&File.dir?/1)
          |> Enum.map(&read_metadata/1)
          |> Enum.reject(&is_nil/1)
          |> Enum.filter(&(&1.target_path == target_path))
          |> Enum.sort_by(& &1.timestamp, :desc)

        {:ok, backups}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Restores a backup from the given backup directory.

  ## Parameters
    - backup_dir: The backup directory to restore from

  ## Returns
    - `{:ok, file_count}` number of files restored
    - `{:error, reason}` on failure
  """
  @spec restore_backup(String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def restore_backup(backup_dir) do
    case read_metadata(backup_dir) do
      nil ->
        {:error, :invalid_backup}

      metadata ->
        target_path = metadata.target_path

        with :ok <- File.mkdir_p(target_path),
             {:ok, count} <- copy_directory_with_count(backup_dir, target_path) do
          {:ok, count}
        end
    end
  end

  # Private helpers

  defp slugify(string) do
    string
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "_")
    |> String.trim("_")
    |> String.slice(0, 50)
  end

  defp copy_directory(source, destination) do
    case File.cp_r(source, destination) do
      {:ok, _} -> :ok
      {:error, reason, _} -> {:error, reason}
    end
  end

  defp copy_directory_with_count(source, destination) do
    case File.cp_r(source, destination) do
      {:ok, files} -> {:ok, length(files)}
      {:error, reason, _} -> {:error, reason}
    end
  end

  defp write_metadata(backup_path, metadata) do
    metadata_path = Path.join(backup_path, "backup_metadata.json")
    json = Jason.encode!(metadata, pretty: true)
    File.write(metadata_path, json)
  end

  defp read_metadata(backup_path) do
    metadata_path = Path.join(backup_path, "backup_metadata.json")

    case File.read(metadata_path) do
      {:ok, content} ->
        case Jason.decode(content, keys: :atoms) do
          {:ok, metadata} ->
            Map.put(metadata, :backup_dir, backup_path)

          _ ->
            nil
        end

      _ ->
        nil
    end
  end
end
