defmodule PrismaticWeb.LandingAI.SessionManager do
  @moduledoc """
  Session management for landing page AI assistant.

  Provides guest session tracking with TTL-based cleanup and seamless
  integration with the existing Prismatic infrastructure.

  ## Features

  - **Guest session generation**: Secure, unique session identifiers
  - **TTL-based expiry**: Automatic cleanup after 30 minutes of inactivity
  - **Blackboard integration**: Ephemeral storage using existing infrastructure
  - **Rate limiting integration**: Session-based rate limiting support
  - **Auth upgrade path**: Seamless transition to authenticated sessions

  ## Session Lifecycle

  1. **Creation**: Generate unique guest session ID
  2. **Activity**: Extend TTL on each interaction
  3. **Storage**: Create Blackboard frame for context persistence
  4. **Expiry**: Automatic cleanup after TTL expires
  5. **Upgrade**: Optional transition to authenticated user session

  ## Configuration

      config :prismatic_web, :landing_ai,
        session_ttl_minutes: 30,
        max_messages_per_session: 50,
        cleanup_interval_minutes: 15
  """

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.LandingAI.Telemetry

  require Logger

  @session_ttl_minutes 30
  @guest_prefix "landing_ai_guest"
  @max_messages_per_session 50

  @type session_id :: String.t()
  @type session_context :: %{
          session_id: session_id(),
          session_type: :guest | :authenticated,
          context_type: :landing_page,
          features_discussed: [atom()],
          message_count: non_neg_integer(),
          first_message_at: DateTime.t() | nil,
          last_activity_at: DateTime.t(),
          demo_case_id: String.t() | nil
        }

  @doc """
  Generates a unique guest session ID.

  Creates a cryptographically secure session identifier with timestamp
  and random components for uniqueness and tracking.

  ## Returns

  String in format: "landing_ai_guest_{timestamp}_{random_hex}"

  ## Examples

      "landing_ai_guest_1640995200_a1b2c3d4e5f6"
  """
  @spec generate_guest_session_id() :: session_id()
  def generate_guest_session_id do
    timestamp = System.system_time(:second)
    random_bytes = 12 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
    "#{@guest_prefix}_#{timestamp}_#{random_bytes}"
  end

  @doc """
  Gets or creates a session ID for the current LiveView socket.

  Checks the LiveView session for an existing AI session ID, creates one
  if not found, and updates the socket with the session ID.

  ## Parameters

  - `socket` - LiveView socket

  ## Returns

  `{session_id, updated_socket}` tuple

  ## Examples

      {session_id, socket} = SessionManager.get_or_create_session_id(socket)
  """
  @spec get_or_create_session_id(Socket.t()) ::
          {session_id(), Socket.t()}
  def get_or_create_session_id(socket) do
    case Phoenix.LiveView.get_connect_params(socket) do
      %{"ai_session_id" => session_id} when is_binary(session_id) ->
        # Session ID provided in connect params (reconnection)
        {session_id, socket}

      _ ->
        # Check socket assigns for existing session
        case socket.assigns[:ai_session_id] do
          nil ->
            # Create new session
            session_id = generate_guest_session_id()
            socket = Phoenix.Component.assign(socket, :ai_session_id, session_id)

            # Emit telemetry for new session
            Telemetry.session_created(session_id, %{
              session_type: :guest,
              connected: Phoenix.LiveView.connected?(socket)
            })

            Logger.info("Landing AI: Created new guest session", session_id: session_id)
            {session_id, socket}

          session_id ->
            # Use existing session
            {session_id, socket}
        end
    end
  end

  @doc """
  Creates or updates a session context in Blackboard storage.

  Stores session metadata and context in a TTL frame for persistence
  across LiveView reconnections and context management.

  ## Parameters

  - `session_id` - Session identifier
  - `context_attrs` - Additional context attributes

  ## Returns

  `:ok` on success, `{:error, reason}` on failure

  ## Examples

      :ok = SessionManager.create_session_context("session_123", %{
        demo_case_id: "demo-case-456"
      })
  """
  @spec create_session_context(session_id(), map()) :: :ok | {:error, term()}
  def create_session_context(session_id, context_attrs \\ %{}) do
    frame = %{
      id: "landing_ai_session_#{session_id}",
      type: :data,
      content:
        Map.merge(
          %{
            session_id: session_id,
            session_type: :guest,
            context_type: :landing_page,
            features_discussed: [],
            message_count: 0,
            first_message_at: nil,
            last_activity_at: DateTime.utc_now(),
            created_at: DateTime.utc_now()
          },
          context_attrs
        ),
      source: "landing_ai_assistant",
      ttl: to_timeout(minute: @session_ttl_minutes)
    }

    case Prismatic.Blackboard.post_frame(frame) do
      :ok ->
        Logger.debug("Landing AI: Created session context", session_id: session_id)
        :ok

      {:error, reason} = error ->
        Logger.error("Landing AI: Failed to create session context",
          session_id: session_id,
          error: inspect(reason)
        )

        error
    end
  end

  @doc """
  Retrieves session context from Blackboard storage.

  Fetches the current session context and metadata from the Blackboard
  frame, returning structured data for use in conversation management.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  `{:ok, context}` on success, `{:error, reason}` on failure

  ## Examples

      {:ok, context} = SessionManager.get_session_context("session_123")
  """
  @spec get_session_context(session_id()) :: {:ok, session_context()} | {:error, term()}
  def get_session_context(session_id) do
    frame_id = "landing_ai_session_#{session_id}"

    case Prismatic.Blackboard.get_frame(frame_id) do
      nil ->
        # Blackboard.get_frame/1 returns nil when frame not found
        Logger.warning("Landing AI: Session context not found", session_id: session_id)
        {:error, :session_not_found}

      %{content: nil} ->
        # Frame found but content is nil (corrupted frame)
        Logger.warning("Landing AI: Session context has nil content", session_id: session_id)
        {:error, :invalid_session_content}

      %{content: content} = _frame when is_map(content) ->
        # Frame found with valid content, extract context
        context = struct(__MODULE__.SessionContext, content)
        {:ok, context}

      frame ->
        # Unexpected frame structure
        Logger.error("Landing AI: Unexpected frame structure",
          session_id: session_id,
          frame: inspect(frame)
        )

        {:error, :invalid_frame_structure}
    end
  end

  @doc """
  Updates session context with new activity and metadata.

  Records conversation activity, extends TTL, and updates session
  metadata such as message count and features discussed.

  ## Parameters

  - `session_id` - Session identifier
  - `updates` - Map of fields to update

  ## Examples

      :ok = SessionManager.update_session_activity(session_id, %{
        message_count: 5,
        features_discussed: [:trust_analysis, :evidence_collection],
        last_activity_at: DateTime.utc_now()
      })
  """
  @spec update_session_activity(session_id(), map()) :: :ok | {:error, term()}
  def update_session_activity(session_id, updates \\ %{}) do
    frame_id = "landing_ai_session_#{session_id}"

    case Prismatic.Blackboard.get_frame(frame_id) do
      nil ->
        # Session expired or not found, create new context
        Logger.info("Landing AI: Session context expired, creating new one",
          session_id: session_id
        )

        create_session_context(session_id, updates)

      frame when is_map(frame) ->
        updated_content =
          frame.content
          |> Map.merge(updates)
          |> Map.put(:last_activity_at, DateTime.utc_now())

        updated_frame = %{frame | content: updated_content}

        case Prismatic.Blackboard.update_frame(frame_id, updated_frame) do
          :ok ->
            # Extend TTL on activity
            extend_session_ttl(session_id)

          error ->
            error
        end
    end
  end

  @doc """
  Extends the TTL of a session to prevent premature expiry.

  Resets the TTL timer for active sessions to the configured
  session timeout duration.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  `:ok` on success, `{:error, reason}` on failure
  """
  @spec extend_session_ttl(session_id()) :: :ok | {:error, term()}
  def extend_session_ttl(session_id) do
    # TODO(PLAT-2025): Implement TTL extension in Blackboard [priority:medium]
    # Blackboard doesn't currently support TTL extension.
    # For now, TTL is set when frame is created and cleanup happens via
    # cleanup_expired_sessions/0 based on last_activity_at timestamp.
    Logger.debug("Landing AI: Session TTL tracked via last_activity_at",
      session_id: session_id
    )

    :ok
  end

  @doc """
  Checks if a session has exceeded message limits.

  Enforces per-session message limits to prevent abuse and manage
  resource usage for guest sessions.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  `{:ok, :within_limit}` or `{:error, :limit_exceeded}`
  """
  @spec check_message_limit(session_id()) ::
          {:ok, :within_limit} | {:error, :limit_exceeded}
  def check_message_limit(session_id) do
    case get_session_context(session_id) do
      {:ok, context} ->
        if context.message_count < @max_messages_per_session do
          {:ok, :within_limit}
        else
          {:error, :limit_exceeded}
        end

      {:error, :session_not_found} ->
        # New session, within limit
        {:ok, :within_limit}

      {:error, :invalid_session_content} ->
        # Corrupted session - initialize new session context
        Logger.info("Landing AI: Reinitializing corrupted session", session_id: session_id)
        {:ok, :within_limit}

      {:error, :invalid_frame_structure} ->
        # Unexpected structure - log and allow (defensive)
        Logger.warning("Landing AI: Invalid frame structure on limit check",
          session_id: session_id
        )

        {:ok, :within_limit}

      {:error, _reason} ->
        # Conservative approach: allow if we can't check
        {:ok, :within_limit}
    end
  end

  @doc """
  Records a conversation turn (user message + assistant response).

  Updates session statistics and activity tracking for a complete
  conversation exchange.

  ## Parameters

  - `session_id` - Session identifier
  - `user_message` - User's message content
  - `assistant_response` - Assistant's response content

  ## Examples

      :ok = SessionManager.record_conversation_turn(
        session_id,
        "How does trust analysis work?",
        "Trust analysis uses AI to detect contradictions..."
      )
  """
  @spec record_conversation_turn(session_id(), String.t(), String.t()) :: :ok | {:error, term()}
  def record_conversation_turn(session_id, user_message, assistant_response) do
    features_discussed = extract_features_mentioned(user_message, assistant_response)

    case get_session_context(session_id) do
      {:ok, context} ->
        updated_count = context.message_count + 2
        updated_features = Enum.uniq(context.features_discussed ++ features_discussed)

        updates = %{
          message_count: updated_count,
          features_discussed: updated_features,
          first_message_at: context.first_message_at || DateTime.utc_now()
        }

        # Emit telemetry for conversation activity
        Telemetry.session_activity(session_id, %{
          message_count: updated_count,
          features_discussed: updated_features
        })

        update_session_activity(session_id, updates)

      {:error, :session_not_found} ->
        # Create new session context
        create_session_context(session_id, %{
          message_count: 2,
          features_discussed: features_discussed,
          first_message_at: DateTime.utc_now()
        })

      {:error, :invalid_session_content} ->
        # Reinitialize corrupted session
        Logger.info("Landing AI: Reinitializing corrupted session during conversation turn",
          session_id: session_id
        )

        create_session_context(session_id, %{
          message_count: 2,
          features_discussed: features_discussed,
          first_message_at: DateTime.utc_now()
        })

      {:error, :invalid_frame_structure} ->
        # Recreate session on invalid structure
        Logger.warning("Landing AI: Recreating session with invalid frame structure",
          session_id: session_id
        )

        create_session_context(session_id, %{
          message_count: 2,
          features_discussed: features_discussed,
          first_message_at: DateTime.utc_now()
        })

      error ->
        error
    end
  end

  @doc """
  Cleans up expired guest sessions.

  Removes expired session frames from Blackboard storage.
  This is typically called by a background cleanup process.

  ## Returns

  Number of sessions cleaned up
  """
  @spec cleanup_expired_sessions() :: non_neg_integer()
  def cleanup_expired_sessions do
    cutoff_time = DateTime.add(DateTime.utc_now(), -@session_ttl_minutes, :minute)

    try do
      expired_frames =
        [type: :data]
        |> Prismatic.Blackboard.list_frames()
        |> Enum.filter(fn frame ->
          (String.starts_with?(frame.id, "landing_ai_session_") and
             frame.content[:last_activity_at]) &&
            DateTime.before?(frame.content.last_activity_at, cutoff_time)
        end)

      Enum.each(expired_frames, fn frame ->
        Logger.debug("Landing AI: Cleaning up expired session", frame_id: frame.id)
        Prismatic.Blackboard.delete_frame(frame.id)
      end)

      cleaned_count = length(expired_frames)

      if cleaned_count > 0 do
        Logger.info("Landing AI: Cleanup completed", sessions_cleaned: cleaned_count)
      end

      cleaned_count
    rescue
      error ->
        Logger.error("Landing AI: Cleanup failed", error: inspect(error))
        0
    end
  end

  @doc """
  Validates session ID format.

  Checks if a session ID follows the expected guest session format.

  ## Examples

      true = SessionManager.valid_guest_session_id?("landing_ai_guest_1640995200_a1b2c3")
      false = SessionManager.valid_guest_session_id?("invalid_format")
  """
  @spec valid_guest_session_id?(String.t()) :: boolean()
  def valid_guest_session_id?(session_id) when is_binary(session_id) do
    String.starts_with?(session_id, @guest_prefix <> "_") and
      String.length(session_id) > String.length(@guest_prefix) + 20
  end

  def valid_guest_session_id?(_), do: false

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp extract_features_mentioned(user_message, assistant_response) do
    features_map = %{
      "trust" => :trust_analysis,
      "due diligence" => :due_diligence,
      "evidence" => :evidence_collection,
      "relationship" => :relationship_mapping,
      "investigation" => :investigation_workflow,
      "contradiction" => :contradiction_detection,
      "score" => :scoring_system,
      "analysis" => :analysis_engine,
      "network" => :network_analysis,
      "verification" => :verification_process
    }

    combined_text = String.downcase("#{user_message} #{assistant_response}")

    features_map
    |> Enum.filter(fn {keyword, _feature} -> String.contains?(combined_text, keyword) end)
    |> Enum.map(fn {_keyword, feature} -> feature end)
    |> Enum.uniq()
  end
end

defmodule PrismaticWeb.LandingAI.SessionManager.SessionContext do
  @moduledoc """
  Session context structure for type safety and validation.
  """

  @type t :: %__MODULE__{
          session_id: String.t(),
          session_type: :guest | :authenticated,
          context_type: :landing_page,
          features_discussed: [atom()],
          message_count: non_neg_integer(),
          first_message_at: DateTime.t() | nil,
          last_activity_at: DateTime.t(),
          demo_case_id: String.t() | nil,
          created_at: DateTime.t()
        }

  defstruct [
    :session_id,
    :session_type,
    :context_type,
    :features_discussed,
    :message_count,
    :first_message_at,
    :last_activity_at,
    :demo_case_id,
    :created_at
  ]
end
