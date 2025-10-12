defmodule PrismaticWeb.LLM.StreamParser do
  @moduledoc """
  Parses SSE and NDJSON streams from various LLM providers.

  Handles streaming responses from:
  - OpenAI (GPT models) - Server-Sent Events
  - Anthropic (Claude models) - Server-Sent Events
  - Ollama (local models) - Newline-Delimited JSON
  - LMStudio (local OpenAI-compatible) - Server-Sent Events

  ## SSE Format

  Server-Sent Events use the format:
  ```
  event: message_type
  data: {"key": "value"}

  ```

  ## NDJSON Format

  Newline-Delimited JSON uses:
  ```
  {"message": {"content": "token"}, "done": false}
  {"done": true}
  ```

  ## Usage

      # Parse OpenAI chunk
      case StreamParser.parse_openai_chunk(chunk) do
        {:ok, content} -> IO.write(content)
        {:done} -> IO.puts("Stream complete")
        {:skip} -> :ok
        {:error, reason} -> Logger.error(reason)
      end
  """

  require Logger

  @type parse_result ::
          {:ok, String.t()}
          | {:done}
          | {:skip}
          | {:error, term()}

  @doc """
  Parses an OpenAI SSE chunk.

  OpenAI sends chunks like:
  - `data: {"choices": [{"delta": {"content": "token"}}]}`
  - `data: [DONE]`

  ## Examples

      iex> parse_openai_chunk("data: {\\"choices\\":[{\\"delta\\":{\\"content\\":\\"Hello\\"}}]}")
      {:ok, "Hello"}

      iex> parse_openai_chunk("data: [DONE]")
      {:done}

      iex> parse_openai_chunk("event: ping")
      {:skip}
  """
  @spec parse_openai_chunk(String.t()) :: parse_result()
  def parse_openai_chunk(chunk) when is_binary(chunk) do
    case String.trim(chunk) do
      # Stream completion marker
      "data: [DONE]" ->
        {:done}

      # Data chunk
      "data: " <> json_str ->
        parse_openai_data(json_str)

      # Event lines or empty lines
      "event: " <> _event ->
        {:skip}

      "" ->
        {:skip}

      # Other SSE fields
      "id: " <> _id ->
        {:skip}

      "retry: " <> _retry ->
        {:skip}

      # Unknown format
      _ ->
        {:skip}
    end
  end

  defp parse_openai_data(json_str) do
    case Jason.decode(json_str) do
      {:ok, %{"choices" => [%{"delta" => %{"content" => content}} | _]}}
      when is_binary(content) and content != "" ->
        {:ok, content}

      {:ok, %{"choices" => [%{"delta" => %{}} | _]}} ->
        # Delta without content (e.g., role or empty delta)
        {:skip}

      {:ok, %{"choices" => []}} ->
        {:skip}

      {:ok, %{"error" => error}} ->
        {:error, {:api_error, error}}

      {:ok, _other} ->
        {:skip}

      {:error, reason} ->
        Logger.warning("Failed to parse OpenAI JSON: #{inspect(reason)}")
        {:error, {:json_decode, reason}}
    end
  end

  @doc """
  Parses an Anthropic SSE chunk.

  Anthropic sends chunks like:
  - `event: message_start`
  - `event: content_block_delta` with `{"delta": {"text": "token"}}`
  - `event: message_stop`

  ## Examples

      iex> parse_anthropic_chunk("event: content_block_delta\\ndata: {\\"delta\\":{\\"text\\":\\"Hello\\"}}")
      {:ok, "Hello"}

      iex> parse_anthropic_chunk("event: message_stop")
      {:done}

      iex> parse_anthropic_chunk("event: message_start")
      {:skip}
  """
  @spec parse_anthropic_chunk(String.t()) :: parse_result()
  def parse_anthropic_chunk(chunk) when is_binary(chunk) do
    # Anthropic uses multi-line SSE events
    lines = String.split(chunk, "\n")
    parse_anthropic_lines(lines)
  end

  defp parse_anthropic_lines(lines) do
    event = find_line_value(lines, "event: ")
    data = find_line_value(lines, "data: ")

    case event do
      "message_stop" ->
        {:done}

      "content_block_delta" ->
        parse_anthropic_delta(data)

      "content_block_start" ->
        {:skip}

      "content_block_stop" ->
        {:skip}

      "message_start" ->
        {:skip}

      "message_delta" ->
        {:skip}

      "ping" ->
        {:skip}

      nil ->
        # No event line, might be continuation
        {:skip}

      _ ->
        {:skip}
    end
  end

  defp find_line_value(lines, prefix) do
    lines
    |> Enum.find_value(fn line ->
      if String.starts_with?(line, prefix) do
        String.trim_leading(line, prefix)
      end
    end)
  end

  defp parse_anthropic_delta(nil), do: {:skip}

  defp parse_anthropic_delta(json_str) do
    case Jason.decode(json_str) do
      {:ok, %{"type" => "content_block_delta", "delta" => %{"type" => "text_delta", "text" => text}}}
      when is_binary(text) and text != "" ->
        {:ok, text}

      {:ok, %{"delta" => %{"text" => text}}} when is_binary(text) and text != "" ->
        {:ok, text}

      {:ok, %{"error" => error}} ->
        {:error, {:api_error, error}}

      {:ok, _other} ->
        {:skip}

      {:error, reason} ->
        Logger.warning("Failed to parse Anthropic JSON: #{inspect(reason)}")
        {:error, {:json_decode, reason}}
    end
  end

  @doc """
  Parses an Ollama JSON chunk.

  Ollama sends newline-delimited JSON:
  - `{"response": "token", "done": false}`
  - `{"response": "", "done": true}`

  ## Examples

      iex> parse_ollama_chunk("{\\"message\\":{\\"content\\":\\"Hello\\"},\\"done\\":false}")
      {:ok, "Hello"}

      iex> parse_ollama_chunk("{\\"done\\":true}")
      {:done}
  """
  @spec parse_ollama_chunk(String.t()) :: parse_result()
  def parse_ollama_chunk(chunk) when is_binary(chunk) do
    case String.trim(chunk) do
      "" ->
        {:skip}

      json_str ->
        parse_ollama_json(json_str)
    end
  end

  defp parse_ollama_json(json_str) do
    case Jason.decode(json_str) do
      {:ok, %{"done" => true}} ->
        {:done}

      {:ok, %{"message" => %{"content" => content}, "done" => false}}
      when is_binary(content) and content != "" ->
        {:ok, content}

      {:ok, %{"response" => content, "done" => false}}
      when is_binary(content) and content != "" ->
        {:ok, content}

      {:ok, %{"message" => %{"content" => ""}, "done" => false}} ->
        {:skip}

      {:ok, %{"response" => "", "done" => false}} ->
        {:skip}

      {:ok, %{"error" => error}} ->
        {:error, {:api_error, error}}

      {:ok, _other} ->
        {:skip}

      {:error, reason} ->
        Logger.warning("Failed to parse Ollama JSON: #{inspect(reason)}")
        {:error, {:json_decode, reason}}
    end
  end

  @doc """
  Checks if the stream is complete for the given provider.

  ## Examples

      iex> is_stream_complete?("data: [DONE]", :openai)
      true

      iex> is_stream_complete?("event: message_stop", :anthropic)
      true

      iex> is_stream_complete?("{\\"done\\":true}", :ollama)
      true

      iex> is_stream_complete?("data: {\\"choices\\":[]}", :openai)
      false
  """
  @spec is_stream_complete?(String.t(), atom()) :: boolean()
  def is_stream_complete?(chunk, provider) when is_binary(chunk) do
    case provider do
      :openai ->
        String.contains?(chunk, "data: [DONE]")

      :anthropic ->
        String.contains?(chunk, "event: message_stop")

      :ollama ->
        case parse_ollama_chunk(chunk) do
          {:done} -> true
          _ -> false
        end

      :lmstudio ->
        # LMStudio uses OpenAI-compatible format
        String.contains?(chunk, "data: [DONE]")

      _ ->
        false
    end
  end

  @doc """
  Parses a buffer of SSE or NDJSON data into individual chunks.

  Returns a list of parsed chunks and any remaining buffer content.

  ## Examples

      iex> parse_buffer("data: {\\"content\\":\\"hi\\"}\\n\\ndata: {\\"content\\":\\"bye\\"}", :openai)
      {["data: {\\"content\\":\\"hi\\"}"], "data: {\\"content\\":\\"bye\\"}"}
  """
  @spec parse_buffer(String.t(), atom()) :: {[String.t()], String.t()}
  def parse_buffer(buffer, provider) when is_binary(buffer) do
    case provider do
      provider when provider in [:openai, :anthropic, :lmstudio] ->
        parse_sse_buffer(buffer)

      :ollama ->
        parse_ndjson_buffer(buffer)

      _ ->
        {[], buffer}
    end
  end

  # Parse SSE buffer (events separated by double newlines)
  defp parse_sse_buffer(buffer) do
    # SSE events are separated by blank lines (\n\n)
    case String.split(buffer, "\n\n", parts: 2) do
      [complete_chunk, remaining] ->
        # We have at least one complete event
        {more_chunks, final_remaining} = parse_sse_buffer(remaining)
        {[complete_chunk | more_chunks], final_remaining}

      [incomplete] ->
        # No complete event yet
        {[], incomplete}
    end
  end

  # Parse NDJSON buffer (lines separated by newlines)
  defp parse_ndjson_buffer(buffer) do
    lines = String.split(buffer, "\n")

    case lines do
      [] ->
        {[], ""}

      [single_line] ->
        # No complete line yet (no trailing newline)
        {[], single_line}

      lines ->
        # Last element might be incomplete if buffer didn't end with \n
        {complete_lines, remaining} =
          if String.ends_with?(buffer, "\n") do
            {lines, ""}
          else
            {Enum.slice(lines, 0..-2//1), List.last(lines)}
          end

        # Filter out empty lines
        complete_lines = Enum.reject(complete_lines, &(&1 == ""))
        {complete_lines, remaining}
    end
  end

  @doc """
  Extracts content from a parsed chunk for any provider.

  This is a convenience function that handles provider-specific parsing.

  ## Examples

      iex> extract_content("data: {\\"choices\\":[{\\"delta\\":{\\"content\\":\\"hi\\"}}]}", :openai)
      {:ok, "hi"}
  """
  @spec extract_content(String.t(), atom()) :: parse_result()
  def extract_content(chunk, provider) when is_binary(chunk) do
    case provider do
      :openai -> parse_openai_chunk(chunk)
      :anthropic -> parse_anthropic_chunk(chunk)
      :ollama -> parse_ollama_chunk(chunk)
      :lmstudio -> parse_openai_chunk(chunk)
      _ -> {:error, :unsupported_provider}
    end
  end
end
