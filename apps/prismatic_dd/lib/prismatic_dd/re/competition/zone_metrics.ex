defmodule PrismaticDd.RE.Competition.ZoneMetrics do
  @moduledoc """
  Result struct for one competition catchment zone (Phase 5).

  Carries the five reproducible indices (all `[0.0, 1.0]`) plus the geometry and
  the fail-closed honesty fields (`sample_size`, `coverage_confidence`) that
  guard against presenting a confident index off a tiny sample.

  This is a plain struct, not an Ecto schema — it is the pure-core output of
  `PrismaticDd.RE.Competition.analyze_zones/2`. `to_zone_attrs/2` maps it onto
  the persisted `re_competition_zones` schema fields.
  """

  alias __MODULE__

  @enforce_keys [
    :radius_m,
    :area_km2,
    :sample_size,
    :competition_density_index,
    :supply_saturation_index,
    :developer_concentration_index,
    :future_supply_risk_index,
    :market_pressure_index,
    :coverage_confidence
  ]

  defstruct radius_m: nil,
            area_km2: nil,
            sample_size: 0,
            competition_density_index: 0.0,
            supply_saturation_index: 0.0,
            developer_concentration_index: 0.0,
            future_supply_risk_index: 0.0,
            market_pressure_index: 0.0,
            coverage_confidence: 0.0

  @type t :: %ZoneMetrics{
          radius_m: pos_integer(),
          area_km2: float(),
          sample_size: non_neg_integer(),
          competition_density_index: float(),
          supply_saturation_index: float(),
          developer_concentration_index: float(),
          future_supply_risk_index: float(),
          market_pressure_index: float(),
          coverage_confidence: float()
        }

  @doc """
  Map this struct onto attributes for the `re_competition_zones` schema.

  `area_km2`, `sample_size`, and `coverage_confidence` are pure-core honesty
  fields not stored on the schema; they are intentionally omitted here. Only the
  persisted index fields + `radius_m` + `project_id` are returned.
  """
  @spec to_zone_attrs(t(), Ecto.UUID.t()) :: map()
  def to_zone_attrs(%ZoneMetrics{} = z, project_id) do
    %{
      project_id: project_id,
      radius_m: z.radius_m,
      competition_density_index: z.competition_density_index,
      supply_saturation_index: z.supply_saturation_index,
      developer_concentration_index: z.developer_concentration_index,
      future_supply_risk_index: z.future_supply_risk_index,
      market_pressure_index: z.market_pressure_index
    }
  end
end
