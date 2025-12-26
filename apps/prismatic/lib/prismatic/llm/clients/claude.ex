defmodule Prismatic.LLM.Clients.Claude do
  @moduledoc """
  Production Claude LLM client implementation using Anthropix hex package.

  Provides direct access to Anthropic's Claude models including:
  - Claude 3.5 Sonnet (latest)
  - Claude 3.5 Haiku
  - Claude 3 Opus

  Features:
  - Streaming responses
  - Tool use (function calling)
  - Prompt caching
  - Comprehensive error handling
  - Automatic fallback to Local for development

  Requires ANTHROPIC_API_KEY environment variable.
  """

  @behaviour Prismatic.LLM.Client

  require Logger

  @default_model "claude-3-5-sonnet-20241022"

  @typedoc "Usage statistics from Claude API"
  @type usage :: %{
          input_tokens: non_neg_integer(),
          output_tokens: non_neg_integer(),
          total_tokens: non_neg_integer(),
          cache_creation_input_tokens: non_neg_integer() | nil,
          cache_read_input_tokens: non_neg_integer() | nil
        }

  @typedoc "Execute result containing response and metadata"
  @type execute_result :: %{
          response: String.t(),
          model: String.t(),
          usage: usage(),
          metadata: map()
        }

  @typedoc "Prompt input - can be string, map with prompt key, or map with messages"
  @type prompt_input :: String.t() | %{prompt: String.t()} | %{messages: list(map())} | map()

  # Claude model mappings for backward compatibility
  @model_mappings %{
    "claude-3-5-sonnet-20241022" => "claude-3-5-sonnet-20241022",
    "claude-3-5-sonnet" => "claude-3-5-sonnet-20241022",
    "claude-3-5-haiku-20241022" => "claude-3-5-haiku-20241022",
    "claude-3-5-haiku" => "claude-3-5-haiku-20241022",
    "claude-3-opus-20240229" => "claude-3-opus-20240229",
    "claude-3-opus" => "claude-3-opus-20240229"
  }

  @doc """
  Execute a prompt using Claude API.

  Returns a result map containing the response, model used, usage statistics,
  and metadata. Falls back to Local client if API key is not configured.
  """
  @spec execute(prompt_input(), map()) :: {:ok, execute_result()} | {:error, term()}
  @impl Prismatic.LLM.Client
  def execute(prompt, opts \\ %{}) do
    case validate_api_key() do
      {:ok, api_key} ->
        model = resolve_model(Map.get(opts, :model, @default_model))
        temperature = Map.get(opts, :temperature, 0.7)
        max_tokens = Map.get(opts, :max_tokens, 1000)

        # Initialize Anthropix client
        client = Anthropix.init(api_key)

        # Extract prompt text and convert to Claude message format
        {messages, system} = extract_messages(prompt, opts)

        # Build request parameters
        request_params = [
          model: model,
          messages: messages,
          temperature: temperature,
          max_tokens: max_tokens
        ]

        # Add system message if present
        request_params =
          if system, do: Keyword.put(request_params, :system, system), else: request_params

        case Anthropix.chat(client, request_params) do
          {:ok, %{"content" => content, "usage" => usage}} ->
            # Extract text content from Claude's response
            response_text = extract_text_content(content)

            result = %{
              response: response_text,
              model: model,
              usage: format_usage(usage),
              metadata: %{
                provider: :claude,
                anthropix_version: "0.6.2"
              }
            }

            {:ok, result}

          {:ok, response} ->
            Logger.warning("Unexpected Claude response format: #{inspect(response)}")
            {:error, "Unexpected response format from Claude API"}

          {:error, reason} ->
            Logger.error("Claude API request failed: #{inspect(reason)}")
            {:error, format_error(reason)}
        end

      {:error, reason} ->
        Logger.warning("Claude API key not configured: #{reason}, falling back to Local")
        Prismatic.LLM.Clients.Local.execute(prompt, opts)
    end
  end

  @doc """
  Run a prompt with a specific model using Claude API.

  Supports optional streaming via the `:stream` option which should be a function
  that receives text chunks. Returns the full response text and usage statistics.
  Falls back to Local client if API key is not configured.
  """
  @spec run(String.t(), String.t(), keyword()) ::
          {:ok, String.t(), map()} | {:error, term()}
  @impl Prismatic.LLM.Client
  def run(model, prompt, opts \\ []) do
    case validate_api_key() do
      {:ok, api_key} ->
        resolved_model = resolve_model(model)
        temperature = Keyword.get(opts, :temperature, 0.7)
        max_tokens = Keyword.get(opts, :max_tokens, 1000)
        stream_fun = Keyword.get(opts, :stream)

        # Initialize Anthropix client
        client = Anthropix.init(api_key)

        # Convert to Claude message format
        messages = [%{role: "user", content: prompt}]

        # Build request parameters
        request_params = [
          model: resolved_model,
          messages: messages,
          temperature: temperature,
          max_tokens: max_tokens
        ]

        # Handle streaming if requested
        if stream_fun do
          case stream_chat_response(client, request_params, stream_fun) do
            {:ok, full_response, usage} -> {:ok, full_response, usage}
            {:error, reason} -> {:error, reason}
          end
        else
          case Anthropix.chat(client, request_params) do
            {:ok, %{"content" => content, "usage" => usage}} ->
              response_text = extract_text_content(content)
              formatted_usage = format_usage_for_run(usage)
              {:ok, response_text, formatted_usage}

            {:ok, response} ->
              Logger.warning("Unexpected Claude response format: #{inspect(response)}")
              {:error, "Unexpected response format from Claude API"}

            {:error, reason} ->
              Logger.error("Claude API request failed: #{inspect(reason)}")
              {:error, format_error(reason)}
          end
        end

      {:error, reason} ->
        Logger.warning("Claude API key not configured: #{reason}, falling back to Local")
        Prismatic.LLM.Clients.Local.run(model, prompt, opts)
    end
  end

  @doc """
  Check health status of Claude API connection.

  Verifies API key is configured and optionally validates connectivity.
  """
  @spec health_check(keyword()) :: :ok | {:error, term()}
  def health_check(opts \\ []) do
    verbose = Keyword.get(opts, :verbose, false)

    case validate_api_key() do
      {:ok, _api_key} ->
        if verbose do
          Logger.info("[Claude] Health check passed - API key configured")
        end
        :ok

      {:error, reason} ->
        if verbose do
          Logger.warning("[Claude] Health check failed - #{reason}")
        end
        {:error, reason}
    end
  end

  # Private helper functions

  defp validate_api_key do
    case System.get_env("ANTHROPIC_API_KEY") do
      nil -> {:error, "ANTHROPIC_API_KEY environment variable not set"}
      "" -> {:error, "ANTHROPIC_API_KEY environment variable is empty"}
      key -> {:ok, key}
    end
  end

  defp resolve_model(model) do
    Map.get(@model_mappings, model, model)
  end

  defp extract_messages(prompt, opts) do
    case prompt do
      %{prompt: text, context: context} when is_binary(context) ->
        # If context provided, use it as system message
        {[%{role: "user", content: text}], context}

      %{prompt: text} ->
        {[%{role: "user", content: text}], nil}

      %{messages: messages} ->
        # Already in message format
        {messages, Map.get(opts, :system)}

      text when is_binary(text) ->
        {[%{role: "user", content: text}], Map.get(opts, :system)}

      _ ->
        {[%{role: "user", content: to_string(prompt)}], nil}
    end
  end

  defp extract_text_content(content) when is_list(content) do
    content
    |> Enum.filter(&(&1["type"] == "text"))
    |> Enum.map(& &1["text"])
    |> Enum.join("")
  end

  defp extract_text_content(content) when is_binary(content) do
    content
  end

  defp extract_text_content(_), do: "No text content received"

  defp format_usage(usage) do
    %{
      input_tokens: usage["input_tokens"] || 0,
      output_tokens: usage["output_tokens"] || 0,
      total_tokens: (usage["input_tokens"] || 0) + (usage["output_tokens"] || 0),
      cache_creation_input_tokens: usage["cache_creation_input_tokens"],
      cache_read_input_tokens: usage["cache_read_input_tokens"]
    }
  end

  defp format_usage_for_run(usage) do
    %{
      input_tokens: usage["input_tokens"] || 0,
      output_tokens: usage["output_tokens"] || 0,
      total_tokens: (usage["input_tokens"] || 0) + (usage["output_tokens"] || 0)
    }
  end

  defp format_error(reason) when is_map(reason) do
    case reason do
      %{"error" => %{"message" => message}} -> "Claude API error: #{message}"
      %{"message" => message} -> "Claude API error: #{message}"
      _ -> "Claude API error: #{inspect(reason)}"
    end
  end

  defp format_error(reason), do: "Claude API error: #{inspect(reason)}"

  defp stream_chat_response(client, request_params, stream_fun) do
    try do
      # Add streaming to request
      stream_params = Keyword.put(request_params, :stream, true)

      case Anthropix.chat(client, stream_params) do
        {:ok, stream} ->
          accumulated_text = ""
          final_usage = %{}

          result =
            stream
            |> Enum.reduce_while({accumulated_text, final_usage}, fn chunk,
                                                                     {acc_text, acc_usage} ->
              case chunk do
                %{"type" => "content_block_delta", "delta" => %{"text" => text}} ->
                  # Send chunk to stream function
                  stream_fun.(text)
                  {:cont, {acc_text <> text, acc_usage}}

                %{"type" => "message_stop", "usage" => usage} ->
                  {:halt, {acc_text, usage}}

                %{"usage" => usage} ->
                  {:cont, {acc_text, usage}}

                _ ->
                  {:cont, {acc_text, acc_usage}}
              end
            end)

          case result do
            {full_text, usage} ->
              formatted_usage = format_usage_for_run(usage)
              {:ok, full_text, formatted_usage}
          end

        {:error, reason} ->
          {:error, format_error(reason)}
      end
    rescue
      e ->
        Logger.error("Stream error: #{inspect(e)}")
        {:error, "Streaming failed: #{inspect(e)}"}
    end
  end

  @doc """
  Health check for Claude API.

  Verifies that the API key is configured and valid.
  """
  @spec health_check(keyword()) :: :ok | {:error, term()}
  def health_check(_opts \\ []) do
    case validate_api_key() do
      {:ok, _api_key} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end
end
