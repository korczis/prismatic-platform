defmodule Prismatic.Repo.Migrations.CreateReferenceTopology do
  @moduledoc """
  Canonical platform-wide reference graph: nodes (documents, modules, routes,
  commands, agents, workflows, policies, tests, issues, decisions, ...),
  typed bidirectional edges between them, and aliases for stable resolution
  across renames/moves.

  Separate from `evidence_nodes`/`evidence_relations` (OSINT chain-of-custody,
  tenant/investigation-scoped, append-only vault-backed) — this is a plain
  platform-scoped reference index, not evidence.
  """

  use Ecto.Migration

  def change do
    create table(:reference_nodes, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :canonical_id, :string, null: false
      add :kind, :string, null: false
      add :title, :string, null: false
      add :summary, :text
      add :scope, :string, null: false, default: "global"
      add :owner, :string
      add :status, :string, null: false, default: "active"
      add :version, :integer, null: false, default: 1
      add :source_path, :string
      add :content_hash, :string
      add :metadata, :map, default: %{}
      add :provenance, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:reference_nodes, [:canonical_id])
    create index(:reference_nodes, [:kind])
    create index(:reference_nodes, [:scope])
    create index(:reference_nodes, [:status])
    create index(:reference_nodes, [:source_path])

    create table(:reference_aliases, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :alias, :string, null: false
      add :scope, :string, null: false, default: "global"

      add :node_id, references(:reference_nodes, type: :binary_id, on_delete: :delete_all),
        null: false

      timestamps(type: :utc_datetime_usec)
    end

    # Enforces: "aliases cannot resolve to multiple active nodes in one scope".
    create unique_index(:reference_aliases, [:alias, :scope])
    create index(:reference_aliases, [:node_id])

    create table(:reference_edges, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :edge_type, :string, null: false
      add :inverse_edge_type, :string, null: false
      add :direction, :string, null: false, default: "forward"
      add :status, :string, null: false, default: "active"
      add :label, :string
      add :description, :text
      add :scope, :string, null: false, default: "global"
      add :confidence, :float, default: 1.0
      add :provenance, :map, default: %{}
      add :metadata, :map, default: %{}
      add :valid_from, :utc_datetime_usec
      add :valid_to, :utc_datetime_usec
      add :created_by, :string
      add :source_commit, :string
      add :target_commit, :string

      add :source_id, references(:reference_nodes, type: :binary_id, on_delete: :delete_all),
        null: false

      add :target_id, references(:reference_nodes, type: :binary_id, on_delete: :delete_all),
        null: false

      timestamps(type: :utc_datetime_usec)
    end

    create index(:reference_edges, [:source_id])
    create index(:reference_edges, [:target_id])
    create index(:reference_edges, [:edge_type])
    create index(:reference_edges, [:status])

    # A canonical edge is authored once; its exact duplicate (same source,
    # target, type) must not be re-authored — that's what "single source of
    # truth, backlinks are derived" means in practice.
    create unique_index(:reference_edges, [:source_id, :target_id, :edge_type],
             name: :reference_edges_unique_canonical_edge
           )
  end
end
