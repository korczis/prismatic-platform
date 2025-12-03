defmodule Prismatic.LLM.Agent.Decorator do
  @moduledoc """
  Behaviour for agent decorators (middleware pattern).

  Decorators wrap agent functionality to add cross-cutting concerns like
  logging, memory management, archiving, caching, rate limiting, etc.

  ## Decorator Pattern

  Decorators are composable modules that enhance agent capabilities without
  modifying core agent code. They intercept lifecycle events and can:

  - Transform messages before they reach the LLM
  - Process responses after they return from the LLM
  - Add side effects (logging, persistence, notifications)
  - Maintain additional state
  - Implement complex logic (memory compression, caching)

  ## Lifecycle Hooks

  Decorators can implement any or all of these hooks:

  1. **`init/1`** - Initialize decorator state
  2. **`before_turn/3`** - Before sending message to LLM
  3. **`after_turn/3`** - After receiving response from LLM
  4. **`on_error/3`** - When error occurs
  5. **`terminate/2`** - When agent shuts down

  ## Example Decorator

  ```elixir
  defmodule MyDecorator do
    @behaviour Prismatic.LLM.Agent.Decorator

    @impl true
    def init(opts) do
      {:ok, %{enabled: Keyword.get(opts, :enabled, true)}}
    end

    @impl true
    @spec before_turn(term(), term(), term()) :: term()
    def before_turn(message, agent_state, decorator_state) do
      # Transform or log message
      Logger.info("Processing: \#{message.content}")
      {:ok, message, agent_state, decorator_state}
    end

    @impl true
    @spec after_turn(term(), term(), term()) :: term()
    def after_turn(turn, agent_state, decorator_state) do
      # Process response, save to DB, etc.
      save_to_database(turn)
      {:ok, agent_state, decorator_state}
    end

    @impl true
    @spec on_error(term(), term(), term()) :: term()
    def on_error(error, agent_state, decorator_state) do
      # Handle errors, send alerts, etc.
      Logger.error("Error: \#{inspect(error)}")
      {:ok, agent_state, decorator_state}
    end

    @impl true
    @spec terminate(term(), term()) :: term()
    @impl true
    def terminate(reason, decorator_state) do
      # Cleanup, flush buffers, etc.
      Logger.info("Shutting down: \#{inspect(reason)}")
      :ok
    end
  end
  ```

  ## Using Decorators

  Decorators are configured when starting an agent:

  ```elixir
  agent_config = %{
    id: "agent-123",
    name: "Assistant",
    provider: :openai,
    model: "gpt-4",
    decorators: [
      {MyDecorator, enabled: true},
      {LoggerDecorator, level: :info},
      {MemoryDecorator, strategy: :window},
      {ArchiveDecorator, storage: :ecto}
    ]
  }

  {:ok, agent} = Prismatic.LLM.Agent.start_link(agent_config)
  ```

  ## Decorator Execution Order

  Decorators execute in the order they are configured:

  - **Before turn**: First → Last (outermost to innermost)
  - **After turn**: Last → First (innermost to outermost)
  - **On error**: All decorators notified in order
  - **Terminate**: All decorators notified in reverse order

  ## State Management

  Each decorator maintains its own state, separate from agent state.
  The decorator state is passed to all hook functions and can be updated.

  ## Error Handling

  If a decorator returns `{:error, reason}`:

  - **before_turn**: Aborts the turn, error returned to caller
  - **after_turn**: Error logged but doesn't affect response
  - **on_error**: Error logged, other decorators still notified

  ## Best Practices

  1. **Keep decorators focused** - One responsibility per decorator
  2. **Avoid blocking operations** - Use async where possible
  3. **Handle errors gracefully** - Don't crash the agent
  4. **Document side effects** - Be clear about what decorator does
  5. **Make decorators optional** - Agent should work without them
  """

  @typedoc "Decorator-specific state"
  @type decorator_state :: any()

  @typedoc "Agent state (passed through decorators)"
  @type agent_state :: map()

  @typedoc "Message structure"
  @type message :: map()

  @typedoc "Turn record after LLM response"
  @type turn :: map()

  @typedoc "Decorator initialization options"
  @type init_opts :: keyword()

  @doc """
  Initialize decorator state.

  Called when the agent starts. Use this to set up any resources,
  connections, or initial state needed by the decorator.

  ## Parameters

  - `opts` - Keyword list of configuration options

  ## Returns

  - `{:ok, decorator_state}` - Successfully initialized
  - `{:error, reason}` - Initialization failed

  ## Examples

      @impl true
      def init(opts) do
        level = Keyword.get(opts, :level, :info)
        {:ok, %{level: level, message_count: 0}}
      end
  """
  @callback init(init_opts()) ::
              {:ok, decorator_state()} | {:error, term()}

  @doc """
  Hook called before sending message to LLM.

  Use this to:
  - Transform messages (add context, modify content)
  - Validate input
  - Log incoming messages
  - Inject additional system prompts
  - Abort processing if needed

  ## Parameters

  - `message` - User message about to be sent
  - `agent_state` - Current agent state
  - `decorator_state` - Current decorator state

  ## Returns

  - `{:ok, message, agent_state, decorator_state}` - Continue with possibly modified state
  - `{:error, reason}` - Abort turn with error

  ## Examples

      @spec before_turn(term(), term(), term()) :: term()
      def before_turn(message, agent_state, decorator_state) do
        # Add context to message
        enriched_message = %{message | content: message.content <> " [context]"}
        {:ok, enriched_message, agent_state, decorator_state}
      end
  """
  @callback before_turn(message(), agent_state(), decorator_state()) ::
              {:ok, message(), agent_state(), decorator_state()} | {:error, term()}

  @doc """
  Hook called after receiving response from LLM.

  Use this to:
  - Archive conversations
  - Send notifications
  - Update external systems
  - Compress memory
  - Log responses

  ## Parameters

  - `turn` - Completed turn with user message and assistant response
  - `agent_state` - Current agent state
  - `decorator_state` - Current decorator state

  ## Returns

  - `{:ok, agent_state, decorator_state}` - Continue with possibly modified state
  - `{:error, reason}` - Error logged but doesn't affect response

  ## Examples

      @spec after_turn(term(), term(), term()) :: term()
      def after_turn(turn, agent_state, decorator_state) do
        # Save to database
        save_turn_to_db(turn)
        {:ok, agent_state, decorator_state}
      end
  """
  @callback after_turn(turn(), agent_state(), decorator_state()) ::
              {:ok, agent_state(), decorator_state()} | {:error, term()}

  @doc """
  Hook called when an error occurs during turn processing.

  Use this to:
  - Log errors
  - Send alerts/notifications
  - Update error metrics
  - Implement fallback logic

  ## Parameters

  - `error` - Error that occurred
  - `agent_state` - Current agent state
  - `decorator_state` - Current decorator state

  ## Returns

  - `{:ok, agent_state, decorator_state}` - Error handled, continue
  - `{:error, reason}` - Additional error (logged)

  ## Examples

      @spec on_error(term(), term(), term()) :: term()
      def on_error(error, agent_state, decorator_state) do
        Logger.error("Agent error: \#{inspect(error)}")
        notify_admin(error)
        {:ok, agent_state, decorator_state}
      end
  """
  @callback on_error(term(), agent_state(), decorator_state()) ::
              {:ok, agent_state(), decorator_state()} | {:error, term()}

  @doc """
  Hook called when agent terminates.

  Use this to:
  - Clean up resources
  - Flush buffers
  - Close connections
  - Save final state

  ## Parameters

  - `reason` - Termination reason (`:normal`, `:shutdown`, error)
  - `decorator_state` - Final decorator state

  ## Returns

  - `:ok` - Cleanup successful

  ## Examples

      @spec terminate(term(), term()) :: term()
      @impl true
      def terminate(reason, decorator_state) do
        Logger.info("Decorator terminating: \#{inspect(reason)}")
        flush_buffers(decorator_state)
        :ok
      end
  """
  @callback terminate(term(), decorator_state()) ::
              :ok

  @optional_callbacks [init: 1, before_turn: 3, after_turn: 3, on_error: 3, terminate: 2]
end
