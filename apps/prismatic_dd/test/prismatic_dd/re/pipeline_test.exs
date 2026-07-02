defmodule PrismaticDd.RE.PipelineTest do
  @moduledoc """
  Phase 12 — Integration Core: end-to-end pipeline tests. PURE (no DB, no network).

  Feeds a realistic Zeleneč observation set (asking `byty` clustered near
  50.1337, 14.6608, consensus ≈ 150 000 CZK/m², n ≥ 30) + the real BP v3 Base
  apartment assumption (140 000) + a base velocity, and runs `Pipeline.run/1`.

  The cross-section consistency assertion is the heart of this suite: the
  achievable band is extracted from the **price section**, from the **audit
  result the pipeline used**, and from the **executive verdict markdown**, and
  the three are asserted equal. A single source of truth, proven.

  The full canonical board pack is `IO.puts`'d so the deliverable is visible.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Pipeline

  # Nový Zeleneč anchor (matches Competition / Sreality / Seeds).
  @lat 50.1337
  @lon 14.6608

  # Reliability-weighted median of the asking set. 32 listings tightly clustered
  # so the tightest (250 m) competition zone is selected with full coverage
  # (fallback_used? == false ⇒ status is NOT capped at :weak). Median 150 000:
  #   achievable band = [150 000 × 0.90, 150 000 × 0.97] = [135 000, 145 500].
  # BP value 140 000 sits inside (above the 135 000 floor, below the 145 500
  # ceiling) with adequate evidence ⇒ :supported.
  @consensus 150_000

  # 32 asking observations within ~120 m of the anchor (well inside the 250 m
  # zone), symmetric ±tight spread so the median is exactly @consensus and price
  # dispersion stays under the 0.20 adequacy threshold.
  defp zelenec_observations do
    # 16 below, 16 above, plus we drop one to land an odd count with exact median.
    offsets =
      Enum.map(1..16, fn i -> -i * 200 end) ++
        [0] ++
        Enum.map(1..16, fn i -> i * 200 end)

    Enum.with_index(offsets, fn offset, idx ->
      # Spread points over a small lat/lon delta (~110 m max) — all inside 250 m.
      dlat = rem(idx, 8) * 0.0002 - 0.0007
      dlon = rem(idx, 5) * 0.0002 - 0.0004

      %{
        id: "obs-#{idx}",
        source_id: "sreality",
        price_kind: :asking,
        price_per_m2: @consensus + offset,
        segment: "apartment",
        lat: @lat + dlat,
        lon: @lon + dlon,
        confidence: 0.6
      }
    end)
  end

  defp base_apartment_assumption do
    %{
      id: "bp-v3-apartment-base",
      category: :pricing,
      label: "apartment",
      segment: "apartment",
      value: 140_000,
      unit: "CZK/m2",
      scenario: :base
    }
  end

  defp source_profiles do
    [
      %{
        source_id: "sreality",
        reliability: 0.6,
        freshness: 0.9,
        coverage: 0.8,
        independence: 0.8,
        bias: 0.1,
        resolution: 0.7,
        consistency: 0.6
      }
    ]
  end

  defp inputs(observations) do
    %{
      project: %{
        name: "Nový Zeleneč",
        scenario: "Base",
        segment: "apartment",
        coords: {@lat, @lon},
        total_units: 240,
        active_inventory: 240
      },
      assumptions: [base_apartment_assumption()],
      observations: observations,
      base_velocity: 8.0,
      source_profiles: source_profiles()
    }
  end

  describe "run/1 — Zeleneč golden case, end-to-end" do
    test "renders a SUPPORTED board pack with consistent numbers across sections" do
      result = Pipeline.run(inputs(zelenec_observations()))

      IO.puts("\n\n===== ZELENEC BASE — CANONICAL BOARD PACK (Pipeline.run/1) =====\n")
      IO.puts(result.markdown)
      IO.puts("\n===== end canonical board pack =====\n")

      md = result.markdown

      # --- Headline verdict ---------------------------------------------------
      assert md =~ "SUPPORTED"

      headline = result.intermediates.headline
      assert headline.result.status == :supported

      # The band came from the geo-refined zone, NOT a flat-radius fallback.
      assert headline.result.evidence_summary.band_source != :flat_consensus
      assert headline.result.evidence_summary.band_fallback_used? == false

      # --- Cross-section consistency: ONE band, three places ------------------
      # 1) the band the AUDIT scored against:
      {audit_low, audit_high} = headline.result.achievable_band

      # 2) the band in the PRICE section (zone_achievable threaded into the report):
      {price_low, price_high} =
        result.structured.price_intelligence.zone_achievable.achievable_band

      # 3) the band printed in the EXECUTIVE VERDICT structured mirror:
      {verdict_low, verdict_high} = result.structured.executive_verdict.achievable_band

      assert audit_low == price_low
      assert audit_high == price_high
      assert audit_low == verdict_low
      assert audit_high == verdict_high

      # The grouped-thousands band must literally appear in the rendered markdown
      # of the executive verdict / price section (prove it reaches the page).
      band_low_str = group(audit_low)
      band_high_str = group(audit_high)
      assert md =~ band_low_str
      assert md =~ band_high_str

      # --- Sample size + consensus are single-sourced too ---------------------
      audit_n = headline.result.evidence_summary.sample_size
      zone_n = result.intermediates.zone_achievable.sample_size
      assert audit_n == zone_n

      audit_consensus = headline.result.evidence_summary.asking_consensus
      zone_consensus = result.intermediates.zone_achievable.asking_median
      assert audit_consensus == zone_consensus

      # --- Defensibility computed once, present in price section --------------
      assert is_number(result.intermediates.defensibility)

      assert result.structured.price_intelligence.defensibility ==
               result.intermediates.defensibility

      # --- All six absorption scenarios present -------------------------------
      assert map_size(result.intermediates.absorption) == 6

      # --- Structured pack has all eight sections -----------------------------
      for key <- [
            :executive_verdict,
            :assumption_matrix,
            :price_intelligence,
            :competition_topology,
            :absorption,
            :board_challenge_matrix,
            :evidence_sources,
            :caveats
          ] do
        assert Map.has_key?(result.structured, key)
      end
    end

    test "determinism — run twice ⇒ byte-identical markdown" do
      a = Pipeline.run(inputs(zelenec_observations()))
      b = Pipeline.run(inputs(zelenec_observations()))

      assert a.markdown == b.markdown
      assert a.structured == b.structured
    end

    test "fail-closed — empty observations ⇒ pricing :unsupported, pack still renders" do
      result = Pipeline.run(inputs([]))

      headline = result.intermediates.headline
      assert headline.result.status == :unsupported
      assert headline.result.achievable_band == nil

      # The pack renders without crashing and marks the price section fail-closed.
      assert is_binary(result.markdown)
      assert result.markdown =~ "INSUFFICIENT DATA"

      # Executive verdict reflects the unsupported headline (no fabricated band).
      assert result.structured.executive_verdict.status == :unsupported
    end
  end

  # Mirror Report's grouped-thousands integer formatting so we can assert the
  # band literally appears in the rendered markdown.
  defp group(n) do
    n
    |> round()
    |> Integer.to_string()
    |> String.graphemes()
    |> Enum.reverse()
    |> Enum.chunk_every(3)
    |> Enum.map(&Enum.reverse/1)
    |> Enum.reverse()
    |> Enum.map(&Enum.join/1)
    |> Enum.join(" ")
  end
end
