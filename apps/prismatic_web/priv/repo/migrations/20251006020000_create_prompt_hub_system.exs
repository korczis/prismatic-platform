defmodule PrismaticWeb.Repo.Migrations.CreatePromptHubSystem do
  @moduledoc false
  use Ecto.Migration

  def change do
    # Create prompts table - main prompt storage with versioning
    create_if_not_exists table(:prompts, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Core identification
      add(:slug, :string, null: false)
      add(:title, :string, null: false)
      add(:description, :text)

      # Content and metadata
      add(:body, :text, null: false)
      add(:tags, {:array, :string}, default: [])
      # Extracted {{VARIABLE}} definitions
      add(:variables, :map, default: %{})

      # Status and versioning
      add(:draft, :boolean, default: true, null: false)
      add(:version, :integer, default: 1, null: false)
      # eex, liquid, mustache, etc.
      add(:engine, :string, default: "eex", null: false)

      # Ownership and audit
      add(:created_by, :string)
      add(:updated_by, :string)

      timestamps(type: :utc_datetime_usec)
    end

    # Create prompt_versions table - immutable snapshots on publish
    create_if_not_exists table(:prompt_versions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:prompt_id, references(:prompts, type: :binary_id, on_delete: :delete_all), null: false)

      # Version metadata
      # semver: 1.0.0, 1.1.0, etc.
      add(:version_number, :string, null: false)
      add(:title, :string, null: false)
      add(:description, :text)
      add(:body, :text, null: false)
      add(:tags, {:array, :string}, default: [])
      add(:variables, :map, default: %{})
      add(:engine, :string, null: false)

      # Snapshot metadata
      add(:published_by, :string)
      add(:change_summary, :text)
      add(:checksum, :string, null: false)

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # Create prompt_runs table - execution tracking
    create_if_not_exists table(:prompt_runs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:prompt_id, references(:prompts, type: :binary_id, on_delete: :nilify_all))

      # Execution context
      # agent, user, system, api
      add(:executor_type, :string, null: false)
      # agent_id, user_id, system_name, api_key_id
      add(:executor_ref, :string)
      # Variables passed for rendering
      add(:vars, :map, default: %{})
      # Final rendered prompt
      add(:rendered_content, :text)

      # Execution results
      # pending, running, completed, failed, cancelled
      add(:status, :string, null: false)
      add(:started_at, :utc_datetime_usec)
      add(:completed_at, :utc_datetime_usec)
      add(:duration_ms, :integer)

      # Usage metrics
      # tokens, cost, model info, etc.
      add(:usage, :map, default: %{})
      # LLM response or execution result
      add(:output, :text)
      add(:error_message, :text)

      # Metadata
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    # Create prompt_collections table - organization and grouping
    create_if_not_exists table(:prompt_collections, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Collection metadata
      add(:name, :string, null: false)
      add(:description, :text)
      add(:slug, :string, null: false)
      add(:tags, {:array, :string}, default: [])

      # Organization
      add(:parent_id, references(:prompt_collections, type: :binary_id, on_delete: :nilify_all))
      add(:sort_order, :integer, default: 0)

      # Access control
      # private, public, shared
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
    create_if_not_exists(unique_index(:prompts, [:slug]))
    create_if_not_exists(index(:prompts, [:draft]))
    create_if_not_exists(index(:prompts, [:version]))
    create_if_not_exists(index(:prompts, [:created_by]))
    create_if_not_exists(index(:prompts, [:updated_by]))
    create_if_not_exists(index(:prompts, [:inserted_at]))
    create_if_not_exists(index(:prompts, [:tags], using: :gin))
    create_if_not_exists(index(:prompts, [:engine]))

    # Indexes for prompt_versions table
    create_if_not_exists(unique_index(:prompt_versions, [:prompt_id, :version_number]))
    create_if_not_exists(index(:prompt_versions, [:prompt_id]))
    create_if_not_exists(index(:prompt_versions, [:version_number]))
    create_if_not_exists(index(:prompt_versions, [:published_by]))
    create_if_not_exists(index(:prompt_versions, [:inserted_at]))
    create_if_not_exists(index(:prompt_versions, [:checksum]))
    create_if_not_exists(index(:prompt_versions, [:tags], using: :gin))

    # Indexes for prompt_runs table
    create_if_not_exists(index(:prompt_runs, [:prompt_id]))
    create_if_not_exists(index(:prompt_runs, [:executor_type]))
    create_if_not_exists(index(:prompt_runs, [:executor_ref]))
    create_if_not_exists(index(:prompt_runs, [:status]))
    create_if_not_exists(index(:prompt_runs, [:started_at]))
    create_if_not_exists(index(:prompt_runs, [:completed_at]))
    create_if_not_exists(index(:prompt_runs, [:inserted_at]))
    create_if_not_exists(index(:prompt_runs, [:executor_type, :executor_ref]))
    create_if_not_exists(index(:prompt_runs, [:status, :inserted_at]))

    # Indexes for prompt_collections table
    create_if_not_exists(unique_index(:prompt_collections, [:slug]))
    create_if_not_exists(index(:prompt_collections, [:parent_id]))
    create_if_not_exists(index(:prompt_collections, [:visibility]))
    create_if_not_exists(index(:prompt_collections, [:created_by]))
    create_if_not_exists(index(:prompt_collections, [:sort_order]))
    create_if_not_exists(index(:prompt_collections, [:tags], using: :gin))

    # Indexes for prompt_collection_memberships table
    create_if_not_exists(unique_index(:prompt_collection_memberships, [:prompt_id, :collection_id]))
    create_if_not_exists(index(:prompt_collection_memberships, [:prompt_id]))
    create_if_not_exists(index(:prompt_collection_memberships, [:collection_id]))
    create_if_not_exists(index(:prompt_collection_memberships, [:sort_order]))
  end
end
