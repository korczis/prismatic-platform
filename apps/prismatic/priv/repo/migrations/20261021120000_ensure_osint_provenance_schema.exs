defmodule Prismatic.Repo.Migrations.EnsureOsintProvenanceSchema do
  @moduledoc """
  Repairs `osint_tool_runs`, `provenance_artifacts` and `provenance_assertions` on
  databases whose `schema_migrations` already records the five migrations that own
  them (`20260223120000`, `20260328110000`, `20260721090000`, `20260721090500`,
  `20260721091000`) but which lack some of their objects (#1938, #1902).

  Moving those five files onto the `Prismatic.Repo` path and making their DDL
  conditional repairs only a database that never recorded their versions.
  `Ecto.Migrator` picks pending migrations by version alone, so a database that
  records a version is never handed that file again. #1902 documents exactly that
  state in dev and test: `20260328110000` is recorded as applied, yet
  `osint_tool_runs.entity_id` and `dd_case_id` are absent, so every
  `PrismaticDd.OsintBridge` query and every `ToolRunStore` insert fails on
  `undefined_column`.

  This migration carries a new version, so it runs once on every database,
  including those. Every step is conditional and leaves an object that already
  exists untouched:

  - `create_if_not_exists` for the three tables (with every column the five
    migrations define) and for every index they create;
  - `add_if_not_exists` for the four columns the two `alter` migrations add
    (`entity_id`, `dd_case_id`, `artifact_id`, `content_hash`);
  - `osint_tool_runs_artifact_id_fkey` in a `DO` block guarded by `pg_constraint`,
    because PostgreSQL has no `ADD CONSTRAINT IF NOT EXISTS`. Its name and its
    `ON DELETE NO ACTION` behaviour match what
    `references(:provenance_artifacts, on_delete: :nothing)` produced. The guard
    also accepts an existing foreign key on `artifact_id` under another name, so
    no redundant second constraint is added. The constraint is validated: if
    `artifact_id` already holds values with no matching artifact, the migration
    fails loudly rather than leave the link unenforced.

  It does not rewrite the columns `create_osint_tool_runs` defines on an existing
  table: `tool_slug` is `NOT NULL` without a default, so adding it to a populated
  table would fail, and no recorded drift touches those columns.

  `down/0` is a no-op. The five earlier migrations own these objects and drop them
  on their own rollback; this one only fills gaps, and it cannot tell a gap it
  filled from an object that was already there.
  """

  use Ecto.Migration

  @fk_name :osint_tool_runs_artifact_id_fkey

  def up do
    ensure_provenance_artifacts()
    ensure_osint_tool_runs()
    ensure_provenance_assertions()
  end

  def down, do: :ok

  defp ensure_provenance_artifacts do
    create_if_not_exists table(:provenance_artifacts, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :content_hash, :string, size: 64, null: false
      add :raw_data, :map, null: false
      add :raw_headers, :map
      add :http_status, :integer
      add :source_url, :string, size: 2048
      add :request_fingerprint, :string, size: 64, null: false
      add :source_id, :string, null: false
      add :entity_ref, :string
      add :fetched_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create_if_not_exists unique_index(:provenance_artifacts, [:content_hash])
    create_if_not_exists index(:provenance_artifacts, [:source_id])
    create_if_not_exists index(:provenance_artifacts, [:request_fingerprint])
    create_if_not_exists index(:provenance_artifacts, [:fetched_at])
  end

  defp ensure_osint_tool_runs do
    create_if_not_exists table(:osint_tool_runs, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :tool_slug, :string, null: false
      add :tool_module, :string
      add :user_id, :string
      add :query, :text
      add :params, :map, default: %{}
      add :status, :string, null: false, default: "pending"
      add :result, :map
      add :error, :text
      add :started_at, :utc_datetime
      add :completed_at, :utc_datetime
      add :entity_id, :binary_id
      add :dd_case_id, :string, size: 256
      add :artifact_id, :binary_id, null: true
      add :content_hash, :string, size: 64, null: true

      timestamps()
    end

    alter table(:osint_tool_runs) do
      add_if_not_exists :entity_id, :binary_id
      add_if_not_exists :dd_case_id, :string, size: 256
      add_if_not_exists :artifact_id, :binary_id, null: true
      add_if_not_exists :content_hash, :string, size: 64, null: true
    end

    execute("""
    DO $$
    BEGIN
      -- Any foreign key from osint_tool_runs(artifact_id) to provenance_artifacts
      -- counts, whatever its name (a structure load may have named it differently).
      IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'osint_tool_runs'::regclass
          AND (
            conname = '#{@fk_name}'
            OR (
              contype = 'f'
              AND confrelid = 'provenance_artifacts'::regclass
              AND conkey = ARRAY[(
                SELECT attnum FROM pg_attribute
                WHERE attrelid = 'osint_tool_runs'::regclass AND attname = 'artifact_id'
              )]
            )
          )
      ) THEN
        ALTER TABLE osint_tool_runs
          ADD CONSTRAINT #{@fk_name}
          FOREIGN KEY (artifact_id) REFERENCES provenance_artifacts (id);
      END IF;
    END
    $$
    """)

    create_if_not_exists index(:osint_tool_runs, [:tool_slug])
    create_if_not_exists index(:osint_tool_runs, [:user_id])
    create_if_not_exists index(:osint_tool_runs, [:status])
    create_if_not_exists index(:osint_tool_runs, [:tool_slug, :user_id])
    create_if_not_exists index(:osint_tool_runs, [:inserted_at])
    create_if_not_exists index(:osint_tool_runs, [:entity_id])
    create_if_not_exists index(:osint_tool_runs, [:dd_case_id])
    create_if_not_exists index(:osint_tool_runs, [:entity_id, :tool_slug])
    create_if_not_exists index(:osint_tool_runs, [:artifact_id])
    create_if_not_exists index(:osint_tool_runs, [:content_hash])
  end

  defp ensure_provenance_assertions do
    create_if_not_exists table(:provenance_assertions, primary_key: false) do
      add :id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()")
      add :artifact_hash, :string, size: 64, null: false
      add :subject_entity_ref, :string, size: 512, null: false
      add :predicate, :string, null: false
      add :object, :map, null: false
      add :confidence, :float, null: false
      add :extractor, :string, null: false
      add :extracted_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create_if_not_exists index(:provenance_assertions, [:artifact_hash])
    create_if_not_exists index(:provenance_assertions, [:subject_entity_ref])
    create_if_not_exists index(:provenance_assertions, [:predicate])
    create_if_not_exists index(:provenance_assertions, [:extracted_at])
  end
end
