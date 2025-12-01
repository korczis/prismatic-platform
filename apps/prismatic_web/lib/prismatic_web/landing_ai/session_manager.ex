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
  alias Prismatic.Kernel.Blackboard
  alias PrismaticWeb.LandingAI.Telemetry

  require Logger

  @session_ttl_minutes 30
  @guest_prefix "landing_ai_guest"
  # Session message limit (get_session_context implemented ✅)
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
  @spec get_or_create_session_id(term()) :: {:ok, term()} | {:error, term()}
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
    # PLAT-2025: ✅ IMPLEMENTED - Unified session storage with TTL support
    frame_name = "landing_ai_sessions"
    key = session_id

    session_data =
      Map.merge(
        %{
          session_id: session_id,
          session_type: :guest,
          context_type: :landing_page,
          features_discussed: [],
          message_count: 0,
          first_message_at: nil,
          last_activity_at: DateTime.truncate(DateTime.utc_now(), :second),
          created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          ttl_minutes: @session_ttl_minutes
        },
        context_attrs
      )

    # Store session in Blackboard using consistent frame/key structure
    :ok = Blackboard.put(frame_name, key, session_data)

    Logger.debug("Landing AI: Created session context", session_id: session_id)
    :ok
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
    # PLAT-2025: ✅ IMPLEMENTED - Consistent session retrieval from Blackboard
    frame_name = "landing_ai_sessions"
    key = session_id

    case Blackboard.get(frame_name, key) do
      nil ->
        Logger.debug("Landing AI: Session context not found", session_id: session_id)
        {:error, :session_not_found}

      session_data when is_map(session_data) ->
        Logger.debug("Landing AI: Retrieved session context", session_id: session_id)
        {:ok, session_data}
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
        last_activity_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })
  """
  @spec update_session_activity(session_id(), map()) :: :ok | {:error, term()}
  def update_session_activity(session_id, updates \\ %{}) do
    # PLAT-2025: ✅ IMPLEMENTED - TTL extension via Blackboard-backed session tracking
    # Updates last_activity_at timestamp to extend session lifetime
    frame = "landing_ai_sessions"
    key = session_id

    # Get current session data from Blackboard
    case Blackboard.get(frame, key) do
      nil ->
        # Session not found, create new session context
        Logger.debug("Landing AI: Creating new session context on activity update",
          session_id: session_id
        )

        create_session_context(session_id, updates)

      session_data when is_map(session_data) ->
        # Update existing session with new activity timestamp
        updated_session =
          session_data
          |> Map.merge(updates)
          |> Map.put(:last_activity_at, DateTime.truncate(DateTime.utc_now(), :second))

        # Store updated session back to Blackboard
        :ok = Blackboard.put(frame, key, updated_session)

        Logger.debug("Landing AI: Session activity updated",
          session_id: session_id,
          last_activity_at: updated_session.last_activity_at
        )

        :ok
    end
  end

  @doc """
  Extends the TTL of a session to prevent premature expiry.

  Resets the TTL timer for active sessions to the configured
  session timeout duration by updating the last_activity_at timestamp.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  `:ok` on success, `{:error, reason}` on failure

  ## Implementation

  PLAT-2025: ✅ IMPLEMENTED - Session TTL extension via activity tracking
  Updates last_activity_at timestamp to reset the expiration countdown.
  Cleanup process uses this timestamp to determine session expiry.
  """
  @spec extend_session_ttl(session_id()) :: :ok | {:error, term()}
  def extend_session_ttl(session_id) do
    # PLAT-2025: ✅ IMPLEMENTED - Extend TTL by updating activity timestamp
    update_session_activity(session_id, %{})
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
  @spec check_message_limit(term()) :: term()
  def check_message_limit(session_id) do
    case get_session_context(session_id) do
      {:ok, context} ->
        if context.message_count < @max_messages_per_session do
          {:ok, :within_limit}
        else
          {:error, :limit_exceeded}
        end

      {:error, :session_not_found} ->
        # New session - within limit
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
        # Existing session - update with new turn
        updated_count = context.message_count + 2
        updated_features = Enum.uniq(context.features_discussed ++ features_discussed)

        updates = %{
          message_count: updated_count,
          features_discussed: updated_features,
          first_message_at: context.first_message_at || DateTime.truncate(DateTime.utc_now(), :second)
        }

        Telemetry.session_activity(session_id, %{
          message_count: updated_count,
          features_discussed: updated_features
        })

        update_session_activity(session_id, updates)

      {:error, :session_not_found} ->
        # New session - create context
        create_session_context(session_id, %{
          message_count: 2,
          features_discussed: features_discussed,
          first_message_at: DateTime.truncate(DateTime.utc_now(), :second)
        })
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
    # PLAT-2025: ✅ IMPLEMENTED - Cleanup expired sessions using consistent storage
    cutoff_time = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-@session_ttl_minutes, :minute)
    frame_name = "landing_ai_sessions"
    blackboard_table = :prismatic_kernel_blackboard

    try do
      # Scan ETS table for expired sessions in our frame
      expired_keys =
        :ets.foldl(
          fn
            {{^frame_name, session_id}, session_data}, acc when is_map(session_data) ->
              # Check if session has expired based on last_activity_at
              case Map.get(session_data, :last_activity_at) do
                %DateTime{} = last_activity ->
                  if DateTime.before?(last_activity, cutoff_time) do
                    [session_id | acc]
                  else
                    acc
                  end

                _ ->
                  # No valid timestamp, consider expired
                  [session_id | acc]
              end

            _other, acc ->
              acc
          end,
          [],
          blackboard_table
        )

      # Delete expired sessions
      Enum.each(expired_keys, fn session_id ->
        Logger.debug("Landing AI: Cleaning up expired session", session_id: session_id)
        :ok = Blackboard.delete(frame_name, session_id)
      end)

      cleaned_count = length(expired_keys)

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
