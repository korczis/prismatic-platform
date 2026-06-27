defmodule PrismaticDd.RE.AuditTest do
  @moduledoc """
  Pure (DB-free) tests for the Phase 8 BP audit engine.

  These tests feed the **real board numbers** for the Zeleneč Base case and
  assert the engine's verdict, scores, and achievable band. They run with no
  repo: `audit_assumption/3` is the pure scoring core, and the orchestration
  (`run_for_version/1`) is deliberately not exercised here so the deterministic
  scoring path is validated in isolation.

  The 140 000 CZK/m² apartment case prints its full `%AuditResult{}` via
  `IO.inspect` so the board-relevant output is visible in the test log.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Audit
  alias PrismaticDd.RE.Audit.AuditResult

  @delta 1.0e-6

  # --- Real board fixture -----------------------------------------------------
  #
  # 35 Sreality asking observations whose reliability-weighted median is exactly
  # 153 448 CZK/m². All carry source reliability 0.6 (Sreality), so the weighted
  # median collapses to the plain median: with 35 points the 18th sorted value is
  # the median. We center a symmetric spread on 153 448 so the median is exact and
  # the dispersion stays tight enough to be "adequate".
  @consensus 153_448.0
  @sreality_reliability 0.6

  defp sreality_observations do
    # 17 below, the exact median, 17 above — symmetric, tight ±3 000 spread.
    offsets =
      Enum.map(1..17, fn i -> -i * 180.0 end) ++
        [0.0] ++
        Enum.map(1..17, fn i -> i * 180.0 end)

    Enum.with_index(offsets, fn offset, idx ->
      %{
        id: "obs-#{idx}",
        source_id: "sreality",
        price_kind: :asking,
        price_per_m2: @consensus + offset,
        segment: "apartment",
        confidence: @sreality_reliability
      }
    end)
  end

  defp sreality_profile do
    [
      %{
        source_id: "sreality",
        reliability: @sreality_reliability,
        freshness: 0.9,
        coverage: 0.8,
        bias: 0.1,
        resolution: 0.7,
        independence: 0.8,
        consistency: 0.8
      }
    ]
  end

  defp base_apartment_assumption(value) do
    %{
      id: "assumption-apt-base",
      category: :pricing,
      label: "apartment",
      segment: "apartment",
      value: value,
      unit: "CZK/m2",
      scenario: :base
    }
  end

  describe "audit_assumption/3 — real Base 140000 board case" do
    test "value=140000 falls in/below the achievable band ⇒ supported or verified" do
      assumption = base_apartment_assumption(140_000)
      observations = sreality_observations()
      profiles = sreality_profile()

      result = Audit.audit_assumption(assumption, observations, profiles)

      IO.inspect(result,
        label: "BOARD ANSWER — Base apartment 140 000 CZK/m²",
        limit: :infinity,
        printable_limit: :infinity
      )

      # Sanity: the median of the constructed sample is exactly the consensus.
      assert result.evidence_summary.asking_consensus == 153_448.0

      # achievable_band = [consensus × 0.90, consensus × 0.97]
      #                 = [138 103.2, 148 844.56] → rounded to 2 decimals.
      {low, high} = result.achievable_band
      assert_in_delta low, 138_103.20, 0.01
      assert_in_delta high, 148_844.56, 0.01

      # 140 000 is above achievable_low (138 103) and below achievable_high
      # (148 844) ⇒ inside the band, well-evidenced ⇒ :supported.
      assert result.status in [:supported, :verified]
      assert result.status == :supported

      # No contradiction (value is below the ceiling).
      assert result.contradiction_score == 0.0
      assert result.risk_score == 0.0

      # Evidence + confidence are substantive (n=35, reliability 0.6).
      assert result.evidence_score > 0.4
      assert result.confidence_score > 0.4

      # All six scores are well-formed probabilities.
      for score <- [
            result.evidence_score,
            result.contradiction_score,
            result.confidence_score,
            result.risk_score,
            result.uncertainty_score,
            result.approval_impact_score
          ] do
        assert score >= 0.0 and score <= 1.0
      end

      # Pricing is a high board-approval-impact category.
      assert_in_delta result.approval_impact_score, 0.9, @delta
    end
  end

  describe "audit_assumption/3 — contradicted case" do
    test "value=200000 exceeds the achievable ceiling ⇒ :contradicted" do
      assumption = base_apartment_assumption(200_000)
      result = Audit.audit_assumption(assumption, sreality_observations(), sreality_profile())

      assert result.status == :contradicted
      # contradiction + risk fire above the ceiling.
      assert result.contradiction_score > 0.0
      assert result.risk_score > 0.0
      # 200 000 vs achievable_high 148 844 ⇒ ~34 % overshoot ⇒ full contradiction.
      assert result.contradiction_score == 1.0
    end
  end

  describe "audit_assumption/3 — unsupported / fail-closed" do
    test "no observations ⇒ :unsupported, evidence 0, uncertainty 1, no band" do
      assumption = base_apartment_assumption(140_000)
      result = Audit.audit_assumption(assumption, [], sreality_profile())

      assert result.status == :unsupported
      assert result.evidence_score == 0.0
      assert result.uncertainty_score == 1.0
      assert result.achievable_band == nil
      assert result.contradiction_score == 0.0
    end

    test "observations of a different segment do not support ⇒ :unsupported" do
      assumption = base_apartment_assumption(140_000)

      mismatched =
        sreality_observations()
        |> Enum.map(&Map.put(&1, :segment, "office"))

      result = Audit.audit_assumption(assumption, mismatched, sreality_profile())

      assert result.status == :unsupported
      assert result.evidence_score == 0.0
    end

    # Regression: re_business_plan_assumptions.value is nullable and not a required
    # changeset field, so a pricing assumption can carry value = nil. With matching
    # observations present the code reached `nil > achievable_high`, which raised
    # ArgumentError and crashed the whole audit run. It must fail closed instead.
    test "nil value with matching observations ⇒ fail-closed, no crash (regression)" do
      assumption = base_apartment_assumption(nil)

      result = Audit.audit_assumption(assumption, sreality_observations(), sreality_profile())

      assert result.status == :unsupported
      assert result.evidence_score == 0.0
      assert result.uncertainty_score == 1.0
      assert result.achievable_band == nil
      assert result.evidence_summary.reason == :no_assumption_value
    end

    test "non-pricing category with no wired evidence ⇒ fail-closed :unsupported" do
      assumption = %{
        id: "assumption-velocity",
        category: :velocity,
        label: "absorption velocity",
        value: 12,
        unit: "units/quarter",
        scenario: :base
      }

      result = Audit.audit_assumption(assumption, sreality_observations(), sreality_profile())

      assert result.status == :unsupported
      assert result.evidence_score == 0.0
      assert result.uncertainty_score >= 0.9
      assert result.achievable_band == nil
    end
  end

  describe "audit_assumption/3 — determinism" do
    test "same inputs twice ⇒ identical %AuditResult{}" do
      assumption = base_apartment_assumption(140_000)
      observations = sreality_observations()
      profiles = sreality_profile()

      r1 = Audit.audit_assumption(assumption, observations, profiles)
      r2 = Audit.audit_assumption(assumption, observations, profiles)

      assert %AuditResult{} = r1
      assert r1 == r2
    end

    test "reordering observations does not change the verdict" do
      assumption = base_apartment_assumption(140_000)
      profiles = sreality_profile()

      r1 = Audit.audit_assumption(assumption, sreality_observations(), profiles)
      r2 = Audit.audit_assumption(assumption, Enum.reverse(sreality_observations()), profiles)

      assert r1.status == r2.status
      assert r1.achievable_band == r2.achievable_band
      assert_in_delta r1.evidence_score, r2.evidence_score, @delta
    end
  end

  # --- Regression: board-critical fail-closed fixes --------------------------

  describe "F1 — weighted_reliability is the plain mean (not self-weighted)" do
    # Two points with reliabilities 0.9 and 0.1. The old self-weighting
    # (Σr²/Σr = (0.81 + 0.01)/1.0 = 0.82) inflated the value; the plain mean is
    # 0.5. The inflated 0.82 would clear the 0.5 adequacy gate and over-promote.
    defp mixed_reliability_observations do
      [
        %{
          id: "obs-hi",
          source_id: "src-hi",
          price_kind: :asking,
          price_per_m2: 140_000.0,
          segment: "apartment",
          confidence: 0.9
        },
        %{
          id: "obs-lo",
          source_id: "src-lo",
          price_kind: :asking,
          price_per_m2: 140_000.0,
          segment: "apartment",
          confidence: 0.1
        }
      ]
    end

    test "reliabilities [0.9, 0.1] ⇒ weighted_reliability == 0.5, not 0.82" do
      assumption = base_apartment_assumption(120_000)
      result = Audit.audit_assumption(assumption, mixed_reliability_observations(), [])

      assert_in_delta result.evidence_summary.weighted_reliability, 0.5, @delta
      # The old self-weighted value (0.82) is explicitly NOT what we get.
      assert abs(result.evidence_summary.weighted_reliability - 0.82) > 0.1
    end

    test "the plain-mean reliability does not over-promote a thin set to supported" do
      # n=2 (below @min_sample 8) and reliability mean 0.5. Even with value inside
      # the band, the set is inadequate ⇒ must NOT reach :supported/:verified.
      assumption = base_apartment_assumption(120_000)
      result = Audit.audit_assumption(assumption, mixed_reliability_observations(), [])

      refute result.status in [:supported, :verified]
      assert result.status == :weak
    end
  end

  describe "F2 — zero-reliability consensus fails closed (reliability_floored?)" do
    # All observations carry reliability 0.0 (no source profile, confidence 0.0).
    # The weighted median has no weight to walk ⇒ plain-median fallback. That must
    # NOT be presented as an adequately-evidenced consensus.
    defp zero_reliability_observations do
      Enum.map(1..10, fn i ->
        %{
          id: "obs-#{i}",
          source_id: "src-#{i}",
          price_kind: :asking,
          price_per_m2: 140_000.0 + i * 100.0,
          segment: "apartment",
          confidence: 0.0
        }
      end)
    end

    test "all-zero reliability ⇒ status ≤ :weak AND reliability_floored? == true" do
      assumption = base_apartment_assumption(140_000)
      result = Audit.audit_assumption(assumption, zero_reliability_observations(), [])

      assert result.evidence_summary.reliability_floored? == true
      # Status caps at :weak (or lower) — never :supported/:verified off a
      # consensus that has no reliability backing.
      assert result.status in [:weak, :unsupported, :contradicted]
      refute result.status in [:supported, :verified]
    end
  end

  describe "F3 — evidence scored against the band-defining sample (band_n)" do
    # A large full matching set (n=40) but a geo-refined band that rests on only a
    # handful of zone listings (band_n small). Evidence/uncertainty must reflect
    # band_n so the auditor persona is not falsely satisfied.
    @near_anchor PrismaticDd.RE.Competition.anchor()

    defp at_km_north(km) do
      {alat, alon} = @near_anchor
      {alat + km / 111.32, alon}
    end

    defp f3_observations do
      {near_lat, near_lon} = at_km_north(0.15)
      {far_lat, far_lon} = at_km_north(8.0)

      # 15 listings inside the tight (250 m) zone — just clears the 0.4 coverage
      # floor ((15−5)/25 = 0.4), so this tight zone IS the selected comparable and
      # band_n = 15. This is the band-defining sample.
      near =
        Enum.map(1..15, fn i ->
          %{
            id: "near-#{i}",
            source_id: "sreality",
            price_kind: :asking,
            price_per_m2: 150_000.0 + i * 100.0,
            segment: "apartment",
            lat: near_lat,
            lon: near_lon + i / 100_000,
            confidence: 0.6
          }
        end)

      # 25 listings far away (8 km) — they pad full_n to 40 but do NOT define the
      # band (excluded from the tight 250 m zone).
      far =
        Enum.map(1..25, fn i ->
          %{
            id: "far-#{i}",
            source_id: "sreality",
            price_kind: :asking,
            price_per_m2: 150_000.0 + i * 100.0,
            segment: "apartment",
            lat: far_lat,
            lon: far_lon + i / 100_000,
            confidence: 0.6
          }
        end)

      near ++ far
    end

    test "full_n=40 but band_n small ⇒ evidence_score low enough the auditor flags it" do
      assumption = base_apartment_assumption(140_000)

      result =
        Audit.audit_assumption(assumption, f3_observations(), sreality_profile(),
          project_coords: @near_anchor
        )

      # Both sample sizes are carried; full_n is the large matching set, band_n the
      # zone-defining one (strictly smaller).
      assert result.evidence_summary.full_n == 40
      assert result.evidence_summary.band_n < result.evidence_summary.full_n

      # Evidence is scored against band_n, so it sits below the auditor's 0.40
      # reliance threshold — the auditor would NOT be satisfied off the small zone.
      assert result.evidence_score < 0.4
    end
  end

  describe "F5 — sample standard deviation (Bessel, ÷ (n-1))" do
    test "dispersion uses the sample std dev on a known set" do
      # Prices {100, 200, 300}, all reliability 0.6, median 200.
      #   sample variance = ((−100)² + 0² + 100²)/(3−1) = 20000/2 = 10000
      #   sample std dev   = 100.0  (population would give √(20000/3) ≈ 81.65)
      #   dispersion       = 100 / 200 = 0.5
      observations =
        Enum.map([100.0, 200.0, 300.0], fn p ->
          %{
            id: "obs-#{trunc(p)}",
            source_id: "sreality",
            price_kind: :asking,
            price_per_m2: p,
            segment: "apartment",
            confidence: 0.6
          }
        end)

      # value below the (tiny) band so we get a deterministic verdict; we only
      # assert dispersion, which is independent of value.
      result = Audit.audit_assumption(base_apartment_assumption(150.0), observations, [])

      assert_in_delta result.evidence_summary.price_dispersion, 0.5, 1.0e-4
    end
  end

  describe "weighted_median/1" do
    test "empty ⇒ 0.0" do
      assert Audit.weighted_median([]) == 0.0
    end

    test "reliability weighting pulls the median toward the reliable side" do
      # Two cheap, low-reliability points and one expensive, high-reliability one.
      points = [
        %{price: 100.0, reliability: 0.1},
        %{price: 100.0, reliability: 0.1},
        %{price: 200.0, reliability: 0.9}
      ]

      # Total weight 1.1, half 0.55. Walking sorted by price: 0.1, 0.2 (< 0.55),
      # then the 200.0 point crosses ⇒ weighted median 200.0.
      assert Audit.weighted_median(points) == 200.0
    end
  end
end
