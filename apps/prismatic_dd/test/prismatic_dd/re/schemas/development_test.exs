defmodule PrismaticDd.RE.Schemas.DevelopmentTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.Development`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.Development

  @project_id "66666666-6666-6666-6666-666666666666"

  describe "changeset/2 — validity" do
    test "valid with required project_id + product" do
      cs =
        Development.changeset(%Development{}, %{
          project_id: @project_id,
          product: :apartment,
          etapa: 1,
          nsa_m2: Decimal.new("12000")
        })

      assert cs.valid?
    end

    test "missing required fields ⇒ invalid" do
      cs = Development.changeset(%Development{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :project_id)
      assert Keyword.has_key?(cs.errors, :product)
    end

    test "negative NSA ⇒ invalid" do
      cs =
        Development.changeset(%Development{}, %{
          project_id: @project_id,
          product: :house,
          nsa_m2: Decimal.new("-5")
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :nsa_m2)
    end

    test "unknown product ⇒ invalid" do
      cs = Development.changeset(%Development{}, %{project_id: @project_id, product: :castle})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :product)
    end
  end

  describe "introspection" do
    test "products/0 covers the five product types" do
      assert Enum.sort(Development.products()) ==
               Enum.sort([:apartment, :house, :row_house, :cellar, :parking])
    end

    test "__schema__ source + fields" do
      assert Development.__schema__(:source) == "re_developments"
      fields = Development.__schema__(:fields)
      assert :etapa in fields
      assert :product in fields
      assert :nsa_m2 in fields
    end
  end
end
