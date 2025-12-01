defmodule Prismatic.Catch.Society.Snapshot do
  @moduledoc """
  Schema for society state snapshots (time-travel and replay).

  A Snapshot represents a complete frozen state of a Society at a point in time:
  - Complete LLM-IR v0.2 state
  - Agent states and configurations
  - Chat history up to snapshot point
  - Evidence references
  - Metadata for context

  Snapshots enable:
  - **Time-travel debugging**: Inspect Society state at any point in history
  - **Replay functionality**: Restore Society to previous state
  - **Milestone tracking**: Mark important investigation points
  - **Rollback recovery**: Revert to known-good state after errors
  - **Audit trail**: Complete investigation history

  ## Snapshot Types
  - `:manual` - User-created snapshot (explicit save)
  - `:auto` - Automatically created snapshot (periodic, on events)
  - `:milestone` - Important investigation milestone (case breakthrough, verdict)
  - `:pre_rollback` - Created before destructive operation (safety checkpoint)
  - `:scheduled` - Created by scheduled job (hourly, daily backups)

  ## Creator Types
  - `:user` - Created by human user (manual snapshot, rollback)
  - `:agent` - Created by AI agent (agent-initiated checkpoint)
  - `:system` - Created by system (auto-save, scheduled backup)

  ## State Structure
  The `state` JSONB field contains:
  ```json
  {
    "ir": <complete IR v0.2 structure>,
    "agents": [
      {
        "agent_id": "mendel",
        "role": "coordinator",
        "status": "busy",
        "metadata": {...}
      }
    ],
    "chat_history": [
      {
        "id": "uuid",
        "sender_type": "agent",
        "sender_id": "mendel",
        "content": "...",
        "inserted_at": "2025-11-04T21:30:00Z"
      }
    ],
    "evidence_refs": [
      {
        "id": "uuid",
        "type": "image",
        "sha256": "...",
        "source_url": "..."
      }
    ],
    "snapshot_metadata": {
      "trigger": "milestone_reached",
      "completion_percentage": 75.5,
      "active_step": "legal_review"
    }
  }
  ```

  ## Immutability
  Snapshots are **immutable** (insert-only, no updates):
  - `inserted_at` timestamp only (no `updated_at`)
  - Cannot modify existing snapshot
  - Create new snapshot for new state
  - Enables reliable audit trail and replay
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @snapshot_types [:manual, :auto, :milestone, :pre_rollback, :scheduled]
  @creator_types [:user, :agent, :system]

  schema "snapshots" do
    field :name, :string
    field :description, :string
    field :snapshot_type, Ecto.Enum, values: @snapshot_types, default: :manual
    field :state, :map
    field :metadata, :map, default: %{}
    field :created_by_type, Ecto.Enum, values: @creator_types, default: :system
    field :created_by_id, :string

    belongs_to :society, Prismatic.Catch.Society.Society

    # Insert-only timestamp (no updated_at)
    field :inserted_at, :naive_datetime
  end

  @doc """
  Changeset for creating snapshots (insert-only, no updates).

  ## Required fields
  - `name` (min 3 chars, max 200 chars)
  - `state` (complete state snapshot as map)
  - `society_id` (references societies)

  ## Optional fields
  - `description` (max 1000 chars)
  - `snapshot_type` (defaults to :manual)
  - `metadata` (custom snapshot metadata)
  - `created_by_type` (defaults to :system)
  - `created_by_id` (user_id or agent_id)

  ## Validation Rules
  1. `name` must be unique within society (for easy reference)
  2. `state` must be a valid map containing IR v0.2 structure
  3. `state` must include required keys: "ir", "agents", "chat_history"
  4. If `created_by_type = :user` or `:agent`, `created_by_id` must be specified
  """
  @spec changeset(term(), term()) :: term()
  def changeset(snapshot, attrs) do
    snapshot
    |> cast(attrs, [
      :name,
      :description,
      :snapshot_type,
      :state,
      :metadata,
      :created_by_type,
      :created_by_id,
      :society_id
    ])
    |> validate_required([:name, :state, :society_id])
    |> validate_length(:name, min: 3, max: 200)
    |> validate_length(:description, max: 1000)
    |> validate_inclusion(:snapshot_type, @snapshot_types)
    |> validate_inclusion(:created_by_type, @creator_types)
    |> validate_state()
    |> validate_creator_id()
    |> put_timestamp()
  end

  defp validate_state(changeset) do
    case get_change(changeset, :state) do
      nil ->
        changeset

      state when is_map(state) ->
        required_keys = ["ir", "agents", "chat_history"]
        missing_keys = Enum.reject(required_keys, &Map.has_key?(state, &1))

        if Enum.empty?(missing_keys) do
          changeset
        else
          add_error(
            changeset,
            :state,
            "missing required keys: #{Enum.join(missing_keys, ", ")}"
          )
        end

      _ ->
        add_error(changeset, :state, "must be a map")
    end
  end

  defp validate_creator_id(changeset) do
    created_by_type = get_field(changeset, :created_by_type)
    created_by_id = get_field(changeset, :created_by_id)

    case created_by_type do
      :system ->
        changeset

      type when type in [:user, :agent] ->
        if created_by_id == nil or created_by_id == "" do
          add_error(
            changeset,
            :created_by_id,
            "required when created_by_type is #{type}"
          )
        else
          changeset
        end

      _ ->
        changeset
    end
  end

  defp put_timestamp(changeset) do
    if get_field(changeset, :inserted_at) == nil do
      put_change(
        changeset,
        :inserted_at,
        NaiveDateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second)
      )
    else
      changeset
    end
  end
end
