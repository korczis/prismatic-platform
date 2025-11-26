defmodule Prismatic.Repo.Migrations.CreateArtifactStorage do
  @moduledoc """
  Create artifact_storage table for persistent storage of Job and IR execution artifacts.

  Provides comprehensive artifact tracking with:
  - Job/Session/Case/Run linkage
  - SHA256 checksum for deduplication
  - JSONB data storage with GIN indexing
  - Multi-backend support (database, S3, filesystem)
  - Tagging and metadata for flexible querying
  """
  use Ecto.Migration

  def change do
    create table(:artifact_storage, primary_key: false) do
      # Primary key
      add :id, :binary_id, primary_key: true, null: false

      # Core linkage - every artifact links to a job and session
      add :job_id, :binary_id, null: false
      add :session_id, :binary_id, null: false

      # Investigation linkage (optional - only for investigation workflows)
      add :case_id, :binary_id, null: true
      add :run_id, :binary_id, null: true

      # Sequencing and ordering
      add :seq, :integer, null: false, comment: "Artifact sequence within job"

      # Artifact type and classification
      add :type, :string,
        null: false,
        comment: "ir_result, pvm_output, agent_output, intermediate"

      # Data storage
      add :data, :map, null: false, comment: "Artifact data as JSONB"
      add :metadata, :map, null: false, default: %{}, comment: "Additional metadata"

      # Versioning and integrity
      add :version, :integer, null: false, default: 1
      add :checksum, :string, size: 64, null: false, comment: "SHA256 checksum for deduplication"
      add :size_bytes, :integer, null: false

      # Multi-backend storage support
      add :storage_backend, :string,
        null: false,
        default: "database",
        comment: "database, s3, filesystem"

      add :storage_path, :text, null: true, comment: "Path for non-database backends"

      # Audit trail
      add :created_by, :string, null: true, comment: "User or agent ID"
      add :tags, {:array, :string}, default: [], comment: "Categorization tags"

      timestamps(type: :utc_datetime)
    end

    # Performance indexes
    create index(:artifact_storage, [:session_id, :seq],
             name: :artifact_storage_session_id_seq_index,
             comment: "Fast retrieval of session artifacts in order"
           )

    create index(:artifact_storage, [:job_id, :seq],
             name: :artifact_storage_job_id_seq_index,
             comment: "Fast retrieval of job artifacts in order"
           )

    # Investigation-specific indexes (partial - only for investigation artifacts)
    create index(:artifact_storage, [:case_id, :inserted_at],
             where: "case_id IS NOT NULL",
             name: :artifact_storage_case_id_inserted_at_index,
             comment: "Fast retrieval of case artifacts chronologically"
           )

    create index(:artifact_storage, [:run_id, :type, :inserted_at],
             where: "run_id IS NOT NULL",
             name: :artifact_storage_run_id_type_inserted_at_index,
             comment: "Fast retrieval of run artifacts by type"
           )

    # Deduplication index
    create unique_index(:artifact_storage, [:checksum],
             name: :artifact_storage_checksum_index,
             comment: "Enforce checksum uniqueness for deduplication"
           )

    # Query optimization indexes
    create index(:artifact_storage, [:type],
             name: :artifact_storage_type_index,
             comment: "Filter by artifact type"
           )

    create index(:artifact_storage, [:tags],
             using: "GIN",
             name: :artifact_storage_tags_index,
             comment: "Fast tag-based filtering"
           )

    # Data constraints
    create constraint(:artifact_storage, :seq_positive,
             check: "seq > 0",
             comment: "Sequence must be positive"
           )

    create constraint(:artifact_storage, :size_bytes_non_negative,
             check: "size_bytes >= 0",
             comment: "Size cannot be negative"
           )
  end
end
