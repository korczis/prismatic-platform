defmodule PrismaticDd.RE.Confidence do
  @moduledoc """
  Deterministic confidence propagation for the RE evidence graph.

  Given a reasoning path through the evidence graph and the reliability of the
  sources it rests on, this module computes how much we should trust a derived
  conclusion. It is fully deterministic and reproducible: identical inputs always
  yield identical outputs. No randomness, no clock, no I/O.

  Consumed by the Phase 8 BP audit engine together with `PrismaticDd.RE.Graph`.

  ## Unknown-source reliability (fail-closed default)

  A cited source that is absent from the `reliabilities` map has *unknown*
  reliability. Defaulting it to `1.0` (fully reliable) is fail-OPEN: it lets an
  unverified source inflate a propagated chain to its maximum, and lets an
  unknown contradicting source carry full weight or — worse — an unknown
  supporting source dominate a contradiction balance. Both directions are
  favourable-by-omission, which board-facing financial code must never do.

  Instead, an unknown cited source is treated with a documented **conservative
  neutral default** `@unknown_source_reliability = 0.5`: it neither certifies nor
  zeroes a chain, it discounts it toward neutral. A source with *no* citation at
  all (no `:source_id` on the edge) is a different case — there is nothing to look
  up — and contributes a reliability factor of `1.0` (the edge's own `confidence`
  is the only signal); missing *provenance* is caught upstream by the graph's
  fail-closed write rule, not silently here.
  """

  # Conservative neutral reliability for a cited-but-unknown source (F7). Used by
  # both `propagate/2` (min-reliability factor) and `contradiction_weight/1`
  # (per-edge weight) so an unverified source can never inflate a result to its
  # most-favourable value. 0.5 = "we do not know" → discount toward neutral.
  @unknown_source_reliability 0.5

  @typedoc """
  An edge in a path. Either an `EvidenceEdge` struct or a plain map carrying at
  least `:confidence` and an `:evidence_ref` (whose `:source_id` keys into the
  reliability map).
  """
  @type edge :: map()

  @doc """
  Propagates confidence along a path.

  ## Formula

      propagate(path, reliabilities) =
        (∏ edge.confidence over edges in path)
        × min(reliability(source_id) for every source referenced on the path)

  Rationale:

    * The **product of edge confidences** models a reasoning chain: each hop can
      only *lose* confidence (every factor ≤ 1.0), so a long or weak chain decays
      toward 0. This is the standard noisy-AND assumption for independent links.

    * The **min over source reliabilities** is the weakest-link rule: a
      conclusion is only as trustworthy as the *least* reliable source feeding
      it. A single unreliable source caps the whole chain. Sources are looked up
      by the `source_id` inside each edge's `evidence_ref`; a source that is
      *cited but absent* from `reliabilities` has unknown reliability and is
      treated with the conservative neutral default
      `#{@unknown_source_reliability}` (F7 — never the fail-open `1.0`), so an
      unverified source can only ever *discount* the chain, not inflate it.
      *Missing provenance* (no `source_id` at all) is a separate case caught
      upstream by the graph's fail-closed write rule.

  An empty path yields `0.0` (nothing derived ⇒ no confidence). A path whose
  edges cite NO sources at all uses a reliability factor of `1.0` (nothing to
  look up). Result is clamped to `[0,1]`.

  ## Examples

      iex> path = [
      ...>   %{confidence: 0.9, evidence_ref: %{source_id: "a"}},
      ...>   %{confidence: 0.8, evidence_ref: %{source_id: "b"}}
      ...> ]
      iex> PrismaticDd.RE.Confidence.propagate(path, %{"a" => 0.7, "b" => 0.5}) |> Float.round(4)
      0.36
  """
  @spec propagate([edge()], %{optional(String.t()) => number()}) :: float()
  def propagate([], _reliabilities), do: 0.0

  def propagate(path, reliabilities) when is_list(path) and is_map(reliabilities) do
    edge_product =
      Enum.reduce(path, 1.0, fn edge, acc -> acc * confidence_of(edge) end)

    min_reliability = min_source_reliability(path, reliabilities)

    clamp(edge_product * min_reliability)
  end

  @doc """
  Computes a net contradiction signal for an assumption in `[-1.0, 1.0]`.

  ## Inputs

  Two lists describing edges incident on the assumption:

    * `supporting` — edges that support it
    * `contradicting` — edges that contradict it

  Each edge is a map with `:confidence` and optionally an `:evidence_ref`
  (`:source_id`). `reliabilities` maps `source_id => reliability ∈ [0,1]`.

  ## Formula

  Each edge contributes a *weight*:

      w(edge) = edge.confidence × reliability(source_id)
      (no source_id ⇒ reliability 1.0; cited-but-unknown ⇒ #{@unknown_source_reliability}, F7)

      S = Σ w(edge) over supporting
      C = Σ w(edge) over contradicting

      contradiction_weight = (S - C) / (S + C)     when S + C > 0
                           = 0.0                    when S + C == 0

  The result is the normalized net agreement:

    * `+1.0` ⇒ only support (assumption well-corroborated)
    * `-1.0` ⇒ only contradiction (assumption under attack)
    * `0.0`  ⇒ balanced or no evidence

  This normalization makes the signal scale-free (independent of how many edges
  exist) and bounded, so the audit engine can threshold it directly.

  ## Examples

      iex> sup = [%{confidence: 0.9, evidence_ref: %{source_id: "a"}}]
      iex> con = [%{confidence: 0.6, evidence_ref: %{source_id: "b"}}]
      iex> PrismaticDd.RE.Confidence.contradiction_weight(%{supporting: sup, contradicting: con, reliabilities: %{"a" => 1.0, "b" => 1.0}}) |> Float.round(4)
      0.2
  """
  @spec contradiction_weight(%{
          optional(:supporting) => [edge()],
          optional(:contradicting) => [edge()],
          optional(:reliabilities) => %{optional(String.t()) => number()}
        }) :: float()
  def contradiction_weight(%{} = args) do
    supporting = Map.get(args, :supporting, [])
    contradicting = Map.get(args, :contradicting, [])
    reliabilities = Map.get(args, :reliabilities, %{})

    s = sum_weights(supporting, reliabilities)
    c = sum_weights(contradicting, reliabilities)

    total = s + c

    if total > 0.0 do
      clamp_signed((s - c) / total)
    else
      0.0
    end
  end

  # -- internals --------------------------------------------------------------

  defp sum_weights(edges, reliabilities) do
    Enum.reduce(edges, 0.0, fn edge, acc ->
      acc + confidence_of(edge) * source_reliability(edge, reliabilities)
    end)
  end

  defp confidence_of(edge) do
    case fetch(edge, :confidence) do
      c when is_number(c) -> c * 1.0
      _ -> 0.0
    end
  end

  # No source_id on the edge ⇒ nothing to look up ⇒ reliability factor 1.0 (the
  # edge's own confidence is the only signal). A cited-but-unknown source ⇒
  # conservative neutral 0.5 (fail-closed, F7), never the fail-open 1.0.
  defp source_reliability(edge, reliabilities) do
    case source_id_of(edge) do
      nil -> 1.0
      id -> Map.get(reliabilities, id, @unknown_source_reliability) * 1.0
    end
  end

  defp min_source_reliability(path, reliabilities) do
    path
    |> Enum.map(&source_id_of/1)
    |> Enum.reject(&is_nil/1)
    |> case do
      [] ->
        1.0

      ids ->
        # A cited-but-unknown source defaults to the conservative neutral 0.5
        # (F7), so an absent source can never inflate the weakest-link factor to
        # its most-favourable value.
        ids
        |> Enum.map(&(Map.get(reliabilities, &1, @unknown_source_reliability) * 1.0))
        |> Enum.min()
    end
  end

  defp source_id_of(edge) do
    case fetch(edge, :evidence_ref) do
      ref when is_map(ref) -> fetch(ref, :source_id)
      _ -> nil
    end
  end

  defp fetch(map, key) when is_map(map) do
    Map.get(map, key) || Map.get(map, to_string(key))
  end

  defp clamp(v) when v < 0.0, do: 0.0
  defp clamp(v) when v > 1.0, do: 1.0
  defp clamp(v), do: v * 1.0

  defp clamp_signed(v) when v < -1.0, do: -1.0
  defp clamp_signed(v) when v > 1.0, do: 1.0
  defp clamp_signed(v), do: v * 1.0
end
