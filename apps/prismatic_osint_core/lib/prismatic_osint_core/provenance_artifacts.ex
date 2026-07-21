defmodule PrismaticOsintCore.ProvenanceArtifacts do
  @moduledoc """
  Append-only context for provenance artifacts (ADR-028 Provenance Spine).

  Provides content-addressable persistence of raw tool responses:

  - `create_from_raw/1` - normalize a raw payload, compute its SHA-256
    content hash, and insert it idempotently (an existing artifact with the
    same hash is returned instead of a duplicate row)
  - `get_by_hash/1` - fetch an artifact by its content hash
  - `verify_integrity/1` - recompute the hash over `raw_data` and compare it
    with the stored `content_hash`

  ## Append-Only Doctrine

  This context intentionally exposes NO update and NO delete functions.
  Artifacts are immutable chain-of-custody evidence.

  ## Canonical Hashing

  `content_hash` is computed over a canonical JSON encoding of the payload
  (recursively sorted object keys, string keys). The payload is normalized
  through a JSON round-trip first, so the hash is stable across atom/string
  key representations and across a PostgreSQL JSONB round-trip. This mirrors
  the semantics of `PrismaticStorageCore.Contracts.ArtifactContract`
  (sha256 -> lowercase hex), which cannot be a compile-time dependency of
  this app.

  ## Repo Resolution

  The Ecto repo is resolved at runtime via
  `Application.get_env(:prismatic_osint_core, :repo)` (same convention as
  `PrismaticOsintCore.ToolRunStore`) to avoid compile-time circular
  dependencies. When the repo is not configured or not started, functions
  return `{:error, :repo_unavailable}` - never a silent no-op.
  """

  require Logger

  alias PrismaticOsintCore.Schemas.ProvenanceArtifact

  @fingerprint_hex_length 32

  @type raw_payload :: map() | binary() | list()
  @type create_error ::
          :repo_unavailable
          | :invalid_raw_data
          | :unencodable_raw_data
          | Ecto.Changeset.t()

  ## Public API

  @doc """
  Creates a provenance artifact from a raw payload, idempotent on content hash.

  Required attrs:
  - `:raw_data` - the raw payload (map, binary, or list)
  - `:source_id` - identifier of the producing source (string)
  - `:request_fingerprint` - stable request hash (16-64 chars); see
    `compute_request_fingerprint/3`
  - `:fetched_at` - when the payload was obtained (defaults to now)

  Optional attrs: `:raw_headers`, `:http_status`, `:source_url`, `:entity_ref`.

  The content hash is always computed here over the normalized payload;
  any caller-provided `:content_hash` is ignored.

  Returns `{:ok, artifact}` (existing artifact on hash conflict) or
  `{:error, reason}`.
  """
  @spec create_from_raw(map()) :: {:ok, ProvenanceArtifact.t()} | {:error, create_error()}
  def create_from_raw(attrs) when is_map(attrs) do
    case available_repo() do
      {:ok, repo} -> insert_or_get(repo, attrs)
      {:error, :repo_unavailable} -> {:error, :repo_unavailable}
    end
  end

  @doc """
  Same as `create_from_raw/1` but against an explicit repo.

  Intended for composition inside `Ecto.Multi.run/3` steps where the
  transaction supplies the repo (see `PrismaticOsintCore.ToolRunStore`).
  """
  @spec insert_or_get(module(), map()) :: {:ok, ProvenanceArtifact.t()} | {:error, create_error()}
  def insert_or_get(repo, attrs) when is_atom(repo) and is_map(attrs) do
    with {:ok, normalized} <- normalize_raw_data(Map.get(attrs, :raw_data)) do
      content_hash = canonical_hash(normalized)

      case repo.get_by(ProvenanceArtifact, content_hash: content_hash) do
        %ProvenanceArtifact{} = existing ->
          {:ok, existing}

        nil ->
          attrs
          |> Map.merge(%{raw_data: normalized, content_hash: content_hash})
          |> Map.put_new(:fetched_at, DateTime.utc_now())
          |> do_insert(repo, content_hash)
      end
    end
  end

  @doc """
  Fetches an artifact by its lowercase 64-hex SHA-256 content hash.

  Returns `{:ok, artifact}`, `{:error, :not_found}`,
  `{:error, :invalid_hash}` for malformed input, or
  `{:error, :repo_unavailable}`.
  """
  @spec get_by_hash(String.t()) ::
          {:ok, ProvenanceArtifact.t()}
          | {:error, :not_found | :invalid_hash | :repo_unavailable}
  def get_by_hash(content_hash) when is_binary(content_hash) do
    if Regex.match?(ProvenanceArtifact.content_hash_format(), content_hash) do
      case available_repo() do
        {:ok, repo} ->
          case repo.get_by(ProvenanceArtifact, content_hash: content_hash) do
            %ProvenanceArtifact{} = artifact -> {:ok, artifact}
            nil -> {:error, :not_found}
          end

        {:error, :repo_unavailable} ->
          {:error, :repo_unavailable}
      end
    else
      {:error, :invalid_hash}
    end
  end

  def get_by_hash(_), do: {:error, :invalid_hash}

  @doc """
  Verifies artifact integrity by recomputing the hash over `raw_data`.

  Returns `:ok` when the recomputed hash matches `content_hash`,
  `{:error, :hash_mismatch}` when the payload was tampered with, or
  `{:error, :unencodable_raw_data | :invalid_raw_data}` when the payload
  cannot be canonicalized.
  """
  @spec verify_integrity(ProvenanceArtifact.t()) ::
          :ok | {:error, :hash_mismatch | :invalid_raw_data | :unencodable_raw_data}
  def verify_integrity(%ProvenanceArtifact{content_hash: expected, raw_data: raw_data}) do
    with {:ok, normalized} <- normalize_raw_data(raw_data) do
      if canonical_hash(normalized) == expected do
        :ok
      else
        {:error, :hash_mismatch}
      end
    end
  end

  @doc """
  Computes the lowercase 64-hex SHA-256 content hash of a raw payload.

  The payload is normalized (JSON round-trip) and encoded canonically
  (recursively sorted object keys) before hashing, so logically equal
  payloads always produce the same hash.
  """
  @spec compute_content_hash(term()) ::
          {:ok, String.t()} | {:error, :invalid_raw_data | :unencodable_raw_data}
  def compute_content_hash(raw) do
    case normalize_raw_data(raw) do
      {:ok, normalized} -> {:ok, canonical_hash(normalized)}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Computes a stable request fingerprint for deduplication.

  Mirrors `ArtifactContract.compute_request_fingerprint/3` semantics:
  SHA-256 over the request identity, truncated to #{@fingerprint_hex_length}
  lowercase hex characters (within the contract's 16-64 length constraint).
  """
  @spec compute_request_fingerprint(String.t(), String.t(), map()) :: String.t()
  def compute_request_fingerprint(source_id, query, params)
      when is_binary(source_id) and is_binary(query) and is_map(params) do
    %{source_id: source_id, query: query, params: params}
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, @fingerprint_hex_length)
  end

  @doc """
  Normalizes a raw payload into a JSON-safe, string-keyed map.

  - maps are kept as-is (keys stringified via JSON round-trip)
  - binaries are wrapped as `%{"raw" => binary}`
  - lists are wrapped as `%{"items" => list}`

  Returns `{:error, :invalid_raw_data}` for other types and
  `{:error, :unencodable_raw_data}` for payloads that are not JSON-encodable
  (e.g. tuples, non-UTF-8 binaries).
  """
  @spec normalize_raw_data(term()) ::
          {:ok, map()} | {:error, :invalid_raw_data | :unencodable_raw_data}
  def normalize_raw_data(raw) do
    with {:ok, wrapped} <- wrap_raw_data(raw),
         {:ok, encoded} <- safe_json_encode(wrapped),
         {:ok, decoded} <- safe_json_decode(encoded) do
      {:ok, decoded}
    end
  end

  ## Private Functions - Persistence

  defp do_insert(attrs, repo, content_hash) do
    changeset = ProvenanceArtifact.changeset(%ProvenanceArtifact{}, attrs)

    case repo.insert(changeset) do
      {:ok, artifact} ->
        {:ok, artifact}

      {:error, %Ecto.Changeset{} = failed_changeset} ->
        resolve_insert_conflict(repo, content_hash, failed_changeset)
    end
  end

  # Idempotency under concurrent insert: a unique-constraint violation on
  # content_hash means another writer won the race - fetch and return the
  # canonical existing row instead of surfacing an error.
  defp resolve_insert_conflict(repo, content_hash, failed_changeset) do
    if unique_hash_violation?(failed_changeset) do
      case repo.get_by(ProvenanceArtifact, content_hash: content_hash) do
        %ProvenanceArtifact{} = existing -> {:ok, existing}
        nil -> {:error, failed_changeset}
      end
    else
      {:error, failed_changeset}
    end
  end

  defp unique_hash_violation?(%Ecto.Changeset{errors: errors}) do
    Enum.any?(errors, fn
      {:content_hash, {_msg, opts}} -> Keyword.get(opts, :constraint) == :unique
      _other -> false
    end)
  end

  ## Private Functions - Repo Resolution

  defp available_repo do
    case Application.get_env(:prismatic_osint_core, :repo) do
      nil ->
        {:error, :repo_unavailable}

      repo ->
        if repo_running?(repo), do: {:ok, repo}, else: {:error, :repo_unavailable}
    end
  end

  @doc """
  Checks whether the configured repo process is started and usable.

  Follows the `PrismaticDd.Persistence.WriteThrough.repo_available?/0`
  convention (Ecto repo registry lookup with a process-name fallback for
  non-adapter repos such as test stubs).
  """
  @spec repo_running?(module()) :: boolean()
  def repo_running?(repo) when is_atom(repo) do
    case Ecto.Repo.Registry.lookup(repo) do
      {_adapter_meta, _repo_meta, _started_at} -> true
      _other -> Process.whereis(repo) != nil
    end
  rescue
    e in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.debug("ProvenanceArtifacts repo registry check failed: #{inspect(e.__struct__)}")
      Process.whereis(repo) != nil
  end

  ## Private Functions - Canonicalization

  defp wrap_raw_data(raw) when is_map(raw) and not is_struct(raw), do: {:ok, raw}
  defp wrap_raw_data(raw) when is_binary(raw), do: {:ok, %{"raw" => raw}}
  defp wrap_raw_data(raw) when is_list(raw), do: {:ok, %{"items" => raw}}
  defp wrap_raw_data(_raw), do: {:error, :invalid_raw_data}

  defp safe_json_encode(term) do
    case Jason.encode(term) do
      {:ok, json} -> {:ok, json}
      {:error, _reason} -> {:error, :unencodable_raw_data}
    end
  end

  defp safe_json_decode(json) do
    case Jason.decode(json) do
      {:ok, decoded} when is_map(decoded) -> {:ok, decoded}
      {:ok, _non_map} -> {:error, :invalid_raw_data}
      {:error, _reason} -> {:error, :unencodable_raw_data}
    end
  end

  # Hashes an already-normalized (JSON round-tripped) payload.
  defp canonical_hash(normalized) do
    :sha256
    |> :crypto.hash(canonical_iodata(normalized))
    |> Base.encode16(case: :lower)
  end

  # Canonical JSON: object keys emitted in sorted order at every depth.
  # Operates on already-normalized (JSON round-tripped) data, so every scalar
  # is JSON-native and Jason.encode!/1 is total here.
  defp canonical_iodata(map) when is_map(map) do
    inner =
      map
      |> Enum.sort_by(fn {key, _value} -> key end)
      |> Enum.map(fn {key, value} -> [Jason.encode!(key), ":", canonical_iodata(value)] end)
      |> Enum.intersperse(",")

    ["{", inner, "}"]
  end

  defp canonical_iodata(list) when is_list(list) do
    ["[", list |> Enum.map(&canonical_iodata/1) |> Enum.intersperse(","), "]"]
  end

  defp canonical_iodata(scalar), do: Jason.encode!(scalar)
end
