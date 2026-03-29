defmodule PrismaticDd.Schemas.RecommendationTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.Recommendation

  describe "changeset/2" do
    test "valid with required fields" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        verdict: "proceed",
        confidence: 0.85,
        summary: "Recommendation: Proceed. Low risk across all dimensions."
      }
      changeset = Recommendation.changeset(%Recommendation{}, attrs)
      assert changeset.valid?
    end

    test "invalid without verdict" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        confidence: 0.85,
        summary: "Test summary text for validation."
      }
      changeset = Recommendation.changeset(%Recommendation{}, attrs)
      refute changeset.valid?
    end

    test "validates verdict inclusion" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        verdict: "invalid_verdict",
        confidence: 0.5,
        summary: "Test summary text for validation."
      }
      changeset = Recommendation.changeset(%Recommendation{}, attrs)
      refute changeset.valid?
    end

    test "validates risk_level inclusion" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        verdict: "proceed",
        confidence: 0.5,
        summary: "Test summary text for validation.",
        risk_level: "invalid_level"
      }
      changeset = Recommendation.changeset(%Recommendation{}, attrs)
      refute changeset.valid?
    end

    test "validates confidence bounds" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        verdict: "proceed",
        confidence: 1.5,
        summary: "Test summary text for validation."
      }
      changeset = Recommendation.changeset(%Recommendation{}, attrs)
      refute changeset.valid?
    end

    test "validates summary minimum length" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        verdict: "proceed",
        confidence: 0.5,
        summary: "Short"
      }
      changeset = Recommendation.changeset(%Recommendation{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid verdicts" do
      for verdict <- Recommendation.verdicts() do
        attrs = %{
          decision_case_id: Ecto.UUID.generate(),
          verdict: verdict,
          confidence: 0.5,
          summary: "Test recommendation summary text."
        }
        changeset = Recommendation.changeset(%Recommendation{}, attrs)
        assert changeset.valid?, "Verdict '#{verdict}' should be valid"
      end
    end
  end

  describe "verdict_label/1" do
    test "returns human-readable labels" do
      assert Recommendation.verdict_label("proceed") == "Proceed"
      assert Recommendation.verdict_label("proceed_with_conditions") == "Proceed with Conditions"
      assert Recommendation.verdict_label("caution") == "Caution"
      assert Recommendation.verdict_label("halt") == "Halt"
    end

    test "capitalizes unknown verdicts" do
      assert Recommendation.verdict_label("unknown") == "Unknown"
    end
  end
end
