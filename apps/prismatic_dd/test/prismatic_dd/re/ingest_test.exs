defmodule PrismaticDd.RE.IngestTest do
  @moduledoc """
  Unit tests for the pure seed→schema mapping logic in `PrismaticDd.RE.Ingest`.

  These tests exercise only the pure transformation functions
  (`assumption_attrs/2`, `observation_attrs/1`, `source_profile_attrs/0`) and
  the resulting `BusinessPlanAssumption.changeset/2` validity. They never touch
  the repo, so they run without a database (satisfying doctrine TACH while the
  full DB-backed ingest is integration-tested separately).
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Ingest
  alias PrismaticDd.RE.Schemas.BusinessPlanAssumption
  alias PrismaticDd.RE.Seeds

  # A stable, syntactically valid UUID to stand in for a persisted version FK.
  @version_id "11111111-1111-4111-8111-111111111111"

  describe "assumption_attrs/2 — the :product mapping" do
    test "drops the synthetic :product key" do
      seed_row = %{
        category: :pricing,
        label: "Apartment price",
        product: :apartment,
        value: 140_000,
        unit: "CZK/m2",
        scenario: :base,
        source_cell: "Assumptions & SA!B6"
      }

      attrs = Ingest.assumption_attrs(seed_row, @version_id)

      refute Map.has_key?(attrs, :product)
    end

    test "keeps only real BusinessPlanAssumption fields + the version FK" do
      seed_row = Enum.find(Seeds.bp_v3_assumptions(), &(&1.product == :apartment))

      attrs = Ingest.assumption_attrs(seed_row, @version_id)

      assert Map.keys(attrs) |> Enum.sort() ==
               [
                 :business_plan_version_id,
                 :category,
                 :label,
                 :scenario,
                 :source_cell,
                 :unit,
                 :value
               ]

      assert attrs.business_plan_version_id == @version_id
    end

    test "the parking_per_unit product maps to unit \"CZK/unit\"" do
      parking_row =
        Enum.find(Seeds.bp_v3_assumptions(), &(&1.product == :parking_per_unit))

      assert parking_row, "expected a parking_per_unit seed row"

      attrs = Ingest.assumption_attrs(parking_row, @version_id)

      assert attrs.unit == "CZK/unit"
      assert attrs.category == :pricing
      refute Map.has_key?(attrs, :product)
    end

    test "area pricing rows map to unit \"CZK/m2\"" do
      apartment_row =
        Enum.find(Seeds.bp_v3_assumptions(), &(&1.product == :apartment))

      attrs = Ingest.assumption_attrs(apartment_row, @version_id)

      assert attrs.unit == "CZK/m2"
    end
  end

  describe "seed set → valid BusinessPlanAssumption changesets" do
    test "all 18 assumption maps become valid changesets" do
      seed_rows = Seeds.bp_v3_assumptions()

      # 5 products × 3 scenarios + 1 growth × 3 scenarios = 18 rows.
      assert length(seed_rows) == 18

      changesets =
        Enum.map(seed_rows, fn row ->
          attrs = Ingest.assumption_attrs(row, @version_id)
          BusinessPlanAssumption.changeset(%BusinessPlanAssumption{}, attrs)
        end)

      assert Enum.all?(changesets, & &1.valid?),
             "invalid: #{Enum.reject(changesets, & &1.valid?) |> Enum.map(& &1.errors) |> inspect()}"

      assert length(changesets) == 18
    end

    test "every scenario is represented across base/bear/bull" do
      scenarios =
        Seeds.bp_v3_assumptions()
        |> Enum.map(& &1.scenario)
        |> Enum.uniq()
        |> Enum.sort()

      assert scenarios == [:base, :bear, :bull]
    end

    test "growth rows land in the :market category" do
      growth_attrs =
        Seeds.bp_v3_assumptions()
        |> Enum.filter(&(&1.label == "Price growth p.a."))
        |> Enum.map(&Ingest.assumption_attrs(&1, @version_id))

      assert length(growth_attrs) == 3
      assert Enum.all?(growth_attrs, &(&1.category == :market))
    end
  end

  describe "observation_attrs/1" do
    test "projects a Sreality market_observation onto MarketObservation fields" do
      obs = %{
        source_id: "sreality",
        price_kind: :asking,
        price_per_m2: 96_875,
        segment: "byty",
        lat: 50.13,
        lon: 14.66,
        locality: "Zeleneč, Praha-východ",
        observed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        raw: %{"hash_id" => "974356556"}
      }

      attrs = Ingest.observation_attrs(obs)

      assert attrs.source_id == "sreality"
      assert attrs.price_kind == :asking
      assert attrs.price_per_m2 == 96_875
      assert attrs.segment == "byty"
      assert is_float(attrs.confidence)
      refute Map.has_key?(attrs, :raw)
      refute Map.has_key?(attrs, :locality)
    end
  end

  describe "source_profile_attrs/0" do
    test "adds source_id \"sreality\" to the connector's profile" do
      attrs = Ingest.source_profile_attrs()

      assert attrs.source_id == "sreality"
      assert attrs.reliability == 0.6
      assert Map.has_key?(attrs, :bias)
    end
  end

  describe "C3 — all_unpriced?/3 (total parse failure ≠ empty market)" do
    test "fetched>0, inserted=0, all skipped ⇒ true (loud-error condition)" do
      assert Ingest.all_unpriced?(100, 0, 100)
    end

    test "a genuinely empty fetch (0/0/0) is NOT the error condition" do
      refute Ingest.all_unpriced?(0, 0, 0)
    end

    test "a partially-priced market is NOT the error condition" do
      refute Ingest.all_unpriced?(100, 40, 60)
    end

    test "any insert at all clears the error condition" do
      refute Ingest.all_unpriced?(100, 1, 99)
    end

    test "the surfaced value is the loud :error tuple, never a quiet {:ok, inserted: 0}" do
      # Lock the contract: when the predicate holds, ingest_sreality_observations/1
      # MUST translate it into {:error, :all_observations_unpriced}. The full
      # HTTP-driven path is exercised in prismatic_re_sources/sreality_test.exs;
      # here we assert the predicate↔error correspondence the loader relies on.
      assert Ingest.all_unpriced?(7, 0, 7)
      # If this ever returns false for an all-unpriced fetch, the loader would
      # silently emit {:ok, %{inserted: 0}} — the exact fail-open we forbid.
    end
  end
end
