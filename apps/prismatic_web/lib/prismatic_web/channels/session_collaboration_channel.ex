defmodule PrismaticWeb.SessionCollaborationChannel do
  @moduledoc """
  Phoenix Channel for real-time collaborative session editing.

  NOTE: This module is currently under development. SessionCollaboration
  schema functions are stubbed until Wave 2 implementation is complete.

  Handles WebSocket communication for multi-user session context development with
  sub-100ms latency, live cursor tracking, collaborative decision making, and
  intelligent conflict resolution.

  ## Channel Events

  ### Inbound (Client → Server)

  - `"session:join"` - Join collaboration session
  - `"session:edit"` - Session content changes from user
  - `"cursor:move"` - Cursor position updates
  - `"decision:propose"` - Propose new decision
  - `"decision:vote"` - Vote on existing decision
  - `"annotation:add"` - Add comment/annotation
  - `"lock:request"` - Request exclusive edit lock on section
  - `"lock:release"` - Release edit lock

  ### Outbound (Server → Client)

  - `"session:updated"` - Session content updated by other user
  - `"cursor:moved"` - Other user cursor position changed
  - `"decision:proposed"` - New decision proposed
  - `"decision:voted"` - Vote cast on decision
  - `"decision:finalized"` - Decision reached consensus
  - `"annotation:added"` - New annotation added
  - `"lock:granted"` - Edit lock granted
  - `"lock:denied"` - Edit lock denied
  - `"conflict:detected"` - Merge conflict detected
  - `"user:joined"` - User joined collaboration
  - `"user:left"` - User left collaboration

  ## Usage

      # Client-side JavaScript
      channel = socket.channel("session_collaboration:session-123", {})

      channel.join()
        .receive("ok", resp => { console.log("Joined successfully", resp) })
        .receive("error", resp => { console.log("Unable to join", resp) })

      // Send edit
      channel.push("session:edit", {
        content: "updated content",
        cursor_position: 150,
        edit_type: "insert"
      })

      // Listen for updates
      channel.on("session:updated", payload => {
        updateSessionContent(payload.content)
      })

  ## Performance

  - Sub-100ms event broadcasting
  - Efficient diffing for large content
  - Smart throttling for cursor events
  - Conflict detection and resolution
  """

  use PrismaticWeb, :channel

  # TODO(PLAT-12089): Implement Presence module and SessionCollaboration schema for real-time collaboration [priority:medium]
  # Includes: Phoenix.Presence tracking, SessionCollaboration schema, participant management, annotation system

  # Re-enable when Presence module is implemented (see TODO(PLAT-12089))
  # alias Phoenix.Presence
  alias Phoenix.PubSub
  alias PrismaticClaude.SessionContext.CollaborativeDecisions
  alias PrismaticClaude.SessionContext.SyncEngine

  # Re-enable when SessionCollaboration schema is implemented (see TODO(PLAT-12089))
  # alias PrismaticIrPvm.Schemas.SessionCollaboration

  require Logger

  @doc """
  Join a session collaboration channel.

  Adds user to collaboration, initializes presence tracking, and sends
  current session state.
  """
  @impl true
  def join("session_collaboration:" <> session_id, payload, socket) do
    user_id = Map.get(payload, "user_id") || generate_user_id()
    user_name = Map.get(payload, "user_name") || "User #{String.slice(user_id, 0, 8)}"

    # See module-level TODO(PLAT-12089) for SessionCollaboration schema implementation
    case stub_get_by_session_id(session_id) do
      {:ok, _collaboration} ->
        # Add user to collaboration
        {:ok, updated_collaboration} =
          stub_add_participant(session_id, %{
            user_id: user_id,
            name: user_name,
            joined_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          })

        # Track presence - see module-level TODO(PLAT-12089) for Presence implementation
        # _presence_data = %{
        #   user_id: user_id,
        #   name: user_name,
        #   joined_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        #   cursor_position: nil,
        #   active_section: nil
        # }

        send(self(), :after_join)

        socket =
          socket
          |> assign(:session_id, session_id)
          |> assign(:user_id, user_id)
          |> assign(:user_name, user_name)

        # Subscribe to session events
        PubSub.subscribe(PrismaticWeb.PubSub, "session_collab:#{session_id}")

        # Track presence - see module-level TODO(PLAT-12089) for Presence implementation
        # Presence.track(socket, user_id, presence_data)

        # Send current state
        collaboration_state = %{
          session_id: session_id,
          content: updated_collaboration.content,
          participants: updated_collaboration.participants,
          decisions: updated_collaboration.decisions,
          annotations: updated_collaboration.annotations,
          locks: updated_collaboration.locks,
          version: updated_collaboration.version
        }

        {:ok, collaboration_state, socket}

      {:error, :not_found} ->
        # Create new collaboration
        {:ok, collaboration} =
          stub_create_collaboration(%{
            session_id: session_id,
            status: :active,
            participants: [
              %{
                user_id: user_id,
                name: user_name,
                joined_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
              }
            ],
            content: load_session_content(session_id),
            decisions: [],
            annotations: [],
            locks: [],
            events: []
          })

        # Track presence - see module-level TODO(PLAT-12089) for Presence implementation
        # _presence_data = %{
        #   user_id: user_id,
        #   name: user_name,
        #   joined_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        # }

        send(self(), :after_join)

        socket =
          socket
          |> assign(:session_id, session_id)
          |> assign(:user_id, user_id)
          |> assign(:user_name, user_name)

        # See module-level TODO(PLAT-12089) for Presence implementation
        # Presence.track(socket, user_id, presence_data)

        collaboration_state = %{
          session_id: session_id,
          content: collaboration.content,
          participants: collaboration.participants,
          decisions: collaboration.decisions,
          annotations: collaboration.annotations,
          locks: collaboration.locks,
          version: collaboration.version
        }

        {:ok, collaboration_state, socket}

      {:error, reason} ->
        Logger.error("[SessionCollaboration] Failed to join session #{session_id}: #{inspect(reason)}")
        {:error, %{reason: "Unable to join session"}}
    end
  end

  def join(_topic, _payload, _socket) do
    {:error, %{reason: "Invalid channel topic"}}
  end

  @doc """
  Handle inbound channel events from clients.

  ## Event Types

  ### "session:edit"
  Processes session content edits from users, detects conflicts, applies merge
  strategies, and broadcasts updates to other participants.

  ### "cursor:move"
  Handles cursor position updates with throttling to maintain performance.
  Broadcasts cursor movements to other users (throttled to 100ms intervals).

  ### "decision:propose"
  Creates new collaborative decisions for team voting.

  ### "decision:vote"
  Processes votes on decisions, checks for consensus, and auto-finalizes
  if criteria are met.

  ### "annotation:add"
  Adds comments/annotations to specific lines or sections of session content.

  ### "lock:request"
  Grants exclusive edit rights for specific sections to prevent conflicts.
  Locks expire after 5 minutes.

  ### "lock:release"
  Releases exclusive edit locks when user finishes editing section.

  ### "conflict:resolve"
  Applies chosen conflict resolution strategy and updates session content.
  """
  @impl true
  def handle_in("session:edit", %{"content" => content} = payload, socket) do
    session_id = socket.assigns.session_id
    user_id = socket.assigns.user_id

    edit_data = %{
      user_id: user_id,
      content: content,
      cursor_position: Map.get(payload, "cursor_position"),
      edit_type: Map.get(payload, "edit_type") || "update",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    case SyncEngine.sync_session_changes(session_id, edit_data) do
      {:ok, :synced} ->
        # No conflicts, broadcast update to other users
        broadcast_from!(socket, "session:updated", %{
          content: content,
          user_id: user_id,
          user_name: socket.assigns.user_name,
          edit_type: edit_data.edit_type,
          timestamp: edit_data.timestamp
        })

        # Record event - TODO(PLAT-12087): Implement SessionCollaboration.record_event
        # SessionCollaboration.record_event(session_id, %{
        #   type: "session_edit",
        #   user_id: user_id,
        #   data: edit_data,
        #   timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        # })

        {:reply, :ok, socket}

      {:conflict, conflict_data} ->
        # Conflict detected, attempt auto-resolution
        case SyncEngine.resolve_conflicts(session_id, conflict_data, :auto) do
          {:ok, resolution} ->
            # Auto-merge successful - use resolved_content key from SyncEngine
            resolved_content = Map.get(resolution, :resolved_content, "")

            broadcast_from!(socket, "session:updated", %{
              content: resolved_content,
              user_id: user_id,
              user_name: socket.assigns.user_name,
              edit_type: "auto_merged",
              resolution: resolution
            })

            {:reply, {:ok, %{merged: true, content: resolved_content}}, socket}

          {:error, :manual_resolution_required} ->
            # Send conflict to user for manual resolution
            push(socket, "conflict:detected", %{
              conflict_id: conflict_data.id,
              ours: conflict_data.ours,
              theirs: conflict_data.theirs,
              base: conflict_data.base,
              merge_strategies: ["ours", "theirs", "three_way", "manual"]
            })

            {:reply, {:error, %{conflict: true, conflict_id: conflict_data.id}}, socket}
        end

      {:error, reason} ->
        Logger.error("[SessionCollaboration] Sync failed for session #{session_id}: #{inspect(reason)}")
        {:reply, {:error, %{reason: "Sync failed"}}, socket}
    end
  end

  def handle_in("cursor:move", %{"position" => position}, socket) do
    user_id = socket.assigns.user_id
    user_name = socket.assigns.user_name

    # Update presence with cursor position - TODO(PLAT-12087): Implement Presence module
    # Presence.update(socket, user_id, fn presence ->
    #   %{presence | cursor_position: position}
    # end)

    # Throttled broadcast (only send every 100ms)
    if should_broadcast_cursor?(socket) do
      broadcast_from!(socket, "cursor:moved", %{
        user_id: user_id,
        user_name: user_name,
        position: position
      })

      # Update throttle timestamp
      Process.put(:last_cursor_broadcast, System.monotonic_time(:millisecond))
    end

    {:noreply, socket}
  end

  def handle_in("decision:propose", %{"decision" => decision_data}, socket) do
    session_id = socket.assigns.session_id
    user_id = socket.assigns.user_id

    proposal =
      Map.merge(decision_data, %{
        "proposed_by" => user_id,
        "proposed_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        "session_id" => session_id
      })

    {:ok, decision} = CollaborativeDecisions.create_decision(session_id, proposal)

    # Broadcast new decision to all participants
    # Use decision_type key (schema field name) and provide defaults for optional fields
    broadcast!(socket, "decision:proposed", %{
      decision_id: decision.id,
      title: decision.title,
      description: decision.description,
      type: Map.get(decision, :decision_type, :general),
      proposed_by: user_id,
      proposed_by_name: socket.assigns.user_name,
      voting_type: Map.get(decision, :voting_type, :simple_majority)
    })

    {:reply, {:ok, %{decision_id: decision.id}}, socket}
  end

  def handle_in("decision:vote", %{"decision_id" => decision_id, "vote" => vote}, socket) do
    session_id = socket.assigns.session_id
    user_id = socket.assigns.user_id

    case CollaborativeDecisions.cast_vote(session_id, decision_id, user_id, vote) do
      {:ok, decision} ->
        # Broadcast vote to all participants
        broadcast!(socket, "decision:voted", %{
          decision_id: decision_id,
          user_id: user_id,
          user_name: socket.assigns.user_name,
          vote: vote,
          votes: decision.votes,
          consensus_score: decision.consensus_score
        })

        # Check if decision should be finalized
        if decision.status == :finalized do
          broadcast!(socket, "decision:finalized", %{
            decision_id: decision_id,
            final_status: decision.final_decision,
            consensus_score: decision.consensus_score,
            finalized_at: decision.finalized_at
          })
        end

        {:reply, :ok, socket}

      {:error, reason} ->
        {:reply, {:error, %{reason: reason}}, socket}
    end
  end

  def handle_in("annotation:add", %{"annotation" => annotation_data}, socket) do
    _session_id = socket.assigns.session_id
    user_id = socket.assigns.user_id

    annotation =
      Map.merge(annotation_data, %{
        "user_id" => user_id,
        "user_name" => socket.assigns.user_name,
        "created_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })

    # See module-level TODO(PLAT-12089) for add_annotation implementation
    # Broadcast annotation to all participants
    broadcast!(socket, "annotation:added", annotation)
    {:reply, :ok, socket}
  end

  def handle_in("lock:request", %{"section" => section_data}, socket) do
    session_id = socket.assigns.session_id
    user_id = socket.assigns.user_id

    lock_request =
      Map.merge(section_data, %{
        "user_id" => user_id,
        "user_name" => socket.assigns.user_name,
        "requested_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        # 5 minute lock
        "expires_at" =>
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(300, :second)
      })

    case SyncEngine.lock_session_section(session_id, lock_request) do
      {:ok, lock} ->
        # Broadcast lock granted
        broadcast!(socket, "lock:granted", %{
          lock_id: Map.get(lock, "id"),
          user_id: user_id,
          user_name: socket.assigns.user_name,
          section: Map.get(lock, "section"),
          expires_at: Map.get(lock, "expires_at")
        })

        {:reply, {:ok, %{lock_id: Map.get(lock, "id"), expires_at: Map.get(lock, "expires_at")}}, socket}

      {:error, :section_locked} ->
        {:reply, {:error, %{reason: "Section already locked"}}, socket}

      {:error, reason} ->
        {:reply, {:error, %{reason: reason}}, socket}
    end
  end

  def handle_in("lock:release", %{"lock_id" => lock_id}, socket) do
    session_id = socket.assigns.session_id
    user_id = socket.assigns.user_id

    {:ok, _} = SyncEngine.release_lock(session_id, lock_id, user_id)

    # Broadcast lock released
    broadcast!(socket, "lock:released", %{
      lock_id: lock_id,
      user_id: user_id,
      released_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    })

    {:reply, :ok, socket}
  end

  def handle_in("conflict:resolve", %{"conflict_id" => conflict_id, "strategy" => strategy}, socket) do
    session_id = socket.assigns.session_id

    case SyncEngine.resolve_conflicts(session_id, %{id: conflict_id}, strategy) do
      {:ok, resolution} ->
        # Broadcast resolution to all participants - use resolved_content key
        resolved_content = Map.get(resolution, :resolved_content, "")

        broadcast!(socket, "conflict:resolved", %{
          conflict_id: conflict_id,
          strategy: strategy,
          merged_content: resolved_content,
          resolved_by: socket.assigns.user_id,
          resolved_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        })

        {:reply, {:ok, %{merged_content: resolved_content}}, socket}

      {:error, reason} ->
        {:reply, {:error, %{reason: reason}}, socket}
    end
  end

  @doc """
  Handle asynchronous events.

  ## Event Types

  ### :after_join
  Announces new user to existing participants after successful channel join.

  ### %{event: "presence_diff"}
  Forwards presence state changes (user joins/leaves) to clients.
  """
  @impl true
  def handle_info(:after_join, socket) do
    # See module-level TODO(PLAT-12089) for Presence module implementation
    # Get current presence list
    # presences = Presence.list(socket)

    # Broadcast user joined to other participants
    broadcast_from!(socket, "user:joined", %{
      user_id: socket.assigns.user_id,
      user_name: socket.assigns.user_name,
      joined_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      total_participants: 1
    })

    # Send presence list to new user
    # push(socket, "presence:state", presences)

    {:noreply, socket}
  end

  @impl true
  def handle_info(%{event: "presence_diff", payload: diff}, socket) do
    push(socket, "presence:diff", diff)
    {:noreply, socket}
  end

  @doc """
  Handle user disconnections.

  Removes user from collaboration and announces departure.
  """
  @impl true
  def terminate(reason, socket) do
    session_id = Map.get(socket.assigns, :session_id)
    user_id = Map.get(socket.assigns, :user_id)

    if session_id && user_id do
      # Remove user from collaboration - TODO(PLAT-12087): Implement SessionCollaboration.remove_participant
      # SessionCollaboration.remove_participant(session_id, user_id)

      # Broadcast user left
      broadcast_from!(socket, "user:left", %{
        user_id: user_id,
        left_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        reason: reason
      })

      # Release any locks held by user
      SyncEngine.release_user_locks(session_id, user_id)
    end

    :ok
  end

  # Private helper functions

  defp load_session_content(session_id) do
    case File.read(".claude/session-context/#{session_id}-session.md") do
      {:ok, content} -> content
      {:error, _} -> "# New Session #{session_id}\n\n## Objective\n\n## Actions\n\n"
    end
  end

  defp generate_user_id do
    16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end

  defp should_broadcast_cursor?(_socket) do
    last_broadcast = Process.get(:last_cursor_broadcast, 0)
    current_time = System.monotonic_time(:millisecond)

    # Throttle to max 10 cursor broadcasts per second (100ms minimum interval)
    current_time - last_broadcast >= 100
  end

  # Stub functions - TODO(PLAT-12087): Replace with real SessionCollaboration schema
  # Returns {:ok, collaboration} if session exists (e.g. session_id starts with "existing-")
  # Returns {:error, :not_found} for new sessions
  defp stub_get_by_session_id(session_id) do
    # Check if there's an existing collaboration for this session
    # For now, use simple logic: sessions starting with "existing-" are found
    if String.starts_with?(session_id, "existing-") do
      {:ok,
       %{
         content: load_session_content(session_id),
         participants: [],
         decisions: [],
         annotations: [],
         locks: [],
         version: 1
       }}
    else
      {:error, :not_found}
    end
  end

  defp stub_add_participant(_session_id, participant) do
    {:ok,
     %{
       content: "",
       participants: [participant],
       decisions: [],
       annotations: [],
       locks: [],
       version: 1
     }}
  end

  defp stub_create_collaboration(attrs) do
    {:ok, Map.merge(attrs, %{version: 1, id: generate_user_id()})}
  end
end
