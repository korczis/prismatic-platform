defmodule PrismaticWeb.LLM.Client.Stub do
  @moduledoc """
  Stub implementation of LLMClient behaviour for offline development and testing.

  This implementation provides realistic fake responses without requiring
  actual LLM provider connections.

  ## Features

  - Simulates message delivery with realistic delays
  - Generates AI responses with canned content
  - Provides mock agent information
  - Broadcasts messages via PubSub for testing LiveView interactions
  - Supports error simulation for testing error handling paths (PLAT-LLM)

  ## Configuration

      config :prismatic_web, PrismaticWeb.LLM.RoomLive,
        llm_client: PrismaticWeb.LLM.Client.Stub

      # Optional: Enable error simulation for testing (default: false)
      config :prismatic_web, :llm_stub_simulate_errors, true
  """

  @behaviour PrismaticWeb.LLM.Behaviours.LLMClient

  require Logger

  @ai_responses [
    "I understand. Let me help you with that.",
    "That's an interesting question! Here's what I think...",
    "Based on the context, I would suggest...",
    "Let me break this down for you:",
    "Great question! The key points are:",
    "I can help with that. Here's my approach:",
    "That reminds me of a similar situation where...",
    "From my analysis, the best course of action would be...",
    "Let me provide some insight on this:",
    "Here's a comprehensive approach to consider:",
    "I've analyzed your request and here's my recommendation:",
    "This is a nuanced topic. Let me explain:",
    "Based on best practices, I'd suggest:",
    "Let's explore this systematically:",
    "I can offer several perspectives on this:"
  ]

  @agents [
    %{id: "agent_gpt4", name: "GPT-4 Assistant", status: :active, model: "gpt-4"},
    %{id: "agent_claude", name: "Claude Assistant", status: :active, model: "claude-3"},
    %{id: "agent_analyst", name: "Code Analyst", status: :idle, model: "gpt-4"},
    %{id: "agent_writer", name: "Technical Writer", status: :idle, model: "claude-3"}
  ]

  @impl true
  @spec send(term(), term(), term(), term()) :: term()
  def send(provider, society_id, channel_id, message) do
    Logger.debug("""
    [LLMClient.Stub] Sending message:
      Provider: #{provider}
      Society: #{society_id}
      Channel: #{channel_id}
      Content: #{String.slice(message.content, 0..100)}
    """)

    # PLAT-LLM: ✅ IMPLEMENTED - Error simulation for testing error handling
    if should_simulate_error?() do
      Logger.warning("[LLMClient.Stub] Simulating send error for testing")
      {:error, :simulated_failure}
    else
      # Broadcast user message
      broadcast_message(provider, society_id, channel_id, message)

      # ARCHER SUPREME: Async processing delay with cancellation support
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        Enum.random(100..500) -> :ok
      end

      # Generate AI response
      ai_message = generate_ai_response(provider, society_id, channel_id, message)

      # ARCHER SUPREME: Async AI thinking delay with cancellation support
      spawn(fn ->
        receive do
          {:cancel_operation} -> :ok
        after
          Enum.random(500..2000) -> :ok
        end

        broadcast_message(provider, society_id, channel_id, ai_message)
      end)

      {:ok, message}
    end
  end

  @impl true
  @spec list_agents(term(), term(), term()) :: list()
  def list_agents(_provider, _society_id, _channel_id) do
    # PLAT-LLM: ✅ IMPLEMENTED - Error simulation for testing error handling
    if should_simulate_error?() do
      Logger.warning("[LLMClient.Stub] Simulating list_agents error for testing")
      {:error, :simulated_failure}
    else
      # Return mock agents with randomized status
      agents =
        Enum.map(@agents, fn agent ->
          %{agent | status: Enum.random([:active, :idle, :offline])}
        end)

      {:ok, agents}
    end
  end

  @impl true
  @spec cancel(term(), term()) :: term()
  def cancel(_provider, message_id) do
    Logger.debug("[LLMClient.Stub] Cancelling message: #{message_id}")
    :ok
  end

  # ----------------------------------------------------------------------------
  # Private Helpers
  # ----------------------------------------------------------------------------

  defp generate_ai_response(provider, society_id, channel_id, user_message) do
    response_content = generate_response_content(user_message.content)

    %{
      id: "msg_#{System.unique_integer([:positive, :monotonic])}",
      role: :assistant,
      content: response_content,
      author: "AI Assistant",
      author_id: "ai_assistant",
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      provider: provider,
      society_id: society_id,
      channel_id: channel_id
    }
  end

  defp generate_response_content(user_content) do
    # Select a random response starter
    starter = Enum.random(@ai_responses)
    content_lower = String.downcase(user_content)

    # Add context-aware content based on user message
    additional =
      cond do
        # Code/implementation requests
        String.contains?(content_lower, ["code", "implement", "function"]) ->
          """

          ```elixir
          @spec example_function(term()) :: {:ok, term()} | {:error, term()}
          def example_function(param) do
            with {:ok, validated} <- validate_param(param),
                 {:ok, processed} <- process_data(validated) do
              {:ok, processed}
            else
              {:error, reason} -> {:error, reason}
            end
          end
          ```

          This pattern ensures proper error handling and follows Elixir best practices.
          """

        # Error/debugging requests
        String.contains?(content_lower, ["error", "bug", "issue", "problem", "fix"]) ->
          """

          Common causes and solutions:
          1. **Configuration**: Verify environment variables and config files
          2. **Dependencies**: Run `mix deps.get && mix deps.compile`
          3. **Data validation**: Check input data types and constraints
          4. **Logs**: Review logs for detailed error messages

          Would you like me to help debug a specific error?
          """

        # Documentation/explanation requests
        String.contains?(content_lower, ["how", "what", "why", "explain", "documentation"]) ->
          """

          Here's a comprehensive explanation:

          **Overview**: The key concept involves understanding the relationship between components and their interactions.

          **Technical Details**:
          - Architecture follows OTP principles
          - Supervision trees ensure fault tolerance
          - GenServers manage stateful processes

          **Best Practices**:
          - Use behaviours for extensibility
          - Implement proper error handling
          - Add comprehensive tests
          """

        # Help/guidance requests
        String.contains?(content_lower, ["help", "assist", "guide", "tutorial", "learn"]) ->
          """

          I'm here to help! Here's how we can proceed:

          1. **Identify the goal**: What are you trying to achieve?
          2. **Review options**: Let's explore different approaches
          3. **Implementation**: I'll guide you through step-by-step
          4. **Testing**: We'll verify everything works correctly

          What would you like to start with?
          """

        # Testing requests
        String.contains?(content_lower, ["test", "testing", "spec", "coverage"]) ->
          """

          For comprehensive testing, consider:

          1. **Unit Tests**: Test individual functions with ExUnit
          2. **Integration Tests**: Test component interactions
          3. **Property Tests**: Use PropCheck for edge cases
          4. **Coverage**: Aim for 80%+ with meaningful tests

          Example test structure:
          ```elixir
          describe "function_name/1" do
            test "handles valid input" do
              assert {:ok, result} = function_name(valid_input)
            end

            test "returns error for invalid input" do
              assert {:error, reason} = function_name(invalid_input)
            end
          end
          ```
          """

        # Performance/optimization requests
        String.contains?(content_lower, ["performance", "optimize", "slow", "fast", "speed"]) ->
          """

          Performance optimization strategies:

          1. **Profile First**: Use `:observer` to identify bottlenecks
          2. **ETS for Caching**: Fast in-memory lookups
          3. **Stream Processing**: Handle large datasets efficiently
          4. **Concurrent Processing**: Use Task.async_stream
          5. **Database Optimization**: Add indexes, optimize queries

          What specific area would you like to optimize?
          """

        # Architecture/design requests
        String.contains?(content_lower, ["architecture", "design", "pattern", "structure"]) ->
          """

          Architectural considerations:

          **OTP Patterns**:
          - Supervision trees for fault tolerance
          - GenServers for stateful processes
          - Behaviours for extensibility

          **Domain-Driven Design**:
          - Clear domain boundaries
          - Context modules for operations
          - Schema modules for data

          **Best Practices**:
          - Keep modules focused and cohesive
          - Use protocols for polymorphism
          - Document public APIs thoroughly
          """

        # Default friendly response
        true ->
          """

          I've analyzed your request and I'm ready to help. Could you provide more details about:
          - What you're trying to accomplish
          - Any specific constraints or requirements
          - Your current approach (if any)

          This will help me provide more targeted assistance!
          """
      end

    starter <> additional
  end

  defp broadcast_message(provider, society_id, channel_id, message) do
    topic = "llm:#{provider}:#{society_id}:#{channel_id}"

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      topic,
      {:new_message, message}
    )
  end

  # PLAT-LLM: ✅ IMPLEMENTED - Error simulation helper
  # Returns true if errors should be simulated (for testing error handling)
  # Set config :prismatic_web, :llm_stub_simulate_errors, true to enable
  defp should_simulate_error? do
    Application.get_env(:prismatic_web, :llm_stub_simulate_errors, false)
  end
end
