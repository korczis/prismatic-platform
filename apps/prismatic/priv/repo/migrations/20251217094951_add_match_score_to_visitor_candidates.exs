defmodule Prismatic.Repo.Migrations.AddMatchScoreToVisitorCandidates do
  use Ecto.Migration

  def change do
    alter table(:visitor_candidates) do
      add :match_score, :decimal, precision: 5, scale: 2, default: nil
    end

    # Add index for efficient sorting by match_score
    create index(:visitor_candidates, [:session_id, :match_score],
             name: :visitor_candidates_session_match_score_index,
             comment: "Index for sorting candidates by match score within a session"
           )

    # Also add index for high-scoring candidates across all sessions
    create index(:visitor_candidates, [:match_score],
             where: "match_score >= 0.5",
             name: :visitor_candidates_high_match_score_index,
             comment: "Partial index for high-scoring candidates"
           )
  end
end
