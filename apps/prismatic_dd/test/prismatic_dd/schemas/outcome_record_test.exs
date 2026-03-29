defmodule PrismaticDd.Schemas.OutcomeRecordTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.OutcomeRecord

  describe "changeset/2" do
    test "valid with required fields" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        decision_taken: "accepted"
      }
      changeset = OutcomeRecord.changeset(%OutcomeRecord{}, attrs)
      assert changeset.valid?
    end

    test "invalid without decision_case_id" do
      attrs = %{decision_taken: "accepted"}
      changeset = OutcomeRecord.changeset(%OutcomeRecord{}, attrs)
      refute changeset.valid?
    end

    test "invalid without decision_taken" do
      attrs = %{decision_case_id: Ecto.UUID.generate()}
      changeset = OutcomeRecord.changeset(%OutcomeRecord{}, attrs)
      refute changeset.valid?
    end

    test "validates decision_taken inclusion" do
      attrs = %{decision_case_id: Ecto.UUID.generate(), decision_taken: "invalid"}
      changeset = OutcomeRecord.changeset(%OutcomeRecord{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid decision_taken values" do
      for dt <- OutcomeRecord.decisions_taken() do
        attrs = %{decision_case_id: Ecto.UUID.generate(), decision_taken: dt}
        changeset = OutcomeRecord.changeset(%OutcomeRecord{}, attrs)
        assert changeset.valid?, "decision_taken '#{dt}' should be valid"
      end
    end

    test "validates actual_outcome inclusion" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        decision_taken: "accepted",
        actual_outcome: "invalid"
      }
      changeset = OutcomeRecord.changeset(%OutcomeRecord{}, attrs)
      refute changeset.valid?
    end

    test "validates correctness inclusion" do
      attrs = %{
        decision_case_id: Ecto.UUID.generate(),
        decision_taken: "accepted",
        correctness: "invalid"
      }
      changeset = OutcomeRecord.changeset(%OutcomeRecord{}, attrs)
      refute changeset.valid?
    end

    test "accepts all valid correctness values" do
      for c <- OutcomeRecord.correctness_values() do
        attrs = %{
          decision_case_id: Ecto.UUID.generate(),
          decision_taken: "accepted",
          correctness: c
        }
        changeset = OutcomeRecord.changeset(%OutcomeRecord{}, attrs)
        assert changeset.valid?, "correctness '#{c}' should be valid"
      end
    end
  end

  describe "outcome_changeset/2" do
    test "updates outcome fields" do
      record = %OutcomeRecord{
        decision_case_id: Ecto.UUID.generate(),
        decision_taken: "accepted"
      }

      changeset = OutcomeRecord.outcome_changeset(record, %{
        actual_outcome: "positive",
        correctness: "correct",
        outcome_date: ~D[2026-06-15],
        hindsight_notes: "Investment performing well"
      })

      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :actual_outcome) == "positive"
      assert Ecto.Changeset.get_change(changeset, :correctness) == "correct"
    end

    test "rejects invalid actual_outcome" do
      record = %OutcomeRecord{decision_case_id: Ecto.UUID.generate(), decision_taken: "accepted"}
      changeset = OutcomeRecord.outcome_changeset(record, %{actual_outcome: "invalid"})
      refute changeset.valid?
    end
  end
end
