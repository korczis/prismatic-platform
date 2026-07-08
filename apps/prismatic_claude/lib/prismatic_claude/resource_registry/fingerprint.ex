defmodule PrismaticClaude.ResourceRegistry.Fingerprint do
  @moduledoc """
  File fingerprint for change detection in the ResourceRegistry incremental cache.

  The fingerprint lets the reconciler avoid re-reading unchanged files. It captures
  cheap `File.stat` metadata plus parser/schema versions, and an *optional* content
  hash that is computed only when a file looks changed (or when explicitly requested).

  ## Change-detection gate

  `changed?/2` deliberately uses **size + mtime + parser_version + schema_version** as
  the cheap gate. `inode` and `ctime` are stored for diagnostics but are NOT part of the
  gate: a fresh `git clone`/checkout or container rebuild changes inode/ctime for every
  file even when content is identical, which would defeat the whole point of a warm boot.
  When the cheap gate is unchanged but both fingerprints carry a `content_hash`, a hash
  mismatch is reported separately as `:content_changed`.

  Timestamps are stored as POSIX integers (`File.stat(path, time: :posix)`) so comparison
  and DETS serialization are trivial and locale-independent.
  """

  @type change :: :unchanged | :changed | :content_changed

  @type t :: %__MODULE__{
          path: String.t(),
          source: :aiad | :claude,
          resource_type: atom() | nil,
          size: non_neg_integer(),
          mtime: integer(),
          ctime: integer() | nil,
          inode: integer() | nil,
          extension: String.t(),
          parser_version: integer(),
          schema_version: integer(),
          content_hash: String.t() | nil
        }

  defstruct [
    :path,
    :source,
    :resource_type,
    :size,
    :mtime,
    :ctime,
    :inode,
    :extension,
    :parser_version,
    :schema_version,
    :content_hash
  ]

  @default_parser_version 1
  @default_schema_version 1

  @doc """
  Create a fingerprint from file metadata.

  Reads only `File.stat` (cheap) unless `compute_hash: true` is passed, in which case the
  file content is read once and a hex SHA-256 is stored in `content_hash`.

  ## Options

    * `:parser_version` / `:parser_v` - parser contract version (default 1)
    * `:schema_version` / `:schema_v` - cache schema version (default 1)
    * `:compute_hash` - read content and store SHA-256 hex (default false)

  ## Examples

      iex> alias PrismaticClaude.ResourceRegistry.Fingerprint
      iex> {:ok, fp} = Fingerprint.create("mix.exs", :aiad, :metadata, parser_v: 1, schema_v: 1)
      iex> fp.source
      :aiad
  """
  @spec create(Path.t(), :aiad | :claude, atom() | nil, keyword()) :: {:ok, t()} | {:error, term()}
  def create(path, source, resource_type, opts \\ []) do
    parser_version = opts[:parser_version] || opts[:parser_v] || @default_parser_version
    schema_version = opts[:schema_version] || opts[:schema_v] || @default_schema_version
    compute_hash = Keyword.get(opts, :compute_hash, false)

    case File.stat(path, time: :posix) do
      {:ok, %File.Stat{} = stat} ->
        fingerprint = %__MODULE__{
          path: path,
          source: source,
          resource_type: resource_type,
          size: stat.size,
          mtime: stat.mtime,
          ctime: stat.ctime,
          inode: stat.inode,
          extension: Path.extname(path),
          parser_version: parser_version,
          schema_version: schema_version,
          content_hash: nil
        }

        if compute_hash do
          {:ok, maybe_attach_hash(fingerprint, path)}
        else
          {:ok, fingerprint}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Classify the change between a stored fingerprint and a freshly computed one.

  Returns:

    * `:unchanged` - cheap gate matches and (if both hashes present) hashes match
    * `:changed` - size, mtime, parser_version, or schema_version differs
    * `:content_changed` - cheap gate matches but the stored/new content hashes differ

  ## Examples

      iex> alias PrismaticClaude.ResourceRegistry.Fingerprint
      iex> a = %Fingerprint{size: 10, mtime: 1, parser_version: 1, schema_version: 1}
      iex> Fingerprint.changed?(a, %{a | size: 20})
      :changed

      iex> alias PrismaticClaude.ResourceRegistry.Fingerprint
      iex> a = %Fingerprint{size: 10, mtime: 1, parser_version: 1, schema_version: 1}
      iex> Fingerprint.changed?(a, a)
      :unchanged
  """
  @spec changed?(t(), t()) :: change()
  def changed?(%__MODULE__{} = old, %__MODULE__{} = new) do
    cond do
      old.parser_version != new.parser_version -> :changed
      old.schema_version != new.schema_version -> :changed
      old.size != new.size -> :changed
      old.mtime != new.mtime -> :changed
      content_hash_differs?(old, new) -> :content_changed
      true -> :unchanged
    end
  end

  @doc """
  Compute a lowercase hex SHA-256 of in-memory content.

  ## Examples

      iex> alias PrismaticClaude.ResourceRegistry.Fingerprint
      iex> Fingerprint.hash_content("abc") |> String.length()
      64
  """
  @spec hash_content(binary()) :: String.t()
  def hash_content(content) when is_binary(content) do
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
  end

  @doc """
  Compute a lowercase hex SHA-256 of a file's content.

  ## Examples

      iex> alias PrismaticClaude.ResourceRegistry.Fingerprint
      iex> match?({:ok, _}, Fingerprint.hash_file("mix.exs"))
      true

      iex> alias PrismaticClaude.ResourceRegistry.Fingerprint
      iex> Fingerprint.hash_file("/nonexistent/file.md")
      {:error, :enoent}
  """
  @spec hash_file(Path.t()) :: {:ok, String.t()} | {:error, term()}
  def hash_file(path) do
    case File.read(path) do
      {:ok, content} -> {:ok, hash_content(content)}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc "Attach a precomputed content hash to a fingerprint."
  @spec with_hash(t(), String.t()) :: t()
  def with_hash(%__MODULE__{} = fingerprint, hash) when is_binary(hash) do
    %{fingerprint | content_hash: hash}
  end

  @doc "True when the fingerprint already carries a content hash."
  @spec has_hash?(t()) :: boolean()
  def has_hash?(%__MODULE__{content_hash: hash}), do: is_binary(hash)

  @doc """
  Convert a fingerprint to a plain map (for telemetry, JSON, or inspection).

  DETS itself stores the struct directly, so this is not required for persistence.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = fingerprint), do: Map.from_struct(fingerprint)

  @doc """
  Rebuild a fingerprint struct from a plain map.

  Accepts both atom and string keys; unknown keys are ignored. No dynamic atom creation
  is performed (ZERO-safe): only the struct's known keys are read.
  """
  @spec from_map(map()) :: t()
  def from_map(map) when is_map(map) do
    known_keys = %__MODULE__{} |> Map.from_struct() |> Map.keys()

    attrs =
      Enum.reduce(known_keys, %{}, fn key, acc ->
        cond do
          Map.has_key?(map, key) -> Map.put(acc, key, Map.get(map, key))
          Map.has_key?(map, to_string(key)) -> Map.put(acc, key, Map.get(map, to_string(key)))
          true -> acc
        end
      end)

    struct(__MODULE__, attrs)
  end

  ## Private

  defp maybe_attach_hash(%__MODULE__{} = fingerprint, path) do
    case hash_file(path) do
      {:ok, hash} -> %{fingerprint | content_hash: hash}
      {:error, _reason} -> fingerprint
    end
  end

  defp content_hash_differs?(%__MODULE__{content_hash: a}, %__MODULE__{content_hash: b})
       when is_binary(a) and is_binary(b), do: a != b

  defp content_hash_differs?(_old, _new), do: false
end
