defmodule Prismatic.LinkAnalysis.CaseStore.DevImpl do
  @moduledoc """
  Development implementation of CaseStore for testing and demos.

  Provides in-memory storage with persistence to local files for development
  and testing purposes. Perfect for development without requiring external
  database dependencies.
  """

  @behaviour Prismatic.LinkAnalysis.CaseStore

  alias Prismatic.LinkAnalysis.Types

  # In-memory storage (in production, use ETS or proper database)
  @storage_file "tmp/link_analysis_cases.json"

  defstruct cases: %{}, snapshots: %{}, notes: %{}, evidence: %{},
           bookmarks: %{}, audit_log: %{}, auto_saves: %{}

  @doc """
  Initialize storage, loading from file if it exists.
  """
  def init do
    case File.read(@storage_file) do
      {:ok, content} ->
        data = Jason.decode!(content, keys: :atoms)
        struct(__MODULE__, data)
      {:error, _} ->
        %__MODULE__{}
    end
  end

  @doc """
  Save current state to file.
  """
  def persist(state) do
    File.mkdir_p("tmp")
    content = Jason.encode!(Map.from_struct(state))
    File.write(@storage_file, content)
  end

  # Create a GenServer to hold state (simplified for demo)
  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    state = init()
    {:ok, state}
  end

  # API functions that delegate to GenServer

  @impl true
  def create_case(attrs) do
    GenServer.call(__MODULE__, {:create_case, attrs})
  end

  @impl true
  def get_case(case_id) do
    GenServer.call(__MODULE__, {:get_case, case_id})
  end

  @impl true
  def list_cases(filters \\ %{}) do
    GenServer.call(__MODULE__, {:list_cases, filters})
  end

  @impl true
  def update_case(case_id, attrs) do
    GenServer.call(__MODULE__, {:update_case, case_id, attrs})
  end

  @impl true
  def delete_case(case_id) do
    GenServer.call(__MODULE__, {:delete_case, case_id})
  end

  @impl true
  def save_snapshot(case_id, name, graph, view_state, user_id) do
    GenServer.call(__MODULE__, {:save_snapshot, case_id, name, graph, view_state, user_id})
  end

  @impl true
  def load_snapshot(snapshot_id) do
    GenServer.call(__MODULE__, {:load_snapshot, snapshot_id})
  end

  @impl true
  def list_snapshots(case_id) do
    GenServer.call(__MODULE__, {:list_snapshots, case_id})
  end

  @impl true
  def delete_snapshot(snapshot_id) do
    GenServer.call(__MODULE__, {:delete_snapshot, snapshot_id})
  end

  @impl true
  def add_note(case_id, target_id, target_type, content, user_id, tags) do
    GenServer.call(__MODULE__, {:add_note, case_id, target_id, target_type, content, user_id, tags})
  end

  @impl true
  def get_notes(case_id, target_id, target_type) do
    GenServer.call(__MODULE__, {:get_notes, case_id, target_id, target_type})
  end

  @impl true
  def update_note(note_id, attrs) do
    GenServer.call(__MODULE__, {:update_note, note_id, attrs})
  end

  @impl true
  def delete_note(note_id) do
    GenServer.call(__MODULE__, {:delete_note, note_id})
  end

  @impl true
  def add_evidence(case_id, entity_id, filename, file_data, description, user_id) do
    GenServer.call(__MODULE__, {:add_evidence, case_id, entity_id, filename, file_data, description, user_id})
  end

  @impl true
  def get_evidence(case_id, entity_id \\ nil) do
    GenServer.call(__MODULE__, {:get_evidence, case_id, entity_id})
  end

  @impl true
  def delete_evidence(evidence_id) do
    GenServer.call(__MODULE__, {:delete_evidence, evidence_id})
  end

  @impl true
  def add_bookmark(case_id, name, entity_ids, view_state, user_id) do
    GenServer.call(__MODULE__, {:add_bookmark, case_id, name, entity_ids, view_state, user_id})
  end

  @impl true
  def get_bookmarks(case_id) do
    GenServer.call(__MODULE__, {:get_bookmarks, case_id})
  end

  @impl true
  def load_bookmark(bookmark_id) do
    GenServer.call(__MODULE__, {:load_bookmark, bookmark_id})
  end

  @impl true
  def delete_bookmark(bookmark_id) do
    GenServer.call(__MODULE__, {:delete_bookmark, bookmark_id})
  end

  @impl true
  def log_action(case_id, action, user_id, entity_id \\ nil, details \\ %{}) do
    GenServer.call(__MODULE__, {:log_action, case_id, action, user_id, entity_id, details})
  end

  @impl true
  def get_audit_log(case_id, opts \\ %{}) do
    GenServer.call(__MODULE__, {:get_audit_log, case_id, opts})
  end

  @impl true
  def auto_save(case_id, graph, view_state, user_id) do
    GenServer.call(__MODULE__, {:auto_save, case_id, graph, view_state, user_id})
  end

  @impl true
  def get_auto_save(case_id, user_id) do
    GenServer.call(__MODULE__, {:get_auto_save, case_id, user_id})
  end

  # GenServer callbacks

  def handle_call({:create_case, attrs}, _from, state) do
    case_id = generate_id()
    now = DateTime.utc_now()

    case_info = %{
      id: case_id,
      name: Map.get(attrs, :name, "Untitled Case"),
      description: Map.get(attrs, :description, ""),
      created_by: Map.get(attrs, :created_by, "system"),
      created_at: now,
      updated_at: now,
      status: Map.get(attrs, :status, :active),
      tags: Map.get(attrs, :tags, []),
      metadata: Map.get(attrs, :metadata, %{})
    }

    new_state = %{state | cases: Map.put(state.cases, case_id, case_info)}
    persist(new_state)

    # Log case creation
    log_entry = create_audit_entry(case_id, "case_created", case_info.created_by, nil, %{name: case_info.name})
    audit_state = add_audit_entry(new_state, log_entry)

    {:reply, {:ok, case_info}, audit_state}
  end

  def handle_call({:get_case, case_id}, _from, state) do
    case Map.get(state.cases, case_id) do
      nil -> {:reply, {:error, :not_found}, state}
      case_info -> {:reply, {:ok, case_info}, state}
    end
  end

  def handle_call({:list_cases, filters}, _from, state) do
    cases = state.cases
            |> Map.values()
            |> apply_filters(filters)
            |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})

    {:reply, {:ok, cases}, state}
  end

  def handle_call({:update_case, case_id, attrs}, _from, state) do
    case Map.get(state.cases, case_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      case_info ->
        updated_case = case_info
                      |> Map.merge(attrs)
                      |> Map.put(:updated_at, DateTime.utc_now())

        new_state = %{state | cases: Map.put(state.cases, case_id, updated_case)}
        persist(new_state)

        {:reply, {:ok, updated_case}, new_state}
    end
  end

  def handle_call({:delete_case, case_id}, _from, state) do
    if Map.has_key?(state.cases, case_id) do
      # Remove all related data
      new_state = %{
        state |
        cases: Map.delete(state.cases, case_id),
        snapshots: remove_by_case_id(state.snapshots, case_id),
        notes: remove_by_case_id(state.notes, case_id),
        evidence: remove_by_case_id(state.evidence, case_id),
        bookmarks: remove_by_case_id(state.bookmarks, case_id),
        audit_log: Map.delete(state.audit_log, case_id),
        auto_saves: Map.delete(state.auto_saves, case_id)
      }

      persist(new_state)
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  def handle_call({:save_snapshot, case_id, name, graph, view_state, user_id}, _from, state) do
    snapshot_id = generate_id()
    now = DateTime.utc_now()

    snapshot = %{
      id: snapshot_id,
      case_id: case_id,
      name: name,
      graph: graph,
      view_state: view_state,
      created_at: now,
      created_by: user_id
    }

    new_state = %{state | snapshots: Map.put(state.snapshots, snapshot_id, snapshot)}
    persist(new_state)

    # Log snapshot creation
    log_entry = create_audit_entry(case_id, "snapshot_created", user_id, nil, %{name: name})
    audit_state = add_audit_entry(new_state, log_entry)

    {:reply, {:ok, snapshot}, audit_state}
  end

  def handle_call({:load_snapshot, snapshot_id}, _from, state) do
    case Map.get(state.snapshots, snapshot_id) do
      nil -> {:reply, {:error, :not_found}, state}
      snapshot -> {:reply, {:ok, snapshot}, state}
    end
  end

  def handle_call({:list_snapshots, case_id}, _from, state) do
    snapshots = state.snapshots
                |> Map.values()
                |> Enum.filter(&(&1.case_id == case_id))
                |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

    {:reply, {:ok, snapshots}, state}
  end

  def handle_call({:delete_snapshot, snapshot_id}, _from, state) do
    if Map.has_key?(state.snapshots, snapshot_id) do
      new_state = %{state | snapshots: Map.delete(state.snapshots, snapshot_id)}
      persist(new_state)
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  def handle_call({:add_note, case_id, target_id, target_type, content, user_id, tags}, _from, state) do
    note_id = generate_id()
    now = DateTime.utc_now()

    note = %{
      id: note_id,
      case_id: case_id,
      entity_id: if(target_type == :entity, do: target_id, else: nil),
      edge_id: if(target_type == :edge, do: target_id, else: nil),
      content: content,
      created_by: user_id,
      created_at: now,
      updated_at: now,
      tags: tags
    }

    new_state = %{state | notes: Map.put(state.notes, note_id, note)}
    persist(new_state)

    # Log note creation
    log_entry = create_audit_entry(case_id, "note_added", user_id, target_id, %{target_type: target_type})
    audit_state = add_audit_entry(new_state, log_entry)

    {:reply, {:ok, note}, audit_state}
  end

  def handle_call({:get_notes, case_id, target_id, target_type}, _from, state) do
    notes = state.notes
            |> Map.values()
            |> Enum.filter(fn note ->
              note.case_id == case_id and
              ((target_type == :entity and note.entity_id == target_id) or
               (target_type == :edge and note.edge_id == target_id))
            end)
            |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

    {:reply, {:ok, notes}, state}
  end

  def handle_call({:update_note, note_id, attrs}, _from, state) do
    case Map.get(state.notes, note_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      note ->
        updated_note = note
                      |> Map.merge(attrs)
                      |> Map.put(:updated_at, DateTime.utc_now())

        new_state = %{state | notes: Map.put(state.notes, note_id, updated_note)}
        persist(new_state)

        {:reply, {:ok, updated_note}, new_state}
    end
  end

  def handle_call({:delete_note, note_id}, _from, state) do
    if Map.has_key?(state.notes, note_id) do
      new_state = %{state | notes: Map.delete(state.notes, note_id)}
      persist(new_state)
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  def handle_call({:add_evidence, case_id, entity_id, filename, file_data, description, user_id}, _from, state) do
    evidence_id = generate_id()
    now = DateTime.utc_now()

    # In real implementation, save file to storage
    file_url = "/tmp/evidence/#{evidence_id}/#{filename}"
    File.mkdir_p(Path.dirname(file_url))
    File.write(file_url, file_data)

    evidence = %{
      id: evidence_id,
      case_id: case_id,
      entity_id: entity_id,
      filename: filename,
      file_type: Path.extname(filename),
      file_size: byte_size(file_data),
      url: file_url,
      description: description,
      uploaded_by: user_id,
      uploaded_at: now
    }

    new_state = %{state | evidence: Map.put(state.evidence, evidence_id, evidence)}
    persist(new_state)

    # Log evidence addition
    log_entry = create_audit_entry(case_id, "evidence_added", user_id, entity_id, %{filename: filename})
    audit_state = add_audit_entry(new_state, log_entry)

    {:reply, {:ok, evidence}, audit_state}
  end

  def handle_call({:get_evidence, case_id, entity_id}, _from, state) do
    evidence = state.evidence
               |> Map.values()
               |> Enum.filter(fn ev ->
                 ev.case_id == case_id and
                 (entity_id == nil or ev.entity_id == entity_id)
               end)
               |> Enum.sort_by(& &1.uploaded_at, {:desc, DateTime})

    {:reply, {:ok, evidence}, state}
  end

  def handle_call({:delete_evidence, evidence_id}, _from, state) do
    case Map.get(state.evidence, evidence_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      evidence ->
        # Delete file
        File.rm(evidence.url)

        new_state = %{state | evidence: Map.delete(state.evidence, evidence_id)}
        persist(new_state)
        {:reply, :ok, new_state}
    end
  end

  def handle_call({:add_bookmark, case_id, name, entity_ids, view_state, user_id}, _from, state) do
    bookmark_id = generate_id()
    now = DateTime.utc_now()

    bookmark = %{
      id: bookmark_id,
      case_id: case_id,
      name: name,
      entity_ids: entity_ids,
      view_state: view_state,
      created_by: user_id,
      created_at: now
    }

    new_state = %{state | bookmarks: Map.put(state.bookmarks, bookmark_id, bookmark)}
    persist(new_state)

    # Log bookmark creation
    log_entry = create_audit_entry(case_id, "bookmark_created", user_id, nil, %{name: name})
    audit_state = add_audit_entry(new_state, log_entry)

    {:reply, {:ok, bookmark}, audit_state}
  end

  def handle_call({:get_bookmarks, case_id}, _from, state) do
    bookmarks = state.bookmarks
                |> Map.values()
                |> Enum.filter(&(&1.case_id == case_id))
                |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

    {:reply, {:ok, bookmarks}, state}
  end

  def handle_call({:load_bookmark, bookmark_id}, _from, state) do
    case Map.get(state.bookmarks, bookmark_id) do
      nil -> {:reply, {:error, :not_found}, state}
      bookmark -> {:reply, {:ok, bookmark}, state}
    end
  end

  def handle_call({:delete_bookmark, bookmark_id}, _from, state) do
    if Map.has_key?(state.bookmarks, bookmark_id) do
      new_state = %{state | bookmarks: Map.delete(state.bookmarks, bookmark_id)}
      persist(new_state)
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  def handle_call({:log_action, case_id, action, user_id, entity_id, details}, _from, state) do
    log_entry = create_audit_entry(case_id, action, user_id, entity_id, details)
    new_state = add_audit_entry(state, log_entry)
    persist(new_state)

    {:reply, {:ok, log_entry}, new_state}
  end

  def handle_call({:get_audit_log, case_id, opts}, _from, state) do
    limit = Map.get(opts, :limit, 100)
    offset = Map.get(opts, :offset, 0)

    entries = case Map.get(state.audit_log, case_id) do
      nil -> []
      entries ->
        entries
        |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
        |> Enum.drop(offset)
        |> Enum.take(limit)
    end

    {:reply, {:ok, entries}, state}
  end

  def handle_call({:auto_save, case_id, graph, view_state, user_id}, _from, state) do
    auto_save_id = "#{case_id}:#{user_id}"

    auto_save_data = %{
      graph: graph,
      view_state: view_state,
      timestamp: DateTime.utc_now()
    }

    new_state = %{state | auto_saves: Map.put(state.auto_saves, auto_save_id, auto_save_data)}
    # Don't persist auto-saves to file (too frequent)

    {:reply, {:ok, auto_save_id}, new_state}
  end

  def handle_call({:get_auto_save, case_id, user_id}, _from, state) do
    auto_save_id = "#{case_id}:#{user_id}"

    case Map.get(state.auto_saves, auto_save_id) do
      nil -> {:reply, {:error, :not_found}, state}
      data -> {:reply, {:ok, data}, state}
    end
  end

  # Helper functions

  defp generate_id do
    :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
  end

  defp apply_filters(cases, filters) do
    Enum.filter(cases, fn case_info ->
      Enum.all?(filters, fn {key, value} ->
        case key do
          :status -> case_info.status == value
          :created_by -> case_info.created_by == value
          :tags -> value in case_info.tags
          :name_contains -> String.contains?(String.downcase(case_info.name), String.downcase(value))
          _ -> true
        end
      end)
    end)
  end

  defp remove_by_case_id(map, case_id) do
    map
    |> Enum.reject(fn {_id, item} -> item.case_id == case_id end)
    |> Enum.into(%{})
  end

  defp create_audit_entry(case_id, action, user_id, entity_id, details) do
    %{
      id: generate_id(),
      case_id: case_id,
      action: action,
      entity_id: entity_id,
      user_id: user_id,
      timestamp: DateTime.utc_now(),
      details: details
    }
  end

  defp add_audit_entry(state, log_entry) do
    case_entries = Map.get(state.audit_log, log_entry.case_id, [])
    updated_entries = [log_entry | case_entries]

    %{state | audit_log: Map.put(state.audit_log, log_entry.case_id, updated_entries)}
  end
end