defmodule PrismaticDd.RE.EvidenceRef do
  @moduledoc """
  Anti-hallucination primitive for the RE evidence graph.

  An `evidence_ref` is the provenance record attached to every edge in the
  evidence graph. No edge may be persisted without a *valid* evidence_ref — this
  is the fail-closed rule that prevents fabricated reasoning links from entering
  the graph-of-record (`re_evidence_edges`).

  The map shape mirrors `PrismaticPowerGraph.Relationship`'s `evidence_ref` for
  cross-app consistency:

      %{
        source_kind: String.t() | nil,   # e.g. "official_registry", "scraper", "manual"
        source_id:   String.t(),         # REQUIRED — identifies the source profile
        source_url:  String.t() | nil,   # optional locator
        retrieved_at: DateTime.t(),      # REQUIRED — when the fact was observed
        confidence:  float(),            # REQUIRED — 0.0..1.0
        ref:         String.t() | nil    # optional in-source reference (page/cell/row)
      }

  ## Validity (fail-closed)

  A ref is valid only when `source_id`, `retrieved_at`, and `confidence` are all
  present and well-typed, with `confidence ∈ [0.0, 1.0]`. A missing `source_id`,
  `retrieved_at`, or `confidence` makes the ref invalid — and therefore the edge
  unpersistable.
  """

  @type t :: %{
          required(:source_id) => String.t(),
          required(:retrieved_at) => DateTime.t(),
          required(:confidence) => float(),
          optional(:source_kind) => String.t() | nil,
          optional(:source_url) => String.t() | nil,
          optional(:ref) => String.t() | nil
        }

  @doc """
  Builds a validated evidence_ref map from attributes.

  Accepts a keyword list or a (string- or atom-keyed) map. Requires `source_id`,
  `retrieved_at`, and `confidence`. Returns `{:ok, evidence_ref}` on success or
  `{:error, reason}` when a required field is missing or out of range — it never
  silently fills defaults for the three required fields (fail-closed).

  ## Examples

      iex> {:ok, ref} = PrismaticDd.RE.EvidenceRef.new(
      ...>   source_id: "sreality",
      ...>   retrieved_at: ~U[2026-06-16 10:00:00Z],
      ...>   confidence: 0.9
      ...> )
      iex> ref.confidence
      0.9

      iex> PrismaticDd.RE.EvidenceRef.new(retrieved_at: ~U[2026-06-16 10:00:00Z], confidence: 0.9)
      {:error, {:missing, :source_id}}

      iex> PrismaticDd.RE.EvidenceRef.new(source_id: "x", retrieved_at: ~U[2026-06-16 10:00:00Z], confidence: 1.5)
      {:error, {:invalid_confidence, 1.5}}
  """
  @spec new(keyword() | map()) :: {:ok, t()} | {:error, term()}
  def new(attrs) when is_list(attrs), do: attrs |> Map.new() |> new()

  def new(attrs) when is_map(attrs) do
    attrs = normalize_keys(attrs)

    with {:ok, source_id} <- fetch_source_id(attrs),
         {:ok, retrieved_at} <- fetch_retrieved_at(attrs),
         {:ok, confidence} <- fetch_confidence(attrs) do
      ref = %{
        source_kind: Map.get(attrs, :source_kind),
        source_id: source_id,
        source_url: Map.get(attrs, :source_url),
        retrieved_at: retrieved_at,
        confidence: confidence,
        ref: Map.get(attrs, :ref)
      }

      {:ok, ref}
    end
  end

  def new(other), do: {:error, {:invalid_evidence_ref, other}}

  @doc """
  Returns `true` when the given value is a valid evidence_ref.

  Validity requires `source_id` (non-empty string), `retrieved_at` (a `DateTime`),
  and `confidence` (a number in `[0.0, 1.0]`). Anything else — including a missing
  field or a non-map — is invalid. Accepts both atom- and string-keyed maps.

  ## Examples

      iex> PrismaticDd.RE.EvidenceRef.valid?(%{source_id: "x", retrieved_at: ~U[2026-06-16 10:00:00Z], confidence: 0.5})
      true

      iex> PrismaticDd.RE.EvidenceRef.valid?(%{source_id: "x", confidence: 0.5})
      false

      iex> PrismaticDd.RE.EvidenceRef.valid?(%{})
      false
  """
  @spec valid?(any()) :: boolean()
  def valid?(ref) when is_map(ref) do
    ref = normalize_keys(ref)

    valid_source_id?(Map.get(ref, :source_id)) and
      valid_retrieved_at?(Map.get(ref, :retrieved_at)) and
      valid_confidence?(Map.get(ref, :confidence))
  end

  def valid?(_), do: false

  # -- internals --------------------------------------------------------------

  defp fetch_source_id(attrs) do
    case Map.get(attrs, :source_id) do
      v when is_binary(v) ->
        if String.trim(v) == "", do: {:error, {:missing, :source_id}}, else: {:ok, v}

      _ ->
        {:error, {:missing, :source_id}}
    end
  end

  defp fetch_retrieved_at(attrs) do
    case Map.get(attrs, :retrieved_at) do
      %DateTime{} = dt -> {:ok, dt}
      _ -> {:error, {:missing, :retrieved_at}}
    end
  end

  defp fetch_confidence(attrs) do
    case Map.get(attrs, :confidence) do
      c when is_number(c) ->
        if c >= 0.0 and c <= 1.0, do: {:ok, c * 1.0}, else: {:error, {:invalid_confidence, c}}

      nil ->
        {:error, {:missing, :confidence}}

      other ->
        {:error, {:invalid_confidence, other}}
    end
  end

  defp valid_source_id?(v) when is_binary(v), do: String.trim(v) != ""
  defp valid_source_id?(_), do: false

  defp valid_retrieved_at?(%DateTime{}), do: true
  defp valid_retrieved_at?(_), do: false

  defp valid_confidence?(c) when is_number(c), do: c >= 0.0 and c <= 1.0
  defp valid_confidence?(_), do: false

  @known_keys ~w(source_kind source_id source_url retrieved_at confidence ref)

  # Normalizes to atom keys, keeping only the known evidence_ref fields. Unknown
  # string keys are dropped (never coerced to new atoms — avoids atom-table growth).
  defp normalize_keys(map) do
    Enum.reduce(map, %{}, fn
      {k, v}, acc when is_atom(k) ->
        Map.put(acc, k, v)

      {k, v}, acc when is_binary(k) and k in @known_keys ->
        Map.put(acc, String.to_existing_atom(k), v)

      {_k, _v}, acc ->
        acc
    end)
  end
end
