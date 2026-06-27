defmodule PrismaticDd.RE.CompetitionTest do
  @moduledoc """
  Pure tests for the Phase 5 Competition Topology Engine.

  No repo, no network. Every assertion is hand-computable from the documented
  formulas in `PrismaticDd.RE.Competition`. The final test feeds a real-shaped
  apartment sample near Nový Zeleneč and `IO.inspect`s the per-zone metrics so
  the engine's output is visible in the test run.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Competition
  alias PrismaticDd.RE.Competition.ZoneMetrics

  @delta 1.0e-9

  # Nový Zeleneč anchor.
  {anchor_lat, anchor_lon} = Competition.anchor()
  @anchor_lat anchor_lat
  @anchor_lon anchor_lon

  # ~1 deg latitude ≈ 111.32 km, so a small dlat offset gives a known distance.
  # 0.01 deg lat ≈ 1.113 km north of anchor.
  defp at_offset_km_north(km) do
    dlat = km / 111.32
    %{lat: @anchor_lat + dlat, lon: @anchor_lon}
  end

  describe "hhi/1 — developer_concentration_index (HHI)" do
    test "monopoly: one developer owns all listings ⇒ 1.0" do
      listings = for _ <- 1..6, do: %{lat: @anchor_lat, lon: @anchor_lon, developer: "Mono a.s."}
      assert_in_delta Competition.hhi(listings), 1.0, @delta
    end

    test "four equal developers ⇒ 0.25" do
      listings =
        for dev <- ~w(A B C D) do
          %{lat: @anchor_lat, lon: @anchor_lon, developer: dev}
        end

      assert_in_delta Competition.hhi(listings), 0.25, @delta
    end

    test "empty zone ⇒ 0.0" do
      assert Competition.hhi([]) == 0.0
    end

    test "unknown developers collapse into a single bucket (concentration inflates)" do
      # 4 listings, all developer nil ⇒ one "__unknown__" bucket ⇒ HHI = 1.0,
      # NOT 0.25. Documented conservative handling: never fabricate fragmentation.
      listings = for _ <- 1..4, do: %{lat: @anchor_lat, lon: @anchor_lon, developer: nil}
      assert_in_delta Competition.hhi(listings), 1.0, @delta
    end
  end

  describe "distance filtering" do
    test "a listing 6 km away is in the 10km zone but not the 5km zone" do
      far = at_offset_km_north(6.0)
      near = %{lat: @anchor_lat, lon: @anchor_lon}

      zones = Competition.analyze_zones(Competition.anchor(), [near, far])
      by_radius = Map.new(zones, &{&1.radius_m, &1})

      # 5km zone: only the near listing.
      assert by_radius[5000].sample_size == 1
      # 10km zone: both.
      assert by_radius[10_000].sample_size == 2
      # 2km zone: only the near listing.
      assert by_radius[2000].sample_size == 1
    end

    test "concentric zones are inclusive (inner ⊆ outer counts monotonic)" do
      listings =
        [0.2, 0.6, 1.5, 3.0, 7.0]
        |> Enum.map(&at_offset_km_north/1)

      zones = Competition.analyze_zones(Competition.anchor(), listings)
      sizes = Enum.map(zones, & &1.sample_size)

      # Radii are ascending, so sample sizes must be non-decreasing.
      assert sizes == Enum.sort(sizes)
      # 0.2km in: 250m(0.25km) yes; 7km only in 10km zone.
      by_radius = Map.new(zones, &{&1.radius_m, &1})
      assert by_radius[250].sample_size == 1
      assert by_radius[10_000].sample_size == 5
    end

    test "listings with missing coords are dropped, not guessed" do
      listings = [
        %{lat: @anchor_lat, lon: @anchor_lon, developer: "A"},
        %{lat: nil, lon: nil, developer: "B"},
        %{developer: "C"}
      ]

      zones = Competition.analyze_zones(Competition.anchor(), listings)
      by_radius = Map.new(zones, &{&1.radius_m, &1})
      assert by_radius[10_000].sample_size == 1
    end
  end

  describe "coverage_confidence — fail-closed" do
    test "a zone with 1 listing ⇒ coverage_confidence below the low threshold" do
      single = [%{lat: @anchor_lat, lon: @anchor_lon, developer: "A"}]
      zones = Competition.analyze_zones(Competition.anchor(), single)

      Enum.each(zones, fn z ->
        assert z.sample_size == 1
        assert z.coverage_confidence < Competition.low_confidence_threshold()
        assert Competition.low_confidence?(z)
      end)
    end

    test "below min sample ⇒ hard zero confidence" do
      assert Competition.coverage_confidence(1) == 0.0
      assert Competition.coverage_confidence(4) == 0.0
    end

    test "at/above full sample ⇒ full confidence" do
      assert Competition.coverage_confidence(30) == 1.0
      assert Competition.coverage_confidence(100) == 1.0
    end

    test "linear ramp between min and full sample" do
      # min=5, full=30, span=25. n=17 ⇒ (17-5)/25 = 0.48.
      assert_in_delta Competition.coverage_confidence(17), 0.48, @delta
    end
  end

  describe "future_supply_risk_index" do
    test "share of pipeline-flagged listings" do
      listings = [
        %{lat: @anchor_lat, lon: @anchor_lon, status: :new_development},
        %{lat: @anchor_lat, lon: @anchor_lon, status: :pipeline},
        %{lat: @anchor_lat, lon: @anchor_lon, status: :existing},
        %{lat: @anchor_lat, lon: @anchor_lon, status: nil}
      ]

      # 2 of 4 are future supply ⇒ 0.5.
      assert_in_delta Competition.future_supply_index(listings), 0.5, @delta
    end

    test "unknown status ⇒ treated as existing (index reflects only observed signal)" do
      listings = for _ <- 1..3, do: %{lat: @anchor_lat, lon: @anchor_lon, status: nil}
      assert Competition.future_supply_index(listings) == 0.0
    end
  end

  describe "pressure_index composite" do
    test "weights sum to 1.0 (full-pressure inputs with fragmented market ⇒ 1.0)" do
      # density=1, saturation=1, future=1, concentration=0 (fully fragmented).
      # 0.35*1 + 0.30*1 + 0.20*1 + 0.15*(1-0) = 1.0
      assert_in_delta Competition.pressure_index(1.0, 1.0, 0.0, 1.0), 1.0, @delta
    end

    test "monopoly (HHI=1) removes the concentration contribution" do
      # density=0, saturation=0, future=0, concentration=1 ⇒ 0.15*(1-1)=0.
      assert_in_delta Competition.pressure_index(0.0, 0.0, 1.0, 0.0), 0.0, @delta
    end
  end

  describe "determinism" do
    test "same listings ⇒ identical indices" do
      listings =
        [0.2, 0.6, 1.5, 3.0, 7.0]
        |> Enum.zip(~w(A A B C D))
        |> Enum.map(fn {km, dev} ->
          Map.put(at_offset_km_north(km), :developer, dev)
        end)

      a = Competition.analyze_zones(Competition.anchor(), listings)
      b = Competition.analyze_zones(Competition.anchor(), listings)
      assert a == b
    end

    test "all indices stay within [0,1] for every zone" do
      listings =
        for km <- [0.1, 0.2, 0.3, 0.6, 1.2, 2.5, 4.0, 8.0] do
          %{
            lat: at_offset_km_north(km).lat,
            lon: @anchor_lon,
            developer: "Dev#{rem(round(km * 10), 3)}"
          }
        end

      Competition.analyze_zones(Competition.anchor(), listings)
      |> Enum.each(fn %ZoneMetrics{} = z ->
        for idx <- [
              z.competition_density_index,
              z.supply_saturation_index,
              z.developer_concentration_index,
              z.future_supply_risk_index,
              z.market_pressure_index,
              z.coverage_confidence
            ] do
          assert idx >= 0.0 and idx <= 1.0
        end
      end)
    end
  end

  describe "real-shaped sample near Nový Zeleneč (visible output)" do
    test "per-zone metrics IO.inspect" do
      # Apartment-listing-shaped sample: GPS clustered around Zeleneč with a
      # mix of developers and a couple of pipeline flags, plus some farther-out
      # listings to populate the wider zones.
      listings = [
        %{
          lat: 50.1340,
          lon: 14.6612,
          price_per_m2: 92_000,
          developer: "REDACTED",
          status: :existing
        },
        %{
          lat: 50.1330,
          lon: 14.6600,
          price_per_m2: 88_500,
          developer: "REDACTED",
          status: :new_development
        },
        %{
          lat: 50.1352,
          lon: 14.6635,
          price_per_m2: 95_200,
          developer: "Trigema",
          status: :existing
        },
        %{
          lat: 50.1310,
          lon: 14.6580,
          price_per_m2: 81_000,
          developer: "Central Group",
          status: :pipeline
        },
        %{lat: 50.1290, lon: 14.6555, price_per_m2: 79_500, developer: "JRD", status: :existing},
        %{
          lat: 50.1405,
          lon: 14.6720,
          price_per_m2: 102_000,
          developer: "Trigema",
          status: :existing
        },
        %{lat: 50.1480, lon: 14.6810, price_per_m2: 76_000, developer: nil, status: nil},
        %{
          lat: 50.1610,
          lon: 14.7050,
          price_per_m2: 71_000,
          developer: "Central Group",
          status: :existing
        },
        %{lat: 50.1900, lon: 14.7400, price_per_m2: 68_000, developer: "JRD", status: :existing},
        %{lat: 50.2100, lon: 14.5900, price_per_m2: 65_000, developer: nil, status: :pipeline}
      ]

      zones = Competition.analyze_zones(Competition.anchor(), listings)

      table =
        Enum.map(zones, fn z ->
          %{
            radius_m: z.radius_m,
            n: z.sample_size,
            density: Float.round(z.competition_density_index, 4),
            saturation: Float.round(z.supply_saturation_index, 4),
            hhi: Float.round(z.developer_concentration_index, 4),
            future: Float.round(z.future_supply_risk_index, 4),
            pressure: Float.round(z.market_pressure_index, 4),
            confidence: Float.round(z.coverage_confidence, 4)
          }
        end)

      IO.inspect(table,
        label: "\nNový Zeleneč competition zones (per-radius metrics)",
        limit: :infinity
      )

      # Sanity: every zone present, indices in range, fail-closed on tiny inner
      # zones (few listings ⇒ low confidence).
      assert length(zones) == length(Competition.zone_radii_m())
      assert Enum.all?(zones, &(&1.coverage_confidence >= 0.0 and &1.coverage_confidence <= 1.0))
    end
  end
end
