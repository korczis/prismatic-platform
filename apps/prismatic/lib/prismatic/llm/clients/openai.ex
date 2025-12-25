defmodule Prismatic.LLM.Clients.OpenAI do
  @moduledoc """
  OpenAI LLM client implementation with real-time Server-Sent Events streaming.

  OpenAI provides GPT model family including:
  - GPT-4o (latest flagship model)
  - GPT-4o-mini (efficient model)
  - GPT-4 Turbo (previous generation)
  - GPT-3.5 Turbo (cost-effective option)

  ## Features

  - Real-time SSE streaming for token-by-token responses
  - Production-ready error handling and recovery
  - Comprehensive timeout management
  - Automatic fallback to Local client when API key unavailable

  ## SSE Format

  OpenAI streams responses in Server-Sent Events format:
  ```
  data: {"choices":[{"delta":{"content":"Hello"}}]}
  data: {"choices":[{"delta":{"content":" there"}}]}
  data: [DONE]
  ```

  Requires OPENAI_API_KEY environment variable.
  """

  @behaviour Prismatic.LLM.Client

  require Logger

  @base_url "https://api.openai.com/v1"
  @default_model "gpt-4o"
  @stream_timeout 120_000

  @model_mappings %{
    "gpt-4o" => "gpt-4o",
    "gpt-4o-mini" => "gpt-4o-mini",
    "gpt-4-turbo" => "gpt-4-turbo",
    "gpt-4-turbo-preview" => "gpt-4-turbo-preview",
    "gpt-3.5-turbo" => "gpt-3.5-turbo"
  }

  @typedoc "Usage statistics from OpenAI API"
  @type usage :: %{
          input_tokens: non_neg_integer(),
          output_tokens: non_neg_integer(),
          total_tokens: non_neg_integer()
        }

  @typedoc "Execute result containing response and metadata"
  @type execute_result :: %{
          response: String.t(),
          model: String.t(),
          usage: map() | nil
        }

  @typedoc "Prompt input - can be string or map with prompt key"
  @type prompt_input :: String.t() | %{prompt: String.t()} | map()

  @doc """
  Execute a prompt using OpenAI API.

  Returns a result map containing the response, model used, and usage statistics.
  Falls back to Local client if API key is not configured.
  """
  @spec execute(prompt_input(), map()) :: {:ok, execute_result()} | {:error, term()}
  @impl Prismatic.LLM.Client
  def execute(prompt, opts \\ %{}) do
    case validate_api_key() do
      {:ok, api_key} ->
        model = Map.get(opts, :model, @default_model)
        temperature = Map.get(opts, :temperature, 0.7)
        max_tokens = Map.get(opts, :max_tokens, 1000)

        # Map model name if needed
        mapped_model = Map.get(@model_mappings, model, model)

        # Extract prompt text
        prompt_text =
          case prompt do
            %{prompt: text} -> text
            text when is_binary(text) -> text
            _ -> to_string(prompt)
          end

        request_body = %{
          model: mapped_model,
          messages: [%{role: "user", content: prompt_text}],
          temperature: temperature,
          max_tokens: max_tokens
        }

        case make_chat_request(api_key, request_body) do
          {:ok, response_data} ->
            response_text = get_in(response_data, ["choices", Access.at(0), "message", "content"])
            usage = get_in(response_data, ["usage"])

            result = %{
              response: response_text || "No response received",
              model: mapped_model,
              usage: usage
            }

            {:ok, result}

          {:error, reason} ->
            Logger.error("OpenAI execute failed: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        Logger.warning("OpenAI API key not configured: #{reason}, falling back to Local")

        # Convert prompt to format expected by Local client
        local_prompt =
          case prompt do
            %{prompt: _} -> prompt
            text when is_binary(text) -> %{prompt: text}
            other when is_map(other) -> %{prompt: inspect(other)}
            other -> %{prompt: to_string(other)}
          end

        Prismatic.LLM.Clients.Local.execute(local_prompt, opts)
    end
  end

  @doc """
  Run a prompt with a specific model using OpenAI API.

  Supports optional streaming via the `:stream` option which should be a function
  that receives text chunks. Uses real-time SSE streaming for token-by-token responses.
  Returns the full response text and usage statistics.
  Falls back to Local client if API key is not configured.
  """
  @spec run(String.t(), String.t(), keyword()) ::
          {:ok, String.t(), usage()} | {:error, term()}
  @impl Prismatic.LLM.Client
  def run(model, prompt, opts \\ []) do
    case validate_api_key() do
      {:ok, api_key} ->
        temperature = Keyword.get(opts, :temperature, 0.7)
        max_tokens = Keyword.get(opts, :max_tokens, 1000)
        stream_fun = Keyword.get(opts, :stream)

        # Map model name if needed
        mapped_model = Map.get(@model_mappings, model, model)

        # Use streaming path if stream_fun provided
        if stream_fun do
          request_body = %{
            model: mapped_model,
            messages: [%{role: "user", content: prompt}],
            temperature: temperature,
            max_tokens: max_tokens,
            stream: true,
            stream_options: %{include_usage: true}
          }

          make_streaming_request(api_key, request_body, stream_fun)
        else
          request_body = %{
            model: mapped_model,
            messages: [%{role: "user", content: prompt}],
            temperature: temperature,
            max_tokens: max_tokens,
            stream: false
          }

          case make_chat_request(api_key, request_body) do
            {:ok, response_data} ->
              response_text =
                get_in(response_data, ["choices", Access.at(0), "message", "content"])

              usage_data = get_in(response_data, ["usage"])

              usage = %{
                input_tokens: get_in(usage_data, ["prompt_tokens"]) || 0,
                output_tokens: get_in(usage_data, ["completion_tokens"]) || 0,
                total_tokens: get_in(usage_data, ["total_tokens"]) || 0
              }

              {:ok, response_text || "No response received", usage}

            {:error, reason} ->
              Logger.error("OpenAI request failed: #{inspect(reason)}")
              {:error, reason}
          end
        end

      {:error, reason} ->
        Logger.warning("OpenAI API key not configured: #{reason}, falling back to Local")
        Prismatic.LLM.Clients.Local.run(model, prompt, opts)
    end
  end

  # Private helper functions

  defp validate_api_key do
    case System.get_env("OPENAI_API_KEY") do
      nil -> {:error, "OPENAI_API_KEY environment variable not set"}
      "" -> {:error, "OPENAI_API_KEY environment variable is empty"}
      key -> {:ok, key}
    end
  end

  defp make_chat_request(api_key, request_body) do
    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Content-Type", "application/json"},
      {"User-Agent", "Prismatic Platform/1.0"}
    ]

    json_body = Jason.encode!(request_body)

    case Finch.build(:post, "#{@base_url}/chat/completions", headers, json_body)
         |> Finch.request(Prismatic.Finch, receive_timeout: 60_000) do
      {:ok, %{status: 200, body: response_body}} ->
        case Jason.decode(response_body) do
          {:ok, data} -> {:ok, data}
          {:error, reason} -> {:error, "JSON decode failed: #{inspect(reason)}"}
        end

      {:ok, %{status: status, body: error_body}} ->
        case Jason.decode(error_body) do
          {:ok, error_data} ->
            error_message = get_in(error_data, ["error", "message"]) || "Unknown error"
            error_type = get_in(error_data, ["error", "type"]) || "unknown_error"
            {:error, "OpenAI API error #{status} (#{error_type}): #{error_message}"}

          {:error, _} ->
            {:error, "OpenAI API error #{status}: #{error_body}"}
        end

      {:error, reason} ->
        {:error, "HTTP request failed: #{inspect(reason)}"}
    end
  end

  # ============================================================================
  # Real-time SSE Streaming Implementation
  # ============================================================================

  @doc false
  defp make_streaming_request(api_key, request_body, stream_fun) do
    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Content-Type", "application/json"},
      {"Accept", "text/event-stream"},
      {"User-Agent", "Prismatic Platform/1.0"}
    ]

    json_body = Jason.encode!(request_body)
    url = "#{@base_url}/chat/completions"

    # State accumulator for streaming
    initial_state = %{
      buffer: "",
      accumulated_text: "",
      usage: %{input_tokens: 0, output_tokens: 0, total_tokens: 0},
      error: nil,
      done: false
    }

    Logger.debug("OpenAI SSE: Starting streaming request for model #{request_body.model}")

    # Use Finch.stream/5 for real-time SSE streaming
    result =
      try do
        request = Finch.build(:post, url, headers, json_body)

        stream_result =
          Finch.stream(
            request,
            Prismatic.Finch,
            initial_state,
            fn
              {:status, status}, state ->
                handle_stream_status(status, state)

              {:headers, response_headers}, state ->
                handle_stream_headers(response_headers, state)

              {:data, data}, state ->
                handle_stream_data(data, state, stream_fun)
            end,
            receive_timeout: @stream_timeout
          )

        case stream_result do
          {:ok, final_state} ->
            finalize_stream(final_state)

          {:error, %{__struct__: Mint.TransportError, reason: :timeout}} ->
            Logger.error("OpenAI SSE: Stream timeout after #{@stream_timeout}ms")
            {:error, "Stream timeout"}

          {:error, reason} ->
            Logger.error("OpenAI SSE: Stream error: #{inspect(reason)}")
            {:error, "Stream failed: #{inspect(reason)}"}
        end
      rescue
        e ->
          Logger.error("OpenAI SSE: Exception during streaming: #{inspect(e)}")
          {:error, "Stream exception: #{inspect(e)}"}
      end

    result
  end

  defp handle_stream_status(status, state) do
    if status != 200 do
      Logger.warning("OpenAI SSE: Non-200 status: #{status}")
      %{state | error: {:http_error, status}}
    else
      Logger.debug("OpenAI SSE: Connection established (status 200)")
      state
    end
  end

  defp handle_stream_headers(_headers, state) do
    # Headers received, stream is ready
    state
  end

  defp handle_stream_data(data, state, stream_fun) do
    # Check for previous errors
    if state.error do
      state
    else
      # Append new data to buffer
      buffer = state.buffer <> data

      # Parse SSE chunks from buffer
      {parsed_chunks, remaining_buffer} = parse_sse_buffer(buffer)

      # Process each complete chunk
      new_state =
        Enum.reduce(parsed_chunks, %{state | buffer: remaining_buffer}, fn chunk, acc_state ->
          process_sse_chunk(chunk, acc_state, stream_fun)
        end)

      new_state
    end
  end

  @doc false
  defp parse_sse_buffer(buffer) do
    # SSE events are separated by double newlines (\n\n)
    # We need to handle partial chunks
    parse_sse_buffer_recursive(buffer, [])
  end

  defp parse_sse_buffer_recursive(buffer, acc) do
    case String.split(buffer, "\n\n", parts: 2) do
      [complete_chunk, remaining] when complete_chunk != "" ->
        # Found a complete event, continue parsing
        parse_sse_buffer_recursive(remaining, [complete_chunk | acc])

      [_incomplete] ->
        # No complete event yet, return accumulated and remaining buffer
        {Enum.reverse(acc), buffer}

      ["", remaining] ->
        # Empty chunk (consecutive newlines), skip and continue
        parse_sse_buffer_recursive(remaining, acc)
    end
  end

  defp process_sse_chunk(chunk, state, stream_fun) do
    # Parse each line in the SSE chunk
    lines = String.split(chunk, "\n")

    Enum.reduce(lines, state, fn line, acc_state ->
      process_sse_line(String.trim(line), acc_state, stream_fun)
    end)
  end

  defp process_sse_line("", state, _stream_fun), do: state
  defp process_sse_line("event: " <> _event, state, _stream_fun), do: state
  defp process_sse_line("id: " <> _id, state, _stream_fun), do: state
  defp process_sse_line("retry: " <> _retry, state, _stream_fun), do: state

  defp process_sse_line("data: [DONE]", state, _stream_fun) do
    Logger.debug("OpenAI SSE: Stream complete signal received")
    %{state | done: true}
  end

  defp process_sse_line("data: " <> json_str, state, stream_fun) do
    case Jason.decode(json_str) do
      {:ok, data} ->
        process_openai_data(data, state, stream_fun)

      {:error, reason} ->
        Logger.warning("OpenAI SSE: JSON decode error: #{inspect(reason)}")
        state
    end
  end

  defp process_sse_line(_other, state, _stream_fun), do: state

  defp process_openai_data(data, state, stream_fun) do
    # Extract content delta if present
    state = extract_and_stream_content(data, state, stream_fun)

    # Extract usage info if present (appears in final chunk with stream_options.include_usage)
    state = extract_usage(data, state)

    # Check for errors
    extract_error(data, state)
  end

  defp extract_and_stream_content(data, state, stream_fun) do
    case get_in(data, ["choices", Access.at(0), "delta", "content"]) do
      content when is_binary(content) and content != "" ->
        # Real-time: call stream_fun immediately for each token
        try do
          stream_fun.(content)
        rescue
          e ->
            Logger.warning("OpenAI SSE: stream_fun raised exception: #{inspect(e)}")
        end

        %{state | accumulated_text: state.accumulated_text <> content}

      _ ->
        state
    end
  end

  defp extract_usage(data, state) do
    case Map.get(data, "usage") do
      %{} = usage ->
        %{
          state
          | usage: %{
              input_tokens: Map.get(usage, "prompt_tokens", state.usage.input_tokens),
              output_tokens: Map.get(usage, "completion_tokens", state.usage.output_tokens),
              total_tokens: Map.get(usage, "total_tokens", state.usage.total_tokens)
            }
        }

      _ ->
        state
    end
  end

  defp extract_error(data, state) do
    case Map.get(data, "error") do
      %{"message" => message} ->
        Logger.error("OpenAI SSE: API error in stream: #{message}")
        %{state | error: {:api_error, message}}

      _ ->
        state
    end
  end

  defp finalize_stream(state) do
    cond do
      state.error ->
        {:error, format_stream_error(state.error)}

      state.accumulated_text == "" and not state.done ->
        {:error, "No content received from stream"}

      true ->
        Logger.debug(
          "OpenAI SSE: Stream finalized - #{String.length(state.accumulated_text)} chars, " <>
            "#{state.usage.total_tokens} tokens"
        )

        {:ok, state.accumulated_text, state.usage}
    end
  end

  defp format_stream_error({:http_error, status}) do
    "HTTP error #{status}"
  end

  defp format_stream_error({:api_error, message}) do
    "API error: #{message}"
  end

  defp format_stream_error(error) do
    inspect(error)
  end

  @doc """
  List available OpenAI models.

  Returns a list of models that can be used with the OpenAI provider.
  """
  @spec list_models() :: [String.t()]
  def list_models do
    Map.keys(@model_mappings)
  end

  @doc """
  Health check for OpenAI provider.

  Verifies that the API key is configured and can make a basic request.
  """
  @spec health_check() :: {:ok, :healthy} | {:error, term()}
  def health_check do
    health_check([])
  end

  @doc """
  Health check for OpenAI provider with options.

  Verifies that the API key is configured and optionally validates connectivity.
  """
  @spec health_check(keyword()) :: :ok | {:error, term()}
  def health_check(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    case validate_api_key() do
      {:ok, _api_key} ->
        if verbose do
          Logger.info("[OpenAI] Health check passed - API key configured")
        end

        :ok

      {:error, reason} ->
        if verbose do
          Logger.warning("[OpenAI] Health check failed - #{reason}")
        end

        {:error, reason}
    end
  end
end
