defmodule Prismatic.AIBridge.Artifact do
  @moduledoc """
  A content-addressed artifact produced or consumed during a mission.

  Artifacts (source bundles, patches, reports, provider payloads, evidence
  packages) are hashed with SHA-256 so integrity and lineage are verifiable.
  `verify/2` recomputes the hash over supplied content.
  """

  alias Prismatic.AIBridge.ID

  @kinds ~w(
    source_bundle context_bundle patch diff test_report doctrine_report
    security_report benchmark_report conversation_export provider_request
    provider_response log screenshot architecture_document evidence_package
  )a

  @type kind :: atom()

  @type t :: %__MODULE__{
          id: ID.t(),
          mission_id: ID.t() | nil,
          kind: kind(),
          name: String.t(),
          content_type: String.t(),
          storage_backend: atom(),
          storage_key: String.t() | nil,
          sha256: String.t() | nil,
          size_bytes: non_neg_integer(),
          producer_participant_id: ID.t() | nil,
          parent_artifact_id: ID.t() | nil,
          metadata: map()
        }

  @enforce_keys [:id, :kind, :name]
  defstruct id: nil,
            mission_id: nil,
            kind: nil,
            name: nil,
            content_type: "application/octet-stream",
            storage_backend: :inline,
            storage_key: nil,
            sha256: nil,
            size_bytes: 0,
            producer_participant_id: nil,
            parent_artifact_id: nil,
            metadata: %{}

  @doc "All recognised artifact kinds."
  @spec kinds() :: [kind()]
  def kinds, do: @kinds

  @doc """
  Build an artifact from `content`, computing size and SHA-256 hash.

  ## Examples

      iex> a = Prismatic.AIBridge.Artifact.new(:log, "run.log", "hello")
      iex> a.size_bytes
      5
      iex> Prismatic.AIBridge.Artifact.verify(a, "hello")
      true
      iex> Prismatic.AIBridge.Artifact.verify(a, "tampered")
      false
  """
  @spec new(kind(), String.t(), binary(), keyword() | map()) :: t()
  def new(kind, name, content, attrs \\ []) when is_binary(content) do
    attrs = Map.new(attrs)

    %__MODULE__{
      id: Map.get(attrs, :id, ID.generate()),
      mission_id: Map.get(attrs, :mission_id),
      kind: kind,
      name: name,
      content_type: Map.get(attrs, :content_type, "application/octet-stream"),
      storage_backend: Map.get(attrs, :storage_backend, :inline),
      storage_key: Map.get(attrs, :storage_key),
      sha256: sha256(content),
      size_bytes: byte_size(content),
      producer_participant_id: Map.get(attrs, :producer_participant_id),
      parent_artifact_id: Map.get(attrs, :parent_artifact_id),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  @doc """
  Build an artifact from a provider's string-keyed `artifacts[]` entry.

  The provider reports an artifact it holds; the bus never sees the bytes, so
  the SHA-256 is *recorded as claimed*, not computed, and `size_bytes` stays 0
  until the content is fetched. `verify/2` still works the moment the content
  arrives — and will fail if the provider's claim was wrong, which is the point.

  Without this, provider entries were stored as raw string-keyed maps and
  `EvidencePackage.build/2` read them with `Map.take(&1, [:id, :kind, ...])`,
  atom keys against string keys, so every artifact in the merge evidence package
  came out as `%{}` — an empty evidence chain that still looked populated.

  ## Examples

      iex> a = Prismatic.AIBridge.Artifact.from_payload(
      ...>   %{"kind" => "patch", "name" => "changes.diff", "sha256" => "deadbeef"}
      ...> )
      iex> {a.kind, a.name, a.sha256}
      {:patch, "changes.diff", "deadbeef"}

      iex> a = Prismatic.AIBridge.Artifact.from_payload(%{"kind" => "not_a_kind"})
      iex> a.kind
      :unknown
  """
  @spec from_payload(map(), keyword() | map()) :: t()
  def from_payload(payload, attrs \\ []) when is_map(payload) do
    attrs = Map.new(attrs)

    %__MODULE__{
      id: Map.get(payload, "id") || Map.get(attrs, :id, ID.generate()),
      mission_id: Map.get(attrs, :mission_id),
      kind: payload_kind(Map.get(payload, "kind")),
      name: Map.get(payload, "name", "unnamed"),
      content_type: Map.get(payload, "content_type", "application/octet-stream"),
      storage_backend: :provider,
      storage_key: Map.get(payload, "storage_key"),
      sha256: Map.get(payload, "sha256"),
      size_bytes: Map.get(payload, "size_bytes", 0),
      producer_participant_id: Map.get(attrs, :producer_participant_id),
      parent_artifact_id: Map.get(attrs, :parent_artifact_id),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  # An unrecognised kind becomes :unknown rather than a new atom. Providers are
  # remote input; String.to_atom/1 on their payloads is an unbounded atom table.
  @spec payload_kind(term()) :: kind()
  defp payload_kind(kind) when is_binary(kind) do
    Enum.find(@kinds, :unknown, fn known -> Atom.to_string(known) == kind end)
  end

  defp payload_kind(kind) when kind in @kinds, do: kind
  defp payload_kind(_other), do: :unknown

  @doc "Return `true` when `content` hashes to the artifact's recorded SHA-256."
  @spec verify(t(), binary()) :: boolean()
  def verify(%__MODULE__{sha256: expected}, content) when is_binary(content) do
    not is_nil(expected) and sha256(content) == expected
  end

  @doc "Compute the lowercase hex SHA-256 of `content`."
  @spec sha256(binary()) :: String.t()
  def sha256(content) when is_binary(content) do
    :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
  end
end
