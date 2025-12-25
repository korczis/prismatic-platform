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
      # Entity extraction prompts - return JSON format with actual extracted entities
      String.contains?(prompt, "Extract ALL entities") or
        String.contains?(prompt, "Return ONLY valid JSON") or
          String.contains?(prompt, "entity extraction") ->
        extract_entities_from_prompt(prompt)

      String.contains?(String.downcase(prompt), "error") ->
        "Error simulation: This response demonstrates error handling in the local adapter."

      String.contains?(String.downcase(prompt), "code") ->
        """
        Here's a sample code response:

        ```elixir
        @spec example_function(term()) :: term()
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
          # Simulate network delay with interruptible timing
          # Using receive/after pattern for non-blocking, interruptible simulation
          delay = Enum.random(50..200)

          receive do
            :stream_interrupt -> :interrupted
          after
            delay -> :ok
          end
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
      # Simulate network delay with interruptible timing
      # Using receive/after pattern for non-blocking, interruptible simulation
      delay = min(timeout, Enum.random(100..500))

      receive do
        :local_interrupt -> :interrupted
      after
        delay -> :ok
      end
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
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  # Helper to extract entities from prompt text for realistic mock responses
  defp extract_entities_from_prompt(prompt) do
    # Extract the text to analyze (after "Text to analyze:" marker)
    text =
      case String.split(prompt, "Text to analyze:", parts: 2) do
        [_, text_part] -> String.trim(text_part)
        _ -> prompt
      end

    entities = []

    # Extract emails
    emails =
      Regex.scan(~r/\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b/, text)
      |> Enum.map(&List.first/1)
      |> Enum.uniq()
      |> Enum.map(fn email ->
        %{
          "type" => "email",
          "value" => email,
          "normalized" => String.downcase(email),
          "confidence" => 0.95,
          "context" => "contact information"
        }
      end)

    # Extract phone numbers
    phones =
      Regex.scan(~r/\+?[\d\s\-\(\)]{10,}/, text)
      |> Enum.map(&List.first/1)
      |> Enum.filter(fn phone ->
        digit_count = String.replace(phone, ~r/\D/, "") |> String.length()
        digit_count >= 10 && String.length(phone) <= 25
      end)
      |> Enum.map(fn phone ->
        %{
          "type" => "phone",
          "value" => phone,
          "normalized" => String.replace(phone, ~r/\D/, ""),
          "confidence" => 0.92,
          "context" => "contact phone"
        }
      end)

    # Extract company IDs (IČO - 8 digits)
    company_ids =
      Regex.scan(~r/\b(\d{8})\b/, text)
      |> Enum.map(&List.last/1)
      |> Enum.uniq()
      |> Enum.map(fn ico ->
        %{
          "type" => "company_id",
          "value" => ico,
          "normalized" => ico,
          "confidence" => 0.98,
          "context" => "IČO registration number"
        }
      end)

    # Extract URLs
    urls =
      Regex.scan(~r/https?:\/\/[^\s]+/, text)
      |> Enum.map(&List.first/1)
      |> Enum.map(fn url ->
        %{
          "type" => "url",
          "value" => url,
          "normalized" => String.trim(url),
          "confidence" => 0.99,
          "context" => "website"
        }
      end)

    # Extract person names (simple pattern: capitalized words)
    person_names =
      Regex.scan(~r/\b[A-Z][a-z]+\s+[A-Z][a-z]+\b/, text)
      |> Enum.map(&List.first/1)
      |> Enum.uniq()
      |> Enum.map(fn name ->
        %{
          "type" => "person",
          "value" => name,
          "normalized" => name |> String.downcase() |> String.replace(" ", "_"),
          "confidence" => 0.85,
          "context" => "individual name"
        }
      end)

    # Extract company names (pattern: words ending with s.r.o., a.s., Corp, etc.)
    company_names =
      Regex.scan(~r/\b[A-Z][a-zA-Z\s]+(?:s\.r\.o\.|a\.s\.|Corp|Inc|Ltd)\.?/, text)
      |> Enum.map(&List.first/1)
      |> Enum.map(fn company ->
        %{
          "type" => "company",
          "value" => company,
          "normalized" => company |> String.downcase() |> String.replace(~r/\s+/, "_"),
          "confidence" => 0.88,
          "context" => "organization"
        }
      end)

    # Combine all entities
    all_entities =
      entities ++ emails ++ phones ++ company_ids ++ urls ++ person_names ++ company_names

    # If no entities found, return generic mock entities
    final_entities =
      if all_entities == [] do
        [
          %{
            "type" => "email",
            "value" => "john@example.com",
            "normalized" => "john@example.com",
            "confidence" => 0.95,
            "context" => "contact information"
          }
        ]
      else
        all_entities
      end

    Jason.encode!(%{"entities" => final_entities})
  end

  @doc """
  Check health status of Local LLM client.

  Always returns :ok since the local client doesn't require external services.
  """
  @spec health_check(keyword()) :: :ok | {:error, term()}
  def health_check(opts \\ []) do
    verbose = Keyword.get(opts, :verbose, false)

    if verbose do
      Logger.info("[Local] Health check passed - Local client always available")
    end

    :ok
  end
end
