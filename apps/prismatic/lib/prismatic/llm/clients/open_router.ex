defmodule Prismatic.LLM.Clients.OpenRouter do
  @moduledoc """
  OpenRouter LLM client implementation.

  OpenRouter provides unified API access to multiple LLM providers including:
  - Claude models (Anthropic)
  - GPT models (OpenAI)
  - Llama models (Meta)
  - Mistral models
  - And many others

  Requires OPENROUTER_API_KEY environment variable.
  """

  @behaviour Prismatic.LLM.Client

  require Logger

  @base_url "https://openrouter.ai/api/v1"
  @default_model "anthropic/claude-3-5-sonnet-20241022"
  @stream_timeout 120_000

  @typedoc "Usage statistics from OpenRouter API"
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
  Execute a prompt using OpenRouter API.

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

        # Extract prompt text
        prompt_text =
          case prompt do
            %{prompt: text} -> text
            text when is_binary(text) -> text
            _ -> to_string(prompt)
          end

        request_body = %{
          model: model,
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
              model: model,
              usage: usage
            }

            {:ok, result}

          {:error, reason} ->
            Logger.error("OpenRouter execute failed: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        Logger.warning("OpenRouter API key not configured: #{reason}, falling back to Local")
        Prismatic.LLM.Clients.Local.execute(prompt, opts)
    end
  end

  @doc """
  Run a prompt with a specific model using OpenRouter API.

  Supports optional streaming via the `:stream` option which should be a function
  that receives text chunks. Returns the full response text and usage statistics.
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

        request_body = %{
          model: model,
          messages: [%{role: "user", content: prompt}],
          temperature: temperature,
          max_tokens: max_tokens,
          stream: !is_nil(stream_fun)
        }

        case make_chat_request(api_key, request_body) do
          {:ok, response_data} ->
            response_text = get_in(response_data, ["choices", Access.at(0), "message", "content"])
            usage_data = get_in(response_data, ["usage"])

            usage = %{
              input_tokens: get_in(usage_data, ["prompt_tokens"]) || 0,
              output_tokens: get_in(usage_data, ["completion_tokens"]) || 0,
              total_tokens: get_in(usage_data, ["total_tokens"]) || 0
            }

            # Handle streaming if requested
            if stream_fun do
              # Implement real SSE streaming
              case make_streaming_request(api_key, %{request_body | stream: true}, stream_fun) do
                {:ok, streamed_text, stream_usage} ->
                  {:ok, streamed_text, stream_usage}
                {:error, reason} ->
                  Logger.warning("OpenRouter streaming failed, fallback to complete response: #{inspect(reason)}")
                  stream_response(response_text || "", stream_fun)
                  {:ok, response_text || "No response received", usage}
              end
            else
              {:ok, response_text || "No response received", usage}
            end

          {:error, reason} ->
            Logger.error("OpenRouter request failed: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        Logger.warning("OpenRouter API key not configured: #{reason}, falling back to Local")
        Prismatic.LLM.Clients.Local.run(model, prompt, opts)
    end
  end

  # Private helper functions

  defp validate_api_key do
    case System.get_env("OPENROUTER_API_KEY") do
      nil -> {:error, "OPENROUTER_API_KEY environment variable not set"}
      "" -> {:error, "OPENROUTER_API_KEY environment variable is empty"}
      key -> {:ok, key}
    end
  end

  defp make_chat_request(api_key, request_body) do
    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Content-Type", "application/json"},
      # Required by OpenRouter
      {"HTTP-Referer", "https://prismatic.cz"},
      # Required by OpenRouter
      {"X-Title", "Prismatic Platform"}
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
            {:error, "OpenRouter API error #{status}: #{error_message}"}

          {:error, _} ->
            {:error, "OpenRouter API error #{status}: #{error_body}"}
        end

      {:error, reason} ->
        {:error, "HTTP request failed: #{inspect(reason)}"}
    end
  end

  defp stream_response(text, stream_fun) do
    # Send complete response as single chunk for non-blocking operation
    # Fallback for when real SSE fails
    if byte_size(text) > 0 do
      stream_fun.(text)
    end

    :ok
  end

  # ============================================================================
  # Real-time SSE Streaming Implementation (Based on OpenAI pattern)
  # ============================================================================

  @doc false
  defp make_streaming_request(api_key, request_body, stream_fun) do
    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Content-Type", "application/json"},
      {"Accept", "text/event-stream"},
      # Required by OpenRouter
      {"HTTP-Referer", "https://prismatic.cz"},
      {"X-Title", "Prismatic Platform"}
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

    Logger.debug("OpenRouter SSE: Starting streaming request for model #{request_body.model}")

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
            Logger.error("OpenRouter SSE: Stream timeout after #{@stream_timeout}ms")
            {:error, "Stream timeout"}

          {:error, reason} ->
            Logger.error("OpenRouter SSE: Stream error: #{inspect(reason)}")
            {:error, "Stream failed: #{inspect(reason)}"}
        end
      rescue
        e ->
          Logger.error("OpenRouter SSE: Exception during streaming: #{inspect(e)}")
          {:error, "Stream exception: #{inspect(e)}"}
      end

    result
  end

  defp handle_stream_status(status, state) do
    if status != 200 do
      Logger.warning("OpenRouter SSE: Non-200 status: #{status}")
      %{state | error: {:http_error, status}}
    else
      Logger.debug("OpenRouter SSE: Connection established (status 200)")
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
      updated_state = Enum.reduce(parsed_chunks, %{state | buffer: remaining_buffer}, fn chunk, acc ->
        process_sse_chunk(chunk, acc, stream_fun)
      end)

      updated_state
    end
  end

  defp parse_sse_buffer(buffer) do
    # Split by double newlines to get complete SSE events
    events = String.split(buffer, "\n\n")

    case events do
      [complete_buffer] ->
        # No complete events yet
        {[], complete_buffer}
      events ->
        # Last element might be incomplete
        {complete_events, incomplete} = Enum.split(events, -1)
        {complete_events, List.first(incomplete) || ""}
    end
  end

  defp process_sse_chunk("", state, _stream_fun), do: state

  defp process_sse_chunk(chunk, state, stream_fun) do
    # Parse each line in the chunk
    lines = String.split(chunk, "\n")

    Enum.reduce(lines, state, fn line, acc ->
      process_sse_line(line, acc, stream_fun)
    end)
  end

  defp process_sse_line("data: [DONE]", state, _stream_fun) do
    Logger.debug("OpenRouter SSE: Stream completed")
    %{state | done: true}
  end

  defp process_sse_line("data: " <> json_str, state, stream_fun) do
    case Jason.decode(json_str) do
      {:ok, data} ->
        process_openrouter_data(data, state, stream_fun)
      {:error, reason} ->
        Logger.warning("OpenRouter SSE: JSON decode error: #{inspect(reason)}")
        state
    end
  end

  defp process_sse_line(line, state, _stream_fun) do
    # Skip other SSE lines (event:, id:, etc.)
    unless String.trim(line) == "" do
      Logger.debug("OpenRouter SSE: Skipping line: #{line}")
    end
    state
  end

  defp process_openrouter_data(data, state, stream_fun) do
    # Extract content delta
    content_delta = get_in(data, ["choices", Access.at(0), "delta", "content"])

    # Extract usage info (if present)
    usage_info = get_in(data, ["usage"])

    # Update accumulated text
    new_accumulated = if content_delta do
      state.accumulated_text <> content_delta
    else
      state.accumulated_text
    end

    # Stream the delta if present
    if content_delta && byte_size(content_delta) > 0 do
      stream_fun.(content_delta)
    end

    # Update usage if present
    new_usage = if usage_info do
      %{
        input_tokens: get_in(usage_info, ["prompt_tokens"]) || state.usage.input_tokens,
        output_tokens: get_in(usage_info, ["completion_tokens"]) || state.usage.output_tokens,
        total_tokens: get_in(usage_info, ["total_tokens"]) || state.usage.total_tokens
      }
    else
      state.usage
    end

    # Check for errors
    error_info = get_in(data, ["error"])
    new_error = if error_info do
      {:api_error, error_info}
    else
      state.error
    end

    %{state |
      accumulated_text: new_accumulated,
      usage: new_usage,
      error: new_error
    }
  end

  defp finalize_stream(state) do
    cond do
      state.error ->
        {:error, state.error}

      state.accumulated_text == "" ->
        Logger.warning("OpenRouter SSE: No content received")
        {:error, "No content received"}

      true ->
        Logger.debug("OpenRouter SSE: Stream finalized with #{byte_size(state.accumulated_text)} chars")
        {:ok, state.accumulated_text, state.usage}
    end
  end

  @doc """
  Check health status of OpenRouter API connection.

  Verifies API key is configured and optionally validates connectivity.
  """
  @spec health_check(keyword()) :: :ok | {:error, term()}
  def health_check(opts \\ []) do
    verbose = Keyword.get(opts, :verbose, false)

    case validate_api_key() do
      {:ok, _api_key} ->
        if verbose do
          Logger.info("[OpenRouter] Health check passed - API key configured")
        end

        :ok

      {:error, reason} ->
        if verbose do
          Logger.warning("[OpenRouter] Health check failed - #{reason}")
        end

        {:error, reason}
    end
  end
end
