defmodule Prismatic.Repo.Migrations.CreateDdFortress do
  @moduledoc """
  Creates the DD (Due Diligence) fortress tables in PostgreSQL.

  PostgreSQL is the single source of truth for all DD data.
  KuzuDB can be reconstructed from these tables at any time.

  Tables:
  - dd_load_runs: Tracks each fetch/load cycle
  - dd_fetch_records: Raw data fetched from OSINT sources (Client output)
  - dd_entities: Normalized entities (Loader output)
  - dd_relationships: Entity-to-entity relationships
  - dd_entity_attributes: Flexible key-value attributes per entity
  - dd_cases: Investigation case management
  """

  use Ecto.Migration

  def up do
    # -------------------------------------------------------
    # dd_load_runs - tracks each fetch/load cycle
    # -------------------------------------------------------
    create table(:dd_load_runs, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :source_group, :string, null: false
      add :phase, :string, null: false, default: "full"
      add :status, :string, null: false, default: "pending"
      add :fetch_version, :integer, null: false, default: 1
      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec
      add :stats, :map, default: %{}
      add :error, :text

      timestamps(type: :utc_datetime_usec)
    end

    create index(:dd_load_runs, [:source_group])
    create index(:dd_load_runs, [:status])
    create index(:dd_load_runs, [:source_group, :fetch_version])

    # -------------------------------------------------------
    # dd_fetch_records - raw data from OSINT sources (Client)
    # -------------------------------------------------------
    create table(:dd_fetch_records, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :source_group, :string, null: false
      add :source_adapter, :string, null: false
      add :source_id, :string, null: false
      add :raw_data, :map, null: false, default: %{}
      add :content_hash, :string, null: false
      add :fetch_version, :integer, null: false, default: 1
      add :fetched_at, :utc_datetime_usec, null: false
      add :status, :string, null: false, default: "pending"
      add :load_run_id, references(:dd_load_runs, type: :uuid, on_delete: :nilify_all)

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:dd_fetch_records, [:source_group, :source_id, :fetch_version],
             name: :dd_fetch_records_source_version_idx
           )

    create index(:dd_fetch_records, [:source_group])
    create index(:dd_fetch_records, [:status])
    create index(:dd_fetch_records, [:content_hash])
    create index(:dd_fetch_records, [:load_run_id])

    execute "CREATE INDEX dd_fetch_records_raw_data_gin ON dd_fetch_records USING gin (raw_data)"

    # -------------------------------------------------------
    # dd_entities - normalized entities (Loader output)
    # -------------------------------------------------------
    execute "DROP TABLE IF EXISTS dd_entities CASCADE"

    create table(:dd_entities, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :type, :string, null: false
      add :name, :string, null: false
      add :source_group, :string, null: false
      add :source_id, :string
      add :content_hash, :string
      add :fetch_version, :integer, default: 1
      add :status, :string, null: false, default: "active"
      add :identifiers, :map, default: %{}
      add :attributes, :map, default: %{}
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:dd_entities, [:source_group, :source_id],
             name: :dd_entities_source_idx,
             where: "source_id IS NOT NULL"
           )

    create index(:dd_entities, [:type])
    create index(:dd_entities, [:source_group])
    create index(:dd_entities, [:status])
    create index(:dd_entities, [:content_hash])
    create index(:dd_entities, [:name])

    execute "CREATE INDEX dd_entities_identifiers_gin ON dd_entities USING gin (identifiers)"
    execute "CREATE INDEX dd_entities_attributes_gin ON dd_entities USING gin (attributes)"

    # -------------------------------------------------------
    # dd_relationships - entity-to-entity relationships
    # -------------------------------------------------------
    execute "DROP TABLE IF EXISTS dd_relationships CASCADE"

    create table(:dd_relationships, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :from_entity_id, references(:dd_entities, type: :uuid, on_delete: :delete_all),
        null: false

      add :to_entity_id, references(:dd_entities, type: :uuid, on_delete: :delete_all),
        null: false

      add :type, :string, null: false
      add :source, :string
      add :confidence, :float, default: 1.0
      add :valid_from, :utc_datetime_usec
      add :valid_until, :utc_datetime_usec
      add :attributes, :map, default: %{}
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:dd_relationships, [:from_entity_id, :to_entity_id, :type],
             name: :dd_relationships_unique_idx
           )

    create index(:dd_relationships, [:from_entity_id])
    create index(:dd_relationships, [:to_entity_id])
    create index(:dd_relationships, [:type])
    create index(:dd_relationships, [:source])

    execute "CREATE INDEX dd_relationships_attributes_gin ON dd_relationships USING gin (attributes)"

    # -------------------------------------------------------
    # dd_entity_attributes - flexible key-value per entity
    # -------------------------------------------------------
    create table(:dd_entity_attributes, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :entity_id, references(:dd_entities, type: :uuid, on_delete: :delete_all),
        null: false

      add :key, :string, null: false
      add :value, :map, null: false
      add :source, :string
      add :confidence, :float, default: 1.0
      add :valid_from, :utc_datetime_usec
      add :valid_until, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:dd_entity_attributes, [:entity_id])
    create unique_index(:dd_entity_attributes, [:entity_id, :key, :source],
             name: :dd_entity_attributes_unique_idx
           )

    create index(:dd_entity_attributes, [:key])

    execute "CREATE INDEX dd_entity_attributes_value_gin ON dd_entity_attributes USING gin (value)"

    # -------------------------------------------------------
    # dd_cases - investigation cases
    # -------------------------------------------------------
    execute "DROP TABLE IF EXISTS dd_cases CASCADE"

    create table(:dd_cases, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :name, :string, null: false
      add :description, :text
      add :status, :string, null: false, default: "draft"
      add :risk_level, :string, null: false, default: "unknown"
      add :entity_ids, {:array, :uuid}, default: []
      add :tags, {:array, :string}, default: []
      add :notes, :text
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:dd_cases, [:status])
    create index(:dd_cases, [:risk_level])
  end

  def down do
    drop_if_exists table(:dd_entity_attributes)
    drop_if_exists table(:dd_relationships)
    drop_if_exists table(:dd_cases)
    drop_if_exists table(:dd_entities)
    drop_if_exists table(:dd_fetch_records)
    drop_if_exists table(:dd_load_runs)
  end
end
