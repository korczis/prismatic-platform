defmodule AIAD.Builder do
  @moduledoc """
  Builds registry.jsonl files from validated specs with stable sorting.
  """

  alias AIAD.JSON

  @doc """
  Build a registry from a list of specs and write to JSONL file.

  ## Examples

      iex> specs = [%{id: "b", version: "1.0.0"}, %{id: "a", version: "2.0.0"}]
      iex> AIAD.Builder.build_registry(specs, "registry.jsonl")
      :ok

  """
  def build_registry(specs, output_path) do
    entries =
      specs
      |> Enum.map(&to_registry_entry/1)
      |> stable_sort()

    lines = Enum.map(entries, &JSON.encode!/1)
    content = Enum.join(lines, "\n")

    File.write!(output_path, content <> "\n")
  end

  @doc """
  Convert a spec to a registry entry.

  Adds metadata:
  - source file path
  - cache key (deterministic hash)
  - aiad_version (AIAD standard version)
  """
  def to_registry_entry(%{spec: spec, source: source}) do
    # Ensure aiad_version and id are present
    spec_with_version = ensure_aiad_version(spec)
    spec_with_id = ensure_id(spec_with_version)

    Map.merge(spec_with_id, %{
      "source" => source,
      "cache_key" => generate_entry_cache_key(spec, source)
    })
  end

  def to_registry_entry(spec) when is_map(spec) do
    # Ensure aiad_version and id are present
    spec_with_version = ensure_aiad_version(spec)
    spec_with_id = ensure_id(spec_with_version)

    Map.merge(spec_with_id, %{
      "cache_key" => generate_entry_cache_key(spec, nil)
    })
  end

  # Ensure aiad_version field exists and is not nil
  defp ensure_aiad_version(spec) do
    case Map.get(spec, "aiad_version") do
      nil -> Map.put(spec, "aiad_version", "1.0.0")
      "" -> Map.put(spec, "aiad_version", "1.0.0")
      _version -> spec  # Keep existing non-nil version
    end
  end

  # Ensure id field exists (copy from name if missing)
  # Commands use "name" field but registry requires "id"
  defp ensure_id(spec) do
    case {Map.get(spec, "id"), Map.get(spec, "name")} do
      {nil, name} when is_binary(name) -> Map.put(spec, "id", name)
      {nil, _} -> spec  # No name available, keep id as nil
      {_id, _} -> spec  # id already exists
    end
  end

  @doc """
  Sort registry entries with stable, deterministic algorithm.

  Sort order:
  1. By ID (ascending, lexicographic)
  2. By version (descending, semver)

  ## Examples

      iex> entries = [
      ...>   %{"id" => "b", "version" => "1.0.0"},
      ...>   %{"id" => "a", "version" => "2.0.0"},
      ...>   %{"id" => "a", "version" => "1.0.0"}
      ...> ]
      iex> AIAD.Builder.stable_sort(entries)
      [
        %{"id" => "a", "version" => "2.0.0"},
        %{"id" => "a", "version" => "1.0.0"},
        %{"id" => "b", "version" => "1.0.0"}
      ]

  """
  def stable_sort(entries) do
    Enum.sort_by(entries, &sort_key/1)
  end

  # Generate sort key for stable sorting
  defp sort_key(entry) do
    id = Map.get(entry, "id", "")
    version = Map.get(entry, "version", "0.0.0")

    {id, version_tuple(version)}
  end

  # Convert semver string to tuple for sorting (descending)
  defp version_tuple(version_string) do
    case parse_semver(version_string) do
      {:ok, {major, minor, patch}} ->
        # Negative values for descending order
        {-major, -minor, -patch}

      :error ->
        {0, 0, 0}
    end
  end

  # Parse semantic version string
  defp parse_semver(version) when is_binary(version) do
    # Remove any pre-release or build metadata
    base_version =
      version
      |> String.split("-", parts: 2)
      |> List.first()
      |> String.split("+", parts: 2)
      |> List.first()

    case String.split(base_version, ".") do
      [major, minor, patch] ->
        with {major_int, ""} <- Integer.parse(major),
             {minor_int, ""} <- Integer.parse(minor),
             {patch_int, ""} <- Integer.parse(patch) do
          {:ok, {major_int, minor_int, patch_int}}
        else
          _ -> :error
        end

      _ ->
        :error
    end
  end

  defp parse_semver(_), do: :error

  # Generate cache key for a single entry
  defp generate_entry_cache_key(spec, source) do
    content = JSON.encode!(spec)
    source_str = source || ""

    :crypto.hash(:sha256, content <> source_str)
    |> Base.encode16(case: :lower)
    |> String.slice(0..15)
  end

  @doc """
  Generate cache key for entire registry.

  Uses SHA256 hash of:
  - Registry content
  - Source file modification times
  """
  def generate_registry_cache_key(registry_content, file_mtimes) do
    content_hash = :crypto.hash(:sha256, registry_content)
    mtime_str = inspect(Enum.sort(file_mtimes))
    mtime_hash = :crypto.hash(:sha256, mtime_str)

    :crypto.hash(:sha256, content_hash <> mtime_hash)
    |> Base.encode16(case: :lower)
  end

  @doc """
  Load existing registry from JSONL file.

  Returns list of registry entries.
  """
  def load_registry(path) do
    case File.read(path) do
      {:ok, content} ->
        entries =
          content
          |> String.split("\n")
          |> Enum.reject(&(&1 == ""))
          |> Enum.map(fn line ->
            case JSON.decode(line) do
              {:ok, decoded} -> decoded
              _ -> %{}
            end
          end)

        {:ok, entries}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, {:file_error, path, reason}}
    end
  end
end
