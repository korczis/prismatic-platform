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
end
