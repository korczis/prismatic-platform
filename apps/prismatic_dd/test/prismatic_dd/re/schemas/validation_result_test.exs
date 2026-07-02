defmodule PrismaticDd.RE.Schemas.ValidationResultTest do
  @moduledoc """
  Changeset + schema-shape tests for `PrismaticDd.RE.Schemas.ValidationResult`.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.RE.Schemas.ValidationResult

  @assumption_id "88888888-8888-8888-8888-888888888888"

  describe "changeset/2 — validity" do
    test "valid with required assumption_id + status" do
      cs =
        ValidationResult.changeset(%ValidationResult{}, %{
          assumption_id: @assumption_id,
          status: :supported,
          rationale: "Median asking price within band.",
          confidence: 0.7
        })

      assert cs.valid?
    end

    test "missing required fields ⇒ invalid" do
      cs = ValidationResult.changeset(%ValidationResult{}, %{})
      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :assumption_id)
      assert Keyword.has_key?(cs.errors, :status)
    end

    test "confidence above 1.0 ⇒ invalid" do
      cs =
        ValidationResult.changeset(%ValidationResult{}, %{
          assumption_id: @assumption_id,
          status: :weak,
          confidence: 1.3
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :confidence)
    end

    test "unknown status ⇒ invalid" do
      cs =
        ValidationResult.changeset(%ValidationResult{}, %{
          assumption_id: @assumption_id,
          status: :maybe
        })

      refute cs.valid?
      assert Keyword.has_key?(cs.errors, :status)
    end
  end

  describe "introspection" do
    test "statuses/0 cover the verdict scale" do
      assert Enum.sort(ValidationResult.statuses()) ==
               Enum.sort([:verified, :supported, :weak, :unsupported, :contradicted])
    end

    test "__schema__ source + fields" do
      assert ValidationResult.__schema__(:source) == "re_validation_results"
      fields = ValidationResult.__schema__(:fields)
      assert :status in fields
      assert :rationale in fields
      assert :confidence in fields
    end
  end
end
