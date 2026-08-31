# DOCS:NO_DOCTEST_OK - Reads spec files from disk; covered by test/prismatic/milestones/spec/loader_test.exs
defmodule Prismatic.Milestones.Spec.Loader do
  @moduledoc """
  Reads milestone specifications from disk.

  Supported formats are YAML (`.yaml`, `.yml`) and JSON (`.json`). Files are
  decoded deterministically and handed to `Prismatic.Milestones.Spec.new/1`.
  Specs live under the configured spec directory (default `.aiad/milestones`)
  as `<key>.milestone.yaml`; `resolve/1` accepts either a key or a path.

  The loader never mutates a spec file. GitLab identities produced by a sync
  are written to a sibling projection cache (`<key>.gitlab.json`), never into
  the human-authored specification.
  """

  alias Prismatic.Milestones.Spec

  @default_dir ".aiad/milestones"
  @spec_suffix ".milestone.yaml"

  @typedoc "Why a file could not be loaded."
  @type load_error ::
          {:not_found, Path.t()}
          | {:unsupported_format, Path.t()}
          | {:decode_error, Path.t(), String.t()}
          | {:invalid_spec, Path.t(), term()}

  @doc "Directory that holds milestone specs (configurable via `:prismatic, Prismatic.Milestones, :spec_dir`)."
  @spec spec_dir() :: Path.t()
  def spec_dir do
    :prismatic
    |> Application.get_env(Prismatic.Milestones, [])
    |> Keyword.get(:spec_dir, @default_dir)
  end

  @doc """
  Resolves a key or a path to a spec file path.

  A value that names an existing file is used as-is; otherwise it is treated
  as a key inside `spec_dir/0`.

  ## Examples

      iex> Prismatic.Milestones.Spec.Loader.resolve("demo") |> Path.basename()
      "demo.milestone.yaml"

  """
  @spec resolve(String.t()) :: Path.t()
  def resolve(key_or_path) when is_binary(key_or_path) do
    cond do
      File.regular?(key_or_path) -> key_or_path
      String.ends_with?(key_or_path, [".yaml", ".yml", ".json"]) -> key_or_path
      true -> Path.join(spec_dir(), key_or_path <> @spec_suffix)
    end
  end

  @doc "Path of the projection cache that belongs to a spec file."
  @spec cache_path(Path.t()) :: Path.t()
  def cache_path(spec_path) do
    dir = Path.dirname(spec_path)
    base = spec_path |> Path.basename() |> String.replace(~r/\.milestone\.(ya?ml|json)$/, "")
    Path.join(dir, base <> ".gitlab.json")
  end

  @doc """
  Loads and builds a spec from `key_or_path`.
  """
  @spec load(String.t()) :: {:ok, Spec.t(), Path.t()} | {:error, load_error()}
  def load(key_or_path) do
    path = resolve(key_or_path)

    with {:ok, content} <- read(path),
         {:ok, decoded} <- decode(path, content),
         {:ok, spec} <- build(path, decoded) do
      {:ok, spec, path}
    end
  end

  @doc """
  Decodes spec content of the given format without touching the filesystem.

  ## Examples

      iex> {:ok, spec} = Prismatic.Milestones.Spec.Loader.parse("key: demo\\ntitle: Demo\\n", :yaml)
      iex> spec.key
      "demo"

      iex> {:ok, spec} = Prismatic.Milestones.Spec.Loader.parse(~s({"key":"j","title":"J"}), :json)
      iex> spec.title
      "J"

  """
  @spec parse(String.t(), :yaml | :json) :: {:ok, Spec.t()} | {:error, load_error()}
  def parse(content, format) when format in [:yaml, :json] do
    path = "<inline>.#{format}"

    with {:ok, decoded} <- decode(path, content) do
      build(path, decoded)
    end
  end

  @doc "Lists spec files in `spec_dir/0` (sorted)."
  @spec list() :: [Path.t()]
  def list do
    spec_dir()
    |> Path.join("*" <> @spec_suffix)
    |> Path.wildcard()
    |> Enum.sort()
  end

  # -- private ------------------------------------------------------------------

  defp read(path) do
    case File.read(path) do
      {:ok, content} -> {:ok, content}
      {:error, :enoent} -> {:error, {:not_found, path}}
      {:error, reason} -> {:error, {:decode_error, path, inspect(reason)}}
    end
  end

  defp decode(path, content) do
    case Path.extname(path) do
      ext when ext in [".yaml", ".yml"] -> decode_yaml(path, content)
      ".json" -> decode_json(path, content)
      _other -> {:error, {:unsupported_format, path}}
    end
  end

  defp decode_yaml(path, content) do
    case YamlElixir.read_from_string(content) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, %{message: message}} -> {:error, {:decode_error, path, message}}
      {:error, reason} -> {:error, {:decode_error, path, inspect(reason)}}
    end
  end

  defp decode_json(path, content) do
    case Jason.decode(content) do
      {:ok, decoded} ->
        {:ok, decoded}

      {:error, %Jason.DecodeError{} = error} ->
        {:error, {:decode_error, path, Exception.message(error)}}
    end
  end

  defp build(path, decoded) do
    case Spec.new(decoded) do
      {:ok, spec} -> {:ok, spec}
      {:error, reason} -> {:error, {:invalid_spec, path, reason}}
    end
  end
end
