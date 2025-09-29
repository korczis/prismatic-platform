defmodule Prismatic.LinkAnalysis.CaseStore do
  @moduledoc """
  Behaviour for case management and annotation storage.

  Handles creation, persistence, and management of investigation cases,
  notes, evidence, bookmarks, and audit trails.
  """

  alias Prismatic.LinkAnalysis.Types

  @typedoc "Case metadata"
  @type case_info :: %{
    id: String.t(),
    name: String.t(),
    description: String.t(),
    created_by: String.t(),
    created_at: DateTime.t(),
    updated_at: DateTime.t(),
    status: :active | :archived | :closed,
    tags: [String.t()],
    metadata: map()
  }

  @typedoc "Case snapshot"
  @type snapshot :: %{
    id: String.t(),
    case_id: String.t(),
    name: String.t(),
    graph: Types.graph(),
    view_state: map(),
    created_at: DateTime.t(),
    created_by: String.t()
  }

  @typedoc "Entity or edge annotation"
  @type note :: %{
    id: String.t(),
    case_id: String.t(),
    entity_id: Types.entity_id() | nil,
    edge_id: Types.edge_id() | nil,
    content: String.t(),
    created_by: String.t(),
    created_at: DateTime.t(),
    updated_at: DateTime.t(),
    tags: [String.t()]
  }

  @typedoc "Evidence attachment"
  @type evidence :: %{
    id: String.t(),
    case_id: String.t(),
    entity_id: Types.entity_id() | nil,
    filename: String.t(),
    file_type: String.t(),
    file_size: non_neg_integer(),
    url: String.t(),
    description: String.t() | nil,
    uploaded_by: String.t(),
    uploaded_at: DateTime.t()
  }

  @typedoc "Bookmark for quick navigation"
  @type bookmark :: %{
    id: String.t(),
    case_id: String.t(),
    name: String.t(),
    entity_ids: [Types.entity_id()],
    view_state: map(),
    created_by: String.t(),
    created_at: DateTime.t()
  }

  @typedoc "Audit log entry"
  @type audit_entry :: %{
    id: String.t(),
    case_id: String.t(),
    action: String.t(),
    entity_id: Types.entity_id() | nil,
    user_id: String.t(),
    timestamp: DateTime.t(),
    details: map()
  }

  @doc """
  Create a new investigation case.
  """
  @callback create_case(attrs :: map()) ::
    {:ok, case_info()} |
    {:error, term()}

  @doc """
  Get case information by ID.
  """
  @callback get_case(case_id :: String.t()) ::
    {:ok, case_info()} |
    {:error, :not_found} |
    {:error, term()}

  @doc """
  List all cases with optional filtering.
  """
  @callback list_cases(filters :: map()) ::
    {:ok, [case_info()]} |
    {:error, term()}

  @doc """
  Update case metadata.
  """
  @callback update_case(case_id :: String.t(), attrs :: map()) ::
    {:ok, case_info()} |
    {:error, term()}

  @doc """
  Delete a case and all associated data.
  """
  @callback delete_case(case_id :: String.t()) ::
    :ok |
    {:error, term()}

  @doc """
  Save a snapshot of the current graph state.
  """
  @callback save_snapshot(
    case_id :: String.t(),
    name :: String.t(),
    graph :: Types.graph(),
    view_state :: map(),
    user_id :: String.t()
  ) ::
    {:ok, snapshot()} |
    {:error, term()}

  @doc """
  Load a saved snapshot.
  """
  @callback load_snapshot(snapshot_id :: String.t()) ::
    {:ok, snapshot()} |
    {:error, :not_found} |
    {:error, term()}

  @doc """
  List snapshots for a case.
  """
  @callback list_snapshots(case_id :: String.t()) ::
    {:ok, [snapshot()]} |
    {:error, term()}

  @doc """
  Delete a snapshot.
  """
  @callback delete_snapshot(snapshot_id :: String.t()) ::
    :ok |
    {:error, term()}

  @doc """
  Add a note to an entity or edge.
  """
  @callback add_note(
    case_id :: String.t(),
    target_id :: String.t(),
    target_type :: :entity | :edge,
    content :: String.t(),
    user_id :: String.t(),
    tags :: [String.t()]
  ) ::
    {:ok, note()} |
    {:error, term()}

  @doc """
  Get notes for an entity or edge.
  """
  @callback get_notes(
    case_id :: String.t(),
    target_id :: String.t(),
    target_type :: :entity | :edge
  ) ::
    {:ok, [note()]} |
    {:error, term()}

  @doc """
  Update a note.
  """
  @callback update_note(note_id :: String.t(), attrs :: map()) ::
    {:ok, note()} |
    {:error, term()}

  @doc """
  Delete a note.
  """
  @callback delete_note(note_id :: String.t()) ::
    :ok |
    {:error, term()}

  @doc """
  Add evidence attachment.
  """
  @callback add_evidence(
    case_id :: String.t(),
    entity_id :: Types.entity_id() | nil,
    filename :: String.t(),
    file_data :: binary(),
    description :: String.t() | nil,
    user_id :: String.t()
  ) ::
    {:ok, evidence()} |
    {:error, term()}

  @doc """
  Get evidence for an entity or case.
  """
  @callback get_evidence(case_id :: String.t(), entity_id :: Types.entity_id() | nil) ::
    {:ok, [evidence()]} |
    {:error, term()}

  @doc """
  Delete evidence.
  """
  @callback delete_evidence(evidence_id :: String.t()) ::
    :ok |
    {:error, term()}

  @doc """
  Create a bookmark.
  """
  @callback add_bookmark(
    case_id :: String.t(),
    name :: String.t(),
    entity_ids :: [Types.entity_id()],
    view_state :: map(),
    user_id :: String.t()
  ) ::
    {:ok, bookmark()} |
    {:error, term()}

  @doc """
  Get bookmarks for a case.
  """
  @callback get_bookmarks(case_id :: String.t()) ::
    {:ok, [bookmark()]} |
    {:error, term()}

  @doc """
  Load a bookmark's view state.
  """
  @callback load_bookmark(bookmark_id :: String.t()) ::
    {:ok, bookmark()} |
    {:error, :not_found} |
    {:error, term()}

  @doc """
  Delete a bookmark.
  """
  @callback delete_bookmark(bookmark_id :: String.t()) ::
    :ok |
    {:error, term()}

  @doc """
  Log an action for audit trail.
  """
  @callback log_action(
    case_id :: String.t(),
    action :: String.t(),
    user_id :: String.t(),
    entity_id :: Types.entity_id() | nil,
    details :: map()
  ) ::
    {:ok, audit_entry()} |
    {:error, term()}

  @doc """
  Get audit log for a case.
  """
  @callback get_audit_log(case_id :: String.t(), opts :: map()) ::
    {:ok, [audit_entry()]} |
    {:error, term()}

  @doc """
  Auto-save current state.
  """
  @callback auto_save(
    case_id :: String.t(),
    graph :: Types.graph(),
    view_state :: map(),
    user_id :: String.t()
  ) ::
    {:ok, String.t()} |
    {:error, term()}

  @doc """
  Get auto-save data.
  """
  @callback get_auto_save(case_id :: String.t(), user_id :: String.t()) ::
    {:ok, %{graph: Types.graph(), view_state: map(), timestamp: DateTime.t()}} |
    {:error, :not_found} |
    {:error, term()}

  @optional_callbacks [
    auto_save: 4,
    get_auto_save: 2
  ]
end