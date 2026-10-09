defmodule PrismaticOsintSocialMedia.Evidence do
  @moduledoc """
  Evidence record with a SHA-256 content hash and a hash-linked chain of custody.

  ## Tamper-evident (hash-linked), not tamper-proof

  Every custody entry stores `prev_hash` and
  `entry_hash = sha256(prev_hash <> canonical(entry))`, where `canonical/1` is
  the deterministic external term format of `{event, actor, timestamp, sha256}`.
  The first entry (the capture) chains from a root that binds the content hash
  to the record's provenance — `sha256(sha256 <> metadata digest)`, the digest
  being the deterministic external term format of `canonical_url`, `external_id`,
  `actor_ref`, `dom_hash`, `screenshot_hash`, `collector_identity`, `provider`,
  `transport`, `authorization_id`, `session_ref` and `captured_at` — and
  `custody_head` holds the last `entry_hash`. `verify_chain/1` recomputes the
  content hash, the root and every link, so editing the content or any
  provenance field, editing, reordering or removing an entry, or cutting the
  tail off the chain is detected.

  The hashes are unkeyed. Someone who can rewrite the whole struct can recompute
  every hash and the head, so this detects partial or careless tampering, not a
  deliberate rewrite. Anchor `custody_head` (and `sha256`) somewhere the holder
  of the evidence cannot write — the `AuditLedger` records `evidence_sha256` —
  for more than that.
  """

  alias PrismaticOsintSocialMedia.Attrs

  @enforce_keys [:canonical_url, :raw_content, :sha256]
  defstruct [
    :canonical_url,
    :raw_content,
    :sha256,
    external_id: nil,
    actor_ref: nil,
    dom_hash: nil,
    screenshot_hash: nil,
    collector_identity: "anonymous",
    provider: "unknown",
    transport: :public_web,
    authorization_id: nil,
    session_ref: nil,
    captured_at: nil,
    chain_of_custody: [],
    custody_head: nil
  ]

  @type custody_entry :: %{
          event: String.t(),
          actor: String.t(),
          timestamp: DateTime.t(),
          sha256: String.t(),
          prev_hash: String.t(),
          entry_hash: String.t()
        }

  @type t :: %__MODULE__{
          canonical_url: String.t(),
          raw_content: binary(),
          sha256: String.t(),
          external_id: String.t() | nil,
          actor_ref: String.t() | nil,
          dom_hash: String.t() | nil,
          screenshot_hash: String.t() | nil,
          collector_identity: String.t(),
          provider: String.t(),
          transport: atom(),
          authorization_id: String.t() | nil,
          session_ref: String.t() | nil,
          captured_at: DateTime.t(),
          chain_of_custody: [custody_entry()],
          custody_head: String.t() | nil
        }

  @doc """
  Builds an Evidence struct from `raw_content`, which must be a non-empty
  binary: missing, `nil`, empty or non-binary content is an error, and nothing is
  hashed. The chain of custody starts with a `"capture"` entry by
  `collector_identity` (default `"operator"`).
  """
  @spec build(term()) :: {:ok, t()} | {:error, [String.t()]}
  def build(attrs) when is_map(attrs) do
    raw = Attrs.fetch(attrs, :raw_content)
    captured_at = Attrs.fetch(attrs, :captured_at, DateTime.utc_now())
    collector = Attrs.fetch(attrs, :collector_identity, "operator")

    errors =
      []
      |> then(&if(is_binary(raw) and raw != "", do: &1, else: [raw_content_error(raw) | &1]))
      |> then(
        &if(match?(%DateTime{}, captured_at),
          do: &1,
          else: ["captured_at must be a DateTime" | &1]
        )
      )
      |> then(
        &if(is_binary(collector) and collector != "",
          do: &1,
          else: ["collector_identity must be a non-empty string" | &1]
        )
      )

    if errors == [] do
      {:ok, do_build(attrs, raw, captured_at, collector)}
    else
      {:error, Enum.reverse(errors)}
    end
  end

  def build(other), do: {:error, ["evidence attributes must be a map, got: #{inspect(other)}"]}

  defp raw_content_error(nil), do: "raw_content is required"
  defp raw_content_error(""), do: "raw_content must not be empty"
  defp raw_content_error(other), do: "raw_content must be a binary, got: #{inspect(other)}"

  defp do_build(attrs, raw, captured_at, collector) do
    sha256 = sha256_hex(raw)

    ev = %__MODULE__{
      canonical_url: Attrs.fetch(attrs, :canonical_url, ""),
      raw_content: raw,
      sha256: sha256,
      external_id: Attrs.fetch(attrs, :external_id),
      actor_ref: Attrs.fetch(attrs, :actor_ref),
      dom_hash: Attrs.fetch(attrs, :dom_hash, sha256),
      screenshot_hash: Attrs.fetch(attrs, :screenshot_hash),
      collector_identity: collector,
      provider: Attrs.fetch(attrs, :provider, "generic"),
      transport: Attrs.fetch(attrs, :transport, :public_web),
      authorization_id: Attrs.fetch(attrs, :authorization_id),
      session_ref: Attrs.fetch(attrs, :session_ref),
      captured_at: captured_at
    }

    capture = link(chain_root(ev), "capture", collector, captured_at, sha256)
    %{ev | chain_of_custody: [capture], custody_head: capture.entry_hash}
  end

  # The capture entry chains from this root: the content hash bound to every
  # provenance field, so rewriting one of them breaks the chain at its first link.
  defp chain_root(%__MODULE__{} = ev) do
    metadata =
      :erlang.term_to_binary(
        {:evidence_metadata_v1, ev.canonical_url, ev.external_id, ev.actor_ref, ev.dom_hash,
         ev.screenshot_hash, ev.collector_identity, ev.provider, ev.transport,
         ev.authorization_id, ev.session_ref, iso8601(ev.captured_at)},
        [:deterministic]
      )

    sha256_hex(ev.sha256 <> metadata)
  end

  defp iso8601(%DateTime{} = at), do: DateTime.to_iso8601(at)
  defp iso8601(other), do: other

  @doc """
  Appends a transfer / verification step by `actor` to the chain of custody,
  linked to the current `custody_head`. Existing entries are never rewritten.
  """
  @spec append_custody(t(), String.t(), String.t()) :: t()
  def append_custody(%__MODULE__{chain_of_custody: chain} = ev, actor, action)
      when is_binary(actor) and is_binary(action) do
    prev_hash = ev.custody_head || chain_root(ev)
    entry = link(prev_hash, action, actor, DateTime.utc_now(), ev.sha256)

    %{ev | chain_of_custody: chain ++ [entry], custody_head: entry.entry_hash}
  end

  @doc """
  `:ok` when `raw_content` still hashes to `sha256` and every custody entry
  links to its predecessor (the first to `sha256`) and hashes correctly, with the
  last entry at `custody_head`.

    * `{:error, :content_hash_mismatch}` — `raw_content` does not hash to `sha256`;
    * `{:error, {:chain_broken, index}}` — entry `index` is not the entry that
      belongs there (edited, reordered, removed, or content rehashed; a rewritten
      provenance field breaks the root, so index 0); an index
      equal to the chain length means entries are missing from the end.
  """
  @spec verify_chain(t()) ::
          :ok | {:error, :content_hash_mismatch | {:chain_broken, non_neg_integer()}}
  def verify_chain(%__MODULE__{raw_content: raw, sha256: sha256} = ev) do
    if is_binary(raw) and sha256_hex(raw) == sha256,
      do: verify_links(ev.chain_of_custody, chain_root(ev), ev.custody_head, 0),
      else: {:error, :content_hash_mismatch}
  end

  # An empty chain has lost its capture entry.
  defp verify_links([], _prev, _head, 0), do: {:error, {:chain_broken, 0}}
  defp verify_links([], head, head, _index), do: :ok
  defp verify_links([], _prev, _head, index), do: {:error, {:chain_broken, index}}

  defp verify_links([entry | rest], prev_hash, head, index) do
    if valid_link?(entry, prev_hash),
      do: verify_links(rest, entry.entry_hash, head, index + 1),
      else: {:error, {:chain_broken, index}}
  end

  defp valid_link?(
         %{
           event: event,
           actor: actor,
           timestamp: %DateTime{} = timestamp,
           sha256: sha256,
           prev_hash: prev_hash,
           entry_hash: entry_hash
         },
         prev_hash
       ) do
    link(prev_hash, event, actor, timestamp, sha256).entry_hash == entry_hash
  end

  defp valid_link?(_entry, _prev_hash), do: false

  defp link(prev_hash, event, actor, timestamp, sha256) do
    canonical =
      :erlang.term_to_binary(
        {:custody_v1, event, actor, DateTime.to_iso8601(timestamp), sha256},
        [:deterministic]
      )

    %{
      event: event,
      actor: actor,
      timestamp: timestamp,
      sha256: sha256,
      prev_hash: prev_hash,
      entry_hash: sha256_hex(prev_hash <> canonical)
    }
  end

  defp sha256_hex(data), do: :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
end
