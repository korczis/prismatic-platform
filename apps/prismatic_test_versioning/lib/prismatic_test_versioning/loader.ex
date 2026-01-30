defmodule PrismaticTestVersioning.Loader do
  @moduledoc """
  Fixture loader for versioned test fixtures.

  Handles:
  - Loading YAML fixtures from versioned directories
  - Caching loaded fixtures in ETS
  - Version discovery and manifest parsing
  """

  require Logger

  alias PrismaticTestVersioning.{Cache, Validation}

  @fixtures_base_path "test/fixtures/versioned"

  @type version :: String.t()
  @type fixture_type :: :queries | :responses | :scenarios

  # Public API

  @doc """
  Lists all available versions.
  """
  @spec list_versions() :: {:ok, list(String.t())}
  def list_versions do
    base_path = fixtures_base_path()

    versions =
      base_path
      |> File.ls!()
      |> Enum.filter(fn name ->
        path = Path.join(base_path, name)
        File.dir?(path) and String.starts_with?(name, "v")
      end)
      |> Enum.sort_by(&version_sort_key/1)

    {:ok, versions}
  end

  @doc """
  Loads all fixtures for a specific version.

  Validates fixtures against schemas before loading.
  Caches results in ETS for fast access.
  """
  @spec load_version(version()) :: {:ok, map()} | {:error, term()}
  def load_version(version) do
    version_path = Path.join(fixtures_base_path(), version)

    unless File.dir?(version_path) do
      {:error, {:version_not_found, version}}
    else
      with {:ok, manifest} <- load_manifest(version_path),
           {:ok, queries} <- load_fixture_type(version_path, :queries),
           {:ok, responses} <- load_fixture_type(version_path, :responses),
           {:ok, scenarios} <- load_fixture_type(version_path, :scenarios),
           :ok <- validate_loaded_fixtures(version, queries, responses, scenarios) do
        fixtures = %{
          manifest: manifest,
          queries: queries,
          responses: responses,
          scenarios: scenarios
        }

        # Cache the loaded fixtures
        Cache.put_version(version, fixtures)

        Logger.info(
          "[TestVersioning.Loader] Loaded version #{version}: " <>
            "#{length(queries)} queries, #{length(responses)} responses, #{length(scenarios)} scenarios"
        )

        {:ok, fixtures}
      end
    end
  end

  @doc """
  Gets a specific fixture by version, type, and ID.

  First checks cache, then loads from disk if not cached.
  """
  @spec get_fixture(version(), fixture_type(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_fixture(version, type, id) do
    case Cache.get(version, type, id) do
      {:ok, fixture} ->
        {:ok, fixture}

      {:error, :not_found} ->
        # Try loading the version
        case load_version(version) do
          {:ok, _} -> Cache.get(version, type, id)
          {:error, reason} -> {:error, reason}
        end
    end
  end

  @doc """
  Lists all fixtures for a version and type.
  """
  @spec list_fixtures(version(), fixture_type()) :: {:ok, list(map())} | {:error, term()}
  def list_fixtures(version, type) do
    # Ensure version is loaded
    case Cache.get_manifest(version) do
      {:ok, _} ->
        {:ok, Cache.list(version, type)}

      {:error, :not_found} ->
        case load_version(version) do
          {:ok, _} -> {:ok, Cache.list(version, type)}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  # Private helpers

  defp fixtures_base_path do
    # Support both umbrella root and app-local paths
    cond do
      File.dir?(@fixtures_base_path) ->
        @fixtures_base_path

      File.dir?(Path.join("../..", @fixtures_base_path)) ->
        Path.join("../..", @fixtures_base_path)

      true ->
        @fixtures_base_path
    end
  end

  defp version_sort_key(version) do
    # Extract version number for sorting (v1 -> 1, v2 -> 2, etc.)
    case Regex.run(~r/v(\d+)/, version) do
      [_, num] -> String.to_integer(num)
      _ -> 0
    end
  end

  defp load_manifest(version_path) do
    manifest_path = Path.join(version_path, "manifest.yaml")

    case File.read(manifest_path) do
      {:ok, content} ->
        case YamlElixir.read_from_string(content) do
          {:ok, manifest} -> {:ok, manifest}
          {:error, reason} -> {:error, {:manifest_parse_error, reason}}
        end

      {:error, :enoent} ->
        # Return default manifest if not present
        {:ok, %{"version" => Path.basename(version_path), "created" => Date.utc_today() |> Date.to_iso8601()}}

      {:error, reason} ->
        {:error, {:manifest_read_error, reason}}
    end
  end

  defp load_fixture_type(version_path, type) do
    type_path = Path.join(version_path, Atom.to_string(type))

    if File.dir?(type_path) do
      fixtures =
        type_path
        |> File.ls!()
        |> Enum.filter(&String.ends_with?(&1, [".yaml", ".yml"]))
        |> Enum.filter(&(not String.starts_with?(&1, "schema")))
        |> Enum.flat_map(fn filename ->
          file_path = Path.join(type_path, filename)
          load_yaml_fixtures(file_path, type)
        end)

      {:ok, fixtures}
    else
      {:ok, []}
    end
  end

  defp load_yaml_fixtures(file_path, type) do
    case File.read(file_path) do
      {:ok, content} ->
        case YamlElixir.read_from_string(content) do
          {:ok, data} ->
            extract_fixtures(data, type, file_path)

          {:error, reason} ->
            Logger.warning("[TestVersioning.Loader] Failed to parse #{file_path}: #{inspect(reason)}")
            []
        end

      {:error, reason} ->
        Logger.warning("[TestVersioning.Loader] Failed to read #{file_path}: #{inspect(reason)}")
        []
    end
  end

  defp extract_fixtures(data, type, source_file) do
    fixtures_key = Atom.to_string(type)

    fixtures =
      case data do
        %{"fixtures" => fixtures} when is_list(fixtures) ->
          fixtures

        %{^fixtures_key => fixtures} when is_list(fixtures) ->
          fixtures

        fixtures when is_list(fixtures) ->
          fixtures

        _ ->
          []
      end

    # Add source metadata to each fixture
    Enum.map(fixtures, fn fixture ->
      fixture
      |> Map.put("_source_file", source_file)
      |> Map.put("_fixture_type", type)
      |> ensure_id(source_file)
    end)
  end

  defp ensure_id(%{"id" => id} = fixture, _source) when is_binary(id), do: fixture

  defp ensure_id(fixture, source_file) do
    # Generate ID from name or source file
    id =
      case fixture do
        %{"name" => name} when is_binary(name) ->
          name
          |> String.downcase()
          |> String.replace(~r/[^a-z0-9]+/, "-")
          |> String.trim("-")

        _ ->
          # Use filename and index
          basename = Path.basename(source_file, Path.extname(source_file))
          "#{basename}-#{System.unique_integer([:positive])}"
      end

    Map.put(fixture, "id", id)
  end

  defp validate_loaded_fixtures(version, queries, responses, scenarios) do
    all_fixtures = queries ++ responses ++ scenarios

    errors =
      all_fixtures
      |> Enum.map(fn fixture ->
        Validation.validate_fixture(fixture, fixture["_fixture_type"])
      end)
      |> Enum.filter(fn
        {:error, _} -> true
        :ok -> false
      end)

    if Enum.empty?(errors) do
      :ok
    else
      Logger.warning("[TestVersioning.Loader] Validation errors for #{version}: #{inspect(errors)}")
      # Continue loading despite validation errors (log warning but don't fail)
      :ok
    end
  end
end
