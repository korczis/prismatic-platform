defmodule PrismaticDd.RE.Schemas.BusinessPlanAssumptionTest do
  @moduledoc """
  Changeset + schema-shape tests for
  `PrismaticDd.RE.Schemas.BusinessPlanAssumption`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.BusinessPlanAssumption

  @bpv_id "33333333-3333-3333-3333-333333333333"

  describe "changeset/2 — validity" do
    test "valid with required fields + scores in range" do
      cs =
        BusinessPlanAssumption.changeset(%BusinessPlanAssumption{}, %{
          business_plan_version_id: @bpv_id,
          category: :pricing,
          label: "Apartment price",
          scenario: :base,
          value: Decimal.new("140000"),
          unit: "CZK/m2",
          confidence_score: 0.8
        })

      assert cs.valid?
    end

    test "missing required fields ⇒ invalid" do
      cs = BusinessPlanAssumption.changeset(%BusinessPlanAssumption{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :business_plan_version_id)
      assert Keyword.has_key?(cs.errors, :category)
      assert Keyword.has_key?(cs.errors, :label)
      assert Keyword.has_key?(cs.errors, :scenario)
    end

    test "score above 1.0 ⇒ invalid" do
      cs =
        BusinessPlanAssumption.changeset(%BusinessPlanAssumption{}, %{
          business_plan_version_id: @bpv_id,
          category: :pricing,
          label: "X",
          scenario: :base,
          confidence_score: 1.5
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :confidence_score)
    end

    test "empty label ⇒ invalid" do
      cs =
        BusinessPlanAssumption.changeset(%BusinessPlanAssumption{}, %{
          business_plan_version_id: @bpv_id,
          category: :pricing,
          label: "",
          scenario: :base
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :label)
    end

    test "status defaults to :unsupported (fail-closed)" do
      assert %BusinessPlanAssumption{}.status == :unsupported
    end
  end

  describe "introspection" do
    test "categories/0 + statuses/0" do
      assert :pricing in BusinessPlanAssumption.categories()
      assert :velocity in BusinessPlanAssumption.categories()
      assert :contradicted in BusinessPlanAssumption.statuses()
      assert :verified in BusinessPlanAssumption.statuses()
    end

    test "__schema__ source + fields" do
      assert BusinessPlanAssumption.__schema__(:source) == "re_business_plan_assumptions"
      fields = BusinessPlanAssumption.__schema__(:fields)
      assert :category in fields
      assert :evidence_score in fields
      assert :business_plan_version_id in fields
    end
  end
end
