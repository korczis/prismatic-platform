defmodule Prismatic.LLM.Client.Mock do
  @moduledoc """
  Mock LLM client for testing and development.

  This client returns pre-configured responses without making any real API calls.
  Perfect for:
  - Unit testing LLM-dependent code
  - Development without API keys
  - Deterministic test scenarios
  - Load testing without costs
  - CI/CD pipelines

  ## Configuration

  Configure responses in your test or config files:

  ```elixir
  config :prismatic, Prismatic.LLM.Client.Mock,
    responses: %{
      "test-query" => "test-response",
      "hello" => "Hello! How can I help you today?"
    },
    default_response: "This is a mock response.",
    latency_ms: 0,  # Simulate API latency
    failure_rate: 0.0  # Simulate failures (0.0-1.0)
  ```

  ## Usage Examples

  ### Basic Mock Response

  ```elixir
  messages = [%{role: :user, content: "Hello"}]
  {:ok, response} = Prismatic.LLM.Client.Mock.chat(messages)

  # Returns configured response or default
  IO.puts(response.content)
  # => "Hello! How can I help you today?"
  ```

  ### Test-Specific Configuration

  ```elixir
  # In your test
  {:ok, response} = Prismatic.LLM.Client.Mock.chat(
    messages,
    mock_response: "Custom test response",
    mock_tokens: %{prompt: 10, completion: 20, total: 30}
  )
  ```

  ### Simulating Failures

  ```elixir
  # Configure 20% failure rate for testing error handling
  config :prismatic, Prismatic.LLM.Client.Mock,
    failure_rate: 0.2
  ```

  ### Simulating Latency

  ```elixir
  # Simulate 1 second API latency
  config :prismatic, Prismatic.LLM.Client.Mock,
    latency_ms: 1000
  ```

  ## Features

  - **Deterministic responses** - Same input always returns same output
  - **Configurable latency** - Simulate real API response times
  - **Failure injection** - Test error handling paths
  - **Token counting** - Mock token usage statistics
  - **Streaming support** - Mock streaming responses
  - **No external dependencies** - Works completely offline

  ## Testing Patterns

  ### Unit Testing

  ```elixir
  test "chat generates response" do
    messages = [%{role: :user, content: "test"}]

    assert {:ok, response} = Prismatic.LLM.Client.Mock.chat(
      messages,
      mock_response: "expected response"
    )

    assert response.content == "expected response"
    assert response.model == "mock"
    assert response.finish_reason == :stop
  end
  ```

  ### Integration Testing

  ```elixir
  setup do
    # Configure mock for all tests in this module
    Application.put_env(:prismatic, Prismatic.LLM.Client.Mock,
      default_response: "Integration test response"
    )

    :ok
  end
  ```

  ## Mock Behavior

  The mock client:
  1. Returns configured responses based on message content
  2. Falls back to default response if no match found
  3. Simulates token usage with reasonable estimates
  4. Respects all Client.Behaviour callbacks
  5. Can inject failures for error testing
  6. Supports streaming with chunked responses
  """

  @behaviour Prismatic.LLM.Client.Behaviour

  require Logger

  alias Prismatic.LLM.Client.Behaviour

  @default_response "This is a mock LLM response for testing purposes."
  @default_latency_ms 0
  @default_failure_rate 0.0

  ## Public API - Client.Behaviour Implementation

  @impl Behaviour
  def chat(messages, opts \\ []) do
    maybe_simulate_latency(opts)
    maybe_simulate_failure(opts)

    last_message = List.last(messages)

    # Handle empty messages list
    message_content = if last_message, do: Map.get(last_message, :content, ""), else: ""
    response_content = get_mock_response(message_content, opts)
    token_usage = get_mock_tokens(messages, response_content, opts)

    result = %{
      content: response_content,
      model: "mock",
      finish_reason: :stop,
      usage: token_usage,
      metadata: %{
        mock: true,
        timestamp: DateTime.utc_now()
      }
    }

    Logger.debug("[Mock] Chat response: #{String.slice(response_content, 0, 50)}...")
    {:ok, result}
  end

  @impl Behaviour
  def stream_chat(messages, opts \\ []) do
    maybe_simulate_latency(opts)
    maybe_simulate_failure(opts)

    last_message = List.last(messages)
    response_content = get_mock_response(last_message.content, opts)

    # Split response into chunks for streaming
    chunks = split_into_chunks(response_content, 10)

    stream =
      Stream.map(chunks, fn {chunk, is_last} ->
        %{
          content: chunk,
          finish_reason: if(is_last, do: :stop, else: nil),
          metadata: %{
            mock: true,
            chunk_number:
              elem(Enum.find(Enum.with_index(chunks), fn {{c, _}, _} -> c == chunk end), 1)
          }
        }
      end)

    Logger.debug("[Mock] Streaming response with #{length(chunks)} chunks")
    {:ok, stream}
  end

  @impl Behaviour
  def embed(text_or_texts, opts \\ []) do
    maybe_simulate_latency(opts)
    maybe_simulate_failure(opts)

    dimension = Keyword.get(opts, :dimension, 1536)

    embedding_fn = fn text ->
      # Generate deterministic embedding based on text hash
      hash = :erlang.phash2(text)
      :rand.seed(:exsss, {hash, hash, hash})

      Enum.map(1..dimension, fn _ ->
        (:rand.uniform() * 2 - 1) * 0.1
      end)
    end

    result =
      if is_list(text_or_texts) do
        Enum.map(text_or_texts, embedding_fn)
      else
        embedding_fn.(text_or_texts)
      end

    Logger.debug("[Mock] Generated embedding(s)")
    {:ok, result}
  end

  @impl Behaviour
  def count_tokens(text, _opts \\ []) do
    # Simple approximation: ~4 characters per token
    tokens = (String.length(text) / 4) |> ceil()
    Logger.debug("[Mock] Token count: #{tokens}")
    {:ok, tokens}
  end

  @impl Behaviour
  def list_models(_opts \\ []) do
    models = [
      %{
        id: "mock-fast",
        name: "Mock Fast Model",
        context_window: 4096,
        capabilities: [:chat, :streaming, :embeddings],
        pricing: nil
      },
      %{
        id: "mock-accurate",
        name: "Mock Accurate Model",
        context_window: 8192,
        capabilities: [:chat, :streaming, :embeddings],
        pricing: nil
      },
      %{
        id: "mock-large",
        name: "Mock Large Model",
        context_window: 32768,
        capabilities: [:chat, :streaming, :embeddings, :functions, :vision],
        pricing: nil
      }
    ]

    Logger.debug("[Mock] Listed #{length(models)} models")
    {:ok, models}
  end

  @impl Behaviour
  def health_check(_opts \\ []) do
    Logger.debug("[Mock] Health check: OK")
    :ok
  end

  @impl Behaviour
  def get_config(_opts \\ []) do
    config = %{
      default_model: "mock-fast",
      default_embedding_model: "mock-fast",
      capabilities: [:chat, :streaming, :embeddings, :functions, :vision],
      provider: :mock,
      notes: [
        "Mock client for testing",
        "No real API calls made",
        "Deterministic responses",
        "Configurable latency and failures"
      ]
    }

    {:ok, config}
  end

  ## Private Helper Functions

  # Get configured or default mock response
  defp get_mock_response(user_message, opts) do
    # Check options first
    case Keyword.get(opts, :mock_response) do
      nil ->
        # Check configured responses
        responses = Application.get_env(:prismatic, __MODULE__)[:responses] || %{}

        Map.get(
          responses,
          user_message,
          Application.get_env(:prismatic, __MODULE__)[:default_response] || @default_response
        )

      response ->
        response
    end
  end

  # Generate mock token usage
  defp get_mock_tokens(messages, response, opts) do
    case Keyword.get(opts, :mock_tokens) do
      nil ->
        prompt_tokens =
          messages |> Enum.map(& &1.content) |> Enum.join() |> String.length() |> div(4)

        completion_tokens = String.length(response) |> div(4)

        %{
          prompt_tokens: prompt_tokens,
          completion_tokens: completion_tokens,
          total_tokens: prompt_tokens + completion_tokens
        }

      tokens ->
        tokens
    end
  end

  # Split response into chunks for streaming
  defp split_into_chunks(text, chunk_size) do
    text
    |> String.graphemes()
    |> Enum.chunk_every(chunk_size)
    |> Enum.map(&Enum.join/1)
    |> Enum.with_index()
    |> Enum.map(fn {chunk, idx} ->
      is_last = idx == div(String.length(text), chunk_size)
      {chunk, is_last}
    end)
  end

  # Simulate API latency if configured
  defp maybe_simulate_latency(opts) do
    latency =
      Keyword.get(opts, :mock_latency_ms) ||
        Application.get_env(:prismatic, __MODULE__)[:latency_ms] ||
        @default_latency_ms

    if latency > 0 do
      Logger.debug("[Mock] Simulating #{latency}ms latency")
      Process.sleep(latency)
    end
  end

  # Simulate random failures for testing error handling
  defp maybe_simulate_failure(opts) do
    failure_rate =
      Keyword.get(opts, :mock_failure_rate) ||
        Application.get_env(:prismatic, __MODULE__)[:failure_rate] ||
        @default_failure_rate

    if failure_rate > 0 && :rand.uniform() < failure_rate do
      error = Keyword.get(opts, :mock_error, {:api_error, 500, "Simulated failure"})
      Logger.debug("[Mock] Simulating failure: #{inspect(error)}")
      throw({:mock_failure, error})
    end
  end
end
