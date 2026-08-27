defmodule Prismatic.Dev.Cache.Layout do
  @moduledoc """
  On-disk layout of the content-addressed build cache.

      <root>/SCHEMA                          # single line: schema version
      <root>/artifacts/<kind>/<key>/         # immutable artifact (manifest.json + payload/)
      <root>/tmp/<random>/                   # staging area for in-flight publishes
      <root>/locks/<kind>-<key>/             # key-scoped lock directories
      <root>/results/<node_id>/<fp>.json     # validation-node result records

  The root comes from `PRISMATIC_CACHE_ROOT` or defaults to
  `~/.cache/prismatic/dev`. A schema version on disk that differs from
  `schema_version/0` makes every read refuse with `:schema_mismatch` — silent
  reuse across incompatible layouts is never allowed.
  """

  @schema_version 1
  @kind_pattern ~r/^[a-z0-9][a-z0-9\-]{0,63}$/
  @key_pattern ~r/^[a-f0-9]{64}$/

  @typedoc "Artifact kind, e.g. `\"beam-build-seed\"`."
  @type kind :: String.t()
  @typedoc "64-character lowercase hex content key."
  @type key :: String.t()

  @doc "The layout schema version this code understands."
  @spec schema_version() :: pos_integer()
  def schema_version, do: @schema_version

  @doc """
  Cache root directory (`PRISMATIC_CACHE_ROOT` or `~/.cache/prismatic/dev`).

  ## Examples

      iex> is_binary(Prismatic.Dev.Cache.Layout.root())
      true
  """
  @spec root() :: Path.t()
  def root do
    case System.get_env("PRISMATIC_CACHE_ROOT") do
      nil -> default_root()
      "" -> default_root()
      explicit -> Path.expand(explicit)
    end
  end

  @doc "Path of the `SCHEMA` marker file."
  @spec schema_file() :: Path.t()
  def schema_file, do: Path.join(root(), "SCHEMA")

  @doc "Directory holding all artifacts."
  @spec artifacts_dir() :: Path.t()
  def artifacts_dir, do: Path.join(root(), "artifacts")

  @doc "Directory holding every artifact of one kind."
  @spec kind_dir(kind()) :: Path.t()
  def kind_dir(kind), do: Path.join(artifacts_dir(), kind)

  @doc "Directory of one artifact (`manifest.json` + `payload/`)."
  @spec artifact_dir(kind(), key()) :: Path.t()
  def artifact_dir(kind, key), do: Path.join(kind_dir(kind), key)

  @doc "Payload directory of one artifact."
  @spec payload_dir(kind(), key()) :: Path.t()
  def payload_dir(kind, key), do: Path.join(artifact_dir(kind, key), "payload")

  @doc "Manifest path of one artifact."
  @spec manifest_path(kind(), key()) :: Path.t()
  def manifest_path(kind, key), do: Path.join(artifact_dir(kind, key), "manifest.json")

  @doc "Last-use touch file inside an artifact dir (the only mutation allowed there)."
  @spec access_path(kind(), key()) :: Path.t()
  def access_path(kind, key), do: Path.join(artifact_dir(kind, key), "access.json")

  @doc "Staging directory for in-flight publishes."
  @spec tmp_dir() :: Path.t()
  def tmp_dir, do: Path.join(root(), "tmp")

  @doc "Directory holding key-scoped lock dirs."
  @spec locks_dir() :: Path.t()
  def locks_dir, do: Path.join(root(), "locks")

  @doc "Lock directory for one `{kind, key}`."
  @spec lock_dir(kind(), key()) :: Path.t()
  def lock_dir(kind, key), do: Path.join(locks_dir(), "#{kind}-#{key}")

  @doc "Directory holding validation-node result records."
  @spec results_dir() :: Path.t()
  def results_dir, do: Path.join(root(), "results")

  @doc """
  Create the root and subdirectories and write the `SCHEMA` marker when it is
  absent. Returns `{:error, :schema_mismatch}` when a different version is
  already recorded on disk.
  """
  @spec ensure() :: :ok | {:error, :schema_mismatch | {:mkdir, File.posix()}}
  def ensure do
    with :ok <- mkdir_all(),
         :ok <- write_schema_if_missing() do
      check_schema()
    end
  end

  @doc """
  Compare the on-disk schema version with `schema_version/0`.

  An absent root is `{:error, :no_root}`; a root without a readable marker,
  or with a different version, is `{:error, :schema_mismatch}`.
  """
  @spec check_schema() :: :ok | {:error, :schema_mismatch | :no_root}
  def check_schema do
    if File.dir?(root()) do
      case File.read(schema_file()) do
        {:ok, content} ->
          if String.trim(content) == Integer.to_string(@schema_version),
            do: :ok,
            else: {:error, :schema_mismatch}

        {:error, _posix} ->
          {:error, :schema_mismatch}
      end
    else
      {:error, :no_root}
    end
  end

  @doc """
  Validate an artifact kind (`^[a-z0-9][a-z0-9-]{0,63}$`).

  ## Examples

      iex> Prismatic.Dev.Cache.Layout.valid_kind?("beam-build-seed")
      true
      iex> Prismatic.Dev.Cache.Layout.valid_kind?("../x")
      false
  """
  @spec valid_kind?(term()) :: boolean()
  def valid_kind?(kind) when is_binary(kind), do: Regex.match?(@kind_pattern, kind)
  def valid_kind?(_), do: false

  @doc """
  Validate a content key (`^[a-f0-9]{64}$`).

  ## Examples

      iex> Prismatic.Dev.Cache.Layout.valid_key?(String.duplicate("ab", 32))
      true
      iex> Prismatic.Dev.Cache.Layout.valid_key?("ABCD")
      false
  """
  @spec valid_key?(term()) :: boolean()
  def valid_key?(key) when is_binary(key), do: Regex.match?(@key_pattern, key)
  def valid_key?(_), do: false

  @doc "Validate both `kind` and `key`, naming the offender."
  @spec validate_ref(term(), term()) :: :ok | {:error, {:invalid_kind | :invalid_key, term()}}
  def validate_ref(kind, key) do
    cond do
      not valid_kind?(kind) -> {:error, {:invalid_kind, kind}}
      not valid_key?(key) -> {:error, {:invalid_key, key}}
      true -> :ok
    end
  end

  @doc "A fresh, unique staging directory path under `tmp/` (not created)."
  @spec new_tmp_path(String.t()) :: Path.t()
  def new_tmp_path(prefix \\ "publish") do
    random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    Path.join(tmp_dir(), "#{prefix}-#{System.pid()}-#{random}")
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp default_root, do: Path.join([System.user_home!(), ".cache", "prismatic", "dev"])

  defp mkdir_all do
    [root(), artifacts_dir(), tmp_dir(), locks_dir(), results_dir()]
    |> Enum.reduce_while(:ok, fn dir, :ok ->
      case File.mkdir_p(dir) do
        :ok -> {:cont, :ok}
        {:error, posix} -> {:halt, {:error, {:mkdir, posix}}}
      end
    end)
  end

  defp write_schema_if_missing do
    if File.exists?(schema_file()) do
      :ok
    else
      case File.write(schema_file(), "#{@schema_version}\n") do
        :ok -> :ok
        {:error, posix} -> {:error, {:mkdir, posix}}
      end
    end
  end
end
