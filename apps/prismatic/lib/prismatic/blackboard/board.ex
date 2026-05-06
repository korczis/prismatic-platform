defmodule Prismatic.Blackboard.Board do
  @moduledoc """
  Domain struct for a Blackboard board.

  Wraps the underlying Ecto schema and exposes atom-typed `:status` and
  `:workspace` to callers. Conversion between schema (string) and domain (atom)
  representation happens here to avoid leaking unsafe `String.to_atom/1` calls.
  """

  alias Prismatic.Blackboard.Schemas

  @enforce_keys [:id, :name, :workspace, :status]
  defstruct [
    :id,
    :name,
    :case_id,
    :workspace,
    :status,
    :metadata,
    :last_event_sequence,
    :last_activity_at,
    :inserted_at,
    :updated_at
  ]

  @type workspace :: :dd | :osint | :decision | :general
  @type status :: :open | :resolved | :archived

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          name: String.t(),
          case_id: String.t() | nil,
          workspace: workspace(),
          status: status(),
          metadata: map(),
          last_event_sequence: non_neg_integer(),
          last_activity_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @workspace_atoms %{
    "dd" => :dd,
    "osint" => :osint,
    "decision" => :decision,
    "general" => :general
  }
  @status_atoms %{"open" => :open, "resolved" => :resolved, "archived" => :archived}

  @workspace_strings %{dd: "dd", osint: "osint", decision: "decision", general: "general"}
  @status_strings %{open: "open", resolved: "resolved", archived: "archived"}

  @spec from_schema(Schemas.Board.t()) :: t()
  def from_schema(%Schemas.Board{} = row) do
    %__MODULE__{
      id: row.id,
      name: row.name,
      case_id: row.case_id,
      workspace: Map.fetch!(@workspace_atoms, row.workspace),
      status: Map.fetch!(@status_atoms, row.status),
      metadata: row.metadata || %{},
      last_event_sequence: row.last_event_sequence || 0,
      last_activity_at: row.last_activity_at,
      inserted_at: row.inserted_at,
      updated_at: row.updated_at
    }
  end

  @spec workspace_to_string(workspace()) :: String.t()
  def workspace_to_string(ws), do: Map.fetch!(@workspace_strings, ws)

  @spec status_to_string(status()) :: String.t()
  def status_to_string(s), do: Map.fetch!(@status_strings, s)

  @spec parse_workspace(String.t() | atom()) :: {:ok, workspace()} | {:error, :invalid_workspace}
  def parse_workspace(value) when is_atom(value) and value in [:dd, :osint, :decision, :general],
    do: {:ok, value}

  def parse_workspace(value) when is_binary(value) do
    case Map.get(@workspace_atoms, value) do
      nil -> {:error, :invalid_workspace}
      atom -> {:ok, atom}
    end
  end

  def parse_workspace(_), do: {:error, :invalid_workspace}

  @spec parse_status(String.t() | atom()) :: {:ok, status()} | {:error, :invalid_status}
  def parse_status(value) when is_atom(value) and value in [:open, :resolved, :archived],
    do: {:ok, value}

  def parse_status(value) when is_binary(value) do
    case Map.get(@status_atoms, value) do
      nil -> {:error, :invalid_status}
      atom -> {:ok, atom}
    end
  end

  def parse_status(_), do: {:error, :invalid_status}
end
