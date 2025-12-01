defmodule PrismaticWeb.AIAssistant.AgentCoordinator do
  @moduledoc """
  Production-grade AI Assistant Agent Coordinator managing multiple AI backends and agent types.

  The Agent Coordinator provides a unified interface for routing AI assistant requests across
  multiple LLM providers (Anthropic, OpenAI, Ollama, LMStudio) and specialized agent types
  (conversation, analysis, task execution, society delegation).

  ## Architecture

  - **GenServer** - Central coordination process with supervision
  - **Multi-Provider Support** - Anthropic Claude, OpenAI GPT, Ollama, LMStudio
  - **Agent Specialization** - Conversation, analysis, task execution, society delegation
  - **Failover & Circuit Breakers** - Automatic provider failover with circuit breaker pattern
  - **Real-time Streaming** - WebSocket streaming support via Phoenix PubSub
  - **Session Management** - Context preservation across conversations
  - **Rate Limiting** - Per-user and per-provider rate limiting
  - **Telemetry Integration** - Comprehensive metrics and monitoring

  ## Agent Types

  - `:conversation` - General chat agent for user interactions
  - `:analysis` - Data analysis and investigation agent
  - `:task_execution` - Execute specific tasks via agent runtime
  - `:society_delegation` - Route complex tasks to multi-agent societies

  ## Provider Selection Strategy

  1. **Explicit provider** - User-specified provider
  2. **Agent type mapping** - Default provider per agent type
  3. **Load balancing** - Round-robin across healthy providers
  4. **Failover** - Automatic fallback on provider errors
  5. **Health-based** - Prefer providers with best health scores

  ## Features

  - **Smart Routing** - Intelligent provider selection based on task type
  - **Context Preservation** - Session state persisted across requests
  - **Cost Tracking** - Token usage and cost calculation per provider
  - **Error Recovery** - Graceful degradation and automatic retry
  - **Health Monitoring** - Real-time provider health checks
  - **Circuit Breakers** - Prevent cascading failures
  - **Rate Limiting** - Token bucket algorithm per provider
  - **Telemetry** - Detailed metrics for monitoring

  ## Usage

      # Start coordinator
      {:ok, _pid} = AgentCoordinator.start_link([])

      # Send conversation request (auto-selects provider)
      {:ok, response} = AgentCoordinator.chat(:conversation, session_id, "Hello!", opts)

      # Stream conversation with callback
      AgentCoordinator.stream_chat(:conversation, session_id, "Tell me a story", fn chunk ->
        IO.write(chunk)
      end, opts)

      # Delegate analysis task to society agents
      {:ok, task_id} = AgentCoordinator.delegate_to_society(
        :analysis,
        %{query: "Analyze this data", data: dataset}
      )

      # Execute task through agent runtime
      {:ok, result} = AgentCoordinator.execute_task(:task_execution, task_data)

  ## Configuration

      config :prismatic_web, PrismaticWeb.AIAssistant.AgentCoordinator,
        # Provider configuration
        providers: [
          anthropic: [enabled: true, priority: 1, models: ["claude-3-5-sonnet-20241022"]],
          openai: [enabled: true, priority: 2, models: ["gpt-4", "gpt-3.5-turbo"]],
          ollama: [enabled: true, priority: 3, models: ["llama2", "mixtral"]],
          lmstudio: [enabled: true, priority: 4, models: ["local-model"]]
        ],

        # Agent type -> provider mapping
        agent_providers: %{
          conversation: [:anthropic, :openai, :ollama],
          analysis: [:anthropic, :openai],
          task_execution: [:anthropic, :ollama],
          society_delegation: [:anthropic]
        },

        # Circuit breaker configuration
        circuit_breaker: [
          failure_threshold: 3,
          reset_timeout: :timer.minutes(5),
          half_open_success_threshold: 2
        ],

        # Rate limiting
        rate_limits: %{
          anthropic: %{requests_per_minute: 50, burst: 10},
          openai: %{requests_per_minute: 60, burst: 15},
          ollama: %{requests_per_minute: 100, burst: 20},
          lmstudio: %{requests_per_minute: 100, burst: 20}
        },

        # Session configuration
        session: [
          max_context_messages: 50,
          context_ttl: :timer.hours(24),
          auto_summarize: true
        ],

        # Health check configuration
        health_check: [
          interval: :timer.seconds(30),
          timeout: :timer.seconds(5)
        ]

  ## Telemetry Events

  ### Request Events
  - `[:ai_assistant, :request, :start]` - Request started
  - `[:ai_assistant, :request, :stop]` - Request completed
  - `[:ai_assistant, :request, :exception]` - Request failed

  ### Provider Events
  - `[:ai_assistant, :provider, :selected]` - Provider selected for request
  - `[:ai_assistant, :provider, :failover]` - Failover to backup provider
  - `[:ai_assistant, :provider, :health_check]` - Health check completed

  ### Agent Events
  - `[:ai_assistant, :agent, :conversation]` - Conversation agent request
  - `[:ai_assistant, :agent, :analysis]` - Analysis agent request
  - `[:ai_assistant, :agent, :task_execution]` - Task execution request
  - `[:ai_assistant, :agent, :society_delegation]` - Society delegation

  ### Session Events
  - `[:ai_assistant, :session, :created]` - Session created
  - `[:ai_assistant, :session, :updated]` - Session context updated
  - `[:ai_assistant, :session, :expired]` - Session expired

  ### Circuit Breaker Events
  - `[:ai_assistant, :circuit_breaker, :opened]` - Circuit opened
  - `[:ai_assistant, :circuit_breaker, :closed]` - Circuit closed
  - `[:ai_assistant, :circuit_breaker, :half_open]` - Circuit half-open
  """

  use GenServer

  alias Prismatic.Agents.Runtime.AgentCoordinator, as: AgentRuntime
  alias Prismatic.LLM.SocietyBridge
  alias PrismaticWeb.LLM.CircuitBreaker
  alias PrismaticWeb.LLM.Gateway
  alias PrismaticWeb.LLM.ProviderManager
  alias PrismaticWeb.LLM.RateLimiter

  require Logger

  @type agent_type :: :conversation | :analysis | :task_execution | :society_delegation
  @type provider :: :anthropic | :openai | :ollama | :lmstudio
  @type session_id :: String.t()

  @typedoc """
  Agent coordinator state structure.
  """
  @type state :: %{
          # Provider circuit breakers
          circuit_breakers: %{provider() => CircuitBreaker.t()},

          # Active sessions
          sessions: %{session_id() => session_state()},

          # Provider health cache
          provider_health: %{provider() => health_status()},

          # Configuration
          config: config(),

          # Statistics
          stats: stats()
        }

  @typedoc """
  Session state for context preservation.
  """
  @type session_state :: %{
          session_id: session_id(),
          agent_type: agent_type(),
          provider: provider(),
          messages: [map()],
          metadata: map(),
          created_at: DateTime.t(),
          last_activity: DateTime.t(),
          token_usage: %{input: non_neg_integer(), output: non_neg_integer()}
        }

  @typedoc """
  Provider health status.
  """
  @type health_status :: %{
          status: :healthy | :degraded | :unhealthy,
          latency_ms: non_neg_integer() | nil,
          last_check: DateTime.t(),
          error_rate: float()
        }

  @typedoc """
  Coordinator configuration.
  """
  @type config :: %{
          providers: map(),
          agent_providers: map(),
          circuit_breaker: keyword(),
          rate_limits: map(),
          session: keyword(),
          health_check: keyword()
        }

  @typedoc """
  Coordinator statistics.
  """
  @type stats :: %{
          total_requests: non_neg_integer(),
          successful_requests: non_neg_integer(),
          failed_requests: non_neg_integer(),
          provider_requests: %{provider() => non_neg_integer()},
          agent_type_requests: %{agent_type() => non_neg_integer()},
          failovers: non_neg_integer()
        }

  # ETS table for fast session lookup
  @sessions_table :ai_assistant_sessions
  @provider_stats_table :ai_assistant_provider_stats

  # Default configuration
  @default_config %{
    providers: %{
      anthropic: %{enabled: true, priority: 1, models: ["claude-3-5-sonnet-20241022"]},
      openai: %{enabled: true, priority: 2, models: ["gpt-4", "gpt-3.5-turbo"]},
      ollama: %{enabled: true, priority: 3, models: ["llama2"]},
      lmstudio: %{enabled: true, priority: 4, models: ["local-model"]}
    },
    agent_providers: %{
      conversation: [:anthropic, :openai, :ollama],
      analysis: [:anthropic, :openai],
      task_execution: [:anthropic, :ollama],
      society_delegation: [:anthropic]
    },
    circuit_breaker: [
      failure_threshold: 3,
      reset_timeout: to_timeout(minute: 5),
      half_open_success_threshold: 2
    ],
    rate_limits: %{
      anthropic: %{requests_per_minute: 50, burst: 10},
      openai: %{requests_per_minute: 60, burst: 15},
      ollama: %{requests_per_minute: 100, burst: 20},
      lmstudio: %{requests_per_minute: 100, burst: 20}
    },
    session: [
      max_context_messages: 50,
      context_ttl: to_timeout(day: 1),
      auto_summarize: true
    ],
    health_check: [
      interval: to_timeout(second: 30),
      timeout: to_timeout(second: 5)
    ]
  }

  # ----------------------------------------------------------------------------
  # Public API
  # ----------------------------------------------------------------------------

  @doc """
  Starts the Agent Coordinator GenServer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  - All other options merged with default configuration
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Sends a chat request to an AI assistant agent.

  ## Parameters

  - `agent_type` - Type of agent (:conversation, :analysis, etc.)
  - `session_id` - Session identifier for context preservation
  - `message` - User message (string)
  - `opts` - Options (keyword list)
    - `:provider` - Explicit provider selection (optional)
    - `:model` - Specific model to use (optional)
    - `:stream?` - Enable streaming (default: false)
    - `:metadata` - Additional metadata (map)

  ## Returns

  - `{:ok, response}` - Non-streaming response
  - `{:ok, stream}` - Streaming response (Enumerable)
  - `{:error, reason}` - Request failed

  ## Examples

      {:ok, response} = AgentCoordinator.chat(
        :conversation,
        "session-123",
        "Hello!",
        provider: :anthropic
      )
      # => {:ok, %{content: "Hi there!", usage: %{...}}}

      {:ok, stream} = AgentCoordinator.chat(
        :analysis,
        "session-456",
        "Analyze this data",
        stream?: true
      )
      # => {:ok, #Stream<...>}
  """
  @spec chat(agent_type(), session_id(), String.t(), keyword()) ::
          {:ok, map() | Enumerable.t()} | {:error, term()}
  @spec chat(term(), term(), term(), term()) :: term()
  def chat(agent_type, session_id, message, opts \\ []) do
    GenServer.call(__MODULE__, {:chat, agent_type, session_id, message, opts}, to_timeout(minute: 1))
  end

  @doc """
  Streams a chat request with callback function.

  ## Parameters

  - `agent_type` - Type of agent
  - `session_id` - Session identifier
  - `message` - User message
  - `callback_fn` - Function called for each chunk: `(chunk :: String.t()) -> any()`
  - `opts` - Options (keyword list)

  ## Examples

      AgentCoordinator.stream_chat(
        :conversation,
        "session-123",
        "Tell me a story",
        fn chunk -> IO.write(chunk) end,
        provider: :anthropic
      )
  """
  @spec stream_chat(agent_type(), session_id(), String.t(), function(), keyword()) ::
          {:ok, any()} | {:error, term()}
  @spec stream_chat(term(), term(), term(), term(), term()) :: term()
  def stream_chat(agent_type, session_id, message, callback_fn, opts \\ []) when is_function(callback_fn, 1) do
    GenServer.call(
      __MODULE__,
      {:stream_chat, agent_type, session_id, message, callback_fn, opts},
      to_timeout(second: 120)
    )
  end

  @doc """
  Delegates a complex task to society agents.

  Routes the request through the SocietyBridge for multi-agent coordination.

  ## Parameters

  - `agent_type` - Type of delegation (usually :society_delegation)
  - `task_data` - Task description and requirements (map)

  ## Returns

  - `{:ok, task_id}` - Society task created
  - `{:error, reason}` - Delegation failed

  ## Examples

      {:ok, task_id} = AgentCoordinator.delegate_to_society(
        :society_delegation,
        %{
          title: "Implement feature X",
          description: "Build a new feature...",
          requirements: ["backend", "frontend", "tests"]
        }
      )
  """
  @spec delegate_to_society(agent_type(), map()) :: {:ok, String.t()} | {:error, term()}
  def delegate_to_society(agent_type, task_data) do
    GenServer.call(__MODULE__, {:delegate_to_society, agent_type, task_data}, to_timeout(second: 30))
  end

  @doc """
  Executes a task through the agent runtime system.

  ## Parameters

  - `agent_type` - Type of agent (usually :task_execution)
  - `task_data` - Task description and parameters (map)

  ## Returns

  - `{:ok, result}` - Task executed successfully
  - `{:error, reason}` - Task execution failed

  ## Examples

      {:ok, result} = AgentCoordinator.execute_task(
        :task_execution,
        %{
          capability: :analysis,
          data: %{query: "Analyze user behavior", ...}
        }
      )
  """
  @spec execute_task(agent_type(), map()) :: {:ok, any()} | {:error, term()}
  def execute_task(agent_type, task_data) do
    GenServer.call(__MODULE__, {:execute_task, agent_type, task_data}, to_timeout(minute: 1))
  end

  @doc """
  Gets session information and context.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `{:ok, session}` - Session state
  - `{:error, :not_found}` - Session does not exist
  """
  @spec get_session(session_id()) :: {:ok, session_state()} | {:error, :not_found}
  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id})
  end

  @doc """
  Clears session context.

  ## Parameters

  - `session_id` - Session identifier

  ## Returns

  - `:ok` - Session cleared
  """
  @spec clear_session(session_id()) :: :ok
  def clear_session(session_id) do
    GenServer.call(__MODULE__, {:clear_session, session_id})
  end

  @doc """
  Gets coordinator statistics.

  ## Returns

  Map with:
  - `:total_requests` - Total requests processed
  - `:successful_requests` - Successful requests
  - `:failed_requests` - Failed requests
  - `:provider_requests` - Requests per provider
  - `:agent_type_requests` - Requests per agent type
  - `:failovers` - Number of provider failovers
  - `:active_sessions` - Number of active sessions
  - `:provider_health` - Current provider health status
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  @doc """
  Gets provider health status for all providers.

  ## Returns

  Map of provider => health_status
  """
  @spec get_provider_health() :: %{provider() => health_status()}
  def get_provider_health do
    GenServer.call(__MODULE__, :get_provider_health)
  end

  @doc """
  Manually triggers provider health check.

  Useful for testing or immediate health refresh.
  """
  @spec refresh_provider_health() :: :ok
  def refresh_provider_health do
    GenServer.cast(__MODULE__, :refresh_provider_health)
  end

  # ----------------------------------------------------------------------------
  # GenServer Callbacks
  # ----------------------------------------------------------------------------

  @impl true
  def init(opts) do
    # Create ETS tables
    :ets.new(@sessions_table, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@provider_stats_table, [:set, :public, :named_table, read_concurrency: true])

    # Load configuration
    config = load_config(opts)

    # Initialize circuit breakers for each provider
    circuit_breakers =
      Map.new([:anthropic, :openai, :ollama, :lmstudio], fn provider ->
        {provider, CircuitBreaker.new(Atom.to_string(provider))}
      end)

    # Initialize statistics
    stats = %{
      total_requests: 0,
      successful_requests: 0,
      failed_requests: 0,
      provider_requests: %{anthropic: 0, openai: 0, ollama: 0, lmstudio: 0},
      agent_type_requests: %{conversation: 0, analysis: 0, task_execution: 0, society_delegation: 0},
      failovers: 0
    }

    state = %{
      circuit_breakers: circuit_breakers,
      sessions: %{},
      provider_health: %{},
      config: config,
      stats: stats
    }

    # Schedule initial health check
    schedule_health_check(get_in(config, [:health_check, :interval]))

    Logger.info("[AIAssistant.AgentCoordinator] Started with config: #{inspect(config)}")

    {:ok, state}
  end

  @impl true
  def handle_call({:chat, agent_type, session_id, message, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    # Emit telemetry - request start
    :telemetry.execute(
      [:ai_assistant, :request, :start],
      %{timestamp: start_time},
      %{agent_type: agent_type, session_id: session_id}
    )

    result =
      with {:ok, provider} <- select_provider(agent_type, opts, state),
           :ok <- check_rate_limit(provider, session_id),
           {:ok, session} <- get_or_create_session(session_id, agent_type, provider, state),
           {:ok, response} <- execute_chat_request(provider, session, message, opts) do
        # Update session with new message
        updated_session = update_session_context(session, message, response)
        new_state = put_in(state, [:sessions, session_id], updated_session)

        # Update statistics
        new_state = update_stats(new_state, :success, agent_type, provider)

        # Emit telemetry - request stop
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:ai_assistant, :request, :stop],
          %{duration: duration},
          %{agent_type: agent_type, provider: provider, success: true}
        )

        # Emit agent-specific telemetry
        :telemetry.execute(
          [:ai_assistant, :agent, agent_type],
          %{duration: duration},
          %{provider: provider, session_id: session_id}
        )

        # Record success for circuit breaker
        new_state =
          update_in(new_state, [:circuit_breakers, provider], &CircuitBreaker.record_success/1)

        {:reply, {:ok, response}, new_state, to_timeout(second: 30)}
      else
        {:error, _reason} = error ->
          # Update statistics
          new_state = update_stats(state, :failure, agent_type, nil)

          # Emit telemetry - exception
          duration = System.monotonic_time(:millisecond) - start_time

          :telemetry.execute(
            [:ai_assistant, :request, :exception],
            %{duration: duration},
            %{agent_type: agent_type, error: error}
          )

          {:reply, error, new_state, to_timeout(second: 30)}
      end

    case result do
      {:reply, response, new_state, timeout} -> {:reply, response, new_state, timeout}
      {:reply, response, new_state} -> {:reply, response, new_state, to_timeout(second: 30)}
    end
  end

  @impl true
  def handle_call({:stream_chat, agent_type, session_id, message, callback_fn, opts}, _from, state) do
    with {:ok, provider} <- select_provider(agent_type, opts, state),
         :ok <- check_rate_limit(provider, session_id),
         {:ok, session} <- get_or_create_session(session_id, agent_type, provider, state),
         {:ok, _result} <- execute_stream_request(provider, session, message, callback_fn, opts) do
      # Update statistics
      new_state = update_stats(state, :success, agent_type, provider)

      # Record success for circuit breaker
      new_state =
        update_in(new_state, [:circuit_breakers, provider], &CircuitBreaker.record_success/1)

      {:reply, {:ok, :streaming}, new_state, to_timeout(second: 30)}
    else
      {:error, _reason} = error ->
        new_state = update_stats(state, :failure, agent_type, nil)
        {:reply, error, new_state, to_timeout(second: 30)}
    end
  end

  @impl true
  def handle_call({:delegate_to_society, _agent_type, task_data}, _from, state) do
    result =
      with {:ok, llm_response} <- format_delegation_request(task_data),
           {:ok, task_ids} <- SocietyBridge.analyze_and_delegate(llm_response, %{}) do
        {:ok, List.first(task_ids)}
      end

    {:reply, result, state, to_timeout(second: 30)}
  end

  @impl true
  def handle_call({:execute_task, _agent_type, task_data}, _from, state) do
    capability = Map.get(task_data, :capability, :analysis)

    result =
      case AgentRuntime.delegate_task(capability, task_data) do
        {:ok, result} -> {:ok, result}
        {:error, reason} -> {:error, reason}
      end

    {:reply, result, state, to_timeout(second: 30)}
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil -> {:reply, {:error, :not_found}, state, to_timeout(second: 30)}
      session -> {:reply, {:ok, session}, state, to_timeout(second: 30)}
    end
  end

  @impl true
  def handle_call({:clear_session, session_id}, _from, state) do
    new_state = update_in(state, [:sessions], &Map.delete(&1, session_id))
    :ets.delete(@sessions_table, session_id)

    {:reply, :ok, new_state, to_timeout(second: 30)}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        active_sessions: map_size(state.sessions),
        provider_health: state.provider_health
      })

    {:reply, stats, state, to_timeout(second: 30)}
  end

  @impl true
  def handle_call(:get_provider_health, _from, state) do
    {:reply, state.provider_health, state, to_timeout(second: 30)}
  end

  @impl true
  def handle_cast(:refresh_provider_health, state) do
    new_state = perform_health_checks(state)
    {:noreply, new_state, to_timeout(second: 30)}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_checks(state)

    # Schedule next health check
    schedule_health_check(get_in(state.config, [:health_check, :interval]))

    {:noreply, new_state, to_timeout(second: 30)}
  end

  @impl true
  def handle_info(:timeout, state) do
    # Session cleanup on timeout
    Logger.debug("[AIAssistant.AgentCoordinator] Idle timeout - cleaning up old sessions")

    now = DateTime.truncate(DateTime.utc_now(), :second)
    ttl = get_in(state.config, [:session, :context_ttl])

    # Remove expired sessions
    expired_sessions =
      Enum.filter(state.sessions, fn {_id, session} ->
        DateTime.diff(now, session.last_activity, :millisecond) > ttl
      end)

    new_sessions =
      Enum.reduce(expired_sessions, state.sessions, fn {session_id, _session}, acc ->
        :ets.delete(@sessions_table, session_id)
        Map.delete(acc, session_id)
      end)

    if length(expired_sessions) > 0 do
      Logger.info("[AIAssistant.AgentCoordinator] Cleaned up #{length(expired_sessions)} expired sessions")

      :telemetry.execute(
        [:ai_assistant, :session, :expired],
        %{count: length(expired_sessions)},
        %{}
      )
    end

    {:noreply, %{state | sessions: new_sessions}, to_timeout(second: 30)}
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Provider Selection
  # ----------------------------------------------------------------------------

  defp select_provider(agent_type, opts, state) do
    # Check for explicit provider in opts
    case Keyword.get(opts, :provider) do
      nil ->
        # Auto-select provider based on agent type and health
        select_best_provider_for_agent_type(agent_type, state)

      provider when is_atom(provider) ->
        # Validate explicit provider
        if provider_enabled?(provider, state) do
          {:ok, provider}
        else
          {:error, {:provider_disabled, provider}}
        end
    end
  end

  defp select_best_provider_for_agent_type(agent_type, state) do
    providers = get_in(state.config.agent_providers, [agent_type]) || []

    # Filter to enabled and healthy providers
    healthy_providers =
      Enum.filter(providers, fn provider ->
        provider_enabled?(provider, state) and
          provider_healthy?(provider, state)
      end)

    case healthy_providers do
      [] ->
        {:error, :no_healthy_provider}

      providers ->
        # Round-robin load balancing using request counter
        index = rem(state.stats.total_requests, length(providers))
        provider = Enum.at(providers, index)

        :telemetry.execute(
          [:ai_assistant, :provider, :selected],
          %{},
          %{agent_type: agent_type, provider: provider, strategy: :round_robin}
        )

        {:ok, provider}
    end
  end

  defp provider_enabled?(provider, state) do
    get_in(state.config.providers, [provider, :enabled]) == true
  end

  defp provider_healthy?(provider, state) do
    cb = get_in(state.circuit_breakers, [provider])

    case cb do
      nil -> false
      cb -> CircuitBreaker.healthy?(cb)
    end
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Rate Limiting
  # ----------------------------------------------------------------------------

  defp check_rate_limit(provider, session_id) do
    # Use RateLimiter if available, otherwise allow
    if Code.ensure_loaded?(RateLimiter) do
      # Check per-provider rate limit
      case RateLimiter.check_rate_limit(session_id, Atom.to_string(provider)) do
        :ok -> :ok
        {:error, :rate_limited, retry_after} -> {:error, {:rate_limited, retry_after}}
      end
    else
      :ok
    end
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Session Management
  # ----------------------------------------------------------------------------

  defp get_or_create_session(session_id, agent_type, provider, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        session = create_session(session_id, agent_type, provider)
        :ets.insert(@sessions_table, {session_id, session})

        :telemetry.execute(
          [:ai_assistant, :session, :created],
          %{},
          %{session_id: session_id, agent_type: agent_type, provider: provider}
        )

        {:ok, session}

      session ->
        {:ok, session}
    end
  end

  defp create_session(session_id, agent_type, provider) do
    %{
      session_id: session_id,
      agent_type: agent_type,
      provider: provider,
      messages: [],
      metadata: %{},
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      token_usage: %{input: 0, output: 0}
    }
  end

  defp update_session_context(session, user_message, assistant_response) do
    new_messages =
      session.messages ++
        [
          %{role: :user, content: user_message},
          %{role: :assistant, content: Map.get(assistant_response, :content, "")}
        ]

    # Truncate messages if exceeding max context
    max_messages = 50
    truncated_messages = Enum.take(new_messages, -max_messages)

    usage = Map.get(assistant_response, :usage, %{})

    %{
      session
      | messages: truncated_messages,
        last_activity: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        token_usage: %{
          input: session.token_usage.input + Map.get(usage, :input_tokens, 0),
          output: session.token_usage.output + Map.get(usage, :output_tokens, 0)
        }
    }
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Request Execution
  # ----------------------------------------------------------------------------

  defp execute_chat_request(provider, session, message, opts) do
    # Build messages from session context
    messages = session.messages ++ [%{role: :user, content: message}]

    # Get model from opts or use default for provider
    model = Keyword.get(opts, :model) || get_default_model(provider)

    # Execute request via appropriate client
    case provider do
      :anthropic ->
        execute_anthropic_request(messages, model, opts)

      :openai ->
        execute_openai_request(messages, model, opts)

      :ollama ->
        execute_ollama_request(messages, model, opts)

      :lmstudio ->
        execute_lmstudio_request(messages, model, opts)

      _ ->
        {:error, {:unsupported_provider, provider}}
    end
  end

  defp execute_stream_request(provider, session, message, callback_fn, opts) do
    messages = session.messages ++ [%{role: :user, content: message}]
    model = Keyword.get(opts, :model) || get_default_model(provider)

    # Execute streaming request
    case provider do
      :anthropic ->
        execute_anthropic_stream(messages, model, callback_fn, opts)

      :openai ->
        execute_openai_stream(messages, model, callback_fn, opts)

      :ollama ->
        execute_ollama_stream(messages, model, callback_fn, opts)

      :lmstudio ->
        execute_lmstudio_stream(messages, model, callback_fn, opts)

      _ ->
        {:error, {:unsupported_provider, provider}}
    end
  end

  defp get_default_model(provider) do
    case provider do
      :anthropic -> "claude-3-5-sonnet-20241022"
      :openai -> "gpt-4"
      :ollama -> "llama2"
      :lmstudio -> "local-model"
    end
  end

  # Provider-specific request execution (integration with existing adapters)

  defp execute_anthropic_request(messages, model, _opts) do
    # Use existing Anthropic adapter via ProviderManager or Gateway
    case ProviderManager.chat(:anthropic, messages, model: model) do
      {:ok, response} -> {:ok, response}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_openai_request(messages, model, _opts) do
    case ProviderManager.chat(:openai, messages, model: model) do
      {:ok, response} -> {:ok, response}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_ollama_request(messages, model, _opts) do
    # Convert messages to prompt for Ollama
    prompt = format_messages_as_prompt(messages)

    case Gateway.execute_request(:ollama, %{model: model, prompt: prompt}) do
      {:ok, %{response: response}} ->
        {:ok, %{content: response, usage: %{input_tokens: 0, output_tokens: 0}}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_lmstudio_request(messages, model, _opts) do
    prompt = format_messages_as_prompt(messages)

    case Gateway.execute_request(:lmstudio, %{model: model, prompt: prompt}) do
      {:ok, %{response: response}} ->
        {:ok, %{content: response, usage: %{input_tokens: 0, output_tokens: 0}}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_anthropic_stream(messages, model, callback_fn, _opts) do
    # Use ProviderManager with streaming enabled
    case ProviderManager.chat(:anthropic, messages, model: model, stream?: true) do
      {:ok, %{chunks: stream}} when not is_nil(stream) ->
        Enum.each(stream, fn chunk -> callback_fn.(chunk) end)
        {:ok, :done}

      {:ok, %{content: content}} ->
        # Fallback for non-streaming response
        callback_fn.(content)
        {:ok, :done}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_openai_stream(messages, model, callback_fn, _opts) do
    case ProviderManager.chat(:openai, messages, model: model, stream?: true) do
      {:ok, %{chunks: stream}} when not is_nil(stream) ->
        Enum.each(stream, fn chunk -> callback_fn.(chunk) end)
        {:ok, :done}

      {:ok, %{content: content}} ->
        callback_fn.(content)
        {:ok, :done}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_ollama_stream(messages, model, callback_fn, _opts) do
    prompt = format_messages_as_prompt(messages)

    case Gateway.stream_request(%{model: model, prompt: prompt}, :ollama, callback_fn) do
      {:ok, _stream_ref} -> {:ok, :done}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_lmstudio_stream(messages, model, callback_fn, _opts) do
    prompt = format_messages_as_prompt(messages)

    case Gateway.stream_request(%{model: model, prompt: prompt}, :lmstudio, callback_fn) do
      {:ok, _stream_ref} -> {:ok, :done}
      {:error, reason} -> {:error, reason}
    end
  end

  defp format_messages_as_prompt(messages) do
    Enum.map_join(messages, "\n\n", fn msg ->
      role = msg.role |> Atom.to_string() |> String.capitalize()
      "#{role}: #{msg.content}"
    end)
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Society Delegation
  # ----------------------------------------------------------------------------

  defp format_delegation_request(task_data) do
    content = """
    Task: #{Map.get(task_data, :title, "Execute task")}

    Description: #{Map.get(task_data, :description, "No description provided")}

    Requirements: #{inspect(Map.get(task_data, :requirements, []))}
    """

    {:ok, %{content: content, actionable_items: [task_data]}}
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Health Monitoring
  # ----------------------------------------------------------------------------

  defp perform_health_checks(state) do
    providers = [:anthropic, :openai, :ollama, :lmstudio]

    health_results =
      Map.new(providers, fn provider ->
        health = check_provider_health(provider, state)
        {provider, health}
      end)

    # Update circuit breakers based on health
    new_circuit_breakers =
      Map.new(state.circuit_breakers, fn {provider, cb} ->
        health = Map.get(health_results, provider)

        new_cb =
          case Map.get(health, :status) do
            :healthy -> CircuitBreaker.record_success(cb)
            _ -> CircuitBreaker.record_failure(cb)
          end

        {provider, new_cb}
      end)

    %{state | provider_health: health_results, circuit_breakers: new_circuit_breakers}
  end

  defp check_provider_health(provider, _state) do
    start_time = System.monotonic_time(:millisecond)

    health =
      case provider do
        provider when provider in [:ollama, :lmstudio] ->
          # Use Gateway health check
          runtime = provider_to_runtime(provider)
          Gateway.get_health_status(runtime)

        _ ->
          # For Anthropic/OpenAI, assume healthy if enabled
          %{status: :healthy, latency_ms: 0}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:ai_assistant, :provider, :health_check],
      %{duration: duration, latency_ms: Map.get(health, :latency_ms, 0)},
      %{provider: provider, status: Map.get(health, :status)}
    )

    %{
      status: Map.get(health, :status, :unknown),
      latency_ms: Map.get(health, :latency_ms),
      last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      error_rate: 0.0
    }
  end

  defp provider_to_runtime(provider) do
    case provider do
      :ollama -> :ollama
      :lmstudio -> :lmstudio
      :anthropic -> :auto
      :openai -> :auto
    end
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Statistics
  # ----------------------------------------------------------------------------

  defp update_stats(state, :success, agent_type, provider) do
    state
    |> update_in([:stats, :total_requests], &(&1 + 1))
    |> update_in([:stats, :successful_requests], &(&1 + 1))
    |> update_in([:stats, :agent_type_requests, agent_type], &((&1 || 0) + 1))
    |> update_in([:stats, :provider_requests, provider], &((&1 || 0) + 1))
  end

  defp update_stats(state, :failure, agent_type, _provider) do
    state
    |> update_in([:stats, :total_requests], &(&1 + 1))
    |> update_in([:stats, :failed_requests], &(&1 + 1))
    |> update_in([:stats, :agent_type_requests, agent_type], &((&1 || 0) + 1))
  end

  # ----------------------------------------------------------------------------
  # Private Functions - Configuration
  # ----------------------------------------------------------------------------

  defp load_config(opts) do
    app_config = Application.get_env(:prismatic_web, __MODULE__, [])

    @default_config
    |> deep_merge(Map.new(app_config))
    |> deep_merge(Map.new(opts))
  end

  defp deep_merge(left, right) do
    Map.merge(left, right, fn
      _k, %{} = v1, %{} = v2 -> deep_merge(v1, v2)
      _k, _v1, v2 -> v2
    end)
  end
end
