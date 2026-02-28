defmodule Prismatic.Epistemic.Artifact do
  @moduledoc """
  Raw artifact from data source with full provenance.

  An artifact is the raw data captured from a source, with complete metadata
  for audit, replay, and deduplication.

  ## Provenance Chain

  ```
  Source → Request → Artifact → Extraction → Assertion
  ```

  Each artifact must be:
  - Content-addressable (hash-based)
  - Immutable once stored
  - Traceable to exact request parameters

  ## GitLab Tracking

  - EPIC: #119 Epistemic Pipeline B+A
  - Issue: #121 EP-002 Ingestion Contract Architecture
  - Issue: #122 EP-003 Raw Artifact Storage Layer
  """

  @type t :: %__MODULE__{
          id: String.t(),
          source_id: atom(),
          entity_ref: map(),
          url: String.t() | nil,
          content_hash: String.t(),
          content_type: String.t(),
          raw_data: binary(),
          metadata: map(),
          fetched_at: DateTime.t(),
          request_fingerprint: String.t(),
          ttl_seconds: integer() | nil
        }

  defstruct [
    :id,
    :source_id,
    :entity_ref,
    :url,
    :content_hash,
    :content_type,
    :raw_data,
    :metadata,
    :fetched_at,
    :request_fingerprint,
    :ttl_seconds
  ]

  @doc """
  Create a new artifact from raw data.
  """
  @spec new(atom(), map(), binary(), keyword()) :: t()
  def new(source_id, entity_ref, raw_data, opts \\ []) do
    content_hash = compute_hash(raw_data)
    request_fingerprint = compute_request_fingerprint(source_id, entity_ref, opts)

    %__MODULE__{
      id: generate_id(),
      source_id: source_id,
      entity_ref: entity_ref,
      url: Keyword.get(opts, :url),
      content_hash: content_hash,
      content_type: Keyword.get(opts, :content_type, "application/octet-stream"),
      raw_data: raw_data,
      metadata: Keyword.get(opts, :metadata, %{}),
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
      request_fingerprint: request_fingerprint,
      ttl_seconds: Keyword.get(opts, :ttl_seconds)
    }
  end

  @doc """
  Check if two artifacts have the same content (for deduplication).
  """
  @spec same_content?(t(), t()) :: boolean()
  def same_content?(%__MODULE__{content_hash: hash1}, %__MODULE__{content_hash: hash2}) do
    hash1 == hash2
  end

  @doc """
  Get artifact age in seconds.
  """
  @spec age_seconds(t()) :: integer()
  def age_seconds(%__MODULE__{fetched_at: fetched_at}) do
    DateTime.diff(DateTime.utc_now(), fetched_at, :second)
  end

  @doc """
  Check if artifact is stale based on TTL.
  """
  @spec stale?(t()) :: boolean()
  def stale?(%__MODULE__{ttl_seconds: nil}), do: false

  def stale?(%__MODULE__{ttl_seconds: ttl} = artifact) do
    age_seconds(artifact) > ttl
  end

  # Private functions

  defp generate_id do
    "artifact_#{System.unique_integer([:positive])}_#{:erlang.phash2(self())}"
  end

  defp compute_hash(data) when is_binary(data) do
    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
  end

  defp compute_request_fingerprint(source_id, entity_ref, opts) do
    data =
      %{
        source_id: source_id,
        entity_ref: entity_ref,
        url: Keyword.get(opts, :url),
        headers: Keyword.get(opts, :headers, [])
      }
      |> :erlang.term_to_binary()

    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower) |> String.slice(0, 16)
  end
end
