defmodule Prismatic.LLM.RuntimeAdapter do
  @moduledoc """
  Runtime Adapter v1 - Central orchestrator for LLM, Blackboard, MCP and UI integration.

  This module serves as the central nervous system for the Prismatic Platform, coordinating
  real-time communication between LLM providers, the Blackboard knowledge system, MCP agent
  orchestration, and LiveView UI components.

  ## Architecture

  ```
  User Input (UI) → RuntimeAdapter → {LLM, Blackboard, MCP} → Response → UI Update
  ```

  The RuntimeAdapter provides:
  - **Unified Request Processing**: Single entry point for all LLM interactions
  - **Blackboard Integration**: Automatic request/response logging to knowledge base
  - **MCP Coordination**: Agent orchestration via Model Context Protocol
  - **UI Broadcasting**: Real-time updates to LiveView components
  - **Error Handling**: Comprehensive error recovery and circuit breaking
  - **Telemetry**: Full observability and performance monitoring

  ## Features

  - **Provider Abstraction**: Supports Ollama, LM Studio, OpenAI, Anthropic
  - **Session Management**: Maintains conversation context and state
  - **Real-time UI**: Broadcasts updates via Phoenix PubSub
  - **Knowledge Persistence**: Stores all interactions in Blackboard
  - **Circuit Breaker**: Automatic failover and health monitoring
  - **Streaming Support**: Real-time response streaming to UI
  - **Replay Capability**: Session recording and playback
  - **Performance Metrics**: Request timing and success rates

  ## Usage

  ### Basic Request

      {:ok, response} = RuntimeAdapter.send_request(
        provider: :ollama,
        prompt: "Explain quantum computing",
        session_id: "session_123",
        context: %{conversation_id: "conv_456"}
      )

  ### Streaming Request

      {:ok, stream} = RuntimeAdapter.stream_request(
        provider: :openai,
        prompt: "Write a story about AI",
        session_id: "session_123"
      )

      stream
      |> Stream.each(fn chunk ->
        IO.write(chunk.content)
      end)
      |> Stream.run()

  ### Real-time UI Integration

      # In LiveView component
      # @spec mount(term(), term(), term()) :: term()
      # def mount(_params, _session, socket) do
      #   RuntimeAdapter.subscribe_session("session_123")
      #   {:ok, socket}
      # end
      #
      # @impl true
      # def handle_info({:runtime_response, session_id, response}, socket) do
      #   {:noreply, update_chat_messages(socket, response)}
      # end

  ## Configuration

      config :prismatic, Prismatic.LLM.RuntimeAdapter,
        # Default provider when none specified
        default_provider: :ollama,

        # Session timeout (inactive sessions cleaned up)
        session_timeout: :timer.minutes(30),

        # Blackboard integration enabled
        blackboard_enabled: true,

        # UI broadcasting enabled
        ui_broadcast_enabled: true,

        # MCP coordination enabled
        mcp_enabled: true,

        # Circuit breaker settings
        circuit_breaker: %{
          failure_threshold: 5,
          recovery_timeout: :timer.minutes(1)
        }

  ## Telemetry Events

  - `[:prismatic, :runtime_adapter, :request, :start]` - Request initiated
  - `[:prismatic, :runtime_adapter, :request, :stop]` - Request completed
  - `[:prismatic, :runtime_adapter, :request, :exception]` - Request failed
  - `[:prismatic, :runtime_adapter, :session, :created]` - New session created
  - `[:prismatic, :runtime_adapter, :session, :updated]` - Session state updated
  - `[:prismatic, :runtime_adapter, :blackboard, :stored]` - Data stored to blackboard
  - `[:prismatic, :runtime_adapter, :ui, :broadcast]` - UI update broadcast

  ## Error Handling

  All operations return standard `{:ok, result}` or `{:error, reason}` tuples:

  - `{:error, :provider_unavailable}` - LLM provider not responding
  - `{:error, :session_not_found}` - Session ID invalid
  - `{:error, :blackboard_unavailable}` - Blackboard system down
  - `{:error, :circuit_open}` - Circuit breaker activated
  - `{:error, {:timeout, duration}}` - Request timeout exceeded
  """

  use GenServer
  require Logger

  alias Phoenix.PubSub
  alias Prismatic.Blackboard
  alias Prismatic.LLM
  alias Prismatic.LLM.CostTracker
  alias Prismatic.LLM.RuntimeMetadata

  # Default configuration
  @default_provider :ollama
  @default_session_timeout :timer.minutes(30)
  @default_circuit_breaker %{
    failure_threshold: 5,
    recovery_timeout: :timer.minutes(1)
  }

  # ETS table for session storage
  @sessions_table :runtime_adapter_sessions

  # PubSub topics
  @session_topic_prefix "runtime_session:"
  @global_topic "runtime_adapter:global"

  defstruct [
    :sessions_table,
    :circuit_breaker,
    :config,
    :provider_stats,
    session_cleanup_timer: nil
  ]

  ## Public API

  @doc """
  Starts the RuntimeAdapter GenServer.

  ## Options

  - `:name` - Registered name (default: `Prismatic.LLM.RuntimeAdapter`)
  - `:default_provider` - Default LLM provider
  - `:session_timeout` - Session cleanup timeout
  - `:blackboard_enabled` - Enable Blackboard integration
  - `:ui_broadcast_enabled` - Enable UI broadcasting
  - `:mcp_enabled` - Enable MCP coordination
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Sends a request to an LLM provider with full orchestration.

  ## Parameters

  - `opts` - Keyword list with:
    - `:tenant_id` - **Required**. Multi-tenancy identifier for data isolation
    - `:session_id` - **Required**. Session identifier for replay capability
    - `:provider` - LLM provider (:ollama, :openai, :anthropic, :lm_studio)
    - `:prompt` - User prompt text
    - `:context` - Optional context map
    - `:model` - Specific model to use
    - `:temperature` - Sampling temperature
    - `:max_tokens` - Maximum response tokens
    - `:investigation_id` - Optional investigation context reference
    - `:evidence_ref` - Optional evidence graph linkage
    - `:tags` - Optional metadata tags map

  ## Returns

  - `{:ok, response}` - Successful response with content and metadata
  - `{:error, reason}` - Error with descriptive reason

  ## Error Reasons

  - `:tenant_id_required` - Missing or empty tenant_id
  - `:session_id_required` - Missing or empty session_id
  - `:invalid_provider` - Unknown provider atom
  - `:provider_required` - Missing provider
  - `:prompt_required` - Missing or empty prompt
  - `:circuit_open` - Circuit breaker is open

  ## Examples

      {:ok, response} = RuntimeAdapter.send_request(
        tenant_id: "acme_corp",
        provider: :ollama,
        prompt: "What is the capital of France?",
        session_id: "user_123_session"
      )

      {:ok, response} = RuntimeAdapter.send_request(
        tenant_id: "enterprise_client",
        provider: :openai,
        prompt: "Explain machine learning",
        session_id: "session_456",
        context: %{conversation_id: "conv_789"},
        model: "gpt-4",
        temperature: 0.7,
        investigation_id: "inv_12345",
        tags: %{priority: "high"}
      )
  """
  @spec send_request(keyword()) :: {:ok, map()} | {:error, term()}
  def send_request(opts) do
    GenServer.call(__MODULE__, {:send_request, opts}, :timer.seconds(30))
  end

  @doc """
  Streams a request to an LLM provider with real-time updates.

  Returns a stream that yields response chunks as they arrive.

  ## Parameters

  - `opts` - Keyword list with:
    - `:tenant_id` - **Required**. Multi-tenancy identifier for data isolation
    - `:session_id` - **Required**. Session identifier for replay capability
    - `:provider` - LLM provider (:ollama, :openai, :anthropic, :lm_studio)
    - `:prompt` - User prompt text
    - `:context` - Optional context map
    - `:model` - Specific model to use
    - `:temperature` - Sampling temperature
    - `:max_tokens` - Maximum response tokens
    - `:investigation_id` - Optional investigation context reference
    - `:evidence_ref` - Optional evidence graph linkage
    - `:tags` - Optional metadata tags map

  ## Returns

  - `{:ok, stream}` - Stream of response chunks with metadata
  - `{:error, reason}` - Error with descriptive reason

  ## Error Reasons

  Same as `send_request/1`

  ## Examples

      {:ok, stream} = RuntimeAdapter.stream_request(
        tenant_id: "acme_corp",
        provider: :ollama,
        prompt: "Write a short story",
        session_id: "session_123"
      )

      stream
      |> Stream.each(fn chunk ->
        IO.write(chunk.content)
      end)
      |> Stream.run()
  """
  @spec stream_request(keyword()) :: {:ok, Enumerable.t()} | {:error, term()}
  def stream_request(opts) do
    GenServer.call(__MODULE__, {:stream_request, opts}, :timer.seconds(30))
  end

  @doc """
  Subscribes the calling process to session updates.

  The process will receive messages when responses arrive for the session.

  ## Examples

      RuntimeAdapter.subscribe_session("session_123")

      # In GenServer or LiveView
      @impl true
      def handle_info({:runtime_response, session_id, response}, state) do
        # Handle response update
        {:noreply, state}
      end
  """
  @spec subscribe_session(String.t()) :: :ok
  def subscribe_session(session_id) do
    topic = @session_topic_prefix <> session_id
    PubSub.subscribe(Prismatic.PubSub, topic)
  end

  @doc """
  Unsubscribes from session updates.
  """
  @spec unsubscribe_session(String.t()) :: :ok
  def unsubscribe_session(session_id) do
    topic = @session_topic_prefix <> session_id
    PubSub.unsubscribe(Prismatic.PubSub, topic)
  end

  @doc """
  Gets the current session state.

  ## Returns

  - `{:ok, session}` - Session data
  - `{:error, :not_found}` - Session doesn't exist

  ## Examples

      {:ok, session} = RuntimeAdapter.get_session("session_123")
      # => %{
      #   session_id: "session_123",
      #   created_at: ~U[...],
      #   last_activity: ~U[...],
      #   request_count: 5,
      #   provider_stats: %{ollama: 3, openai: 2}
      # }
  """
  @spec get_session(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_session(session_id) do
    case :ets.lookup(@sessions_table, session_id) do
      [{^session_id, session}] -> {:ok, session}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all active sessions with optional filtering.

  ## Options

  - `:limit` - Maximum sessions to return
  - `:active_since` - Only sessions active since datetime
  - `:provider` - Filter by provider usage

  ## Examples

      sessions = RuntimeAdapter.list_sessions(limit: 10)
      active_sessions = RuntimeAdapter.list_sessions(active_since: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), -3600))
  """
  @spec list_sessions(keyword()) :: [map()]
  def list_sessions(opts \\ []) do
    GenServer.call(__MODULE__, {:list_sessions, opts}, 30_000)
  end

  @doc """
  Gets comprehensive runtime statistics.

  ## Returns

  Map with performance metrics, provider statistics, session counts, etc.

  ## Examples

      stats = RuntimeAdapter.get_stats()
      # => %{
      #   total_sessions: 150,
      #   active_sessions: 12,
      #   total_requests: 1_250,
      #   avg_response_time_ms: 234,
      #   provider_stats: %{
      #     ollama: %{requests: 800, avg_time_ms: 180, success_rate: 0.98},
      #     openai: %{requests: 450, avg_time_ms: 320, success_rate: 0.99}
      #   },
      #   blackboard_frames: 2_100,
      #   circuit_breaker: %{status: :closed, failure_count: 0}
      # }
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc """
  Performs a health check on the RuntimeAdapter and all dependencies.

  ## Returns

  - `:ok` - All systems healthy
  - `{:error, reasons}` - List of health issues

  ## Examples

      case RuntimeAdapter.health_check() do
        :ok ->
          IO.puts("All systems operational")
        {:error, issues} ->
          IO.puts("Health issues: \#{inspect(issues)}")
      end
  """
  @spec health_check() :: :ok | {:error, [term()]}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 30_000)
  end

  @doc """
  Handle response from LLM provider with automatic UI broadcasting and Blackboard logging.

  This function processes completed LLM responses, ensuring they are logged to the
  Blackboard knowledge system and broadcast to all subscribed UI components.

  ## Parameters

  - `response_data` - Response data map with content, session_id, provider, etc.

  ## Returns

  - `:ok` - Response handled successfully
  - `{:error, reason}` - Error during response handling

  ## Examples

      response_data = %{
        request_id: "abc123",
        session_id: "session_456",
        provider: :ollama,
        content: "Hello, world!",
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        duration_ms: 234
      }

      :ok = RuntimeAdapter.handle_response(response_data)
  """
  @spec handle_response(map()) :: :ok | {:error, term()}
  def handle_response(response_data) do
    GenServer.call(__MODULE__, {:handle_response, response_data}, 30_000)
  end

  @doc """
  Broadcast data to UI components for a specific session.

  Low-level function for sending real-time updates to subscribed UI components.
  This is typically called internally but can be used for custom broadcasting.

  ## Parameters

  - `session_id` - Session identifier
  - `data` - Data to broadcast to UI

  ## Returns

  - `:ok` - Broadcast successful

  ## Examples

      RuntimeAdapter.broadcast_session_update("session_123", %{
        type: :status_update,
        content: "Processing your request...",
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })
  """
  @spec broadcast_session_update(String.t(), map()) :: :ok
  def broadcast_session_update(session_id, data) do
    GenServer.call(__MODULE__, {:broadcast_session_update, session_id, data}, 30_000)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    # Create ETS table for session storage
    sessions_table =
      :ets.new(@sessions_table, [
        :named_table,
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    # Load configuration with defaults
    config = %{
      default_provider: Keyword.get(opts, :default_provider, @default_provider),
      session_timeout: Keyword.get(opts, :session_timeout, @default_session_timeout),
      blackboard_enabled: Keyword.get(opts, :blackboard_enabled, true),
      ui_broadcast_enabled: Keyword.get(opts, :ui_broadcast_enabled, true),
      mcp_enabled: Keyword.get(opts, :mcp_enabled, true)
    }

    # Initialize circuit breaker
    circuit_breaker =
      Map.merge(
        @default_circuit_breaker,
        Keyword.get(opts, :circuit_breaker, %{})
      )
      |> Map.put(:status, :closed)
      |> Map.put(:failure_count, 0)
      |> Map.put(:last_failure, nil)

    # Initialize provider statistics
    provider_stats = %{
      ollama: %{requests: 0, failures: 0, total_time_ms: 0},
      openai: %{requests: 0, failures: 0, total_time_ms: 0},
      anthropic: %{requests: 0, failures: 0, total_time_ms: 0},
      lm_studio: %{requests: 0, failures: 0, total_time_ms: 0}
    }

    # Schedule session cleanup
    cleanup_timer = Process.send_after(self(), :cleanup_sessions, config.session_timeout)

    state = %__MODULE__{
      sessions_table: sessions_table,
      circuit_breaker: circuit_breaker,
      config: config,
      provider_stats: provider_stats,
      session_cleanup_timer: cleanup_timer
    }

    Logger.info("RuntimeAdapter started",
      config: Map.take(config, [:default_provider, :blackboard_enabled, :ui_broadcast_enabled])
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:send_request, opts}, _from, state) do
    case check_circuit_breaker(state.circuit_breaker) do
      :ok ->
        handle_send_request(opts, state)

      {:error, :circuit_open} ->
        {:reply, {:error, :circuit_open}, state}
    end
  end

  @impl true
  def handle_call({:stream_request, opts}, _from, state) do
    case check_circuit_breaker(state.circuit_breaker) do
      :ok ->
        handle_stream_request(opts, state)

      {:error, :circuit_open} ->
        {:reply, {:error, :circuit_open}, state}
    end
  end

  @impl true
  def handle_call({:list_sessions, opts}, _from, state) do
    limit = Keyword.get(opts, :limit)
    active_since = Keyword.get(opts, :active_since)
    provider_filter = Keyword.get(opts, :provider)

    sessions =
      :ets.tab2list(state.sessions_table)
      |> Enum.map(fn {_id, session} -> session end)
      |> filter_sessions(active_since, provider_filter)
      |> sort_sessions_by_activity()
      |> maybe_limit(limit)

    {:reply, sessions, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    sessions = :ets.tab2list(state.sessions_table)
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    active_sessions =
      Enum.count(sessions, fn {_id, session} ->
        # Active in last 5 minutes
        DateTime.diff(now, session.last_activity, :second) < 300
      end)

    # Calculate provider statistics
    provider_summary =
      Enum.map(state.provider_stats, fn {provider, stats} ->
        avg_time =
          if stats.requests > 0 do
            stats.total_time_ms / stats.requests
          else
            0
          end

        success_rate =
          if stats.requests > 0 do
            (stats.requests - stats.failures) / stats.requests
          else
            1.0
          end

        {provider,
         %{
           requests: stats.requests,
           avg_time_ms: round(avg_time),
           success_rate: Float.round(success_rate, 3)
         }}
      end)
      |> Enum.into(%{})

    # Get blackboard frame count
    blackboard_frames =
      try do
        Blackboard.get_stats().total_frames
      rescue
        _ -> 0
      end

    stats = %{
      total_sessions: length(sessions),
      active_sessions: active_sessions,
      total_requests: Enum.sum(Enum.map(state.provider_stats, fn {_p, s} -> s.requests end)),
      provider_stats: provider_summary,
      blackboard_frames: blackboard_frames,
      circuit_breaker: %{
        status: state.circuit_breaker.status,
        failure_count: state.circuit_breaker.failure_count
      }
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    issues = []

    # Check LLM module availability
    issues =
      if Code.ensure_loaded?(Prismatic.LLM) do
        issues
      else
        [:llm_module_unavailable | issues]
      end

    # Check Blackboard if enabled
    issues =
      if state.config.blackboard_enabled do
        case Blackboard.ping() do
          :ok -> issues
          _ -> [:blackboard_unavailable | issues]
        end
      else
        issues
      end

    # Check ETS table
    issues =
      if :ets.info(state.sessions_table, :size) != :undefined do
        issues
      else
        [:sessions_table_unavailable | issues]
      end

    # Check circuit breaker status
    issues =
      if state.circuit_breaker.status == :open do
        [:circuit_breaker_open | issues]
      else
        issues
      end

    case issues do
      [] -> {:reply, :ok, state}
      issues -> {:reply, {:error, Enum.reverse(issues)}, state}
    end
  end

  @impl true
  def handle_call({:handle_response, response_data}, _from, state) do
    try do
      # Extract required fields
      request_id = Map.get(response_data, :request_id)
      session_id = Map.get(response_data, :session_id)
      provider = Map.get(response_data, :provider)
      content = Map.get(response_data, :content)
      duration_ms = Map.get(response_data, :duration_ms, 0)
      usage = Map.get(response_data, :usage, %{})
      cost = Map.get(response_data, :cost, 0.0)

      # Extract or build runtime metadata
      runtime_metadata =
        case Map.get(response_data, :metadata) do
          %{tenant_id: _} = metadata -> metadata
          _ -> build_default_metadata(response_data)
        end

      # Store response to Blackboard if enabled
      if state.config.blackboard_enabled and request_id do
        store_response_to_blackboard(
          request_id,
          content,
          session_id,
          provider,
          duration_ms,
          usage,
          cost,
          runtime_metadata
        )
      end

      # Broadcast to UI if enabled
      if state.config.ui_broadcast_enabled do
        broadcast_to_ui(session_id, response_data, runtime_metadata)
      end

      {:reply, :ok, state}
    rescue
      error ->
        Logger.error("Error handling response",
          error: inspect(error),
          response_data: inspect(response_data)
        )

        {:reply, {:error, :handler_error}, state}
    end
  end

  @impl true
  def handle_call({:broadcast_session_update, session_id, data}, _from, state) do
    if state.config.ui_broadcast_enabled do
      # Extract or build runtime metadata for broadcast
      runtime_metadata =
        case Map.get(data, :metadata) do
          %{tenant_id: _} = metadata -> metadata
          _ -> build_default_metadata(data)
        end

      broadcast_to_ui(session_id, data, runtime_metadata)
    end

    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:cleanup_sessions, state) do
    before_count = :ets.info(state.sessions_table, :size)

    cleanup_inactive_sessions(state.sessions_table, state.config.session_timeout)

    after_count = :ets.info(state.sessions_table, :size)
    cleaned_up = before_count - after_count

    if cleaned_up > 0 do
      Logger.info("Cleaned up #{cleaned_up} inactive sessions")
    end

    # Schedule next cleanup
    cleanup_timer = Process.send_after(self(), :cleanup_sessions, state.config.session_timeout)

    {:noreply, %{state | session_cleanup_timer: cleanup_timer}}
  end

  ## Private Functions

  defp handle_send_request(opts, state) do
    provider = Keyword.get(opts, :provider, state.config.default_provider)
    prompt = Keyword.get(opts, :prompt)
    session_id = Keyword.get(opts, :session_id)
    tenant_id = Keyword.get(opts, :tenant_id)
    context = Keyword.get(opts, :context, %{})

    # Build metadata for validation and propagation
    metadata_opts = %{
      tenant_id: tenant_id,
      session_id: session_id,
      provider: provider,
      investigation_id: Keyword.get(opts, :investigation_id),
      evidence_ref: Keyword.get(opts, :evidence_ref),
      tags: Keyword.get(opts, :tags, %{})
    }

    # Validate required parameters and build metadata
    with :ok <- validate_request_params(provider, prompt, session_id, tenant_id),
         {:ok, metadata} <- RuntimeMetadata.build(metadata_opts) do
      execute_send_request(provider, prompt, session_id, context, opts, state, metadata)
    else
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  defp execute_send_request(provider, prompt, session_id, context, opts, state, metadata) do
    start_time = System.monotonic_time(:millisecond)
    request_id = generate_request_id()

    # Convert metadata to map for telemetry and storage
    metadata_map = RuntimeMetadata.to_blackboard_map(metadata)

    # Emit telemetry - request start with full metadata
    model = Keyword.get(opts, :model, "default")

    :telemetry.execute(
      [:prismatic, :runtime_adapter, :request, :start],
      %{system_time: System.system_time()},
      %{
        provider: provider,
        model: model,
        session_id: session_id,
        request_id: request_id,
        tenant_id: metadata.tenant_id,
        investigation_id: metadata.investigation_id,
        evidence_ref: metadata.evidence_ref,
        tags: metadata.tags
      }
    )

    # Update or create session
    _session = upsert_session(state.sessions_table, session_id, provider)

    # Store request to Blackboard if enabled (with metadata)
    if state.config.blackboard_enabled do
      store_request_to_blackboard(request_id, prompt, session_id, provider, context, metadata_map)
    end

    # Send request to LLM provider
    llm_opts =
      Keyword.take(opts, [:model, :temperature, :max_tokens])
      |> Keyword.put(:provider, provider)

    case LLM.chat(prompt, context, llm_opts) do
      {:ok, %{content: content, usage: usage}} ->
        duration = System.monotonic_time(:millisecond) - start_time
        cost = calculate_cost(provider, usage)

        # Create response structure with metadata
        response_data = %{
          request_id: request_id,
          session_id: session_id,
          tenant_id: metadata.tenant_id,
          provider: provider,
          content: content,
          usage: usage,
          cost: cost,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          duration_ms: duration,
          metadata: metadata_map
        }

        # Store response to Blackboard if enabled (with metadata)
        if state.config.blackboard_enabled do
          store_response_to_blackboard(
            request_id,
            content,
            session_id,
            provider,
            duration,
            usage,
            cost,
            metadata_map
          )
        end

        # Broadcast to UI if enabled (with metadata)
        if state.config.ui_broadcast_enabled do
          broadcast_to_ui(session_id, response_data, metadata_map)
        end

        # Track cost for multi-tenant billing
        model = Keyword.get(opts, :model, "default")
        track_cost(metadata.tenant_id, provider, model, usage, cost)

        # Update statistics
        new_stats = update_provider_stats(state.provider_stats, provider, duration, :success)
        new_circuit_breaker = reset_circuit_breaker_on_success(state.circuit_breaker)

        # Emit telemetry - request stop with full metadata and cost metering
        :telemetry.execute(
          [:prismatic, :runtime_adapter, :request, :stop],
          %{
            duration: duration,
            prompt_tokens: Map.get(usage, :prompt_tokens, 0),
            completion_tokens: Map.get(usage, :completion_tokens, 0),
            total_tokens:
              Map.get(usage, :prompt_tokens, 0) + Map.get(usage, :completion_tokens, 0),
            cost: cost
          },
          %{
            provider: provider,
            model: model,
            session_id: session_id,
            request_id: request_id,
            status: :success,
            tenant_id: metadata.tenant_id,
            investigation_id: metadata.investigation_id,
            evidence_ref: metadata.evidence_ref
          }
        )

        new_state = %{state | provider_stats: new_stats, circuit_breaker: new_circuit_breaker}

        {:reply, {:ok, response_data}, new_state}

      {:error, reason} ->
        duration = System.monotonic_time(:millisecond) - start_time

        # Update statistics
        new_stats = update_provider_stats(state.provider_stats, provider, duration, :failure)
        new_circuit_breaker = increment_circuit_breaker_failures(state.circuit_breaker)

        # Emit telemetry - request exception with metadata
        :telemetry.execute(
          [:prismatic, :runtime_adapter, :request, :exception],
          %{duration: duration},
          %{
            provider: provider,
            session_id: session_id,
            request_id: request_id,
            reason: reason,
            tenant_id: metadata.tenant_id,
            investigation_id: metadata.investigation_id
          }
        )

        new_state = %{state | provider_stats: new_stats, circuit_breaker: new_circuit_breaker}

        {:reply, {:error, reason}, new_state}
    end
  end

  defp handle_stream_request(opts, state) do
    provider = Keyword.get(opts, :provider, state.config.default_provider)
    prompt = Keyword.get(opts, :prompt)
    session_id = Keyword.get(opts, :session_id)
    tenant_id = Keyword.get(opts, :tenant_id)
    context = Keyword.get(opts, :context, %{})

    # Build metadata for validation and propagation
    metadata_opts = %{
      tenant_id: tenant_id,
      session_id: session_id,
      provider: provider,
      investigation_id: Keyword.get(opts, :investigation_id),
      evidence_ref: Keyword.get(opts, :evidence_ref),
      tags: Keyword.get(opts, :tags, %{})
    }

    # Validate required parameters and build metadata
    with :ok <- validate_request_params(provider, prompt, session_id, tenant_id),
         {:ok, metadata} <- RuntimeMetadata.build(metadata_opts) do
      execute_stream_request(provider, prompt, session_id, context, opts, state, metadata)
    else
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  defp execute_stream_request(provider, prompt, session_id, context, opts, state, metadata) do
    request_id = generate_request_id()

    # Convert metadata to map for storage and broadcasting
    metadata_map = RuntimeMetadata.to_blackboard_map(metadata)

    # Update or create session
    _session = upsert_session(state.sessions_table, session_id, provider)

    # Store request to Blackboard if enabled (with metadata)
    if state.config.blackboard_enabled do
      store_request_to_blackboard(request_id, prompt, session_id, provider, context, metadata_map)
    end

    # Create streaming request
    llm_opts =
      Keyword.take(opts, [:model, :temperature, :max_tokens])
      |> Keyword.put(:provider, provider)

    case LLM.stream(prompt, context, llm_opts) do
      {:ok, stream} ->
        # Wrap stream to add broadcasting and telemetry (with metadata)
        enhanced_stream =
          Stream.map(stream, fn chunk ->
            chunk_data = %{
              request_id: request_id,
              session_id: session_id,
              tenant_id: metadata.tenant_id,
              provider: provider,
              content: chunk,
              timestamp: DateTime.truncate(DateTime.utc_now(), :second),
              type: :chunk,
              metadata: metadata_map
            }

            # Broadcast chunk to UI if enabled (with metadata)
            if state.config.ui_broadcast_enabled do
              broadcast_to_ui(session_id, chunk_data, metadata_map)
            end

            chunk_data
          end)

        {:reply, {:ok, enhanced_stream}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  defp validate_request_params(provider, prompt, session_id, tenant_id) do
    cond do
      is_nil(tenant_id) or tenant_id == "" -> {:error, :tenant_id_required}
      not is_binary(tenant_id) -> {:error, :tenant_id_must_be_string}
      is_nil(provider) -> {:error, :provider_required}
      is_nil(prompt) or prompt == "" -> {:error, :prompt_required}
      is_nil(session_id) or session_id == "" -> {:error, :session_id_required}
      not is_binary(prompt) -> {:error, :prompt_must_be_string}
      not is_binary(session_id) -> {:error, :session_id_must_be_string}
      provider not in [:ollama, :openai, :anthropic, :lm_studio] -> {:error, :invalid_provider}
      true -> :ok
    end
  end

  # Build a default metadata map for backward compatibility with callers
  # that don't provide full RuntimeMetadata
  defp build_default_metadata(data) when is_map(data) do
    %{
      tenant_id: Map.get(data, :tenant_id, "legacy"),
      session_id: Map.get(data, :session_id, "unknown"),
      provider: Map.get(data, :provider, :unknown),
      investigation_id: Map.get(data, :investigation_id),
      evidence_ref: Map.get(data, :evidence_ref),
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      tags: Map.get(data, :tags, %{legacy: true})
    }
  end

  defp upsert_session(sessions_table, session_id, provider) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    case :ets.lookup(sessions_table, session_id) do
      [{^session_id, existing_session}] ->
        # Update existing session
        updated_session = %{
          existing_session
          | last_activity: now,
            request_count: existing_session.request_count + 1,
            provider_stats: Map.update(existing_session.provider_stats, provider, 1, &(&1 + 1))
        }

        :ets.insert(sessions_table, {session_id, updated_session})
        updated_session

      [] ->
        # Create new session
        new_session = %{
          session_id: session_id,
          created_at: now,
          last_activity: now,
          request_count: 1,
          provider_stats: %{provider => 1}
        }

        :ets.insert(sessions_table, {session_id, new_session})

        # Emit telemetry for new session
        :telemetry.execute(
          [:prismatic, :runtime_adapter, :session, :created],
          %{count: 1},
          %{session_id: session_id}
        )

        new_session
    end
  end

  defp store_request_to_blackboard(
         request_id,
         prompt,
         session_id,
         provider,
         context,
         runtime_metadata
       ) do
    try do
      frame = %{
        id: "request_#{request_id}",
        type: :data,
        content: %{
          prompt: prompt,
          session_id: session_id,
          provider: provider,
          context: context,
          type: :llm_request,
          # Include full runtime metadata for audit trail
          tenant_id: runtime_metadata.tenant_id,
          investigation_id: runtime_metadata.investigation_id,
          evidence_ref: runtime_metadata.evidence_ref,
          tags: runtime_metadata.tags
        },
        source: "runtime_adapter",
        metadata: %{
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          request_id: request_id,
          # Full runtime metadata for deterministic replay
          runtime_metadata: runtime_metadata
        }
      }

      case Blackboard.post_frame(frame) do
        :ok ->
          :telemetry.execute(
            [:prismatic, :runtime_adapter, :blackboard, :stored],
            %{count: 1},
            %{
              type: :request,
              request_id: request_id,
              tenant_id: runtime_metadata.tenant_id,
              session_id: session_id
            }
          )

        {:error, reason} ->
          Logger.warning("Failed to store request to blackboard",
            request_id: request_id,
            tenant_id: runtime_metadata.tenant_id,
            reason: reason
          )
      end
    rescue
      error ->
        Logger.error("Error storing request to blackboard",
          request_id: request_id,
          tenant_id: runtime_metadata.tenant_id,
          error: inspect(error)
        )
    end
  end

  defp store_response_to_blackboard(
         request_id,
         response,
         session_id,
         provider,
         duration_ms,
         usage,
         cost,
         runtime_metadata
       ) do
    try do
      frame = %{
        id: "response_#{request_id}",
        type: :result,
        content: %{
          response: response,
          session_id: session_id,
          provider: provider,
          duration_ms: duration_ms,
          usage: usage,
          cost: cost,
          type: :llm_response,
          # Include full runtime metadata for audit trail
          tenant_id: runtime_metadata.tenant_id,
          investigation_id: runtime_metadata.investigation_id,
          evidence_ref: runtime_metadata.evidence_ref,
          tags: runtime_metadata.tags
        },
        source: "runtime_adapter",
        metadata: %{
          timestamp: DateTime.truncate(DateTime.utc_now(), :second),
          request_id: request_id,
          performance: %{
            duration_ms: duration_ms,
            token_usage: usage,
            cost: cost
          },
          # Full runtime metadata for deterministic replay
          runtime_metadata: runtime_metadata
        }
      }

      # Add dependency on request frame
      case Blackboard.post_frame(frame) do
        :ok ->
          # Add dependency tracking between response and request
          Blackboard.add_dependency(
            "responses:response_#{request_id}",
            "requests:request_#{request_id}"
          )

          :telemetry.execute(
            [:prismatic, :runtime_adapter, :blackboard, :stored],
            %{count: 1},
            %{
              type: :response,
              request_id: request_id,
              tenant_id: runtime_metadata.tenant_id,
              session_id: session_id
            }
          )

        {:error, reason} ->
          Logger.warning("Failed to store response to blackboard",
            request_id: request_id,
            tenant_id: runtime_metadata.tenant_id,
            reason: reason
          )
      end
    rescue
      error ->
        Logger.error("Error storing response to blackboard",
          request_id: request_id,
          tenant_id: runtime_metadata.tenant_id,
          error: inspect(error)
        )
    end
  end

  defp broadcast_to_ui(session_id, data, runtime_metadata) do
    topic = @session_topic_prefix <> session_id

    # Include metadata in broadcast for tenant isolation verification
    broadcast_data = Map.put(data, :runtime_metadata, runtime_metadata)

    PubSub.broadcast(Prismatic.PubSub, topic, {:runtime_response, session_id, broadcast_data})

    # Also broadcast to global topic for monitoring (with tenant context)
    PubSub.broadcast(
      Prismatic.PubSub,
      @global_topic,
      {:runtime_activity, session_id, broadcast_data}
    )

    :telemetry.execute(
      [:prismatic, :runtime_adapter, :ui, :broadcast],
      %{count: 1},
      %{
        session_id: session_id,
        topic: topic,
        tenant_id: runtime_metadata.tenant_id
      }
    )
  end

  defp update_provider_stats(stats, provider, duration_ms, result) do
    case Map.get(stats, provider) do
      nil ->
        # Provider not tracked, add it
        new_provider_stats = %{requests: 1, failures: 0, total_time_ms: duration_ms}

        new_provider_stats =
          if result == :failure do
            %{new_provider_stats | failures: 1}
          else
            new_provider_stats
          end

        Map.put(stats, provider, new_provider_stats)

      existing_stats ->
        updated_stats = %{
          existing_stats
          | requests: existing_stats.requests + 1,
            total_time_ms: existing_stats.total_time_ms + duration_ms
        }

        updated_stats =
          if result == :failure do
            %{updated_stats | failures: updated_stats.failures + 1}
          else
            updated_stats
          end

        Map.put(stats, provider, updated_stats)
    end
  end

  defp check_circuit_breaker(circuit_breaker) do
    case circuit_breaker.status do
      :closed ->
        :ok

      :open ->
        # Check if recovery timeout has passed
        if circuit_breaker.last_failure do
          time_since_failure =
            DateTime.diff(
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              circuit_breaker.last_failure,
              :millisecond
            )

          if time_since_failure > circuit_breaker.recovery_timeout do
            # Allow one test request
            :ok
          else
            {:error, :circuit_open}
          end
        else
          {:error, :circuit_open}
        end
    end
  end

  defp increment_circuit_breaker_failures(circuit_breaker) do
    new_failure_count = circuit_breaker.failure_count + 1

    if new_failure_count >= circuit_breaker.failure_threshold do
      Logger.warning("Circuit breaker opening due to failures",
        failure_count: new_failure_count,
        threshold: circuit_breaker.failure_threshold
      )

      %{
        circuit_breaker
        | status: :open,
          failure_count: new_failure_count,
          last_failure:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    else
      %{
        circuit_breaker
        | failure_count: new_failure_count,
          last_failure:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    end
  end

  defp reset_circuit_breaker_on_success(circuit_breaker) do
    if circuit_breaker.failure_count > 0 do
      Logger.info("Circuit breaker reset after successful request")
    end

    %{circuit_breaker | status: :closed, failure_count: 0, last_failure: nil}
  end

  defp cleanup_inactive_sessions(sessions_table, timeout_ms) do
    cutoff_time =
      DateTime.add(
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        -timeout_ms,
        :millisecond
      )

    sessions_to_delete =
      :ets.foldl(
        fn {session_id, session}, acc ->
          if DateTime.compare(session.last_activity, cutoff_time) == :lt do
            [session_id | acc]
          else
            acc
          end
        end,
        [],
        sessions_table
      )

    Enum.each(sessions_to_delete, fn session_id ->
      :ets.delete(sessions_table, session_id)
    end)

    length(sessions_to_delete)
  end

  defp filter_sessions(sessions, nil, nil), do: sessions

  defp filter_sessions(sessions, active_since, nil) do
    Enum.filter(sessions, fn session ->
      DateTime.compare(session.last_activity, active_since) != :lt
    end)
  end

  defp filter_sessions(sessions, nil, provider) do
    Enum.filter(sessions, fn session ->
      Map.has_key?(session.provider_stats, provider)
    end)
  end

  defp filter_sessions(sessions, active_since, provider) do
    sessions
    |> filter_sessions(active_since, nil)
    |> filter_sessions(nil, provider)
  end

  defp sort_sessions_by_activity(sessions) do
    Enum.sort_by(sessions, & &1.last_activity, {:desc, DateTime})
  end

  defp maybe_limit(sessions, nil), do: sessions
  defp maybe_limit(sessions, limit), do: Enum.take(sessions, limit)

  defp generate_request_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp calculate_cost(provider, usage) do
    # Default to 0 cost if usage is not a map or is missing
    if not is_map(usage) do
      0.0
    else
      prompt_tokens = Map.get(usage, :prompt_tokens, 0)
      completion_tokens = Map.get(usage, :completion_tokens, 0)

      case provider do
        # Example rates for paid providers (per million tokens)
        :anthropic ->
          # Example: Opus model - $15/M input, $75/M output
          prompt_tokens / 1_000_000 * 15.0 + completion_tokens / 1_000_000 * 75.0

        :openai ->
          # Example: GPT-4 Turbo - $10/M input, $30/M output
          prompt_tokens / 1_000_000 * 10.0 + completion_tokens / 1_000_000 * 30.0

        # Local/free providers
        :ollama ->
          0.0

        :lm_studio ->
          0.0

        # Default for unknown providers
        _ ->
          0.0
      end
    end
  end

  # Track cost in CostTracker for multi-tenant billing
  defp track_cost(tenant_id, provider, model, usage, cost) do
    # Only track if CostTracker is running
    if Process.whereis(CostTracker) do
      prompt_tokens = if is_map(usage), do: Map.get(usage, :prompt_tokens, 0), else: 0
      completion_tokens = if is_map(usage), do: Map.get(usage, :completion_tokens, 0), else: 0

      CostTracker.increment(tenant_id, provider, model, %{
        prompt_tokens: prompt_tokens,
        completion_tokens: completion_tokens,
        cost: cost
      })
    end
  rescue
    # Don't fail the request if cost tracking fails
    error ->
      Logger.warning("Failed to track cost: #{inspect(error)}")
      :ok
  end
end
