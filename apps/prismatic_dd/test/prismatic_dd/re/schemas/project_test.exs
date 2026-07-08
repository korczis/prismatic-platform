defmodule PrismaticDd.RE.Schemas.ProjectTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.Project`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.Project

  describe "changeset/2 — validity" do
    test "valid with required name" do
      cs =
        Project.changeset(%Project{}, %{
          name: "Nový Zeleneč",
          developer_name: "REDACTED",
          total_nsa_m2: Decimal.new("120000"),
          status: :selling
        })

      assert cs.valid?
    end

    test "missing name ⇒ invalid" do
      cs = Project.changeset(%Project{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :name)
    end

    test "empty name ⇒ invalid" do
      cs = Project.changeset(%Project{}, %{name: ""})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :name)
    end

    test "negative total_nsa_m2 ⇒ invalid" do
      cs = Project.changeset(%Project{}, %{name: "X", total_nsa_m2: Decimal.new("-1")})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :total_nsa_m2)
    end

    test "unknown status ⇒ invalid" do
      cs = Project.changeset(%Project{}, %{name: "X", status: :demolished})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :status)
    end

    test "status defaults to :planning" do
      assert %Project{}.status == :planning
    end
  end

  describe "introspection" do
    test "statuses/0 are the documented lifecycle states" do
      assert Enum.sort(Project.statuses()) ==
               Enum.sort([:planning, :active, :selling, :closed])
    end

    test "__schema__ source + fields + associations" do
      assert Project.__schema__(:source) == "re_projects"
      assert :name in Project.__schema__(:fields)
      assert :developments in Project.__schema__(:associations)
      assert :business_plans in Project.__schema__(:associations)
    end
  end
end
