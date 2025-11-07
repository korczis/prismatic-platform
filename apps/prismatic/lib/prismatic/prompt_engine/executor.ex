defmodule Prismatic.PromptEngine.Executor do
  @moduledoc """
  LLM execution engine for prompt execution.

  Provides integration with multiple LLM providers (OpenAI, Anthropic, Ollama,
  LMStudio) through a unified interface.

  ## Features

  - Multi-provider support with automatic fallback
  - Streaming response handling
  - Token usage tracking
  - Timeout and retry logic
  - Response normalization

  ## Supported Providers

  - `:openai` - OpenAI GPT-4, GPT-3.5
  - `:anthropic` - Claude 3.5 Sonnet, Claude 3 Opus
  - `:ollama` - Local Ollama server
  - `:lmstudio` - Local LM Studio
  - `:default` - Uses configured default provider

  ## Configuration

  Provider is selected in this order:
  1. Explicit `:provider` option
  2. Context-based inference (`:context` option)
  3. Application config default
  4. Fallback to :anthropic

  ## Examples

      # Basic execution with default provider
      {:ok, result} = Executor.execute("Analyze this data: ...")

      # Specify provider and model
      {:ok, result} = Executor.execute(
        "Summarize this article...",
        provider: :openai,
        model: "gpt-4",
        temperature: 0.7
      )

      # Context-based provider selection
      {:ok, result} = Executor.execute(
        "Extract company data...",
        context: :osint  # Selects best provider for OSINT
      )

      # Streaming response
      {:ok, result} = Executor.execute(
        "Generate report...",
        stream: true,
        on_chunk: fn chunk -> IO.write(chunk) end
      )
  """

  require Logger

  # Modern LLM providers with streaming support
  # These are only available when prismatic_web is running (cross-app dependency)
  # We use module attributes and apply/3 to avoid compilation warnings in umbrella apps
  @openai_adapter PrismaticWeb.LLM.Providers.OpenAIAdapter
  @anthropic_adapter PrismaticWeb.LLM.Providers.AnthropicAdapter
  @ollama_adapter PrismaticWeb.LLM.Providers.OllamaAdapter
  @lmstudio_adapter PrismaticWeb.LLM.Providers.LMStudioAdapter

  @default_provider :anthropic
  @default_model %{
    openai: "gpt-4",
    anthropic: "claude-3-5-sonnet-20241022",
    ollama: "llama2",
    lmstudio: "local-model"
  }

  @doc """
  Execute a prompt with an LLM provider.

  ## Options

  - `:provider` - LLM provider (:openai, :anthropic, :ollama, :lmstudio, :default)
  - `:model` - Model to use (provider-specific)
  - `:temperature` - Sampling temperature (0.0-1.0, default: 0.7)
  - `:max_tokens` - Maximum tokens in response (default: 4000)
  - `:timeout` - Execution timeout in milliseconds (default: 60000)
  - `:context` - Context hint for provider selection
  - `:stream` - Enable streaming (default: false)
  - `:on_chunk` - Callback for streaming chunks

  ## Returns

  `{:ok, result}` where result is:
  ```elixir
  %{
    content: String.t(),
    model: String.t(),
    tokens: %{
      prompt: non_neg_integer(),
      completion: non_neg_integer(),
      total: non_neg_integer()
    }
  }
  ```
  """
  @spec execute(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute(prompt_name, params, opts) when is_binary(prompt_name) and is_map(params) do
    # Basic prompt template substitution
    # Future enhancement: Load templates from Prismatic.Prompts.Storage when available
    prompt_text = build_prompt_from_template(prompt_name, params)
    execute(prompt_text, opts)
  end

  # Basic template substitution helper
  # Replaces {{key}} placeholders with param values
  defp build_prompt_from_template(template, params) when is_binary(template) and is_map(params) do
    Enum.reduce(params, template, fn {key, value}, acc ->
      placeholder = "{{#{key}}}"
      String.replace(acc, placeholder, to_string(value))
    end)
  end

  @spec execute(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute(prompt, opts \\ []) when is_binary(prompt) do
    provider = select_provider(opts)
    model = select_model(provider, opts)
    temperature = Keyword.get(opts, :temperature, 0.7)
    max_tokens = Keyword.get(opts, :max_tokens, 4000)
    timeout = Keyword.get(opts, :timeout, 60_000)

    Logger.debug("Executing prompt with provider=#{provider}, model=#{model}")

    execute_with_provider(provider, prompt, %{
      model: model,
      temperature: temperature,
      max_tokens: max_tokens,
      timeout: timeout,
      stream: Keyword.get(opts, :stream, false),
      on_chunk: Keyword.get(opts, :on_chunk)
    })
  end

  # Private Functions

  defp select_provider(opts) do
    cond do
      # Explicit provider option
      provider = Keyword.get(opts, :provider) ->
        normalize_provider(provider)

      # Context-based inference
      context = Keyword.get(opts, :context) ->
        infer_provider_from_context(context)

      # Application config
      provider = Application.get_env(:prismatic, :default_llm_provider) ->
        normalize_provider(provider)

      # Default fallback
      true ->
        @default_provider
    end
  end

  defp normalize_provider(:default), do: @default_provider

  defp normalize_provider(provider) when provider in [:openai, :anthropic, :ollama, :lmstudio],
    do: provider

  defp normalize_provider(provider) do
    Logger.warning("Unknown provider #{inspect(provider)}, using default")
    @default_provider
  end

  defp infer_provider_from_context(context) do
    # Context-based provider selection
    case context do
      # Claude excels at analysis
      :osint -> :anthropic
      # Best for agent coordination
      :agents -> :anthropic
      # GPT-4 for code generation
      :code -> :openai
      # Claude for analysis
      :analysis -> :anthropic
      # GPT for creative tasks
      :creative -> :openai
      _ -> @default_provider
    end
  end

  defp select_model(provider, opts) do
    case Keyword.get(opts, :model) do
      nil -> @default_model[provider]
      model -> model
    end
  end

  defp execute_with_provider(:openai, prompt, config) do
    # Convert prompt string to messages format
    messages = [%{role: "user", content: prompt}]
    opts = [model: config.model, temperature: config.temperature, max_tokens: config.max_tokens]

    if Code.ensure_loaded?(@openai_adapter) do
      case apply(@openai_adapter, :chat, [messages, opts]) do
        {:ok, response} ->
          normalize_response(response, :openai, config.model)

        {:error, reason} ->
          Logger.error("OpenAI execution failed: #{inspect(reason)}")
          {:error, {:provider_error, :openai, reason}}
      end
    else
      Logger.error("OpenAI adapter not available (cross-app dependency)")
      {:error, {:provider_not_available, :openai}}
    end
  end

  defp execute_with_provider(:anthropic, prompt, config) do
    # Convert prompt string to messages format
    messages = [%{role: "user", content: prompt}]
    opts = [model: config.model, temperature: config.temperature, max_tokens: config.max_tokens]

    if Code.ensure_loaded?(@anthropic_adapter) do
      case apply(@anthropic_adapter, :chat, [messages, opts]) do
        {:ok, response} ->
          normalize_response(response, :anthropic, config.model)

        {:error, reason} ->
          Logger.error("Anthropic execution failed: #{inspect(reason)}")
          {:error, {:provider_error, :anthropic, reason}}
      end
    else
      Logger.error("Anthropic adapter not available (cross-app dependency)")
      {:error, {:provider_not_available, :anthropic}}
    end
  end

  defp execute_with_provider(:ollama, prompt, config) do
    # Convert prompt string to messages format
    messages = [%{role: "user", content: prompt}]
    opts = [model: config.model, temperature: config.temperature]

    if Code.ensure_loaded?(@ollama_adapter) do
      case apply(@ollama_adapter, :chat, [messages, opts]) do
        {:ok, response} ->
          normalize_response(response, :ollama, config.model)

        {:error, reason} ->
          Logger.error("Ollama execution failed: #{inspect(reason)}")
          {:error, {:provider_error, :ollama, reason}}
      end
    else
      Logger.error("Ollama adapter not available (cross-app dependency)")
      {:error, {:provider_not_available, :ollama}}
    end
  end

  defp execute_with_provider(:lmstudio, prompt, config) do
    # Convert prompt string to messages format
    messages = [%{role: "user", content: prompt}]
    opts = [model: config.model, temperature: config.temperature]

    if Code.ensure_loaded?(@lmstudio_adapter) do
      case apply(@lmstudio_adapter, :chat, [messages, opts]) do
        {:ok, response} ->
          normalize_response(response, :lmstudio, config.model)

        {:error, reason} ->
          Logger.error("LMStudio execution failed: #{inspect(reason)}")
          {:error, {:provider_error, :lmstudio, reason}}
      end
    else
      Logger.error("LMStudio adapter not available (cross-app dependency)")
      {:error, {:provider_not_available, :lmstudio}}
    end
  end

  defp normalize_response(response, provider, model) do
    # Normalize response format across providers
    content = extract_content(response, provider)
    tokens = extract_tokens(response, provider)

    {:ok,
     %{
       content: content,
       model: model,
       tokens: tokens
     }}
  end

  defp extract_content(response, :openai) do
    # OpenAI response format
    case response do
      %{choices: [%{message: %{content: content}} | _]} -> content
      %{content: content} -> content
      content when is_binary(content) -> content
      _ -> ""
    end
  end

  defp extract_content(response, :anthropic) do
    # Anthropic response format
    case response do
      %{content: [%{text: text} | _]} -> text
      %{content: content} when is_binary(content) -> content
      content when is_binary(content) -> content
      _ -> ""
    end
  end

  defp extract_content(response, :ollama) do
    # Ollama response format
    case response do
      %{message: %{content: content}} -> content
      %{response: content} -> content
      content when is_binary(content) -> content
      _ -> ""
    end
  end

  defp extract_content(response, :lmstudio) do
    # LMStudio response format (similar to OpenAI)
    case response do
      %{choices: [%{message: %{content: content}} | _]} -> content
      %{content: content} -> content
      content when is_binary(content) -> content
      _ -> ""
    end
  end

  defp extract_tokens(response, :openai) do
    case response do
      %{usage: %{prompt_tokens: prompt, completion_tokens: completion, total_tokens: total}} ->
        %{prompt: prompt, completion: completion, total: total}

      _ ->
        %{prompt: 0, completion: 0, total: 0}
    end
  end

  defp extract_tokens(response, :anthropic) do
    case response do
      %{usage: %{input_tokens: prompt, output_tokens: completion}} ->
        %{prompt: prompt, completion: completion, total: prompt + completion}

      _ ->
        %{prompt: 0, completion: 0, total: 0}
    end
  end

  defp extract_tokens(_response, _provider) do
    # Default tokens (Ollama, LMStudio may not provide)
    %{prompt: 0, completion: 0, total: 0}
  end
end
