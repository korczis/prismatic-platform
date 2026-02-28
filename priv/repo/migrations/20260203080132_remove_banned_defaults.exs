defmodule Prismatic.Repo.Migrations.RemoveBannedDefaults do
  use Ecto.Migration

  @moduledoc """
  Remove banned defaults from database columns.
  P0-2 fix: Drop defaults for status="pending" and confidence=1.0
  as per NO MERCY, NO DOUBTS doctrine.
  """

  def up do
    # Investigation phases - remove status default
    alter table(:investigation_phases) do
      modify :status, :string, default: nil
    end

    # Investigation graph nodes - remove confidence_score default
    alter table(:investigation_graph_nodes) do
      modify :confidence_score, :float, default: nil
    end

    # Investigation graph edges - remove defaults
    alter table(:investigation_graph_edges) do
      modify :relationship_strength, :float, default: nil
      modify :confidence_score, :float, default: nil
    end

    # Visitor sessions - remove enrichment_status default
    alter table(:visitor_sessions) do
      modify :enrichment_status, :string, default: nil
    end

    # Visitor enrichments - remove defaults
    alter table(:visitor_enrichments) do
      modify :enrichment_status, :string, default: nil
      modify :confidence_score, :float, default: nil
    end
  end

  def down do
    # Restore defaults if rolling back (not recommended)
    alter table(:investigation_phases) do
      modify :status, :string, default: "pending"
    end

    alter table(:investigation_graph_nodes) do
      modify :confidence_score, :float, default: 1.0
    end

    alter table(:investigation_graph_edges) do
      modify :relationship_strength, :float, default: 1.0
      modify :confidence_score, :float, default: 1.0
    end

    alter table(:visitor_sessions) do
      modify :enrichment_status, :string, default: "pending"
    end

    alter table(:visitor_enrichments) do
      modify :enrichment_status, :string, default: "pending"
      modify :confidence_score, :float, default: 0.0
    end
  end
end