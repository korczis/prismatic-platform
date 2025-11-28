defmodule PrismaticWeb.Repo.Migrations.CreatePromptHubSystem do
  @moduledoc """
  Creates prompt hub system tables.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have these tables
  with a different schema.
  """
  use Ecto.Migration

  def change do
    # Create prompts table - main prompt storage with versioning
    create_if_not_exists table(:prompts, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:slug, :string, null: false)
      add(:title, :string, null: false)
      add(:description, :text)
      add(:body, :text, null: false)
      add(:tags, {:array, :string}, default: [])
      add(:variables, :map, default: %{})
      add(:draft, :boolean, default: true, null: false)
      add(:version, :integer, default: 1, null: false)
      add(:engine, :string, default: "eex", null: false)
      add(:created_by, :string)
      add(:updated_by, :string)

      timestamps(type: :utc_datetime_usec)
    end

    # Create prompt_versions table - immutable snapshots on publish
    create_if_not_exists table(:prompt_versions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:prompt_id, references(:prompts, type: :binary_id, on_delete: :delete_all), null: false)
      add(:version_number, :string, null: false)
      add(:title, :string, null: false)
      add(:description, :text)
      add(:body, :text, null: false)
      add(:tags, {:array, :string}, default: [])
      add(:variables, :map, default: %{})
      add(:engine, :string, null: false)
      add(:published_by, :string)
      add(:change_summary, :text)
      add(:checksum, :string, null: false)

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # Create prompt_runs table - execution tracking
    create_if_not_exists table(:prompt_runs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:prompt_id, references(:prompts, type: :binary_id, on_delete: :nilify_all))
      add(:executor_type, :string, null: false)
      add(:executor_ref, :string)
      add(:vars, :map, default: %{})
      add(:rendered_content, :text)
      add(:status, :string, null: false)
      add(:started_at, :utc_datetime_usec)
      add(:completed_at, :utc_datetime_usec)
      add(:duration_ms, :integer)
      add(:usage, :map, default: %{})
      add(:output, :text)
      add(:error_message, :text)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    # Create prompt_collections table - organization and grouping
    create_if_not_exists table(:prompt_collections, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:description, :text)
      add(:slug, :string, null: false)
      add(:tags, {:array, :string}, default: [])
      add(:parent_id, references(:prompt_collections, type: :binary_id, on_delete: :nilify_all))
      add(:sort_order, :integer, default: 0)
      add(:visibility, :string, default: "private", null: false)
      add(:created_by, :string)
      add(:updated_by, :string)

      timestamps(type: :utc_datetime_usec)
    end

    # Create junction table for prompts <-> collections many-to-many
    create_if_not_exists table(:prompt_collection_memberships, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:prompt_id, references(:prompts, type: :binary_id, on_delete: :delete_all), null: false)
      add(:collection_id, references(:prompt_collections, type: :binary_id, on_delete: :delete_all), null: false)
      add(:sort_order, :integer, default: 0)

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # Indexes for prompts table
    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS prompts_slug_index ON prompts (slug); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompts_draft_index ON prompts (draft); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompts_version_index ON prompts (version); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompts_created_by_index ON prompts (created_by); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompts_updated_by_index ON prompts (updated_by); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompts_inserted_at_index ON prompts (inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompts_tags_index ON prompts USING gin (tags); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompts_engine_index ON prompts (engine); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Indexes for prompt_versions table
    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS prompt_versions_prompt_id_version_number_index ON prompt_versions (prompt_id, version_number); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_versions_prompt_id_index ON prompt_versions (prompt_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_versions_version_number_index ON prompt_versions (version_number); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_versions_published_by_index ON prompt_versions (published_by); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_versions_inserted_at_index ON prompt_versions (inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_versions_checksum_index ON prompt_versions (checksum); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_versions_tags_index ON prompt_versions USING gin (tags); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Indexes for prompt_runs table
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_runs_prompt_id_index ON prompt_runs (prompt_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_runs_executor_type_index ON prompt_runs (executor_type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_runs_executor_ref_index ON prompt_runs (executor_ref); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_runs_status_index ON prompt_runs (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_runs_started_at_index ON prompt_runs (started_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_runs_completed_at_index ON prompt_runs (completed_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_runs_inserted_at_index ON prompt_runs (inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_runs_executor_type_executor_ref_index ON prompt_runs (executor_type, executor_ref); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_runs_status_inserted_at_index ON prompt_runs (status, inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Indexes for prompt_collections table
    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS prompt_collections_slug_index ON prompt_collections (slug); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_collections_parent_id_index ON prompt_collections (parent_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_collections_visibility_index ON prompt_collections (visibility); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_collections_created_by_index ON prompt_collections (created_by); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_collections_sort_order_index ON prompt_collections (sort_order); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_collections_tags_index ON prompt_collections USING gin (tags); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Indexes for prompt_collection_memberships table
    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS prompt_collection_memberships_prompt_id_collection_id_index ON prompt_collection_memberships (prompt_id, collection_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_collection_memberships_prompt_id_index ON prompt_collection_memberships (prompt_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_collection_memberships_collection_id_index ON prompt_collection_memberships (collection_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS prompt_collection_memberships_sort_order_index ON prompt_collection_memberships (sort_order); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )
  end
end
