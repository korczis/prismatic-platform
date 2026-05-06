defmodule Prismatic.Blackboard.Event do
  @moduledoc """
  Domain struct for a Blackboard event. Append-only.
  """

  alias Prismatic.Blackboard.Schemas

  @enforce_keys [:id, :board_id, :type, :sequence, :inserted_at]
  defstruct [
    :id,
    :board_id,
    :entry_id,
    :type,
    :payload,
    :actor,
    :idempotency_key,
    :sequence,
    :inserted_at
  ]

  @type event_type ::
          :board_created
          | :entry_appended
          | :entry_updated
          | :entry_resolved
          | :conflict_detected
          | :conflict_resolved
          | :board_attached_to_case
          | :board_archived
          | :snapshot_created
          | :subscription_added

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          board_id: Ecto.UUID.t(),
          entry_id: Ecto.UUID.t() | nil,
          type: event_type(),
          payload: map(),
          actor: map(),
          idempotency_key: String.t() | nil,
          sequence: pos_integer(),
          inserted_at: DateTime.t()
        }

  @type_atoms %{
    "board_created" => :board_created,
    "entry_appended" => :entry_appended,
    "entry_updated" => :entry_updated,
    "entry_resolved" => :entry_resolved,
    "conflict_detected" => :conflict_detected,
    "conflict_resolved" => :conflict_resolved,
    "board_attached_to_case" => :board_attached_to_case,
    "board_archived" => :board_archived,
    "snapshot_created" => :snapshot_created,
    "subscription_added" => :subscription_added
  }

  @type_strings %{
    board_created: "board_created",
    entry_appended: "entry_appended",
    entry_updated: "entry_updated",
    entry_resolved: "entry_resolved",
    conflict_detected: "conflict_detected",
    conflict_resolved: "conflict_resolved",
    board_attached_to_case: "board_attached_to_case",
    board_archived: "board_archived",
    snapshot_created: "snapshot_created",
    subscription_added: "subscription_added"
  }

  @spec from_schema(Schemas.Event.t()) :: t()
  def from_schema(%Schemas.Event{} = row) do
    %__MODULE__{
      id: row.id,
      board_id: row.board_id,
      entry_id: row.entry_id,
      type: Map.fetch!(@type_atoms, row.type),
      payload: row.payload || %{},
      actor: row.actor || %{},
      idempotency_key: row.idempotency_key,
      sequence: row.sequence,
      inserted_at: row.inserted_at
    }
  end

  @spec type_to_string(event_type()) :: String.t()
  def type_to_string(t), do: Map.fetch!(@type_strings, t)

  @spec parse_type(String.t() | atom()) :: {:ok, event_type()} | {:error, :invalid_type}
  def parse_type(value) when is_atom(value) do
    if Map.has_key?(@type_strings, value), do: {:ok, value}, else: {:error, :invalid_type}
  end

  def parse_type(value) when is_binary(value) do
    case Map.get(@type_atoms, value) do
      nil -> {:error, :invalid_type}
      atom -> {:ok, atom}
    end
  end

  def parse_type(_), do: {:error, :invalid_type}
end
