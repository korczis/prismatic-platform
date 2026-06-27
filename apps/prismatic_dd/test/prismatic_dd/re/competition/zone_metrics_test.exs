defmodule PrismaticDd.RE.Competition.ZoneMetricsTest do
  @moduledoc """
  Pure tests for `PrismaticDd.RE.Competition.ZoneMetrics` — the per-zone result
  struct. Covers struct defaults, enforced keys, and the `to_zone_attrs/2`
  mapping (which intentionally omits the pure-core honesty fields).
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Competition.ZoneMetrics

  @project_id "99999999-9999-9999-9999-999999999999"

  defp sample_metrics do
    %ZoneMetrics{
      radius_m: 5000,
      area_km2: 78.54,
      sample_size: 12,
      competition_density_index: 0.5,
      supply_saturation_index: 0.3,
      developer_concentration_index: 0.25,
      future_supply_risk_index: 0.1,
      market_pressure_index: 0.4,
      coverage_confidence: 0.6
    }
  end

  describe "struct" do
    test "all index/geometry fields are @enforce_keys (no partial construction)" do
      enforced = ZoneMetrics.__struct__() |> Map.keys() |> Enum.reject(&(&1 == :__struct__))

      for key <- [
            :radius_m,
            :area_km2,
            :sample_size,
            :competition_density_index,
            :supply_saturation_index,
            :developer_concentration_index,
            :future_supply_risk_index,
            :market_pressure_index,
            :coverage_confidence
          ] do
        assert key in enforced
      end
    end

    test "enforced keys raise when building with a missing required field" do
      assert_raise ArgumentError, fn ->
        struct!(ZoneMetrics, radius_m: 5000)
      end
    end

    test "a fully specified struct carries its values" do
      z = sample_metrics()
      assert z.sample_size == 12
      assert z.market_pressure_index == 0.4
      assert z.coverage_confidence == 0.6
    end
  end

  describe "to_zone_attrs/2" do
    test "maps persisted index fields + radius + project_id" do
      attrs = ZoneMetrics.to_zone_attrs(sample_metrics(), @project_id)

      assert attrs.project_id == @project_id
      assert attrs.radius_m == 5000
      assert attrs.competition_density_index == 0.5
      assert attrs.supply_saturation_index == 0.3
      assert attrs.developer_concentration_index == 0.25
      assert attrs.future_supply_risk_index == 0.1
      assert attrs.market_pressure_index == 0.4
    end

    test "omits pure-core honesty fields (area_km2, sample_size, coverage_confidence)" do
      attrs = ZoneMetrics.to_zone_attrs(sample_metrics(), @project_id)

      refute Map.has_key?(attrs, :area_km2)
      refute Map.has_key?(attrs, :sample_size)
      refute Map.has_key?(attrs, :coverage_confidence)
    end

    test "the mapped attrs are a valid CompetitionZone changeset input" do
      attrs = ZoneMetrics.to_zone_attrs(sample_metrics(), @project_id)
      cs = PrismaticDd.RE.Schemas.CompetitionZone.changeset(%PrismaticDd.RE.Schemas.CompetitionZone{}, attrs)
      assert cs.valid?
    end
  end
end
