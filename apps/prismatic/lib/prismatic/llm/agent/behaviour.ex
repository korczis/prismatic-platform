defmodule Prismatic.LLM.Agent.Behaviour do
  @moduledoc """
  Behaviour defining agent capabilities and lifecycle management.

  The `## Examples` blocks throughout are illustrative, NOT `iex>` doctests.
  `MyAgent` is a stand-in that does not exist and `agent` is never bound, so as
  `iex>` blocks they could not compile — and that failure took the whole
  `Prismatic.LLM.Agent.Behaviour` test module down with it. This module declares
  callbacks and defines no functions, so there is nothing a doctest could execute.

  This behaviour specifies the interface for LLM agents - autonomous entities
  that maintain conversation state, memory, and can be composed with decorators
  to add advanced capabilities like logging, memory management, and archiving.

  ## Agent Architecture

  Agents in the Prismatic Platform are implemented as GenServer processes with:

  - **Persistent identity** - Unique ID and configuration
  - **Conversation management** - Track multiple concurrent conversations
  - **Memory system** - Context window management and long-term memory
  - **Decorator pattern** - Composable middleware for capabilities
  - **Provider abstraction** - Swap LLM providers without code changes

  ## Decorator Pattern

  Agents support decorator composition for adding capabilities:

  ```elixir
  agent_config = %{
    base_agent: Prismatic.LLM.Agent.Base,
    decorators: [
      {Prismatic.LLM.Agent.Decorators.Logger, level: :info},
      {Prismatic.LLM.Agent.Decorators.Memory, strategy: :window},
      {Prismatic.LLM.Agent.Decorators.Archive, storage: :ecto}
    ],
    provider: :openai,
    model: "gpt-4"
  }

  {:ok, agent_pid} = Prismatic.LLM.Agent.start_link(agent_config)
  ```

  ## Memory Management

  Agents handle conversation context through:

  - **Context window** - Active messages within token limit
  - **Summary generation** - Compress old conversations
  - **Long-term storage** - Archive to database/blackboard
  - **Retrieval** - Fetch relevant historical context

  ## Lifecycle Hooks

  Agents support lifecycle callbacks for:

  - `c:init/1` - Agent initialization
  - `c:before_turn/2` - Pre-processing before LLM call
  - `c:after_turn/2` - Post-processing after LLM response
  - `c:on_error/2` - Error handling and recovery
  - `c:terminate/2` - Cleanup on shutdown

  ## Example Implementation

  ```elixir
  defmodule MyCustomAgent do
    @behaviour Prismatic.LLM.Agent.Behaviour

    @impl true
    def init(config) do
      state = %{
        agent_id: config.id,
        model: config.model,
        system_prompt: config.system_prompt,
        conversations: %{}
      }
      {:ok, state}
    end

    @impl true
    @spec send_message(term(), term(), term(), term()) :: term()
    def send_message(agent_pid, conversation_id, message, opts) do
      GenServer.call(agent_pid, {:send_message, conversation_id, message, opts}, 15_000)
    end

    # ... implement other callbacks
  end
  ```

  ## See Also

  - `Prismatic.LLM.Behaviour` - High-level LLM interface
  - `Prismatic.LLM.Client.Behaviour` - Provider client interface
  - `Prismatic.LLM.Agent.Decorators` - Available decorators
  - `Prismatic.LLM.Agent.Memory` - Memory management
  """

  @typedoc """
  Agent configuration map.

  Required fields:
  - `:id` - Unique agent identifier (UUID or slug)
  - `:name` - Human-readable agent name
  - `:provider` - LLM provider (`:openai`, `:anthropic`, `:ollama`, `:lmstudio`)
  - `:model` - Model identifier (e.g., "gpt-4", "claude-3-opus")

  Optional fields:
  - `:system_prompt` - Default system prompt
  - `:temperature` - Default temperature (0.0-2.0)
  - `:max_tokens` - Default max tokens
  - `:memory_strategy` - Memory management strategy (`:window`, `:summary`, `:rag`)
  - `:context_window` - Maximum context tokens (default: model limit)
  - `:decorators` - List of decorator modules and configurations
  - `:metadata` - Additional agent metadata
  """
  @type agent_config :: %{
          required(:id) => String.t(),
          required(:name) => String.t(),
          required(:provider) => atom(),
          required(:model) => String.t(),
          optional(:system_prompt) => String.t(),
          optional(:temperature) => float(),
          optional(:max_tokens) => pos_integer(),
          optional(:memory_strategy) => atom(),
          optional(:context_window) => pos_integer(),
          optional(:decorators) => [module() | {module(), keyword()}],
          optional(:metadata) => map()
        }

  @typedoc """
  Agent state maintained by the GenServer.

  Contains:
  - `:agent_id` - Unique agent identifier
  - `:config` - Agent configuration
  - `:conversations` - Map of conversation_id => conversation_state
  - `:stats` - Usage statistics and metrics
  - `:decorators` - Initialized decorator state
  """
  @type agent_state :: %{
          agent_id: String.t(),
          config: agent_config(),
          conversations: %{String.t() => conversation_state()},
          stats: agent_stats(),
          decorators: [term()]
        }

  @typedoc """
  Conversation state within an agent.

  Tracks:
  - `:conversation_id` - Unique conversation identifier
  - `:turns` - List of conversation turns (user/assistant pairs)
  - `:context_window` - Currently active messages
  - `:summary` - Compressed older messages
  - `:metadata` - Conversation-specific metadata
  - `:created_at` - Conversation start time
  - `:updated_at` - Last message time
  """
  @type conversation_state :: %{
          conversation_id: String.t(),
          turns: [turn()],
          context_window: [message()],
          summary: String.t() | nil,
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @typedoc """
  Single conversation turn (user message + assistant response).

  Contains:
  - `:turn_id` - Unique turn identifier
  - `:user_message` - User input message
  - `:assistant_message` - Agent response message
  - `:tokens_used` - Token usage for this turn
  - `:duration_ms` - Response latency
  - `:created_at` - Turn timestamp
  """
  @type turn :: %{
          turn_id: String.t(),
          user_message: message(),
          assistant_message: message(),
          tokens_used: %{
            prompt: non_neg_integer(),
            completion: non_neg_integer(),
            total: non_neg_integer()
          },
          duration_ms: non_neg_integer(),
          created_at: DateTime.t()
        }

  @typedoc """
  Message structure (same as Client.Behaviour).

  Contains:
  - `:role` - Message role (`:system`, `:user`, `:assistant`, `:function`)
  - `:content` - Message text content
  - `:name` - Optional function/tool name
  - `:function_call` - Optional function call details
  """
  @type message :: %{
          role: :system | :user | :assistant | :function,
          content: String.t(),
          name: String.t() | nil,
          function_call: map() | nil
        }

  @typedoc """
  Agent usage statistics and metrics.

  Tracks:
  - `:total_conversations` - Total conversations handled
  - `:total_turns` - Total turns across all conversations
  - `:total_tokens` - Cumulative token usage
  - `:total_cost` - Estimated API cost (if pricing available)
  - `:average_latency_ms` - Mean response time
  - `:error_count` - Total errors encountered
  """
  @type agent_stats :: %{
          total_conversations: non_neg_integer(),
          total_turns: non_neg_integer(),
          total_tokens: non_neg_integer(),
          total_cost: float(),
          average_latency_ms: float(),
          error_count: non_neg_integer()
        }

  @typedoc """
  Options for agent operations.

  Available options:
  - `:temperature` - Override default temperature
  - `:max_tokens` - Override default max tokens
  - `:stream` - Enable streaming response
  - `:system_prompt` - Override system prompt for this turn
  - `:timeout` - Request timeout (milliseconds)
  - `:metadata` - Additional turn metadata
  """
  @type agent_options :: keyword()

  @doc """
  Initializes agent state from configuration.

  Called when the agent GenServer starts. Sets up:
  - Initial agent state
  - Decorator chain initialization
  - Memory system configuration
  - Statistics tracking

  ## Parameters

  - `config` - Agent configuration map

  ## Returns

  - `{:ok, state}` - Successfully initialized state
  - `{:error, reason}` - Initialization failed

  ## Examples

      config = %{
        id: "agent-123",
        name: "Research Assistant",
        provider: :openai,
        model: "gpt-4",
        system_prompt: "You are a helpful research assistant."
      }
      MyAgent.init(config)
      #=> {:ok, %{
        #=> agent_id: "agent-123",
        #=> config: config,
        #=> conversations: %{},
        #=> stats: %{total_conversations: 0, total_turns: 0, ...},
        #=> decorators: []
      #=> }}

  """
  @callback init(agent_config()) ::
              {:ok, agent_state()} | {:error, term()}

  @doc """
  Sends a message to the agent within a conversation.

  Primary method for interacting with agents. Handles:
  - Message validation and processing
  - Context window management
  - LLM provider communication
  - Response generation
  - State updates

  ## Parameters

  - `agent` - Agent PID or registered name
  - `conversation_id` - Unique conversation identifier
  - `message` - User message string
  - `opts` - Agent options for this turn

  ## Returns

  - `{:ok, response}` - Agent response message
  - `{:error, reason}` - Error during processing

  ## Examples

      {:ok, agent} = Prismatic.LLM.Agent.start_link(config)
      conversation_id = UUID.uuid4()
      MyAgent.send_message(agent, conversation_id, "What is Elixir?", [])
      #=> {:ok, "Elixir is a functional programming language..."}

      # With options
      MyAgent.send_message(agent, conversation_id, "Continue", temperature: 0.9)
      #=> {:ok, "Let me elaborate further..."}

  ## Behavior

  - Creates new conversation if conversation_id doesn't exist
  - Maintains context window automatically
  - Triggers memory compression when needed
  - Updates statistics after each turn
  - Calls decorator hooks (before_turn, after_turn)

  """
  @callback send_message(
              agent :: pid() | atom(),
              conversation_id :: String.t(),
              message :: String.t(),
              opts :: agent_options()
            ) ::
              {:ok, String.t()} | {:error, term()}

  @doc """
  Streams agent response in real-time.

  Similar to `send_message/4` but returns a stream of response chunks
  for progressive rendering in UIs.

  ## Parameters

  - `agent` - Agent PID or registered name
  - `conversation_id` - Unique conversation identifier
  - `message` - User message string
  - `opts` - Agent options (must include `stream: true`)

  ## Returns

  - `{:ok, stream}` - Enumerable stream of response chunks
  - `{:error, reason}` - Error establishing stream

  ## Examples

      {:ok, stream} = MyAgent.stream_message(agent, conv_id, "Write a story", [])
      Enum.each(stream, fn chunk ->
        IO.write(chunk)
      end)
      #=> :ok

  ## Stream Behavior

  - Chunks emitted as they arrive from provider
  - Empty chunks may contain metadata updates
  - Final chunk includes token usage
  - Stream closes automatically on completion
  - Context updated after stream completes

  """
  @callback stream_message(
              agent :: pid() | atom(),
              conversation_id :: String.t(),
              message :: String.t(),
              opts :: agent_options()
            ) ::
              {:ok, Enumerable.t()} | {:error, term()}

  @doc """
  Retrieves conversation history for a specific conversation.

  Returns all turns in the conversation with full message content,
  token usage, and timing information.

  ## Parameters

  - `agent` - Agent PID or registered name
  - `conversation_id` - Unique conversation identifier

  ## Returns

  - `{:ok, turns}` - List of conversation turns
  - `{:error, :not_found}` - Conversation doesn't exist

  ## Examples

      {:ok, turns} = MyAgent.get_conversation(agent, conversation_id)
      Enum.map(turns, & &1.user_message.content)
      #=> ["Hello", "What is Elixir?", "Tell me more"]

  """
  @callback get_conversation(
              agent :: pid() | atom(),
              conversation_id :: String.t()
            ) ::
              {:ok, [turn()]} | {:error, term()}

  @doc """
  Lists all active conversations for this agent.

  Returns conversation metadata without full message history.

  ## Parameters

  - `agent` - Agent PID or registered name

  ## Returns

  - `{:ok, conversations}` - List of conversation metadata

  ## Examples

      {:ok, conversations} = MyAgent.list_conversations(agent)
      Enum.map(conversations, & &1.conversation_id)
      #=> ["conv-1", "conv-2", "conv-3"]

  """
  @callback list_conversations(agent :: pid() | atom()) ::
              {:ok, [map()]}

  @doc """
  Clears conversation history but keeps the conversation active.

  Useful for:
  - Starting fresh while maintaining conversation context
  - Memory management
  - Testing and development

  ## Parameters

  - `agent` - Agent PID or registered name
  - `conversation_id` - Unique conversation identifier

  ## Returns

  - `:ok` - Successfully cleared
  - `{:error, :not_found}` - Conversation doesn't exist

  ## Examples

      MyAgent.clear_conversation(agent, conversation_id)
      #=> :ok

  """
  @callback clear_conversation(
              agent :: pid() | atom(),
              conversation_id :: String.t()
            ) ::
              :ok | {:error, term()}

  @doc """
  Deletes a conversation and all associated data.

  Permanently removes conversation from agent state and any
  persistent storage (database, blackboard).

  ## Parameters

  - `agent` - Agent PID or registered name
  - `conversation_id` - Unique conversation identifier

  ## Returns

  - `:ok` - Successfully deleted
  - `{:error, :not_found}` - Conversation doesn't exist

  ## Examples

      MyAgent.delete_conversation(agent, conversation_id)
      #=> :ok

  """
  @callback delete_conversation(
              agent :: pid() | atom(),
              conversation_id :: String.t()
            ) ::
              :ok | {:error, term()}

  @doc """
  Retrieves agent statistics and usage metrics.

  Returns cumulative statistics across all conversations:
  - Total conversations handled
  - Total turns processed
  - Token usage and costs
  - Performance metrics
  - Error rates

  ## Parameters

  - `agent` - Agent PID or registered name

  ## Returns

  - `{:ok, stats}` - Agent statistics map

  ## Examples

      {:ok, stats} = MyAgent.get_stats(agent)
      stats
      #=> %{
        #=> total_conversations: 42,
        #=> total_turns: 156,
        #=> total_tokens: 87_543,
        #=> total_cost: 1.23,
        #=> average_latency_ms: 1234,
        #=> error_count: 2
      #=> }

  """
  @callback get_stats(agent :: pid() | atom()) ::
              {:ok, agent_stats()}

  @doc """
  Resets agent statistics to zero.

  Useful for:
  - Starting fresh tracking periods
  - Testing and development
  - Post-maintenance reset

  ## Parameters

  - `agent` - Agent PID or registered name

  ## Returns

  - `:ok` - Successfully reset

  ## Examples

      MyAgent.reset_stats(agent)
      #=> :ok

  """
  @callback reset_stats(agent :: pid() | atom()) ::
              :ok

  @doc """
  Lifecycle hook called before each turn.

  Decorators can implement this to:
  - Log incoming messages
  - Validate input
  - Modify messages
  - Inject additional context

  ## Parameters

  - `message` - User message to be sent
  - `state` - Current agent state

  ## Returns

  - `{:ok, message, state}` - Continue with possibly modified message/state
  - `{:error, reason}` - Abort turn with error

  ## Examples

      @spec before_turn(term(), term()) :: term()
      def before_turn(message, state) do
        Logger.info("Processing message")
        {:ok, message, state}
      end

  """
  @callback before_turn(message(), agent_state()) ::
              {:ok, message(), agent_state()} | {:error, term()}

  @doc """
  Lifecycle hook called after each turn.

  Decorators can implement this to:
  - Log responses
  - Archive conversations
  - Update external systems
  - Trigger analytics

  ## Parameters

  - `turn` - Completed turn data
  - `state` - Current agent state

  ## Returns

  - `{:ok, state}` - Continue with possibly modified state
  - `{:error, reason}` - Log error but don't fail

  ## Examples

      def after_turn(turn, state) do
        Archive.store(turn)
        {:ok, state}
      end

  """
  @callback after_turn(turn(), agent_state()) ::
              {:ok, agent_state()} | {:error, term()}

  @doc """
  Error handling hook.

  Called when errors occur during turn processing. Allows decorators to:
  - Log errors
  - Implement retry logic
  - Send notifications
  - Update error metrics

  ## Parameters

  - `error` - Error term
  - `state` - Current agent state

  ## Returns

  - `{:ok, state}` - Continue with possibly modified state
  - `{:error, reason}` - Propagate error

  ## Examples

      @spec on_error(term(), term()) :: term()
      def onerror(_error, state) do
        Logger.error("Agent encountered an error")
        {:ok, state}
      end

  """
  @callback on_error(term(), agent_state()) ::
              {:ok, agent_state()} | {:error, term()}

  @doc """
  Cleanup hook called when agent terminates.

  Allows decorators to:
  - Persist state
  - Close connections
  - Release resources
  - Send final notifications

  ## Parameters

  - `reason` - Termination reason
  - `state` - Final agent state

  ## Returns

  - `:ok` - Cleanup successful

  ## Examples

      @spec terminate(term(), term()) :: term()
      @impl true
      def terminate(_reason, state) do
        Logger.info("Agent terminating")
        Archive.flush(state)
        :ok
      end

  """
  @callback terminate(term(), agent_state()) ::
              :ok
end
