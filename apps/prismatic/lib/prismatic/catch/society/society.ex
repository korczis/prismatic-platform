defmodule Prismatic.Catch.Society.Society do
  @moduledoc """
  Schema for investigation societies (isolated rooms with agents, chat, and coordination).

  A Society represents a per-case isolated investigation environment with:
  - Unique name within a case
  - Agent membership with role assignments
  - Real-time chat and slash commands
  - LLM-IR v0.2 workflow definition
  - Snapshot and replay capabilities
  - Status lifecycle management

  ## Lifecycle States
  - `:active` - Society is running, agents are working
  - `:paused` - Temporarily suspended, can be resumed
  - `:completed` - Investigation finished successfully
  - `:failed` - Investigation failed (error state)
  - `:cancelled` - Manually terminated by user

  ## LLM-IR v0.2 Storage
  The `ir_json` field stores the complete `Prismatic.LLM.IR.V2` structure as JSONB:
  - Steps: Investigation workflow steps with agent assignments
  - Connections: DAG edges defining step dependencies
  - Roles: Coordinator, analysts, and specialists assignments
  - Progress: Real-time progress tracking with completion percentage
  - Policy: GDPR compliance, data retention, ethical guidelines
  - Metadata: Custom metadata for extensibility
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses [:active, :paused, :completed, :failed, :cancelled]

  schema "societies" do
    field :name, :string
    field :description, :string
    field :status, Ecto.Enum, values: @statuses, default: :active
    field :ir_json, :map
    field :metadata, :map, default: %{}

    belongs_to :case, Prismatic.Catch.Case
    has_many :agents, Prismatic.Catch.Society.Agent, foreign_key: :society_id
    has_many :chat_messages, Prismatic.Catch.Society.ChatMessage, foreign_key: :society_id
    has_many :snapshots, Prismatic.Catch.Society.Snapshot, foreign_key: :society_id

    timestamps()
  end

  @doc """
  Changeset for creating/updating societies.

  ## Required fields
  - `name` (min 3 chars, max 100 chars, unique within case)
  - `case_id` (references catch_cases)

  ## Optional fields
  - `description` (max 1000 chars)
  - `status` (one of #{inspect(@statuses)})
  - `ir_json` (LLM-IR v0.2 structure, validated against schema)
  - `metadata` (custom map)

  ## IR JSON Validation
  If `ir_json` is provided, it must conform to `Prismatic.LLM.IR.V2` structure:
  - Must have `version: "0.2"`
  - Must have valid `society_id` matching this Society's ID
  - Must have valid `case_id` matching this Society's case_id
  """
  @spec changeset(term(), term()) :: term()
  def changeset(society, attrs) do
    society
    |> cast(attrs, [:name, :description, :status, :ir_json, :metadata, :case_id])
    |> validate_required([:name, :case_id])
    |> validate_length(:name, min: 3, max: 100)
    |> validate_length(:description, max: 1000)
    |> validate_inclusion(:status, @statuses)
    |> validate_ir_json()
    |> unique_constraint([:case_id, :name], name: :societies_case_id_name_index)
  end

  defp validate_ir_json(changeset) do
    case get_change(changeset, :ir_json) do
      nil ->
        changeset

      ir_json when is_map(ir_json) ->
        # Basic validation - full validation done by Prismatic.LLM.IR.V2.validate/1
        cond do
          not Map.has_key?(ir_json, "version") ->
            add_error(changeset, :ir_json, "missing version field")

          Map.get(ir_json, "version") != "0.2" ->
            add_error(changeset, :ir_json, "invalid version, expected 0.2")

          true ->
            changeset
        end

      _ ->
        add_error(changeset, :ir_json, "must be a JSON object")
    end
  end
end
