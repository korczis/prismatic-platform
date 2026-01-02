defmodule PrismaticIrPvm.Schemas.SessionCollaboration do
  @moduledoc """
  Schema for Session Collaborations - real-time multi-user session editing and collaboration.

  Represents collaborative activities during session context creation and editing,
  including real-time synchronization, cursor tracking, decision voting, and conflict resolution.

  ## Features

  - Multi-user real-time editing with sub-100ms latency
  - Live cursor and selection tracking
  - Collaborative decision voting and consensus
  - Conflict resolution with merge strategies
  - Session section locking for concurrent edits
  - Real-time annotations and comments
  - Presence tracking and user activity

  ## Examples

      # Create new collaboration session
      {:ok, collab} = SessionCollaboration.create(%{
        session_id: "session-123",
        participants: ["user-1", "user-2"],
        coordinator_id: "user-1"
      })

      # Add live edit event
      {:ok, collab} = SessionCollaboration.add_edit(collab, %{
        user_id: "user-2",
        section: "objectives",
        content: "Updated objective text",
        cursor_position: 42
      })

      # Vote on collaborative decision
      {:ok, collab} = SessionCollaboration.add_vote(collab, "decision-1", "user-1", :approve)
  """

  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  alias PrismaticIrPvm.Repo
  alias PrismaticIrPvm.Schemas.SessionMetadata

  @type collaboration_status :: :active | :paused | :completed | :conflict | :cancelled
  @type edit_event :: %{
          user_id: String.t(),
          timestamp: DateTime.t(),
          section: String.t(),
          content: String.t(),
          cursor_position: integer(),
          operation: :insert | :delete | :update
        }
  @type cursor_position :: %{
          user_id: String.t(),
          section: String.t(),
          position: integer(),
          selection_start: integer() | nil,
          selection_end: integer() | nil,
          last_update: DateTime.t()
        }
  @type decision :: %{
          id: String.t(),
          description: String.t(),
          proposer_id: String.t(),
          votes: %{String.t() => :approve | :reject | :abstain},
          status: :pending | :approved | :rejected,
          finalized_at: DateTime.t() | nil
        }
  @type annotation :: %{
          id: String.t(),
          user_id: String.t(),
          section: String.t(),
          position: integer(),
          content: String.t(),
          thread: [map()],
          created_at: DateTime.t(),
          resolved: boolean()
        }
  @type section_lock :: %{
          section: String.t(),
          locked_by: String.t(),
          locked_at: DateTime.t(),
          expires_at: DateTime.t()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          session_id: String.t(),
          status: String.t(),
          participants: [String.t()],
          coordinator_id: String.t() | nil,
          edit_events: [map()],
          cursor_positions: [map()],
          decisions: [map()],
          annotations: [map()],
          section_locks: [map()],
          conflicts: [map()],
          merged_content: map(),
          configuration: map(),
          metadata: map(),
          edit_count: integer(),
          decision_count: integer(),
          conflict_count: integer(),
          consensus_score: Decimal.t() | nil,
          sync_version: integer(),
          started_at: DateTime.t(),
          ended_at: DateTime.t() | nil,
          last_activity_at: DateTime.t() | nil,
          session_metadata: SessionMetadata.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :session_metadata]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "session_collaborations" do
    field(:status, :string, default: "active")
    field(:participants, {:array, :string})
    field(:coordinator_id, :string)

    # Real-time collaboration data
    field(:edit_events, {:array, :map}, default: [])
    field(:cursor_positions, {:array, :map}, default: [])
    field(:decisions, {:array, :map}, default: [])
    field(:annotations, {:array, :map}, default: [])
    field(:section_locks, {:array, :map}, default: [])
    field(:conflicts, {:array, :map}, default: [])

    # Merged session content
    field(:merged_content, :map, default: %{})

    # Configuration and metadata
    field(:configuration, :map, default: %{})
    field(:metadata, :map, default: %{})

    # Performance metrics
    field(:edit_count, :integer, default: 0)
    field(:decision_count, :integer, default: 0)
    field(:conflict_count, :integer, default: 0)
    field(:consensus_score, :decimal)
    field(:sync_version, :integer, default: 1)

    # Timing
    field(:started_at, :utc_datetime_usec)
    field(:ended_at, :utc_datetime_usec)
    field(:last_activity_at, :utc_datetime_usec)

    # Relationships
    belongs_to(:session_metadata, SessionMetadata, foreign_key: :session_id, type: :binary_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a session collaboration.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.changeset(arg_3, %{})
    result
  """
  def changeset(session_collaboration, attrs) do
    session_collaboration
    |> cast(attrs, [
      :session_id,
      :status,
      :participants,
      :coordinator_id,
      :edit_events,
      :cursor_positions,
      :decisions,
      :annotations,
      :section_locks,
      :conflicts,
      :merged_content,
      :configuration,
      :metadata,
      :edit_count,
      :decision_count,
      :conflict_count,
      :consensus_score,
      :sync_version,
      :started_at,
      :ended_at,
      :last_activity_at
    ])
    |> validate_required([:session_id, :status, :participants, :started_at])
    |> validate_inclusion(:status, ["active", "paused", "completed", "conflict", "cancelled"])
    |> validate_participants()
    |> validate_coordinator()
    |> validate_edit_events()
    |> validate_cursor_positions()
    |> validate_decisions()
    |> validate_annotations()
    |> validate_section_locks()
    |> validate_conflicts()
    |> validate_performance_metrics()
    |> validate_timing()
    |> foreign_key_constraint(:session_id)
    |> check_constraint(:participants, name: :participants_not_empty)
  end

  # Validation helpers

  defp validate_participants(changeset) do
    validate_change(changeset, :participants, fn :participants, participants ->
      case participants do
        participants when is_list(participants) and participants != [] ->
          invalid = Enum.reject(participants, &(is_binary(&1) and String.length(&1) > 0))
          if invalid == [], do: [], else: [participants: "contains invalid participant IDs"]

        [] ->
          [participants: "must not be empty"]

        _ ->
          [participants: "must be a non-empty list"]
      end
    end)
  end

  defp validate_coordinator(changeset) do
    validate_change(changeset, :coordinator_id, fn :coordinator_id, coordinator ->
      case coordinator do
        nil ->
          []

        coordinator when is_binary(coordinator) and byte_size(coordinator) > 0 ->
          participants = get_field(changeset, :participants) || []

          if coordinator in participants do
            []
          else
            [coordinator_id: "must be one of the participants"]
          end

        _ ->
          [coordinator_id: "must be a string"]
      end
    end)
  end

  defp validate_edit_events(changeset) do
    validate_change(changeset, :edit_events, fn :edit_events, events ->
      case events do
        events when is_list(events) ->
          invalid = Enum.reject(events, &is_map(&1))
          if invalid == [], do: [], else: [edit_events: "must be a list of maps"]

        _ ->
          [edit_events: "must be a list"]
      end
    end)
  end

  defp validate_cursor_positions(changeset) do
    validate_change(changeset, :cursor_positions, fn :cursor_positions, positions ->
      case positions do
        positions when is_list(positions) ->
          invalid = Enum.reject(positions, &is_map(&1))
          if invalid == [], do: [], else: [cursor_positions: "must be a list of maps"]

        _ ->
          [cursor_positions: "must be a list"]
      end
    end)
  end

  defp validate_decisions(changeset) do
    validate_change(changeset, :decisions, fn :decisions, decisions ->
      case decisions do
        decisions when is_list(decisions) ->
          invalid = Enum.reject(decisions, &is_map(&1))
          if invalid == [], do: [], else: [decisions: "must be a list of maps"]

        _ ->
          [decisions: "must be a list"]
      end
    end)
  end

  defp validate_annotations(changeset) do
    validate_change(changeset, :annotations, fn :annotations, annotations ->
      case annotations do
        annotations when is_list(annotations) ->
          invalid = Enum.reject(annotations, &is_map(&1))
          if invalid == [], do: [], else: [annotations: "must be a list of maps"]

        _ ->
          [annotations: "must be a list"]
      end
    end)
  end

  defp validate_section_locks(changeset) do
    validate_change(changeset, :section_locks, fn :section_locks, locks ->
      case locks do
        locks when is_list(locks) ->
          invalid = Enum.reject(locks, &is_map(&1))
          if invalid == [], do: [], else: [section_locks: "must be a list of maps"]

        _ ->
          [section_locks: "must be a list"]
      end
    end)
  end

  defp validate_conflicts(changeset) do
    validate_change(changeset, :conflicts, fn :conflicts, conflicts ->
      case conflicts do
        conflicts when is_list(conflicts) ->
          invalid = Enum.reject(conflicts, &is_map(&1))
          if invalid == [], do: [], else: [conflicts: "must be a list of maps"]

        _ ->
          [conflicts: "must be a list"]
      end
    end)
  end

  defp validate_performance_metrics(changeset) do
    changeset
    |> validate_number(:edit_count, greater_than_or_equal_to: 0)
    |> validate_number(:decision_count, greater_than_or_equal_to: 0)
    |> validate_number(:conflict_count, greater_than_or_equal_to: 0)
    |> validate_number(:consensus_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:sync_version, greater_than: 0)
  end

  defp validate_timing(changeset) do
    started_at = get_field(changeset, :started_at)
    ended_at = get_field(changeset, :ended_at)
    last_activity_at = get_field(changeset, :last_activity_at)

    changeset
    |> validate_start_before_end(started_at, ended_at)
    |> validate_activity_timing(started_at, last_activity_at)
  end

  defp validate_start_before_end(changeset, nil, _), do: changeset
  defp validate_start_before_end(changeset, _, nil), do: changeset

  defp validate_start_before_end(changeset, started_at, ended_at) do
    if DateTime.after?(started_at, ended_at) do
      add_error(changeset, :ended_at, "must be after started_at")
    else
      changeset
    end
  end

  defp validate_activity_timing(changeset, nil, _), do: changeset
  defp validate_activity_timing(changeset, _, nil), do: changeset

  defp validate_activity_timing(changeset, started_at, last_activity_at) do
    if DateTime.after?(started_at, last_activity_at) do
      add_error(changeset, :last_activity_at, "must be after started_at")
    else
      changeset
    end
  end

  # Database functions

  @doc """
  Creates a new session collaboration.
  """
  @spec create(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Executes create.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.create(arg_1)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.create(arg_2)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.create(arg_3)
    result
  """
  def create(attrs \\ %{}) do
    attrs = Map.put_new(attrs, :started_at, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second))

    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing session collaboration.
  """
  @spec update(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Executes update.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.update(match_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.update(match_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.update(match_3, %{})
    result
  """
  def update(%__MODULE__{} = collaboration, attrs) do
    collaboration
    |> changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a session collaboration.
  """
  @spec delete(t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Executes delete.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.delete(match_1)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.delete(match_2)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.delete(match_3)
    result
  """
  def delete(%__MODULE__{} = collaboration) do
    Repo.delete(collaboration)
  end

  @doc """
  Gets a session collaboration by ID.
  """
  @spec get!(String.t()) :: t()
  def get!(id) do
    Repo.get!(__MODULE__, id)
  end

  @doc """
  Gets a session collaboration by session ID.
  """
  @spec get_by_session_id(String.t()) :: t() | nil
  @doc """
  Gets by session id given session id.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.get_by_session_id("id_1")
    {:ok, result}

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.get_by_session_id("id_2")
    {:ok, result}

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.get_by_session_id("id_3")
    {:ok, result}
  """
  def get_by_session_id(session_id) do
    Repo.get_by(__MODULE__, session_id: session_id)
  end

  @doc """
  Lists active collaborations.
  """
  @spec list_active() :: [t()]
  def list_active do
    from(c in __MODULE__, where: c.status == "active")
    |> order_by([c], desc: c.started_at)
    |> Repo.all()
  end

  @doc """
  Lists collaborations involving a specific user.
  """
  @spec list_by_participant(String.t()) :: [t()]
  @doc """
  Lists by participant given user id.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.list_by_participant("id_1")
    [...]

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.list_by_participant("id_2")
    [...]

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.list_by_participant("id_3")
    [...]
  """
  def list_by_participant(user_id) do
    from(c in __MODULE__, where: ^user_id in c.participants)
    |> order_by([c], desc: c.started_at)
    |> Repo.all()
  end

  @doc """
  Adds an edit event to the collaboration.
  """
  @spec add_edit(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Adds edit given edit event.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.add_edit(match_1, arg_1)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.add_edit(match_2, arg_2)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.add_edit(match_3, arg_3)
    result
  """
  def add_edit(%__MODULE__{} = collaboration, edit_event) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    edit_event =
      edit_event
      |> Map.put_new(:timestamp, now)
      |> Map.put_new(:operation, :update)

    updated_events = collaboration.edit_events ++ [edit_event]

    collaboration
    |> changeset(%{
      edit_events: updated_events,
      edit_count: collaboration.edit_count + 1,
      sync_version: collaboration.sync_version + 1,
      last_activity_at: now
    })
    |> Repo.update()
  end

  @doc """
  Updates cursor position for a user.
  """
  @spec update_cursor(t(), String.t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Updates cursor given user id and given cursor data.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.update_cursor(match_1, "id_1", arg_1)
    {:ok, updated}

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.update_cursor(match_2, "id_2", arg_2)
    {:ok, updated}

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.update_cursor(match_3, "id_3", arg_3)
    {:ok, updated}
  """
  def update_cursor(%__MODULE__{} = collaboration, user_id, cursor_data) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    cursor_data =
      cursor_data
      |> Map.put(:user_id, user_id)
      |> Map.put(:last_update, now)

    # Remove old cursor position for this user
    updated_positions =
      collaboration.cursor_positions
      |> Enum.reject(&(&1["user_id"] == user_id))
      |> Kernel.++([cursor_data])

    collaboration
    |> changeset(%{
      cursor_positions: updated_positions,
      last_activity_at: now
    })
    |> Repo.update()
  end

  @doc """
  Adds a collaborative decision proposal.
  """
  @spec propose_decision(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Executes propose decision.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.propose_decision(match_1, arg_1)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.propose_decision(match_2, arg_2)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.propose_decision(match_3, arg_3)
    result
  """
  def propose_decision(%__MODULE__{} = collaboration, decision_data) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    decision =
      decision_data
      |> Map.put_new(:id, Ecto.UUID.generate())
      |> Map.put_new(:votes, %{})
      |> Map.put_new(:status, "pending")
      |> Map.put(:proposed_at, now)

    updated_decisions = collaboration.decisions ++ [decision]

    collaboration
    |> changeset(%{
      decisions: updated_decisions,
      decision_count: collaboration.decision_count + 1,
      last_activity_at: now
    })
    |> Repo.update()
  end

  @doc """
  Adds a vote to a decision.
  """
  @spec add_vote(t(), String.t(), String.t(), :approve | :reject | :abstain) ::
          {:ok, t()} | {:error, Ecto.Changeset.t()}
  def add_vote(%__MODULE__{} = collaboration, decision_id, user_id, vote) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    updated_decisions =
      Enum.map(collaboration.decisions, fn decision ->
        if decision["id"] == decision_id do
          votes = Map.get(decision, "votes", %{}) |> Map.put(user_id, to_string(vote))
          Map.put(decision, "votes", votes)
        else
          decision
        end
      end)

    collaboration
    |> changeset(%{
      decisions: updated_decisions,
      last_activity_at: now
    })
    |> Repo.update()
  end

  @doc """
  Finalizes a decision based on votes.
  """
  @spec finalize_decision(t(), String.t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Executes finalize decision.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.finalize_decision(match_1, "id_1")
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.finalize_decision(match_2, "id_2")
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.finalize_decision(match_3, "id_3")
    result
  """
  def finalize_decision(%__MODULE__{} = collaboration, decision_id) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    updated_decisions =
      Enum.map(collaboration.decisions, fn decision ->
        if decision["id"] == decision_id do
          votes = Map.get(decision, "votes", %{})
          approvals = Enum.count(votes, fn {_, vote} -> vote == "approve" end)
          rejections = Enum.count(votes, fn {_, vote} -> vote == "reject" end)

          status = if approvals > rejections, do: "approved", else: "rejected"

          decision
          |> Map.put("status", status)
          |> Map.put("finalized_at", now)
        else
          decision
        end
      end)

    # First update the collaboration
    with changeset <- changeset(collaboration, %{
           decisions: updated_decisions,
           last_activity_at: now
         }),
         {:ok, updated_collab} <- Repo.update(changeset) do
      # Then recalculate consensus score on the updated struct
      calculate_consensus_score(updated_collab)
    end
  end

  @doc """
  Adds an annotation/comment to a section.
  """
  @spec add_annotation(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Adds annotation given annotation data.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.add_annotation(match_1, arg_1)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.add_annotation(match_2, arg_2)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.add_annotation(match_3, arg_3)
    result
  """
  def add_annotation(%__MODULE__{} = collaboration, annotation_data) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    annotation =
      annotation_data
      |> Map.put_new(:id, Ecto.UUID.generate())
      |> Map.put_new(:thread, [])
      |> Map.put_new(:resolved, false)
      |> Map.put(:created_at, now)

    updated_annotations = collaboration.annotations ++ [annotation]

    collaboration
    |> changeset(%{
      annotations: updated_annotations,
      last_activity_at: now
    })
    |> Repo.update()
  end

  @doc """
  Locks a session section for exclusive editing.
  """
  @spec lock_section(t(), String.t(), String.t(), integer()) ::
          {:ok, t()} | {:error, :already_locked | Ecto.Changeset.t()}
  def lock_section(%__MODULE__{} = collaboration, section, user_id, duration_seconds \\ 300) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    expires_at = DateTime.add(now, duration_seconds, :second)

    # Check if section is already locked
    existing_lock =
      Enum.find(collaboration.section_locks, fn lock ->
        lock["section"] == section and
        case DateTime.from_iso8601(lock["expires_at"]) do
          {:ok, expires_at, _} -> DateTime.after?(expires_at, now)
          _ -> false
        end
      end)

    if existing_lock do
      {:error, :already_locked}
    else
      lock = %{
        section: section,
        locked_by: user_id,
        locked_at: now,
        expires_at: expires_at
      }

      # Remove expired locks
      updated_locks =
        collaboration.section_locks
        |> Enum.reject(fn lock ->
          case DateTime.from_iso8601(lock["expires_at"]) do
            {:ok, expires_at, _} -> DateTime.before?(expires_at, now)
            _ -> true
          end
        end)
        |> Kernel.++([lock])

      collaboration
      |> changeset(%{
        section_locks: updated_locks,
        last_activity_at: now
      })
      |> Repo.update()
    end
  end

  @doc """
  Unlocks a session section.
  """
  @spec unlock_section(t(), String.t(), String.t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Executes unlock section.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.unlock_section(match_1, arg_1, "id_1")
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.unlock_section(match_2, arg_2, "id_2")
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.unlock_section(match_3, arg_3, "id_3")
    result
  """
  def unlock_section(%__MODULE__{} = collaboration, section, user_id) do
    updated_locks =
      Enum.reject(collaboration.section_locks, fn lock ->
        lock["section"] == section and lock["locked_by"] == user_id
      end)

    collaboration
    |> changeset(%{
      section_locks: updated_locks,
      last_activity_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })
    |> Repo.update()
  end

  @doc """
  Records a conflict detected during synchronization.
  """
  @spec add_conflict(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Adds conflict given conflict data.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.add_conflict(match_1, arg_1)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.add_conflict(match_2, arg_2)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.add_conflict(match_3, arg_3)
    result
  """
  def add_conflict(%__MODULE__{} = collaboration, conflict_data) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    conflict =
      conflict_data
      |> Map.put_new(:id, Ecto.UUID.generate())
      |> Map.put_new(:resolved, false)
      |> Map.put(:detected_at, now)

    updated_conflicts = collaboration.conflicts ++ [conflict]

    collaboration
    |> changeset(%{
      conflicts: updated_conflicts,
      conflict_count: collaboration.conflict_count + 1,
      status: "conflict",
      last_activity_at: now
    })
    |> Repo.update()
  end

  @doc """
  Resolves a conflict with merge strategy.
  """
  @spec resolve_conflict(t(), String.t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Executes resolve conflict.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.resolve_conflict(match_1, "id_1", arg_1)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.resolve_conflict(match_2, "id_2", arg_2)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.resolve_conflict(match_3, "id_3", arg_3)
    result
  """
  def resolve_conflict(%__MODULE__{} = collaboration, conflict_id, resolution_data) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    updated_conflicts =
      Enum.map(collaboration.conflicts, fn conflict ->
        if conflict["id"] == conflict_id do
          conflict
          |> Map.put("resolved", true)
          |> Map.put("resolution", resolution_data)
          |> Map.put("resolved_at", now)
        else
          conflict
        end
      end)

    # Check if all conflicts are resolved
    all_resolved = Enum.all?(updated_conflicts, & &1["resolved"])
    status = if all_resolved, do: "active", else: "conflict"

    collaboration
    |> changeset(%{
      conflicts: updated_conflicts,
      status: status,
      last_activity_at: now
    })
    |> Repo.update()
  end

  @doc """
  Updates merged session content.
  """
  @spec update_merged_content(t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Updates merged content given content updates.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.update_merged_content(match_1, ~D[2024-01-01])
    {:ok, updated}

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.update_merged_content(match_2, ~D[2024-01-02])
    {:ok, updated}

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.update_merged_content(match_3, ~D[2024-01-03])
    {:ok, updated}
  """
  def update_merged_content(%__MODULE__{} = collaboration, content_updates) do
    updated_content = Map.merge(collaboration.merged_content, content_updates)

    collaboration
    |> changeset(%{
      merged_content: updated_content,
      sync_version: collaboration.sync_version + 1,
      last_activity_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })
    |> Repo.update()
  end

  @doc """
  Ends a collaboration session.
  """
  @spec end_collaboration(t(), String.t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Executes end collaboration.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.end_collaboration(match_1, arg_1)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.end_collaboration(match_2, arg_2)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.end_collaboration(match_3, arg_3)
    result
  """
  def end_collaboration(%__MODULE__{} = collaboration, final_status \\ "completed") do
    collaboration
    |> changeset(%{
      status: final_status,
      ended_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    })
    |> Repo.update()
  end

  @doc """
  Calculates and updates consensus score based on decisions.
  """
  @spec calculate_consensus_score(t()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  @doc """
  Calculates consensus score.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.calculate_consensus_score(match_1)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.calculate_consensus_score(match_2)
    result

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.calculate_consensus_score(match_3)
    result
  """
  def calculate_consensus_score(%__MODULE__{} = collaboration) do
    score =
      if collaboration.decision_count > 0 do
        approved =
          Enum.count(collaboration.decisions, fn decision ->
            decision["status"] == "approved"
          end)

        approved / collaboration.decision_count
      else
        0.5
      end

    collaboration
    |> changeset(%{consensus_score: Decimal.from_float(score)})
    |> Repo.update()
  end

  @doc """
  Checks if collaboration is active.
  """
  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{} = collaboration) do
    collaboration.status in ["active", "paused"]
  end

  @doc """
  Gets collaboration statistics.
  """
  @spec get_stats(t()) :: map()
  @doc """
  Gets stats.

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.get_stats(match_1)
    {:ok, result}

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.get_stats(match_2)
    {:ok, result}

    iex> PrismaticIrPvm.Schemas.SessionCollaboration.get_stats(match_3)
    {:ok, result}
  """
  def get_stats(%__MODULE__{} = collaboration) do
    duration =
      if collaboration.started_at and collaboration.ended_at do
        DateTime.diff(collaboration.ended_at, collaboration.started_at, :millisecond)
      end

    %{
      status: collaboration.status,
      participants_count: length(collaboration.participants),
      edit_count: collaboration.edit_count,
      decision_count: collaboration.decision_count,
      conflict_count: collaboration.conflict_count,
      consensus_score: collaboration.consensus_score,
      sync_version: collaboration.sync_version,
      duration_ms: duration,
      started_at: collaboration.started_at,
      ended_at: collaboration.ended_at,
      last_activity_at: collaboration.last_activity_at
    }
  end
end
