defmodule PrismaticDd.Schemas.ScoreCardTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.ScoreCard

  describe "changeset/2" do
    test "valid with required fields" do
      attrs = %{decision_case_id: Ecto.UUID.generate(), engine_version: "1.0.0"}
      changeset = ScoreCard.changeset(%ScoreCard{}, attrs)
      assert changeset.valid?
    end

    test "invalid without decision_case_id" do
      attrs = %{engine_version: "1.0.0"}
      changeset = ScoreCard.changeset(%ScoreCard{}, attrs)
      refute changeset.valid?
    end

    test "invalid without engine_version" do
      attrs = %{decision_case_id: Ecto.UUID.generate()}
      changeset = ScoreCard.changeset(%ScoreCard{}, attrs)
      refute changeset.valid?
    end

    test "validates score ranges 0-100" do
      base = %{decision_case_id: Ecto.UUID.generate(), engine_version: "1.0.0"}

      for field <- [:legal_compliance_score, :financial_operational_score, :integrity_transparency_score, :evidence_completeness_score, :overall_score] do
        over = Map.put(base, field, 101)
        changeset = ScoreCard.changeset(%ScoreCard{}, over)
        refute changeset.valid?, "#{field} = 101 should be invalid"

        under = Map.put(base, field, -1)
        changeset = ScoreCard.changeset(%ScoreCard{}, under)
        refute changeset.valid?, "#{field} = -1 should be invalid"
      end
    end

    test "validates confidence bounds 0.0-1.0" do
      base = %{decision_case_id: Ecto.UUID.generate(), engine_version: "1.0.0"}

      over = Map.put(base, :confidence, 1.5)
      changeset = ScoreCard.changeset(%ScoreCard{}, over)
      refute changeset.valid?

      under = Map.put(base, :confidence, -0.1)
      changeset = ScoreCard.changeset(%ScoreCard{}, under)
      refute changeset.valid?
    end

    test "validates weights sum to 1.0" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        engine_version: "1.0.0",
        legal_weight: 0.5,
        financial_weight: 0.5,
        integrity_weight: 0.5,
        evidence_weight: 0.5
      }
      changeset = ScoreCard.changeset(%ScoreCard{}, attrs)
      refute changeset.valid?
    end

    test "accepts valid weights summing to 1.0" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        engine_version: "1.0.0",
        legal_weight: 0.4,
        financial_weight: 0.3,
        integrity_weight: 0.2,
        evidence_weight: 0.1
      }
      changeset = ScoreCard.changeset(%ScoreCard{}, attrs)
      assert changeset.valid?
    end

    test "accepts full scorecard with all fields" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        engine_version: "1.0.0",
        scoring_hash: "abc123",
        legal_compliance_score: 45,
        financial_operational_score: 30,
        integrity_transparency_score: 60,
        evidence_completeness_score: 50,
        overall_score: 46,
        confidence: 0.72,
        contradiction_index: 0.15,
        evidence_coverage: 0.83,
        dimension_details: %{"legal" => %{"score" => 45}},
        top_drivers: [%{"title" => "Lawsuit"}],
        missing_evidence: ["technical"],
        contradictions: []
      }
      changeset = ScoreCard.changeset(%ScoreCard{}, attrs)
      assert changeset.valid?
    end
  end
end
