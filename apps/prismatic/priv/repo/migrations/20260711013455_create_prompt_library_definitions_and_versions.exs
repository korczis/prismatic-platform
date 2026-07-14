defmodule Prismatic.Repo.Migrations.CreatePromptLibraryDefinitionsAndVersions do
  @moduledoc """
  Canonical Prompt Library — Phase 1 domain tables.

  Creates two NEW, distinctly-named tables that intentionally do NOT collide with
  any of the ~9 pre-existing overlapping prompt systems audited in
  `docs/architecture/prompt-library-current-state.md` (legacy tables `prompts`,
  `prompt_versions`, `prompt_runs`, `llm_prompts`, `llm_prompt_versions`,
  `prompt_queue` are deliberately left untouched — their consolidation is a later
  phase):

    * `prompt_library_definitions` — stable prompt identity + lifecycle metadata
    * `prompt_library_versions`     — immutable, content-hashed executable content

  Circular FK note: `versions.prompt_definition_id` references `definitions`, and
  `definitions.default_version_id` references `versions`. Both tables must exist
  before either FK can be created, so the `definitions -> versions` FK is added in
  a separate `alter/modify` step after both tables (and the versions unique index)
  exist. `modify ... from: :binary_id` keeps the migration reversible.

  Conventions match the house style (see 20260506100000_create_blackboard_tables):
  binary_id PKs with `gen_random_uuid()` default, `:utc_datetime_usec` timestamps,
  and `:map` (jsonb) columns with map defaults.
  """

  use Ecto.Migration

  def change do
    # --- prompt_library_definitions -----------------------------------------
    create table(:prompt_library_definitions, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :slug, :string, null: false
      add :name, :string, null: false
      add :description, :text
      add :category, :string, null: false
      add :tags, {:array, :string}, null: false, default: []
      add :status, :string, null: false, default: "draft"
      add :visibility, :string, null: false, default: "private"
      add :owner_id, :binary_id
      add :tenant_id, :string

      # Circular FK target added AFTER the versions table exists (see alter below).
      # Declared as a plain binary_id column here so the table can be created first.
      add :default_version_id, :binary_id

      timestamps(type: :utc_datetime_usec)
    end

    create constraint(
             :prompt_library_definitions,
             :prompt_library_definitions_status_check,
             check: "status IN ('draft','active','deprecated','archived')"
           )

    create constraint(
             :prompt_library_definitions,
             :prompt_library_definitions_visibility_check,
             check: "visibility IN ('private','workspace','platform')"
           )

    # Slug unique per tenant. (Two NULL-tenant rows are treated as distinct by
    # Postgres; the canonical context layer scopes writes by tenant.)
    create unique_index(:prompt_library_definitions, [:tenant_id, :slug],
             name: :prompt_library_definitions_tenant_slug_index
           )

    create index(:prompt_library_definitions, [:status])
    create index(:prompt_library_definitions, [:category])

    # --- prompt_library_versions --------------------------------------------
    create table(:prompt_library_versions, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")

      add :prompt_definition_id,
          references(:prompt_library_definitions, type: :binary_id, on_delete: :delete_all),
          null: false

      add :version, :string, null: false
      add :schema_version, :integer, null: false, default: 1
      add :system_template, :text
      add :developer_template, :text
      add :user_template, :text, null: false
      add :assistant_prefill_template, :text
      add :variable_schema, :map, null: false, default: %{}
      add :defaults, :map, null: false, default: %{}
      add :execution_defaults, :map, null: false, default: %{}
      add :output_contract, :map
      add :examples, {:array, :map}, null: false, default: []
      add :changelog, :text

      # Required only once published — enforced in the changeset, not the DB,
      # because drafts legitimately have no hash yet.
      add :content_hash, :string

      add :state, :string, null: false, default: "draft"
      add :published_at, :utc_datetime_usec
      add :published_by, :string

      # Versions are immutable once published: track inserted_at only, no updated_at.
      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create constraint(
             :prompt_library_versions,
             :prompt_library_versions_state_check,
             check: "state IN ('draft','published','superseded')"
           )

    create unique_index(:prompt_library_versions, [:prompt_definition_id, :version],
             name: :prompt_library_versions_definition_version_index
           )

    create index(:prompt_library_versions, [:prompt_definition_id, :state])

    # --- circular FK: definitions.default_version_id -> versions.id ----------
    alter table(:prompt_library_definitions) do
      modify :default_version_id,
             references(:prompt_library_versions, type: :binary_id, on_delete: :nilify_all),
             from: :binary_id
    end
  end
end
