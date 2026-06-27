defmodule PrismaticDd.RE.SeedsTest do
  @moduledoc """
  Pure tests for `PrismaticDd.RE.Seeds` — the authoritative BP v3 reference
  values. The module returns data only (never writes), so these tests assert the
  structure, the source-cell provenance, and that every assumption row casts
  into a valid `BusinessPlanAssumption` changeset.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.BusinessPlanAssumption
  alias PrismaticDd.RE.Seeds

  @bpv_id "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"

  describe "bp_v3_assumptions/0" do
    test "returns a non-empty flat list of maps" do
      rows = Seeds.bp_v3_assumptions()
      assert is_list(rows)
      assert rows != []
      assert Enum.all?(rows, &is_map/1)
    end

    test "5 products × 3 scenarios pricing + 3 growth scenarios = 18 rows" do
      rows = Seeds.bp_v3_assumptions()
      pricing = Enum.filter(rows, &(&1.category == :pricing))
      market = Enum.filter(rows, &(&1.category == :market))

      assert length(pricing) == 15
      assert length(market) == 3
      assert length(rows) == 18
    end

    test "every row carries category, label, value, unit, scenario, source_cell" do
      for row <- Seeds.bp_v3_assumptions() do
        assert Map.has_key?(row, :category)
        assert is_binary(row.label)
        assert is_number(row.value)
        assert is_binary(row.unit)
        assert row.scenario in [:base, :bear, :bull]
        assert is_binary(row.source_cell)
      end
    end

    test "apartment base price is the documented BP v3 value (140 000 CZK/m²)" do
      rows = Seeds.bp_v3_assumptions()

      apartment_base =
        Enum.find(rows, &(&1.product == :apartment and &1.scenario == :base))

      assert apartment_base.value == 140_000
      assert apartment_base.unit == "CZK/m2"
      assert apartment_base.source_cell == "Assumptions & SA!B6"
    end

    test "price-growth rows are fractional p.a. and have no product" do
      growth = Enum.filter(Seeds.bp_v3_assumptions(), &(&1.category == :market))

      for row <- growth do
        assert row.product == nil
        assert row.unit == "fraction_pa"
        assert row.value > 0.0 and row.value < 1.0
        assert row.source_cell == "Assumptions & SA!B11"
      end
    end

    test "each row casts into a valid BusinessPlanAssumption changeset" do
      for row <- Seeds.bp_v3_assumptions() do
        attrs =
          row
          |> Map.take([:category, :label, :value, :unit, :scenario, :source_cell])
          |> Map.put(:business_plan_version_id, @bpv_id)
          |> Map.update!(:value, &Decimal.new(to_string(&1)))

        cs = BusinessPlanAssumption.changeset(%BusinessPlanAssumption{}, attrs)
        assert cs.valid?, "expected valid changeset for #{inspect(row)}, got: #{inspect(cs.errors)}"
      end
    end
  end

  describe "project_zelenec/0" do
    test "returns the canonical Nový Zeleneč anchor" do
      anchor = Seeds.project_zelenec()

      assert anchor.name == "Nový Zeleneč"
      assert is_float(anchor.lat) and anchor.lat > 49.0 and anchor.lat < 51.0
      assert is_float(anchor.lon) and anchor.lon > 14.0 and anchor.lon < 15.0
      assert anchor.district == "Praha-východ"
    end
  end
end
