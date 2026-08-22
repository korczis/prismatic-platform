defmodule PrismaticConversations.Ingest.Fingerprint do
  @moduledoc """
  Deterministic content fingerprinting for idempotent, diffable import.

  Mission §13: a hash must never depend on import timestamp, internal ULID,
  or map key ordering. `canonicalize/1` produces a stable term ordering
  before hashing so `fingerprint(x) == fingerprint(x)` holds regardless of
  how the caller constructed the input map.

  Three distinct fingerprints are modeled (mission §13), each answering a
  different "did this change?" question:

  - `raw_fingerprint/1` — hash of the untouched raw provider payload, used
    for `RawBlob` identity and cheap "is this byte-identical to something
    we already have" checks (`PrismaticDd.Schemas.FetchRecord.compute_hash/1`
    is the direct precedent this mirrors).
  - `canonical_fingerprint/1` — hash of the normalized canonical record
    (minus generated ids/timestamps), used to detect "the provider payload
    changed shape but normalizes to the same conversation" vs. genuine
    content drift.
  - `content_fingerprint/1` — hash of just the semantically meaningful
    content (message text/content blocks), used for dedup detection
    independent of metadata churn (e.g. a provider re-exporting with a
    bumped `updated_at` but identical message content).
  """

  @doc """
  Recursively sorts map keys and converts to a stable, deterministic binary
  before hashing. Lists retain order (order is semantically meaningful for
  conversation content); only map key iteration order is normalized.
  """
  @spec canonicalize(term()) :: binary()
  def canonicalize(term) do
    term
    |> stabilize()
    |> :erlang.term_to_binary(minor_version: 2)
  end

  @doc """
  Computes the raw fingerprint of an untouched provider payload.

  Routes through `canonicalize/1` (not a direct `Jason.encode!/1`, unlike
  `PrismaticDd.Schemas.FetchRecord.compute_hash/1` which this is otherwise
  equivalent in spirit to) specifically so this function upholds the same
  key-order-independence guarantee documented for this whole module —
  `Jason.encode!/1` alone does not guarantee identical output for maps with
  identical content built via different code paths, which would otherwise
  contradict this module's own "hash must never depend on... map key
  ordering" invariant and risk spurious "this changed" detections on raw
  payload dedup.
  """
  @spec raw_fingerprint(map()) :: String.t()
  def raw_fingerprint(raw_data) when is_map(raw_data) do
    raw_data
    |> canonicalize()
    |> sha256_hex()
  end

  @doc """
  Computes the canonical fingerprint of a normalized record. Callers must
  strip generated fields (`id`, `inserted_at`, `updated_at`,
  `first_observed_at`, `last_observed_at`) before calling this — the
  fingerprint is meaningless if it includes fields that always differ.
  """
  @spec canonical_fingerprint(map()) :: String.t()
  def canonical_fingerprint(canonical_data) when is_map(canonical_data) do
    canonical_data
    |> canonicalize()
    |> sha256_hex()
  end

  @doc """
  Computes the content fingerprint of a message's ordered content blocks —
  the semantic payload only, independent of timestamps/metadata.
  """
  @spec content_fingerprint([map()]) :: String.t()
  def content_fingerprint(content_blocks) when is_list(content_blocks) do
    content_blocks
    |> Enum.map(&take_content_fields/1)
    |> canonicalize()
    |> sha256_hex()
  end

  # Map.take/2 matches keys exactly, so a string-keyed block (the shape
  # produced by JSON-decoding a provider payload) would silently take
  # nothing and fingerprint as an empty map — colliding with every other
  # string-keyed block regardless of actual content. Normalize both atom
  # and string forms of each field into one atom-keyed map first.
  @content_fields [:kind, :text, :data]
  @spec take_content_fields(map()) :: map()
  defp take_content_fields(block) when is_map(block) do
    Map.new(@content_fields, fn field ->
      value = Map.get(block, field, Map.get(block, Atom.to_string(field)))
      {field, value}
    end)
  end

  @spec sha256_hex(binary()) :: String.t()
  defp sha256_hex(binary) do
    :sha256 |> :crypto.hash(binary) |> Base.encode16(case: :lower)
  end

  @spec stabilize(term()) :: term()
  defp stabilize(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} -> {stabilize_key(k), stabilize(v)} end)
    |> Enum.sort_by(fn {k, _v} -> k end)
  end

  defp stabilize(list) when is_list(list), do: Enum.map(list, &stabilize/1)
  defp stabilize(other), do: other

  defp stabilize_key(key) when is_atom(key), do: Atom.to_string(key)
  defp stabilize_key(key), do: key
end
