defmodule Prismatic.Repo.Migrations.FixCrisisFloatColumns do
  use Ecto.Migration

  @moduledoc """
  Aligns crisis table column types with their Ecto schema definitions.

  The crisis_exercises.score and crisis_exercises.trust_level columns were
  created as :integer but their Ecto schemas define them as :float. Similarly,
  crisis_decisions.score_impact and crisis_decisions.trust_delta were :integer
  but should be :float. This migration corrects the column types to match.
  """

  def up do
    # crisis_exercises: score and trust_level should be float
    alter table(:crisis_exercises) do
      modify :score, :float, null: false, default: 0.0
      modify :trust_level, :float, null: false, default: 50.0
    end

    # crisis_decisions: score_impact and trust_delta should be float
    alter table(:crisis_decisions) do
      modify :score_impact, :float, null: false, default: 0.0
      modify :trust_delta, :float, null: false, default: 0.0
    end

    # crisis_negotiations: relationship_score should be float
    alter table(:crisis_negotiations) do
      modify :relationship_score, :float, null: false, default: 50.0
    end
  end

  def down do
    alter table(:crisis_exercises) do
      modify :score, :integer, null: false, default: 0
      modify :trust_level, :integer, null: false, default: 50
    end

    alter table(:crisis_decisions) do
      modify :score_impact, :integer, null: false, default: 0
      modify :trust_delta, :integer, null: false, default: 0
    end

    alter table(:crisis_negotiations) do
      modify :relationship_score, :integer, null: false, default: 50
    end
  end
end
