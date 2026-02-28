defmodule Prismatic.Investigations.Events.CaseEvent do
  @moduledoc """
  Ecto schema for Investigation Case Events.

  This module provides the database schema for case events, which are stored
  in the `case_events` table for event sourcing and audit trail purposes.

  ## Schema

  - `case_id` - The case identifier (string)
  - `agent` - The agent that generated the event (atom, stored as string)
  - `type` - The event type (atom, stored as string)
  - `data` - Event payload (map/JSONB)
  - `ts` - Event timestamp (DateTime)
  - `event_uid` - Unique event identifier for idempotence

  ## Indexes

  - `case_id` - Fast case lookup
  - `case_id, ts` - Chronological event streaming
  - `type` - Event type filtering
  - `ts` - Temporal queries
  - `event_uid` - Unique constraint for idempotence
  """

  use Ecto.Schema
  import Ecto.Changeset
  require Logger

  @type t :: %__MODULE__{
          id: integer() | nil,
          case_id: String.t(),
          agent: atom(),
          type: atom(),
          data: map(),
          ts: DateTime.t(),
          event_uid: String.t(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  # ECHO SQUAD FIX: Table uses UUID primary key (not bigserial)
  # Database shows: id uuid NOT NULL (no default value)
  # Must use @primary_key with :binary_id and autogenerate: true for UUID generation
  @primary_key {:id, :binary_id, autogenerate: true}
  schema "case_events" do
    field :case_id, :string
    field :agent, :string
    field :type, :string
    field :data, :map
    field :ts, :utc_datetime
    field :event_uid, :string

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for a case event.

  ## Parameters

  - `event` - The event struct (can be new or existing)
  - `attrs` - Attributes to change

  ## Returns

  An `Ecto.Changeset` with validations applied.

  ## Examples

      iex> changeset(%CaseEvent{}, %{case_id: "case-123", type: :case_created})
      #Ecto.Changeset<...>
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, [:case_id, :agent, :type, :data, :ts, :event_uid])
    |> validate_required([:case_id, :agent, :type, :data, :ts, :event_uid])
    |> validate_length(:case_id, min: 1, max: 255)
    |> validate_length(:event_uid, min: 1, max: 255)
    |> unique_constraint(:event_uid)
  end

  @doc """
  Converts an event struct to the domain event format.

  ## Parameters

  - `case_event` - The CaseEvent schema struct

  ## Returns

  A domain event map with atom keys for agent and type.

  ## Examples

      iex> to_domain_event(%CaseEvent{agent: "parser_agent", type: "entity_added"})
      %{agent: :parser_agent, type: :entity_added, ...}
  """
  @spec to_domain_event(t()) :: %{
          ts: DateTime.t(),
          type: atom(),
          agent: atom(),
          data: map(),
          case_id: String.t()
        }
  @spec to_domain_event(term()) :: term()
  def to_domain_event(%__MODULE__{} = event) do
    %{
      ts: event.ts,
      type: String.to_existing_atom(event.type),
      agent: String.to_existing_atom(event.agent),
      data: event.data,
      case_id: event.case_id
    }
  rescue
    ArgumentError ->
      # If atom doesn't exist, use safe fallback with whitelisted atoms only
      %{
        ts: event.ts,
        type: safe_string_to_atom(event.type, :unknown_type),
        agent: safe_string_to_atom(event.agent, :unknown_agent),
        data: event.data,
        case_id: event.case_id
      }
  end

  @doc """
  Converts a domain event to database attributes.

  ## Parameters

  - `case_id` - The case identifier
  - `event` - The domain event map

  ## Returns

  A map of attributes ready for database insertion.

  ## Examples

      iex> from_domain_event("case-123", %{type: :case_created, agent: :supervisor})
      %{case_id: "case-123", type: "case_created", agent: "supervisor", ...}
  """
  @spec from_domain_event(String.t(), map()) :: map()
  def from_domain_event(case_id, event) do
    %{
      case_id: case_id,
      agent: to_string(event.agent),
      type: to_string(event.type),
      data: event.data || %{},
      ts: event.ts || DateTime.utc_now() |> DateTime.truncate(:second),
      event_uid: generate_event_uid(case_id, event)
    }
  end

  # Private Helpers

  # Whitelisted atoms for safe conversion - prevents memory leaks
  @valid_event_types ~w(
    case_created case_updated case_closed case_deleted
    entity_added entity_updated entity_removed
    evidence_collected evidence_verified
    investigation_started investigation_completed
  )a

  @valid_agent_types ~w(
    parser_agent investigator_agent supervisor_agent
    collector_agent analyzer_agent validator_agent
    osint_agent legal_agent financial_agent
  )a

  defp safe_string_to_atom(string, default) when is_binary(string) do
    try do
      # Try to convert to existing atom first
      String.to_existing_atom(string)
    rescue
      ArgumentError ->
        # SECURITY: Validate string against whitelist BEFORE creating atom to prevent atom table exhaustion
        valid_atoms = @valid_event_types ++ @valid_agent_types
        string_atoms = Enum.map(valid_atoms, &to_string/1)

        if string in string_atoms do
          # Safe: string is in whitelist, find corresponding atom
          Enum.find(valid_atoms, fn atom -> to_string(atom) == string end)
        else
          # Log warning about unknown atom for security audit
          Logger.warning("[CaseEvent] Unknown atom attempted: #{string}")
          default
        end
    end
  end

  defp safe_string_to_atom(_, default), do: default

  @doc false
  @spec generate_event_uid(String.t(), map()) :: String.t()
  defp generate_event_uid(case_id, event) do
    # Generate deterministic UID based on case_id, timestamp, type, and agent
    # This ensures idempotence - same event produces same UID
    ts_unix =
      DateTime.to_unix(event.ts || DateTime.utc_now() |> DateTime.truncate(:second), :microsecond)

    content = "#{case_id}:#{ts_unix}:#{event.type}:#{event.agent}"

    :crypto.hash(:sha256, content)
    |> Base.encode16(case: :lower)
    |> binary_part(0, 32)
  end
end
