defmodule PrismaticDd.RE.Schemas.ProjectLocationTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.ProjectLocation`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.ProjectLocation

  @project_id "77777777-7777-7777-7777-777777777777"

  describe "changeset/2 — validity" do
    test "valid with required project_id + WGS-84 coords" do
      cs =
        ProjectLocation.changeset(%ProjectLocation{}, %{
          project_id: @project_id,
          lat: 50.1337,
          lon: 14.6608,
          address: "Zeleneč",
          cadastral_unit: "Zeleneč 791385",
          district: "Praha-východ"
        })

      assert cs.valid?
    end

    test "missing project_id ⇒ invalid" do
      cs = ProjectLocation.changeset(%ProjectLocation{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :project_id)
    end

    test "out-of-range lon ⇒ invalid" do
      cs = ProjectLocation.changeset(%ProjectLocation{}, %{project_id: @project_id, lon: 200.0})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :lon)
    end

    test "out-of-range lat ⇒ invalid" do
      cs = ProjectLocation.changeset(%ProjectLocation{}, %{project_id: @project_id, lat: -100.0})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :lat)
    end
  end

  describe "introspection" do
    test "__schema__ source + fields" do
      assert ProjectLocation.__schema__(:source) == "re_project_locations"
      fields = ProjectLocation.__schema__(:fields)
      assert :lat in fields
      assert :lon in fields
      assert :cadastral_unit in fields
    end
  end
end
