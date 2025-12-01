defmodule PrismaticPlatform.MockServices.LLMMocks do
  @moduledoc """
  LLM provider mock services for E2E testing.

  Provides realistic mock responses for:
  - OpenAI API (GPT-4, GPT-3.5, embeddings)
  - Anthropic Claude API (Messages API, streaming)
  - Ollama (local models)
  - LM Studio (local models)

  ## Features

  - **Streaming support** - Simulate SSE/streaming responses
  - **Token tracking** - Mock token usage statistics
  - **Rate limiting** - Simulate API rate limits
  - **Error scenarios** - Test error handling

  ## Usage

  ```elixir
  # Configure OpenAI mock
  LLMMocks.configure_openai(
    scenario: :success,
    model: "gpt-4",
    response_content: "Custom LLM response",
    latency_ms: 200
  )

  # Make request
  {:ok, response} = LLMMocks.openai_chat_completion([
    %{role: "user", content: "Hello"}
  ])

  # Verify token usage
  assert response.usage.total_tokens > 0
  ```
  """

  alias PrismaticPlatform.MockServices

  ## OpenAI API Mocks

  @doc """
  Configures OpenAI API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:model` - Model identifier (e.g., "gpt-4")
  - `:response_content` - Custom response text
  - `:stream` - Enable streaming mode
  """
  def configure_openai(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)
    model = Keyword.get(opts, :model, "gpt-4")
    response_content = Keyword.get(opts, :response_content)
    stream = Keyword.get(opts, :stream, false)

    response_data =
      if response_content do
        %{
          id: "chatcmpl-#{:rand.uniform(1_000_000)}",
          object: "chat.completion",
          created: System.system_time(:second),
          model: model,
          choices: [
            %{
              index: 0,
              message: %{
                role: "assistant",
                content: response_content
              },
              finish_reason: "stop"
            }
          ],
          usage: %{
            prompt_tokens: count_tokens(response_content),
            completion_tokens: count_tokens(response_content),
            total_tokens: count_tokens(response_content) * 2
          }
        }
      end

    MockServices.configure(:openai,
      scenario: scenario,
      latency_ms: latency_ms,
      response_data: response_data,
      headers: [
        {"content-type", if(stream, do: "text/event-stream", else: "application/json")},
        {"x-ratelimit-limit-requests", "10000"},
        {"x-ratelimit-remaining-requests", "9999"}
      ]
    )
  end

  @doc "Simulates OpenAI chat completion"
  def openai_chat_completion(messages, opts \\ []) do
    MockServices.request(:openai, "/v1/chat/completions", %{messages: messages}, opts)
  end

  @doc "Simulates OpenAI embeddings"
  def openai_embeddings(input, opts \\ []) do
    response_data = %{
      object: "list",
      data: [
        %{
          object: "embedding",
          embedding: List.duplicate(0.5, 1536),
          index: 0
        }
      ],
      model: "text-embedding-ada-002",
      usage: %{
        prompt_tokens: count_tokens(input),
        total_tokens: count_tokens(input)
      }
    }

    MockServices.request(:openai, "/v1/embeddings", %{input: input},
      response_data: response_data
    )
  end

  @doc "Gets all OpenAI requests"
  def openai_requests do
    MockServices.get_requests(:openai)
  end

  ## Anthropic Claude API Mocks

  @doc """
  Configures Anthropic Claude API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:model` - Model identifier (e.g., "claude-3-5-sonnet-20241022")
  - `:response_content` - Custom response text
  - `:stream` - Enable streaming mode
  """
  def configure_anthropic(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)
    model = Keyword.get(opts, :model, "claude-3-5-sonnet-20241022")
    response_content = Keyword.get(opts, :response_content)
    stream = Keyword.get(opts, :stream, false)

    response_data =
      if response_content do
        %{
          id: "msg_#{:rand.uniform(1_000_000)}",
          type: "message",
          role: "assistant",
          content: [
            %{
              type: "text",
              text: response_content
            }
          ],
          model: model,
          stop_reason: "end_turn",
          usage: %{
            input_tokens: count_tokens(response_content),
            output_tokens: count_tokens(response_content)
          }
        }
      end

    MockServices.configure(:anthropic,
      scenario: scenario,
      latency_ms: latency_ms,
      response_data: response_data,
      headers: [
        {"content-type", if(stream, do: "text/event-stream", else: "application/json")},
        {"anthropic-version", "2023-06-01"}
      ]
    )
  end

  @doc "Simulates Anthropic messages API"
  def anthropic_messages(messages, opts \\ []) do
    MockServices.request(:anthropic, "/v1/messages", %{messages: messages}, opts)
  end

  @doc "Gets all Anthropic requests"
  def anthropic_requests do
    MockServices.get_requests(:anthropic)
  end

  ## Ollama API Mocks

  @doc """
  Configures Ollama API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:model` - Model identifier (e.g., "llama3.2:latest")
  - `:response_content` - Custom response text
  """
  def configure_ollama(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)
    model = Keyword.get(opts, :model, "llama3.2:latest")
    response_content = Keyword.get(opts, :response_content)

    response_data =
      if response_content do
        %{
          model: model,
          created_at: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second)),
          message: %{
            role: "assistant",
            content: response_content
          },
          done: true,
          total_duration: 1_234_567_890,
          prompt_eval_count: count_tokens(response_content),
          eval_count: count_tokens(response_content)
        }
      end

    MockServices.configure(:ollama,
      scenario: scenario,
      latency_ms: latency_ms,
      response_data: response_data
    )
  end

  @doc "Simulates Ollama chat API"
  def ollama_chat(model, messages, opts \\ []) do
    MockServices.request(:ollama, "/api/chat", %{model: model, messages: messages}, opts)
  end

  @doc "Simulates Ollama generate API"
  def ollama_generate(model, prompt, opts \\ []) do
    MockServices.request(:ollama, "/api/generate", %{model: model, prompt: prompt}, opts)
  end

  @doc "Gets all Ollama requests"
  def ollama_requests do
    MockServices.get_requests(:ollama)
  end

  ## LM Studio API Mocks

  @doc """
  Configures LM Studio API mock.

  ## Options

  - `:scenario` - Response scenario (default: `:success`)
  - `:latency_ms` - Response latency
  - `:model` - Model identifier
  - `:response_content` - Custom response text
  """
  def configure_lm_studio(opts \\ []) do
    scenario = Keyword.get(opts, :scenario, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)
    model = Keyword.get(opts, :model, "local-model")
    response_content = Keyword.get(opts, :response_content)

    response_data =
      if response_content do
        %{
          id: "lmstudio-#{:rand.uniform(1_000_000)}",
          object: "chat.completion",
          created: System.system_time(:second),
          model: model,
          choices: [
            %{
              index: 0,
              message: %{
                role: "assistant",
                content: response_content
              },
              finish_reason: "stop"
            }
          ]
        }
      end

    MockServices.configure(:lm_studio,
      scenario: scenario,
      latency_ms: latency_ms,
      response_data: response_data
    )
  end

  @doc "Simulates LM Studio chat completion"
  def lm_studio_chat_completion(messages, opts \\ []) do
    MockServices.request(:lm_studio, "/v1/chat/completions", %{messages: messages}, opts)
  end

  @doc "Gets all LM Studio requests"
  def lm_studio_requests do
    MockServices.get_requests(:lm_studio)
  end

  ## Bulk Configuration

  @doc """
  Configures all LLM mocks with the same scenario.

  ## Examples

      LLMMocks.configure_all_llm(
        scenario: :success,
        latency_ms: 200,
        response_content: "Test response"
      )
  """
  def configure_all_llm(opts \\ []) do
    configure_openai(opts)
    configure_anthropic(opts)
    configure_ollama(opts)
    configure_lm_studio(opts)
  end

  @doc """
  Clears all LLM request logs.
  """
  def clear_all_llm_requests do
    MockServices.clear_requests(:openai)
    MockServices.clear_requests(:anthropic)
    MockServices.clear_requests(:ollama)
    MockServices.clear_requests(:lm_studio)
  end

  ## Private Helpers

  defp count_tokens(text) when is_binary(text) do
    # Simple token estimation: ~4 characters per token
    div(String.length(text), 4) + 1
  end

  defp count_tokens(_), do: 10
end
