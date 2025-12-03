defmodule Prismatic.LLM.Agent.Decorators.Logger do
  @moduledoc """
  Logger decorator for comprehensive agent interaction auditing.

  This decorator logs all agent interactions including:
  - Incoming messages
  - Outgoing responses
  - Token usage
  - Latency
  - Errors

  Provides full audit trail for compliance, debugging, and monitoring.

  ## Configuration

  ```elixir
  {Prismatic.LLM.Agent.Decorators.Logger, [
    level: :info,               # Log level (:debug, :info, :warn, :error)
    log_content: true,          # Log full message content
    log_tokens: true,           # Log token usage
    log_latency: true,          # Log response latency
    max_content_length: 500     # Truncate long content
  ]}
  ```

  ## Usage

  ```elixir
  agent_config = %{
    id: "agent-123",
    name: "Assistant",
    provider: :openai,
    model: "gpt-4",
    decorators: [
      {Prismatic.LLM.Agent.Decorators.Logger, level: :info}
    ]
  }
  ```

  ## Log Output Examples

  ```
  [info] [Agent:agent-123] Turn started - User: "What is Elixir?"
  [info] [Agent:agent-123] Turn completed - Tokens: 234 - Latency: 1234ms
  [error] [Agent:agent-123] Turn failed - Error: :timeout
  ```
  """

  @behaviour Prismatic.LLM.Agent.Decorator

  require Logger

  @impl true
  def init(opts) do
    state = %{
      level: Keyword.get(opts, :level, :info),
      log_content: Keyword.get(opts, :log_content, true),
      log_tokens: Keyword.get(opts, :log_tokens, true),
      log_latency: Keyword.get(opts, :log_latency, true),
      max_content_length: Keyword.get(opts, :max_content_length, 500),
      turn_count: 0
    }

    {:ok, state}
  end

  @impl true
  @spec before_turn(term(), term(), term()) :: term()
  def before_turn(message, agent_state, decorator_state) do
    agent_id = agent_state.agent_id

    content =
      if decorator_state.log_content do
        truncate(message.content, decorator_state.max_content_length)
      else
        "<content hidden>"
      end

    log(
      decorator_state.level,
      "[Agent:#{agent_id}] Turn started - User: \"#{content}\""
    )

    updated_decorator_state = %{decorator_state | turn_count: decorator_state.turn_count + 1}
    {:ok, message, agent_state, updated_decorator_state}
  end

  @impl true
  @spec after_turn(term(), term(), term()) :: term()
  def after_turn(turn, agent_state, decorator_state) do
    agent_id = agent_state.agent_id

    content =
      if decorator_state.log_content do
        truncate(turn.assistant_message.content, decorator_state.max_content_length)
      else
        "<content hidden>"
      end

    parts = [
      "[Agent:#{agent_id}] Turn completed",
      if(decorator_state.log_content, do: "Response: \"#{content}\"", else: nil),
      if(decorator_state.log_tokens, do: "Tokens: #{turn.tokens_used.total}", else: nil),
      if(decorator_state.log_latency, do: "Latency: #{turn.duration_ms}ms", else: nil)
    ]

    message = parts |> Enum.reject(&is_nil/1) |> Enum.join(" - ")

    log(decorator_state.level, message)

    {:ok, agent_state, decorator_state}
  end

  @impl true
  @spec on_error(term(), term(), term()) :: term()
  def on_error(error, agent_state, decorator_state) do
    agent_id = agent_state.agent_id

    Logger.error("[Agent:#{agent_id}] Turn failed - Error: #{inspect(error)}")

    {:ok, agent_state, decorator_state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  @impl true
  def terminate(reason, decorator_state) do
    Logger.info(
      "[AgentLogger] Terminating - Processed #{decorator_state.turn_count} turns - Reason: #{inspect(reason)}"
    )

    :ok
  end

  ## Private Functions

  defp truncate(content, max_length) when byte_size(content) <= max_length, do: content

  defp truncate(content, max_length) do
    String.slice(content, 0, max_length) <> "..."
  end

  defp log(:debug, message), do: Logger.debug(message)
  defp log(:info, message), do: Logger.info(message)
  defp log(:warn, message), do: Logger.warning(message)
  defp log(:error, message), do: Logger.error(message)
end
