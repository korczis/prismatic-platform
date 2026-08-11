defmodule Prismatic.Repo.Migrations.CreateBlackboardTables do
  @moduledoc """
  Creates Prismatic.Blackboard event-sourced coordination substrate.

  Tables:
  - blackboard_boards: top-level boards bound optionally to DD case
  - blackboard_entries: typed knowledge units (claim/evidence/hypothesis/task/decision/conflict/...)
  - blackboard_events: append-only audit log; sequence is monotonic per board
  - blackboard_snapshots: materialized projections for fast reads
  - blackboard_subscriptions: durable subscriber registrations (asynchronous, distinct from PubSub)

  All UUIDs are binary_id with gen_random_uuid() default.
  All timestamps are :utc_datetime_usec.
  Idempotency: blackboard_entries has partial unique index on (board_id, idempotency_key)
  where idempotency_key IS NOT NULL — entries without an explicit key bypass dedupe.
  Event sequence uniqueness is enforced via unique index per (board_id, sequence).
  """

  use Ecto.Migration

  def change do
    create table(:blackboard_boards, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:name, :string, null: false)
      add(:workspace, :string, null: false, default: "general")
      add(:case_id, :string)
      add(:status, :string, null: false, default: "open")
      add(:metadata, :map, default: %{})
      add(:last_event_sequence, :integer, null: false, default: 0)
      add(:last_activity_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:blackboard_boards, [:workspace]))
    create(index(:blackboard_boards, [:status]))
    create(index(:blackboard_boards, [:case_id]))
    create(index(:blackboard_boards, [:updated_at]))

    create table(:blackboard_entries, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :board_id,
        references(:blackboard_boards, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:type, :string, null: false)
      add(:status, :string, null: false, default: "open")
      add(:body, :map, null: false, default: %{})
      add(:confidence, :float)
      add(:provenance, :map, default: %{})
      add(:parent_entry_id, :binary_id)
      add(:idempotency_key, :string)
      add(:resolved_at, :utc_datetime_usec)
      add(:resolution, :map)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:blackboard_entries, [:board_id]))
    create(index(:blackboard_entries, [:board_id, :type]))
    create(index(:blackboard_entries, [:board_id, :status]))
    create(index(:blackboard_entries, [:parent_entry_id]))
    create(index(:blackboard_entries, [:inserted_at]))

    # Partial unique index: dedupe per (board_id, idempotency_key) when key supplied.
    # NULL idempotency_key bypasses dedupe (allowed: many anonymous entries).
    create(
      unique_index(
        :blackboard_entries,
        [:board_id, :idempotency_key],
        where: "idempotency_key IS NOT NULL",
        name: :blackboard_entries_idempotency_unique
      )
    )

    create table(:blackboard_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :board_id,
        references(:blackboard_boards, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:entry_id, :binary_id)
      add(:type, :string, null: false)
      add(:payload, :map, null: false, default: %{})
      add(:actor, :map, null: false, default: %{})
      add(:idempotency_key, :string)
      add(:sequence, :integer, null: false)

      add(:inserted_at, :utc_datetime_usec, null: false)
    end

    create(index(:blackboard_events, [:board_id]))
    create(index(:blackboard_events, [:board_id, :sequence]))
    create(index(:blackboard_events, [:type]))
    create(index(:blackboard_events, [:entry_id]))
    create(index(:blackboard_events, [:inserted_at]))

    create(
      unique_index(:blackboard_events, [:board_id, :sequence],
        name: :blackboard_events_sequence_unique
      )
    )

    create(
      unique_index(
        :blackboard_events,
        [:board_id, :idempotency_key],
        where: "idempotency_key IS NOT NULL",
        name: :blackboard_events_idempotency_unique
      )
    )

    create table(:blackboard_snapshots, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :board_id,
        references(:blackboard_boards, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:sequence, :integer, null: false)
      add(:entry_counts, :map, null: false, default: %{})
      add(:active_conflicts, :integer, null: false, default: 0)
      add(:last_activity_at, :utc_datetime_usec)
      add(:health_score, :float, null: false, default: 1.0)
      add(:state, :map, null: false, default: %{})

      add(:inserted_at, :utc_datetime_usec, null: false)
    end

    create(index(:blackboard_snapshots, [:board_id]))
    create(index(:blackboard_snapshots, [:board_id, :sequence]))

    create table(:blackboard_subscriptions, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :board_id,
        references(:blackboard_boards, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:subscriber_id, :string, null: false)
      add(:filter, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:blackboard_subscriptions, [:board_id]))
    create(unique_index(:blackboard_subscriptions, [:board_id, :subscriber_id]))
  end
end
