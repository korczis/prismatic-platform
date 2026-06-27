defmodule PrismaticDd.RE.Schemas.BusinessPlanTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.BusinessPlan`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.BusinessPlan

  @project_id "22222222-2222-2222-2222-222222222222"

  describe "changeset/2 — validity" do
    test "valid with required project_id" do
      cs =
        BusinessPlan.changeset(%BusinessPlan{}, %{
          project_id: @project_id,
          source_doc_ref: "BP_v3.xlsx"
        })

      assert cs.valid?
    end

    test "missing project_id ⇒ invalid" do
      cs = BusinessPlan.changeset(%BusinessPlan{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :project_id)
    end

    test "source_doc_ref over 1024 chars ⇒ invalid" do
      cs =
        BusinessPlan.changeset(%BusinessPlan{}, %{
          project_id: @project_id,
          source_doc_ref: String.duplicate("x", 1025)
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :source_doc_ref)
    end
  end

  describe "introspection" do
    test "__schema__ source + fields + association" do
      assert BusinessPlan.__schema__(:source) == "re_business_plans"
      assert :source_doc_ref in BusinessPlan.__schema__(:fields)
      assert :versions in BusinessPlan.__schema__(:associations)
    end
  end
end
