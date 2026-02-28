defmodule PrismaticStorageKuzudb.Seeds.CzechSeedManifest do
  @moduledoc """
  Manifest reading and validation for Czech seed datasets.

  Handles manifest.json parsing, checksum verification, and
  file integrity validation before loading.
  """

  @type manifest :: %{
    version: String.t(),
    dataset: String.t(),
    files: %{
      entities: %{filename: String.t(), sha256: String.t(), record_count: integer(), size_bytes: integer()},
      edges: %{filename: String.t(), sha256: String.t(), record_count: integer(), size_bytes: integer()}
    },
    entity_types: [String.t()],
    relationship_types: [String.t()]
  }

  @doc """
  Read and verify manifest for dataset version.

  Loads manifest.json, verifies file checksums, and validates
  expected record counts match actual files.
  """
  @spec read_and_verify(atom(), atom()) :: {:ok, manifest()} | {:error, term()}
  def read_and_verify(dataset, version) do
    with {:ok, manifest_path} <- get_manifest_path(dataset, version),
         {:ok, manifest} <- read_manifest(manifest_path),
         {:ok, base_path} <- get_dataset_path(dataset, version),
         :ok <- verify_files_exist(base_path, manifest),
         :ok <- verify_checksums(base_path, manifest),
         :ok <- verify_record_counts(base_path, manifest) do
      {:ok, manifest}
    end
  end

  @doc """
  Read manifest.json file and parse JSON.
  """
  @spec read_manifest(Path.t()) :: {:ok, manifest()} | {:error, term()}
  def read_manifest(manifest_path) do
    with {:ok, content} <- File.read(manifest_path),
         {:ok, json} <- Jason.decode(content, keys: :atoms) do
      {:ok, json}
    else
      {:error, :enoent} ->
        {:error, {:manifest_not_found, manifest_path}}
      {:error, reason} when is_atom(reason) ->
        {:error, {:file_read_error, reason}}
      {:error, %Jason.DecodeError{} = error} ->
        {:error, {:json_parse_error, error}}
    end
  end

  @doc """
  Verify all manifest files exist on disk.
  """
  @spec verify_files_exist(Path.t(), manifest()) :: :ok | {:error, term()}
  def verify_files_exist(base_path, manifest) do
    entities_path = Path.join(base_path, manifest.files.entities.filename)
    edges_path = Path.join(base_path, manifest.files.edges.filename)

    cond do
      not File.exists?(entities_path) ->
        {:error, {:file_not_found, entities_path}}
      not File.exists?(edges_path) ->
        {:error, {:file_not_found, edges_path}}
      true ->
        :ok
    end
  end

  @doc """
  Verify SHA256 checksums match manifest expectations.
  """
  @spec verify_checksums(Path.t(), manifest()) :: :ok | {:error, term()}
  def verify_checksums(base_path, manifest) do
    with :ok <- verify_file_checksum(base_path, manifest.files.entities),
         :ok <- verify_file_checksum(base_path, manifest.files.edges) do
      :ok
    end
  end

  @doc """
  Verify record counts match manifest expectations.
  """
  @spec verify_record_counts(Path.t(), manifest()) :: :ok | {:error, term()}
  def verify_record_counts(base_path, manifest) do
    with :ok <- verify_file_record_count(base_path, manifest.files.entities),
         :ok <- verify_file_record_count(base_path, manifest.files.edges) do
      :ok
    end
  end

  # Private helpers

  defp get_manifest_path(dataset, version) do
    case get_dataset_path(dataset, version) do
      {:ok, base_path} ->
        {:ok, Path.join(base_path, "manifest.json")}
      error ->
        error
    end
  end

  defp get_dataset_path(dataset, version) do
    dataset_str = Atom.to_string(dataset)
    version_str = Atom.to_string(version)

    # Get priv directory for this application
    case :code.priv_dir(:prismatic_storage_kuzudb) do
      {:error, :bad_name} ->
        # Fallback for development
        app_dir = Application.app_dir(:prismatic_storage_kuzudb, "priv")
        path = Path.join([app_dir, "seeds", dataset_str, version_str])
        {:ok, path}

      priv_dir ->
        path = Path.join([to_string(priv_dir), "seeds", dataset_str, version_str])
        {:ok, path}
    end
  end

  defp verify_file_checksum(base_path, file_spec) do
    file_path = Path.join(base_path, file_spec.filename)

    case compute_sha256(file_path) do
      {:ok, actual_checksum} ->
        if actual_checksum == file_spec.sha256 do
          :ok
        else
          {:error, {:checksum_mismatch, file_spec.filename, file_spec.sha256, actual_checksum}}
        end

      error ->
        error
    end
  end

  defp verify_file_record_count(base_path, file_spec) do
    file_path = Path.join(base_path, file_spec.filename)

    case count_lines(file_path) do
      {:ok, actual_count} ->
        if actual_count == file_spec.record_count do
          :ok
        else
          {:error, {:record_count_mismatch, file_spec.filename, file_spec.record_count, actual_count}}
        end

      error ->
        error
    end
  end

  defp compute_sha256(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        hash = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
        {:ok, hash}

      error ->
        error
    end
  end

  defp count_lines(file_path) do
    try do
      count = file_path |> File.stream!() |> Enum.count()
      {:ok, count}
    rescue
      exception ->
        {:error, exception}
    end
  end
end
