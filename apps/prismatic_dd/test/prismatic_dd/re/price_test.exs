defmodule PrismaticDd.RE.PriceTest do
  @moduledoc """
  Pure tests for the Phase 6 Price Intelligence Engine.

  No repo, no network, no clock. Every assertion is hand-computable from the
  documented formulas in `PrismaticDd.RE.Price`. Two tests `IO.inspect` their
  output (the defensibility score and the zone_achievable result) so the
  engine's headline numbers are visible in the test run.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Competition
  alias PrismaticDd.RE.Price
  alias PrismaticDd.RE.Price.PriceProfile

  @anchor Competition.anchor()

  # ~1 deg latitude ≈ 111.32 km. A small dlat offset gives a known distance
  # north of the anchor — used to place observations into specific zones.
  defp at_offset_km_north(km) do
    {alat, alon} = @anchor
    %{lat: alat + km / 111.32, lon: alon}
  end

  # Build a minimal observation map (the pure core reads plain maps).
  defp obs(price, kind, opts \\ []) do
    base = %{
      source_id: Keyword.get(opts, :source_id, "sreality"),
      price_kind: kind,
      price_per_m2: price,
      segment: Keyword.get(opts, :segment, "byty"),
      confidence: Keyword.get(opts, :confidence, 0.6)
    }

    case Keyword.get(opts, :at_km) do
      nil -> Map.merge(%{lat: nil, lon: nil}, base)
      km -> Map.merge(at_offset_km_north(km), base)
    end
  end

  describe "genesis law — price kinds are never merged" do
    test "asking and achievable observations yield separate corridors" do
      observations = [
        obs(100_000, :asking),
        obs(110_000, :asking),
        obs(120_000, :asking),
        # Distinct, deliberately lower achievable observations.
        obs(80_000, :achievable),
        obs(85_000, :achievable),
        obs(90_000, :achievable)
      ]

      %{prague_wide: %PriceProfile{by_kind: by_kind}} =
        Price.price_intelligence(observations, derive_achievable: false)

      assert Map.has_key?(by_kind, :asking)
      assert Map.has_key?(by_kind, :achievable)

      {_a25, asking_median, _a75} = by_kind.asking.price_corridor
      {_b25, achievable_median, _b75} = by_kind.achievable.price_corridor

      # The two series must NOT be merged: asking median sits at the asking data
      # (~110k), achievable at the achievable data (~85k). They are distinct.
      assert asking_median >= 100_000.0
      assert achievable_median <= 90_000.0
      assert asking_median != achievable_median
      refute by_kind.asking.derived
      refute by_kind.achievable.derived
    end

    test "derived achievable is synthesized from asking and labelled derived" do
      observations = [
        obs(100_000, :asking),
        obs(120_000, :asking)
      ]

      %{prague_wide: %PriceProfile{by_kind: by_kind}} =
        Price.price_intelligence(observations, derive_achievable: true)

      assert by_kind.achievable.derived == true
      {_p25, asking_median, _p75} = by_kind.asking.price_corridor
      {_d25, derived_median, _d75} = by_kind.achievable.price_corridor
      # Derived achievable median is the asking median scaled into the 0.90-0.97
      # realization band ⇒ strictly below asking.
      assert derived_median < asking_median
    end

    test "empty price kinds stay empty — never fabricated" do
      observations = [obs(100_000, :asking), obs(110_000, :asking)]

      %{prague_wide: %PriceProfile{by_kind: by_kind}} =
        Price.price_intelligence(observations, derive_achievable: false)

      # Only :asking has data. transaction_estimate/forecast/institutional_estimate
      # must be absent (fail-closed), not zeroed series.
      assert Map.keys(by_kind) == [:asking]
      refute Map.has_key?(by_kind, :transaction_estimate)
      refute Map.has_key?(by_kind, :forecast)
      refute Map.has_key?(by_kind, :institutional_estimate)
    end
  end

  describe "market_percentile/2" do
    test "percentile rank on a known set" do
      # Prices: [100, 110, 120, 130, 140]. count(≤ value)/n × 100.
      observations =
        Enum.map([100_000, 110_000, 120_000, 130_000, 140_000], &obs(&1, :asking))

      # 120000 is ≤ by {100,110,120} = 3 of 5 ⇒ 60.0
      assert Price.market_percentile(120_000, observations) == 60.0
      # 140000 is ≤ by all 5 ⇒ 100.0
      assert Price.market_percentile(140_000, observations) == 100.0
      # 95000 is below all ⇒ 0.0
      assert Price.market_percentile(95_000, observations) == 0.0
    end

    test "empty set yields nil (no fabricated rank)" do
      assert Price.market_percentile(120_000, []) == nil
    end
  end

  describe "relative_premium / relative_discount" do
    test "premium above median, discount below, zero on the other side" do
      assert Price.relative_premium(150_000, 100_000) == 0.5
      assert Price.relative_discount(150_000, 100_000) == 0.0
      assert Price.relative_premium(80_000, 100_000) == 0.0
      assert Price.relative_discount(80_000, 100_000) == 0.2
    end
  end

  describe "pricing_defensibility_score/2" do
    test "BP 140000 is highly defensible vs a ~150k corridor, poorly vs a ~120k corridor" do
      # Corridor A: 30 asking observations tightly around 150k.
      corridor_high =
        Enum.map(1..30, fn i -> obs(150_000 + rem(i, 5) * 1_000, :asking) end)

      # Corridor B: 30 asking observations tightly around 120k.
      corridor_low =
        Enum.map(1..30, fn i -> obs(120_000 + rem(i, 5) * 1_000, :asking) end)

      %{prague_wide: %PriceProfile{by_kind: %{asking: intel_high}}} =
        Price.price_intelligence(corridor_high, derive_achievable: false)

      %{prague_wide: %PriceProfile{by_kind: %{asking: intel_low}}} =
        Price.price_intelligence(corridor_low, derive_achievable: false)

      score_vs_150k = Price.pricing_defensibility_score(140_000, intel_high)
      score_vs_120k = Price.pricing_defensibility_score(140_000, intel_low)

      IO.inspect(
        %{
          bp_value: 140_000,
          corridor_150k: intel_high.price_corridor,
          corridor_120k: intel_low.price_corridor,
          defensibility_vs_150k_corridor: score_vs_150k,
          defensibility_vs_120k_corridor: score_vs_120k
        },
        label: "pricing_defensibility_score"
      )

      # BP 140000 ≤ 150k median ⇒ fully corridor-supported ⇒ high defensibility.
      assert score_vs_150k > 0.8
      # BP 140000 sits above the 120k corridor ceiling ⇒ zero corridor support;
      # the score collapses to the non-corridor floor (sample/reliability/
      # dispersion only ≈ 0.47) — well under the 0.55 "defensible" line.
      assert score_vs_120k < 0.55
      # Ordering: defensible vs the higher corridor, not vs the lower one.
      assert score_vs_150k > score_vs_120k + 0.4
    end

    test "thin sample yields low defensibility even when value is below median" do
      # Only 3 observations ⇒ below @min_sample ⇒ coverage_confidence 0.0.
      observations = Enum.map([150_000, 152_000, 148_000], &obs(&1, :asking))

      %{prague_wide: %PriceProfile{by_kind: %{asking: intel}}} =
        Price.price_intelligence(observations, derive_achievable: false)

      assert intel.coverage_confidence == 0.0
      # Value below median ⇒ full corridor support, but sample_adequacy is 0,
      # so the score is capped well below a full-sample corridor.
      score = Price.pricing_defensibility_score(140_000, intel)
      assert score < 0.75
    end
  end

  describe "zone_achievable/2" do
    test "tightest adequately-covered zone is selected" do
      # 30 observations within ~0.2 km (inside the 250 m zone) ⇒ the tightest
      # zone clears the 0.4 coverage floor ⇒ it wins, no fallback.
      observations =
        Enum.map(1..30, fn i ->
          obs(150_000 + rem(i, 3) * 1_000, :asking, at_km: 0.15 + i / 100_000)
        end)

      result = Price.zone_achievable(@anchor, observations)

      IO.inspect(result, label: "zone_achievable (tightest selected)")

      assert result.primary_zone_radius_m == 250
      assert result.fallback_used? == false
      assert result.coverage_confidence >= 0.4
      {low, high} = result.achievable_band
      # Band is asking_median × 0.90 .. × 0.97.
      assert_in_delta low, result.asking_median * 0.90, 1.0
      assert_in_delta high, result.asking_median * 0.97, 1.0
    end

    test "falls back to a wider zone when all inner zones are below 0.4 confidence" do
      # 2 observations in the inner 250 m zone (below @min_sample ⇒ confidence 0)
      # plus 30 spread out at ~4 km so only the 5 km / 10 km zone clears the floor.
      inner = Enum.map(1..2, fn i -> obs(150_000, :asking, at_km: 0.15 + i / 1000) end)

      outer =
        Enum.map(1..30, fn i ->
          obs(140_000 + rem(i, 4) * 1_000, :asking, at_km: 4.0 + i / 1000)
        end)

      result = Price.zone_achievable(@anchor, inner ++ outer)

      IO.inspect(result, label: "zone_achievable (fallback)")

      # The tightest zones (250/500/1000/2000) have only the 2 inner obs (or 0)
      # ⇒ below floor. A wider zone (≥ 5 km) carries the 30 outer obs and clears
      # the floor, so it is selected as the FIRST zone above floor — but because
      # the inner zones failed, the documented behavior selects the first zone
      # over floor. With this geometry the 5 km zone is the first to clear 0.4.
      assert result.primary_zone_radius_m >= 5_000
      assert result.coverage_confidence >= 0.4
    end

    test "fallback_used? true when no zone clears the floor" do
      # Only 3 observations total, all in the 250 m zone ⇒ every zone is below
      # @min_sample ⇒ no zone clears 0.4 ⇒ fallback to widest-with-sample.
      observations = Enum.map(1..3, fn i -> obs(150_000, :asking, at_km: 0.1 + i / 1000) end)

      result = Price.zone_achievable(@anchor, observations)

      assert result.fallback_used? == true
      assert result.sample_size >= 0
    end

    test "no data at all yields a zeroed, fail-closed result (no fabricated price)" do
      result = Price.zone_achievable(@anchor, [])

      assert result.achievable_band == {0.0, 0.0}
      assert result.coverage_confidence == 0.0
      assert result.fallback_used? == true
    end
  end

  describe "dimensions" do
    test "project_zone uses the tightest adequately-covered zone; prague_wide is broadest" do
      # 30 tight near observations + a few far ones.
      near = Enum.map(1..30, fn i -> obs(150_000, :asking, at_km: 0.15 + i / 100_000) end)
      far = Enum.map(1..5, fn i -> obs(90_000, :asking, at_km: 8.0 + i / 1000) end)
      observations = near ++ far

      profiles = Price.price_intelligence(observations)

      %PriceProfile{total_sample_size: prague_n} = profiles.prague_wide
      %PriceProfile{total_sample_size: zone_n, meta: zone_meta} = profiles.project_zone

      # prague_wide includes everything; project_zone is restricted to the tight
      # primary comparable ⇒ fewer observations, far ones excluded.
      assert prague_n == 35
      assert zone_n <= prague_n
      assert zone_meta.primary_zone_radius_m == 250
      refute zone_meta.fallback_used?

      # project_zone asking median reflects only the near (150k) cluster, not the
      # 90k far observations — the geo-resolution fix.
      {_p25, zone_median, _p75} = profiles.project_zone.by_kind.asking.price_corridor
      assert_in_delta zone_median, 150_000.0, 1.0
    end
  end

  describe "F4 — adequacy floor (Constants.min_sample) vs coverage curve" do
    test "the audit adequacy floor is the unified Constants value (8)" do
      # The single source of truth for the adequacy floor lives in Constants. The
      # price-engine coverage CURVE knee (5) is a deliberately distinct decision
      # (it mirrors Competition's curve); it must NOT be conflated with the floor.
      assert PrismaticDd.RE.Constants.min_sample() == 8
    end

    test "coverage curve is hard-zero below 5 and ramps above — distinct from the floor" do
      # 4 obs (< coverage_curve_min 5) ⇒ coverage_confidence 0.0.
      few = Enum.map([150_000, 151_000, 149_000, 150_500], &obs(&1, :asking))

      %{prague_wide: %PriceProfile{by_kind: %{asking: intel_few}}} =
        Price.price_intelligence(few, derive_achievable: false)

      assert intel_few.coverage_confidence == 0.0

      # 6 obs (≥ curve knee 5 but < adequacy floor 8) ⇒ coverage_confidence > 0,
      # proving the curve and the floor are different thresholds.
      six = Enum.map([150_000, 151_000, 149_000, 150_500, 148_000, 152_000], &obs(&1, :asking))

      %{prague_wide: %PriceProfile{by_kind: %{asking: intel_six}}} =
        Price.price_intelligence(six, derive_achievable: false)

      assert intel_six.coverage_confidence > 0.0
    end
  end

  describe "F2 — zero-reliability corridor fails closed" do
    test "reliability_floored? set and defensibility zeroed when no usable weight" do
      # All observations carry reliability 0.0 ⇒ the weighted quantiles degrade to
      # plain quantiles. The corridor is still produced but flagged floored, and a
      # no-reliability corridor cannot defend a price ⇒ defensibility 0.0.
      observations = Enum.map(1..10, fn i -> obs(150_000 + i * 100, :asking, confidence: 0.0) end)

      %{prague_wide: %PriceProfile{by_kind: %{asking: intel}}} =
        Price.price_intelligence(observations, derive_achievable: false)

      assert intel.reliability_floored? == true
      assert Price.pricing_defensibility_score(140_000, intel) == 0.0
    end
  end

  describe "F5 — sample standard deviation (Bessel) widens the CI" do
    test "confidence_interval uses ÷(n-1) std error on a known set" do
      # Prices {100, 200, 300} reliability 0.6. sample σ = 100 (population √(20000/3)
      # ≈ 81.65). se = 100/√3 ≈ 57.735; half = 1.96 × se ≈ 113.16.
      # CI = {200 − 113.16, 200 + 113.16} = {86.84, 313.16} (population would give
      # a narrower {107.6, 292.4}).
      prices = [100.0, 200.0, 300.0]
      {lo, hi} = Price.confidence_interval(prices, 200.0)

      assert_in_delta lo, 86.84, 0.5
      assert_in_delta hi, 313.16, 0.5
    end
  end

  describe "determinism" do
    test "identical inputs produce identical profiles" do
      observations =
        Enum.map(1..20, fn i ->
          obs(150_000 + rem(i, 7) * 1_000, :asking, at_km: 0.2 + i / 10_000)
        end)

      a = Price.price_intelligence(observations)
      b = Price.price_intelligence(observations)

      assert a == b

      za = Price.zone_achievable(@anchor, observations)
      zb = Price.zone_achievable(@anchor, observations)
      assert za == zb
    end
  end
end
