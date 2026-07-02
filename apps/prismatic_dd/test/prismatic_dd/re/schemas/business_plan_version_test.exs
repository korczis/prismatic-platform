defmodule PrismaticDd.RE.Schemas.BusinessPlanVersionTest do
  @moduledoc """
  Changeset + schema-shape tests for
  `PrismaticDd.RE.Schemas.BusinessPlanVersion`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.BusinessPlanVersion

  @bp_id "44444444-4444-4444-4444-444444444444"

  describe "changeset/2 — validity" do
    test "valid with required business_plan_id + scenario" do
      cs =
        BusinessPlanVersion.changeset(%BusinessPlanVersion{}, %{
          business_plan_id: @bp_id,
          scenario: :base,
          version: "v3",
          gdv_anchor_czk: Decimal.new("5000000000")
        })

      assert cs.valid?
    end

    test "missing required fields ⇒ invalid" do
      cs = BusinessPlanVersion.changeset(%BusinessPlanVersion{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :business_plan_id)
      assert Keyword.has_key?(cs.errors, :scenario)
    end

    test "negative GDV anchor ⇒ invalid" do
      cs =
        BusinessPlanVersion.changeset(%BusinessPlanVersion{}, %{
          business_plan_id: @bp_id,
          scenario: :bear,
          gdv_anchor_czk: Decimal.new("-1")
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :gdv_anchor_czk)
    end

    test "unknown scenario ⇒ invalid" do
      cs =
        BusinessPlanVersion.changeset(%BusinessPlanVersion{}, %{
          business_plan_id: @bp_id,
          scenario: :stress
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :scenario)
    end
  end

  describe "introspection" do
    test "scenarios/0 are base/bear/bull" do
      assert Enum.sort(BusinessPlanVersion.scenarios()) == [:base, :bear, :bull]
    end

    test "__schema__ source + fields + assumptions association" do
      assert BusinessPlanVersion.__schema__(:source) == "re_business_plan_versions"
      assert :gdv_anchor_czk in BusinessPlanVersion.__schema__(:fields)
      assert :assumptions in BusinessPlanVersion.__schema__(:associations)
    end
  end
end
