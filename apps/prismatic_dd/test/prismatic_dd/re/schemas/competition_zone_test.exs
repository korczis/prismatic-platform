defmodule PrismaticDd.RE.Schemas.CompetitionZoneTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.CompetitionZone`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.CompetitionZone

  @project_id "55555555-5555-5555-5555-555555555555"

  describe "changeset/2 — validity" do
    test "valid with required project_id + in-range indices" do
      cs =
        CompetitionZone.changeset(%CompetitionZone{}, %{
          project_id: @project_id,
          radius_m: 5000,
          competition_density_index: 0.5,
          supply_saturation_index: 0.3,
          developer_concentration_index: 0.25,
          future_supply_risk_index: 0.1,
          market_pressure_index: 0.4
        })

      assert cs.valid?
    end

    test "missing project_id ⇒ invalid" do
      cs = CompetitionZone.changeset(%CompetitionZone{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :project_id)
    end

    test "index above 1.0 ⇒ invalid" do
      cs =
        CompetitionZone.changeset(%CompetitionZone{}, %{
          project_id: @project_id,
          market_pressure_index: 1.2
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :market_pressure_index)
    end

    test "negative radius ⇒ invalid" do
      cs = CompetitionZone.changeset(%CompetitionZone{}, %{project_id: @project_id, radius_m: -1})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :radius_m)
    end
  end

  describe "introspection" do
    test "__schema__ source + index fields" do
      assert CompetitionZone.__schema__(:source) == "re_competition_zones"
      fields = CompetitionZone.__schema__(:fields)
      assert :competition_density_index in fields
      assert :market_pressure_index in fields
      assert :radius_m in fields
    end
  end
end
