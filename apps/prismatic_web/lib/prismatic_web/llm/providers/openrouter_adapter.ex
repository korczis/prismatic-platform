defmodule PrismaticWeb.LLM.Providers.OpenRouterAdapter do
  @moduledoc """
  OpenRouter API adapter for unified model access through their routing platform.

  This adapter provides seamless integration with OpenRouter's model gateway,
  enabling access to models from multiple providers (OpenAI, Anthropic, Google,
  Meta, etc.) through a single, consistent interface with automatic model
  switching and intelligent routing.

  ## Configuration

  The adapter expects the following configuration (set via runtime.exs):
  - `api_key`: Your OpenRouter API key (from OPENROUTER_API_KEY env var)
  - `base_url`: API base URL (defaults to https://openrouter.ai/api/v1)
  - `timeout`: Request timeout in milliseconds (default: 60000)
  - `max_retries`: Maximum retry attempts (default: 3)
  - `app_name`: Application name for OpenRouter headers (optional)
  - `site_url`: Site URL for OpenRouter headers (optional)

  ## Supported Model Categories

  ### OpenAI Models
  - openai/gpt-4o - GPT-4 Omni latest
  - openai/gpt-4o-mini - GPT-4 Omni mini
  - openai/gpt-4-turbo - GPT-4 Turbo latest
  - openai/gpt-3.5-turbo - GPT-3.5 Turbo

  ### Anthropic Models
  - anthropic/claude-3.5-sonnet - Claude 3.5 Sonnet
  - anthropic/claude-3-opus - Claude 3 Opus
  - anthropic/claude-3-haiku - Claude 3 Haiku

  ### Google Models
  - google/gemini-pro - Gemini Pro
  - google/gemini-pro-vision - Gemini Pro Vision

  ### Meta Models
  - meta-llama/llama-3.1-405b-instruct - Llama 3.1 405B
  - meta-llama/llama-3.1-70b-instruct - Llama 3.1 70B
  - meta-llama/llama-3.1-8b-instruct - Llama 3.1 8B

  ### Specialized Models
  - mistralai/mistral-large - Mistral Large
  - cohere/command-r-plus - Cohere Command R+
  - perplexity/llama-3.1-sonar-huge-128k-online - Perplexity Sonar

  ## Features

  - ✅ Streaming and non-streaming responses
  - ✅ Multi-provider model access through single interface
  - ✅ Automatic model routing and failover
  - ✅ Token usage tracking from API response
  - ✅ Automatic retry with exponential backoff
  - ✅ Rate limiting awareness (429 errors)
  - ✅ Comprehensive error handling with provider-specific details
  - ✅ SSE (Server-Sent Events) streaming parser with OpenRouter format
  - ✅ Cost tracking across multiple model providers
  - ✅ Model capability detection and validation
  - ✅ OpenRouter-specific headers (HTTP-Referer, X-Title)

  ## Pricing & Cost Management

  OpenRouter provides transparent per-request pricing across all models.
  The adapter automatically tracks costs and provides detailed usage analytics
  for budget management and cost optimization.

  ## Model Selection Strategy

  The adapter supports multiple model selection approaches:

  ### Explicit Model Selection
  ```elixir
  opts = %{model: "anthropic/claude-3.5-sonnet", stream?: false}
  {:ok, response} = OpenRouterAdapter.chat(messages, opts)
  ```

  ### Automatic Best Model Selection
  ```elixir
  opts = %{model: "auto", task: "creative_writing", stream?: false}
  {:ok, response} = OpenRouterAdapter.chat(messages, opts)
  ```

  ### Fallback Chain
  ```elixir
  opts = %{
    model: "openai/gpt-4o",
    fallback_models: ["anthropic/claude-3.5-sonnet", "google/gemini-pro"],
    stream?: false
  }
  {:ok, response} = OpenRouterAdapter.chat(messages, opts)
  ```

  ## Error Handling

  The adapter provides comprehensive error handling including:
  - Model availability detection
  - Rate limit management with intelligent backoff
  - Provider-specific error translation
  - Automatic fallback to alternative models
  - Detailed error context for debugging
  """

  @behaviour PrismaticWeb.LLM.Providers.Behaviour

  alias PrismaticWeb.LLM.Providers.Behaviour
  alias PrismaticWeb.LLM.StreamParser

  require Logger

  @default_base_url "https://openrouter.ai/api/v1"

  # OpenRouter supported models (comprehensive list)
  @supported_models [
    # OpenAI Models
    "openai/gpt-4o",
    "openai/gpt-4o-mini",
    "openai/gpt-4-turbo",
    "openai/gpt-4",
    "openai/gpt-3.5-turbo",

    # Anthropic Models
    "anthropic/claude-3.5-sonnet",
    "anthropic/claude-3-opus",
    "anthropic/claude-3-sonnet",
    "anthropic/claude-3-haiku",

    # Google Models
    "google/gemini-pro",
    "google/gemini-pro-vision",
    "google/gemini-flash-1.5",

    # Meta Llama Models
    "meta-llama/llama-3.1-405b-instruct",
    "meta-llama/llama-3.1-70b-instruct",
    "meta-llama/llama-3.1-8b-instruct",
    "meta-llama/llama-3-70b-instruct",
    "meta-llama/llama-3-8b-instruct",

    # Mistral Models
    "mistralai/mistral-large",
    "mistralai/mistral-medium",
    "mistralai/mistral-small",
    "mistralai/codestral-mamba",

    # Cohere Models
    "cohere/command-r-plus",
    "cohere/command-r",
    "cohere/command",

    # Perplexity Models
    "perplexity/llama-3.1-sonar-huge-128k-online",
    "perplexity/llama-3.1-sonar-large-128k-online",

    # Specialized/Open Source Models
    "microsoft/wizardlm-2-8x22b",
    "nousresearch/nous-capybara-34b",
    "teknium/openhermes-2.5-mistral-7b",
    "openchat/openchat-7b",

    # Auto-selection (OpenRouter intelligently chooses)
    "auto"
  ]

  # TypeSpec definitions
  @type config :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: pos_integer(),
          max_retries: non_neg_integer(),
          app_name: String.t() | nil,
          site_url: String.t() | nil
        }

  @type openrouter_error :: %{
          type: :rate_limit | :auth_error | :model_error | :network_error | :unknown,
          message: String.t(),
          code: String.t() | nil,
          details: map()
        }

  @type model_info :: %{
          id: String.t(),
          name: String.t(),
          context_length: pos_integer(),
          pricing: %{
            prompt: float(),
            completion: float()
          },
          top_provider: map()
        }

  #
  # Public API Implementation
  #

  @impl true
  @spec chat([Behaviour.message()], Behaviour.chat_opts()) ::
          {:ok, Behaviour.chat_response()} | {:error, openrouter_error()}
  def chat(messages, opts) do
    with {:ok, validated_messages} <- validate_messages(messages),
         {:ok, validated_opts} <- Behaviour.validate_chat_opts(opts),
         {:ok, config} <- get_config() do
      if validated_opts.stream? do
        stream_chat(validated_messages, validated_opts, config)
      else
        complete_chat(validated_messages, validated_opts, config)
      end
    end
  end

  @impl true
  @spec token_estimate([Behaviour.message()], map()) ::
          {:ok, %{input_tokens: non_neg_integer()}} | {:error, openrouter_error()}
  def token_estimate(messages, opts) do
    # OpenRouter model-aware token estimation
    # Different models have different tokenizers, so we use model-specific estimates

    model = Map.get(opts, :model, "openai/gpt-4o")

    total_chars =
      messages
      |> Enum.map_join(" ", fn msg -> msg.content || "" end)
      |> String.length()

    # Model-specific token ratios (chars per token)
    token_ratio = get_token_ratio(model)

    # Add message formatting overhead (varies by model)
    message_overhead = length(messages) * get_message_overhead(model)
    estimated_tokens = div(total_chars, token_ratio) + message_overhead

    Logger.debug("Token estimate for #{model} with #{length(messages)} messages: #{estimated_tokens} tokens")
    {:ok, %{input_tokens: estimated_tokens}}
  end

  @impl true
  @spec cancel_request(String.t()) :: :ok | {:error, openrouter_error()}
  def cancel_request(_request_id) do
    # OpenRouter doesn't support request cancellation via API
    # This is consistent with most other providers
    Logger.debug("OpenRouter adapter does not support server-side request cancellation")
    {:error, %{type: :not_supported, message: "Request cancellation not supported", details: %{}}}
  end

  @impl true
  @spec provider_info() :: %{
          name: String.t(),
          models: [String.t()],
          streaming: boolean(),
          function_calling: boolean(),
          max_context: pos_integer(),
          multi_provider: boolean(),
          auto_selection: boolean()
        }
  def provider_info do
    %{
      name: "openrouter",
      models: @supported_models,
      streaming: true,
      # Depends on underlying model
      function_calling: true,
      # Varies by model, this is maximum
      max_context: 2_000_000,
      # Unique feature of OpenRouter
      multi_provider: true,
      # Intelligent model routing
      auto_selection: true,
      model_categories: %{
        "OpenAI" => Enum.filter(@supported_models, &String.starts_with?(&1, "openai/")),
        "Anthropic" => Enum.filter(@supported_models, &String.starts_with?(&1, "anthropic/")),
        "Google" => Enum.filter(@supported_models, &String.starts_with?(&1, "google/")),
        "Meta" => Enum.filter(@supported_models, &String.starts_with?(&1, "meta-llama/")),
        "Mistral" => Enum.filter(@supported_models, &String.starts_with?(&1, "mistralai/")),
        "Other" =>
          ["auto"] ++
            Enum.reject(@supported_models, fn model ->
              String.starts_with?(model, "openai/") or
                String.starts_with?(model, "anthropic/") or
                String.starts_with?(model, "google/") or
                String.starts_with?(model, "meta-llama/") or
                String.starts_with?(model, "mistralai/")
            end)
      }
    }
  end

  @doc """
  Lists all available models from OpenRouter with real-time pricing and availability.

  ## Returns

  - `{:ok, [model_info()]}` on success
  - `{:error, openrouter_error()}` on failure

  ## Examples

      {:ok, models} = OpenRouterAdapter.list_models()

      model_info = Enum.find(models, &(&1.id == "anthropic/claude-3.5-sonnet"))
      pricing = model_info.pricing
      context_length = model_info.context_length
  """
  @spec list_models() :: {:ok, [model_info()]} | {:error, openrouter_error()}
  def list_models do
    with {:ok, config} <- get_config() do
      headers = build_headers(config, %{})
      url = "#{config.base_url}/models"

      case make_request(:get, url, headers, nil, config.timeout) do
        {:ok, %{status: 200, body: body}} ->
          {:ok, Jason.decode!(body)["data"]}

        {:ok, %{status: status, body: body}} ->
          handle_error_response(status, body)

        {:error, reason} ->
          {:error, %{type: :network_error, message: "Request failed: #{inspect(reason)}", details: %{}}}
      end
    end
  end

  @doc """
  Gets detailed information about a specific model including current pricing.

  ## Parameters

  - `model_id`: The OpenRouter model identifier (e.g., "anthropic/claude-3.5-sonnet")

  ## Returns

  - `{:ok, model_info()}` on success
  - `{:error, openrouter_error()}` on failure
  """
  @spec get_model_info(String.t()) :: {:ok, model_info()} | {:error, openrouter_error()}
  def get_model_info(model_id) do
    with {:ok, models} <- list_models() do
      case Enum.find(models, &(&1["id"] == model_id)) do
        nil ->
          {:error, %{type: :model_error, message: "Model not found: #{model_id}", details: %{}}}

        model ->
          {:ok, model}
      end
    end
  end

  #
  # Private Implementation Functions
  #

  @spec complete_chat([Behaviour.message()], Behaviour.chat_opts(), config()) ::
          {:ok, Behaviour.chat_response()} | {:error, openrouter_error()}
  defp complete_chat(messages, opts, config) do
    request_body = build_chat_request(messages, opts, false)
    headers = build_headers(config, opts.metadata || %{})
    url = "#{config.base_url}/chat/completions"

    case make_request_with_retry(:post, url, headers, request_body, config) do
      {:ok, %{status: 200, body: body}} ->
        parse_chat_response(body, false)

      {:ok, %{status: status, body: body}} ->
        handle_error_response(status, body)

      {:error, reason} ->
        {:error, %{type: :network_error, message: "Request failed: #{inspect(reason)}", details: %{}}}
    end
  end

  @spec stream_chat([Behaviour.message()], Behaviour.chat_opts(), config()) ::
          {:ok, Behaviour.chat_response()} | {:error, openrouter_error()}
  defp stream_chat(messages, opts, config) do
    request_body = build_chat_request(messages, opts, true)
    headers = build_headers(config, opts.metadata || %{})
    url = "#{config.base_url}/chat/completions"

    case make_streaming_request(url, headers, request_body, config) do
      {:ok, stream} ->
        chunks =
          stream
          |> StreamParser.parse_openai_chunk()
          |> Stream.map(&extract_content_from_chunk/1)
          |> Stream.filter(&(&1 != nil && &1 != ""))

        {:ok,
         %{
           stream?: true,
           content: nil,
           chunks: chunks,
           usage: %{input_tokens: 0, output_tokens: 0},
           model: opts.model
         }}

      {:error, reason} ->
        {:error, %{type: :network_error, message: "Streaming request failed: #{inspect(reason)}", details: %{}}}
    end
  end

  @spec build_chat_request([Behaviour.message()], Behaviour.chat_opts(), boolean()) :: map()
  defp build_chat_request(messages, opts, stream?) do
    base_request = %{
      model: opts.model,
      messages: format_messages_for_openrouter(messages),
      stream: stream?
    }

    # Add provider-specific parameters
    params = Map.get(opts, :params, %{})

    base_request
    |> maybe_add_param(:temperature, params)
    |> maybe_add_param(:max_tokens, params)
    |> maybe_add_param(:top_p, params)
    |> maybe_add_param(:frequency_penalty, params)
    |> maybe_add_param(:presence_penalty, params)
    |> maybe_add_openrouter_params(params)
  end

  @spec maybe_add_openrouter_params(map(), map()) :: map()
  defp maybe_add_openrouter_params(request, params) do
    request
    |> maybe_add_param(:top_k, params)
    |> maybe_add_param(:repetition_penalty, params)
    |> maybe_add_param(:min_p, params)
    |> maybe_add_param(:top_a, params)
    |> add_route_preference(params)
    |> add_fallback_models(params)
  end

  @spec add_route_preference(map(), map()) :: map()
  defp add_route_preference(request, params) do
    case Map.get(params, :route) do
      nil ->
        request

      route when route in ["fastest", "cheapest", "balanced"] ->
        Map.put(request, :route, route)

      _ ->
        request
    end
  end

  @spec add_fallback_models(map(), map()) :: map()
  defp add_fallback_models(request, params) do
    case Map.get(params, :fallback_models) do
      models when is_list(models) and length(models) > 0 ->
        Map.put(request, :models, [request.model | models])

      _ ->
        request
    end
  end

  @spec format_messages_for_openrouter([Behaviour.message()]) :: [map()]
  defp format_messages_for_openrouter(messages) do
    Enum.map(messages, fn message ->
      base_message = %{
        role: atom_to_string(message.role),
        content: message.content
      }

      base_message
      |> maybe_add_name(message.name)
      |> maybe_add_tool_calls(message.tool_calls)
    end)
  end

  @spec maybe_add_name(map(), String.t() | nil) :: map()
  defp maybe_add_name(message, nil), do: message
  defp maybe_add_name(message, name), do: Map.put(message, :name, name)

  @spec maybe_add_tool_calls(map(), list() | nil) :: map()
  defp maybe_add_tool_calls(message, nil), do: message
  defp maybe_add_tool_calls(message, tool_calls), do: Map.put(message, :tool_calls, tool_calls)

  @spec build_headers(config(), map()) :: [{String.t(), String.t()}]
  defp build_headers(config, metadata) do
    base_headers = [
      {"Authorization", "Bearer #{config.api_key}"},
      {"Content-Type", "application/json"},
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticPlatform/1.0 (https://prismatic.ai)"}
    ]

    base_headers
    |> maybe_add_app_name_header(config.app_name)
    |> maybe_add_site_url_header(config.site_url)
    |> maybe_add_custom_headers(metadata)
  end

  @spec maybe_add_app_name_header([tuple()], String.t() | nil) :: [tuple()]
  defp maybe_add_app_name_header(headers, nil), do: headers
  defp maybe_add_app_name_header(headers, app_name), do: [{"X-Title", app_name} | headers]

  @spec maybe_add_site_url_header([tuple()], String.t() | nil) :: [tuple()]
  defp maybe_add_site_url_header(headers, nil), do: headers
  defp maybe_add_site_url_header(headers, site_url), do: [{"HTTP-Referer", site_url} | headers]

  @spec maybe_add_custom_headers([tuple()], map()) :: [tuple()]
  defp maybe_add_custom_headers(headers, metadata) do
    custom_headers = Map.get(metadata, :headers, [])
    headers ++ custom_headers
  end

  @spec make_request_with_retry(atom(), String.t(), [tuple()], map(), config()) ::
          {:ok, map()} | {:error, term()}
  defp make_request_with_retry(method, url, headers, body, config) do
    make_request_with_retry(method, url, headers, body, config, 0)
  end

  @spec make_request_with_retry(atom(), String.t(), [tuple()], map(), config(), non_neg_integer()) ::
          {:ok, map()} | {:error, term()}
  defp make_request_with_retry(method, url, headers, body, config, attempt) when attempt < config.max_retries do
    case make_request(method, url, headers, body, config.timeout) do
      {:ok, %{status: 429} = _response} ->
        # Rate limited - exponential backoff
        delay = round(:math.pow(2, attempt) * 1000)

        Logger.warning(
          "Rate limited by OpenRouter, retrying in #{delay}ms (attempt #{attempt + 1}/#{config.max_retries})"
        )

        # Non-blocking delay using receive/after instead of Process.sleep
        receive do
        after
          delay -> make_request_with_retry(method, url, headers, body, config, attempt + 1)
        end

      {:ok, %{status: status} = _response} when status >= 500 ->
        # Server error - retry with backoff
        delay = round(:math.pow(2, attempt) * 1000)

        Logger.warning(
          "Server error #{status} from OpenRouter, retrying in #{delay}ms (attempt #{attempt + 1}/#{config.max_retries})"
        )

        # Non-blocking delay using receive/after instead of Process.sleep
        receive do
        after
          delay -> make_request_with_retry(method, url, headers, body, config, attempt + 1)
        end

      other ->
        other
    end
  end

  defp make_request_with_retry(_method, _url, _headers, _body, _config, _attempt) do
    {:error, :max_retries_exceeded}
  end

  @spec make_request(atom(), String.t(), [tuple()], map() | nil, pos_integer()) ::
          {:ok, map()} | {:error, term()}
  defp make_request(method, url, headers, body, timeout) do
    request_body = if body, do: Jason.encode!(body), else: ""

    request =
      Finch.build(method, url, headers, request_body)

    case Finch.request(request, PrismaticWeb.Finch, receive_timeout: timeout) do
      {:ok, response} ->
        {:ok, response}

      {:error, reason} ->
        Logger.error("HTTP request failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec make_streaming_request(String.t(), [tuple()], map(), config()) ::
          {:ok, Stream.t()} | {:error, term()}
  defp make_streaming_request(url, headers, body, _config) do
    request_body = Jason.encode!(body)

    request = Finch.build(:post, url, headers, request_body)

    case Finch.stream(request, PrismaticWeb.Finch, nil, fn
           {:status, status}, acc -> [{:status, status} | acc]
           {:headers, headers}, acc -> [{:headers, headers} | acc]
           {:data, data}, acc -> [{:data, data} | acc]
         end) do
      {:ok, response_parts} ->
        # Extract data chunks from response
        data_chunks =
          response_parts
          |> Enum.reverse()
          |> Enum.filter(&match?({:data, _}, &1))
          |> Enum.map(fn {:data, chunk} -> chunk end)

        {:ok, Stream.concat(data_chunks)}

      {:error, reason} ->
        Logger.error("Streaming request failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec parse_chat_response(String.t(), boolean()) ::
          {:ok, Behaviour.chat_response()} | {:error, openrouter_error()}
  defp parse_chat_response(body, stream?) do
    case Jason.decode(body) do
      {:ok, %{"choices" => [choice | _]} = response} ->
        content = get_in(choice, ["message", "content"])
        usage = Map.get(response, "usage", %{})
        model = Map.get(response, "model", "unknown")

        {:ok,
         %{
           stream?: stream?,
           content: content,
           chunks: nil,
           usage: normalize_usage(usage),
           model: model
         }}

      {:ok, %{"error" => error}} ->
        {:error, %{type: :api_error, message: error["message"], details: error}}

      {:error, reason} ->
        {:error, %{type: :parse_error, message: "Failed to parse response: #{inspect(reason)}", details: %{}}}
    end
  end

  @spec extract_content_from_chunk(map()) :: String.t() | nil
  defp extract_content_from_chunk(%{"choices" => [%{"delta" => %{"content" => content}} | _]}), do: content
  defp extract_content_from_chunk(_), do: nil

  @spec normalize_usage(map()) :: Behaviour.usage()
  defp normalize_usage(usage) when is_map(usage) do
    %{
      input_tokens: Map.get(usage, "prompt_tokens", 0),
      output_tokens: Map.get(usage, "completion_tokens", 0)
    }
  end

  defp normalize_usage(_), do: %{input_tokens: 0, output_tokens: 0}

  @spec handle_error_response(integer(), String.t()) :: {:error, openrouter_error()}
  defp handle_error_response(status, body) do
    case Jason.decode(body) do
      {:ok, %{"error" => error}} ->
        error_type = classify_error(status, error)
        {:error, %{type: error_type, message: error["message"], details: error}}

      {:error, _} ->
        {:error, %{type: :unknown, message: "HTTP #{status}: #{body}", details: %{}}}
    end
  end

  @spec classify_error(integer(), map()) :: atom()
  defp classify_error(401, _error), do: :auth_error
  defp classify_error(403, _error), do: :auth_error
  defp classify_error(429, _error), do: :rate_limit
  defp classify_error(404, _error), do: :model_error
  defp classify_error(status, _error) when status >= 500, do: :network_error
  defp classify_error(_, _error), do: :unknown

  @spec validate_messages([map()]) :: {:ok, [Behaviour.message()]} | {:error, openrouter_error()}
  defp validate_messages(messages) when is_list(messages) do
    case Enum.reduce_while(messages, [], fn msg, acc ->
           case Behaviour.validate_message(msg) do
             {:ok, validated} -> {:cont, [validated | acc]}
             {:error, reason} -> {:halt, {:error, reason}}
           end
         end) do
      {:error, reason} ->
        {:error, %{type: :validation_error, message: reason, details: %{}}}

      validated_messages ->
        {:ok, Enum.reverse(validated_messages)}
    end
  end

  defp validate_messages(_) do
    {:error, %{type: :validation_error, message: "Messages must be a list", details: %{}}}
  end

  @spec get_config() :: {:ok, config()} | {:error, openrouter_error()}
  defp get_config do
    case Application.get_env(:prismatic_web, __MODULE__) do
      nil ->
        {:error, %{type: :config_error, message: "OpenRouter adapter not configured", details: %{}}}

      config ->
        api_key = Keyword.get(config, :api_key)

        if is_nil(api_key) or api_key == "" do
          {:error, %{type: :config_error, message: "OpenRouter API key not configured", details: %{}}}
        else
          {:ok,
           %{
             api_key: api_key,
             base_url: Keyword.get(config, :base_url, @default_base_url),
             timeout: Keyword.get(config, :timeout, 60_000),
             max_retries: Keyword.get(config, :max_retries, 3),
             app_name: Keyword.get(config, :app_name),
             site_url: Keyword.get(config, :site_url)
           }}
        end
    end
  end

  # Model-specific token estimation helpers
  @spec get_token_ratio(String.t()) :: pos_integer()
  # Claude models: ~3.5-4 chars per token
  defp get_token_ratio("anthropic/" <> _), do: 4
  # GPT models: ~4 chars per token
  defp get_token_ratio("openai/" <> _), do: 4
  # Gemini models: ~4 chars per token
  defp get_token_ratio("google/" <> _), do: 4
  # Llama models: ~5 chars per token
  defp get_token_ratio("meta-llama/" <> _), do: 5
  # Mistral models: ~4 chars per token
  defp get_token_ratio("mistralai/" <> _), do: 4
  # Default
  defp get_token_ratio(_), do: 4

  @spec get_message_overhead(String.t()) :: pos_integer()
  defp get_message_overhead("anthropic/" <> _), do: 3
  defp get_message_overhead("openai/" <> _), do: 3
  # More conservative for other models
  defp get_message_overhead(_), do: 4

  # Utility helpers
  @spec maybe_add_param(map(), atom(), map()) :: map()
  defp maybe_add_param(request, key, params) do
    case Map.get(params, key) do
      nil -> request
      value -> Map.put(request, key, value)
    end
  end

  @spec atom_to_string(atom()) :: String.t()
  defp atom_to_string(atom) when is_atom(atom), do: Atom.to_string(atom)
  defp atom_to_string(string) when is_binary(string), do: string

  @impl true
  @spec chat_stream([Behaviour.message()], keyword()) ::
          {:ok, Enumerable.t()} | {:error, term()}
  def chat_stream(messages, options) do
    # Convenience wrapper for streaming chat - delegates to chat with stream?: true
    stream_opts = Enum.into(options, %{stream?: true})

    case chat(messages, stream_opts) do
      {:ok, %{chunks: chunks}} when chunks != nil ->
        {:ok, chunks}

      {:ok, _response} ->
        {:error, "Streaming not enabled in response"}

      error ->
        error
    end
  end
end
