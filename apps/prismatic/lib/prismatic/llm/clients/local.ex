defmodule Prismatic.LLM.Clients.Local do
  @moduledoc """
  Local LLM client implementation for development and testing.

  Provides a mock/fake streaming implementation that simulates
  real LLM responses for development and testing purposes.
  """

  @behaviour Prismatic.LLM.Client

  require Logger

  @fake_responses [
    "This is a simulated response from the local LLM adapter.",
    "Local development mode: your prompt has been processed successfully.",
    "Mock LLM response: generating realistic-looking output for testing.",
    "Development simulation: this response demonstrates the streaming capability.",
    "Test mode active: this is a generated response for your prompt."
  ]

  @impl Prismatic.LLM.Client
  def execute(prompt, opts \\ %{}) do
    Logger.debug("Local LLM processing via execute/2 interface")

    case validate_prompt(prompt) do
      :ok ->
        response = generate_response(prompt, opts)
        {:ok, response}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @impl Prismatic.LLM.Client
  def run(model, prompt, opts \\ []) do
    Logger.debug("Local LLM processing prompt with model #{model}")

    stream_fun = Keyword.get(opts, :stream)
    simulate_delay = Keyword.get(opts, :simulate_delay, true)

    response = select_response(prompt)
    tokens_in = estimate_tokens(prompt)
    tokens_out = estimate_tokens(response)

    if stream_fun do
      stream_response(response, stream_fun, simulate_delay)
    end

    usage = %{
      input_tokens: tokens_in,
      output_tokens: tokens_out,
      total_tokens: tokens_in + tokens_out
    }

    {:ok, response, usage}
  end

  defp select_response(prompt) do
    # Simple logic to vary responses based on prompt content
    cond do
      String.contains?(String.downcase(prompt), "error") ->
        "Error simulation: This response demonstrates error handling in the local adapter."

      String.contains?(String.downcase(prompt), "code") ->
        """
        Here's a sample code response:

        ```elixir
        def example_function(param) do
          param
          |> String.downcase()
          |> String.trim()
        end
        ```

        This demonstrates code generation capabilities.
        """

      String.contains?(String.downcase(prompt), "analysis") ->
        """
        ## Analysis Results

        **Key Findings:**
        - Point 1: Important observation
        - Point 2: Critical insight
        - Point 3: Recommended action

        **Conclusion:**
        The analysis indicates positive outcomes with actionable next steps.
        """

      true ->
        Enum.random(@fake_responses) <> "\n\nPrompt received: #{String.slice(prompt, 0, 50)}..."
    end
  end

  defp stream_response(response, stream_fun, simulate_delay) when is_function(stream_fun) do
    # Split response into chunks and stream them
    chunks = split_into_chunks(response, 10..30)

    Task.start(fn ->
      Enum.each(chunks, fn chunk ->
        if simulate_delay do
          # Simulate network delay
          Process.sleep(Enum.random(50..200))
        end

        stream_fun.(chunk)
      end)
    end)
  end

  defp split_into_chunks(text, chunk_size_range) do
    words = String.split(text, " ")

    words
    |> Enum.chunk_every(Enum.random(chunk_size_range))
    |> Enum.map(&Enum.join(&1, " "))
    |> Enum.map(fn chunk ->
      # Add trailing space except for last chunk
      if String.ends_with?(chunk, ".") or String.ends_with?(chunk, "!") or
           String.ends_with?(chunk, "?") do
        chunk
      else
        chunk <> " "
      end
    end)
  end

  defp estimate_tokens(text) do
    # Rough token estimation (1 token ≈ 4 characters)
    (String.length(text) / 4) |> round() |> max(1)
  end

  # Helper functions for execute/2 interface
  defp validate_prompt(%{prompt: prompt_text}) when is_binary(prompt_text) do
    if String.trim(prompt_text) == "" do
      {:error, :invalid_prompt}
    else
      :ok
    end
  end

  defp validate_prompt(_), do: {:error, :invalid_format}

  defp generate_response(%{prompt: prompt_text}, opts) do
    timeout = Map.get(opts, :timeout, 1000)
    simulate_delay = Map.get(opts, :simulate_delay, true)

    if simulate_delay do
      # Simulate network delay
      delay = min(timeout, Enum.random(100..500))
      Process.sleep(delay)
    end

    response_text = select_response(prompt_text)
    tokens_in = estimate_tokens(prompt_text)
    tokens_out = estimate_tokens(response_text)

    %{
      response: response_text,
      metadata: %{
        model: "local-mock-v1.0",
        provider: "prismatic-local",
        usage: %{
          input_tokens: tokens_in,
          output_tokens: tokens_out,
          total_tokens: tokens_in + tokens_out
        },
        processing_time_ms: if(simulate_delay, do: Enum.random(100..500), else: 0),
        timestamp: DateTime.utc_now()
      }
    }
  end
end
