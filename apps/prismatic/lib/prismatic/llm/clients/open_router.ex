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
              # For simplicity, simulate streaming with the complete response
              # In production, implement actual streaming via Server-Sent Events
              stream_response(response_text || "", stream_fun)
            end

            {:ok, response_text || "No response received", usage}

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
    # Note: In production, implement actual SSE streaming from OpenRouter API
    # which provides real-time chunks without artificial delays
    if byte_size(text) > 0 do
      stream_fun.(text)
    end

    :ok
  end
end
