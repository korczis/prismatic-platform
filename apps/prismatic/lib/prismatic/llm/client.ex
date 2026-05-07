defmodule Prismatic.LLM.Client do
  @moduledoc """
  Minimální kontrakt LLM klienta.

  Definuje jednotné rozhraní pro všechny LLM klienty v Prismatic platformě.
  Všichni klienti musí implementovat tento behavior pro kompatibilitu s
  durable queue systémem.
  """

  @doc """
  Vykonej LLM požadavek a vrať odpověď.

  ## Parametry
    - prompt: Mapa s klíči :prompt (povinný), :context (volitelný)
    - opts: Mapa s možnostmi (:timeout, :model, :temperature, atd.)

  ## Návratové hodnoty
    - {:ok, result} kde result je mapa s :response a volitelně :metadata
    - {:error, reason} při chybě

  ## Příklady
      iex> MyClient.execute(%{prompt: "Ahoj"}, %{})
      {:ok, %{response: "Ahoj, jak se máš?"}}

      iex> MyClient.execute(%{prompt: ""}, %{})
      {:error, :invalid_prompt}
  """
  @callback execute(prompt :: map(), opts :: map()) ::
              {:ok, result :: map()} | {:error, reason :: term()}

  # Backwards compatibility - keep existing run interface
  @callback run(model :: String.t(), prompt :: String.t(), opts :: keyword()) ::
              {:ok, String.t(), map()} | {:error, term()}

  @optional_callbacks execute: 2

  @type provider :: :claude | :openrouter | :openai | :local
  @type model :: String.t()
  @type prompt :: String.t()
  @type options :: keyword()
  @type usage :: %{
          input_tokens: non_neg_integer(),
          output_tokens: non_neg_integer(),
          total_tokens: non_neg_integer()
        }
  @type result :: {:ok, String.t(), usage()} | {:error, term()}

  @doc """
  Execute a prompt using the specified provider.

  When `use_router: true` is passed in opts (or `LLM_USE_ROUTER=true` is set),
  routes through the unified `Prismatic.LLM.ProviderBehaviour` abstraction layer.
  Otherwise falls back to the legacy direct-call path for backward compatibility.
  """
  @spec run(provider(), prompt(), options()) :: result()
  def run(provider, prompt, opts \\ [])

  def run(provider, prompt, opts) when is_binary(provider) do
    case provider do
      "claude" -> run(:claude, prompt, opts)
      "openrouter" -> run(:openrouter, prompt, opts)
      "openai" -> run(:openai, prompt, opts)
      "local" -> run(:local, prompt, opts)
      "ollama" -> run(:ollama, prompt, opts)
      "llm_cpp" -> run(:llm_cpp, prompt, opts)
      "lm_studio" -> run(:lm_studio, prompt, opts)
      other -> {:error, {:unknown_provider, other}}
    end
  end

  def run(provider, prompt, opts) when is_atom(provider) do
    if use_router?(opts) do
      run_routed(provider, prompt, opts)
    else
      run_legacy(provider, prompt, opts)
    end
  end

  @doc """
  Execute through the unified LLM abstraction layer with provider routing.

  This is the new execution path that routes through `Prismatic.LLM.ProviderBehaviour.execute/2`,
  supporting local-first routing, capability matching, and unified telemetry.
  """
  @spec run_routed(atom(), prompt(), options()) :: result()
  def run_routed(provider, prompt, opts \\ []) do
    alias Prismatic.LLM.{Health, ProviderBehaviour, Request}

    task_profile = Keyword.get(opts, :task_profile)
    model = Keyword.get(opts, :model)

    request =
      Request.new(:chat, prompt,
        model: model,
        provider: provider,
        task_profile: task_profile,
        system: Keyword.get(opts, :system),
        temperature: Keyword.get(opts, :temperature),
        max_tokens: Keyword.get(opts, :max_tokens),
        timeout: Keyword.get(opts, :timeout)
      )

    # Resolve provider module
    provider_id =
      case provider do
        :claude -> :anthropic
        :openrouter -> :openai
        other -> other
      end

    case Health.provider_module(provider_id) do
      {:ok, module} ->
        case ProviderBehaviour.execute(module, request) do
          {:ok, response} ->
            usage = response.usage || %{input_tokens: 0, output_tokens: 0, total_tokens: 0}
            {:ok, response.content || "", usage}

          {:error, response} ->
            {:error, if(response.error, do: response.error.code, else: :provider_error)}
        end

      {:error, :unknown_provider} ->
        {:error, {:unknown_provider, provider}}
    end
  end

  # Legacy direct-call path for backward compatibility
  defp run_legacy(:claude, prompt, opts) do
    model = Keyword.get(opts, :model, "claude-3-5-sonnet-20241022")
    Prismatic.LLM.Clients.Claude.run(model, prompt, opts)
  end

  defp run_legacy(:openrouter, prompt, opts) do
    model = Keyword.get(opts, :model, "anthropic/claude-3.5-sonnet")
    Prismatic.LLM.Clients.OpenRouter.run(model, prompt, opts)
  end

  defp run_legacy(:openai, prompt, opts) do
    model = Keyword.get(opts, :model, "gpt-4o")
    Prismatic.LLM.Clients.OpenAI.run(model, prompt, opts)
  end

  defp run_legacy(:local, prompt, opts) do
    model = Keyword.get(opts, :model, "llama3.1-8b")
    Prismatic.LLM.Clients.Local.run(model, prompt, opts)
  end

  defp run_legacy(:ollama, prompt, opts) do
    run_routed(:ollama, prompt, opts)
  end

  defp run_legacy(:llm_cpp, prompt, opts) do
    run_routed(:llm_cpp, prompt, opts)
  end

  defp run_legacy(:lm_studio, prompt, opts) do
    run_routed(:lm_studio, prompt, opts)
  end

  defp run_legacy(unknown, _prompt, _opts) do
    {:error, {:unknown_provider, unknown}}
  end

  defp use_router?(opts) do
    Keyword.get(opts, :use_router, System.get_env("LLM_USE_ROUTER") == "true")
  end

  @doc """
  Chat interface for LLM requests (compatibility wrapper).

  This is a convenience wrapper that maps to the `run/3` function.
  Used by components like the Issues.Extractor for LLM-based extraction.

  ## Parameters

  - `prompt` - The prompt string
  - `context` - Context map (currently unused, for future expansion)
  - `opts` - Options including `:provider`

  ## Returns

  - `{:ok, response}` - The LLM response string
  - `{:error, reason}` - On failure
  """
  @spec chat(prompt(), map(), options()) :: {:ok, String.t()} | {:error, term()}
  def chat(prompt, _context \\ %{}, opts \\ []) do
    provider = Keyword.get(opts, :provider, default_chat_provider())

    case run(provider, prompt, opts) do
      {:ok, response, _usage} -> {:ok, response}
      {:error, reason} -> {:error, reason}
    end
  end

  defp default_chat_provider do
    config = Prismatic.LLM.Config.load()
    config.default_provider
  end

  @doc """
  List available providers.
  """
  @spec list_providers() :: [provider()]
  def list_providers do
    [:claude, :openrouter, :openai, :local, :ollama, :llm_cpp, :lm_studio]
  end

  @doc """
  Check if a provider is available.
  """
  @spec provider_available?(provider()) :: boolean()
  def provider_available?(provider) do
    provider in list_providers()
  end

  @doc """
  Get default model for a provider.
  """
  @spec default_model(provider()) :: model()
  def default_model(:claude), do: "claude-sonnet-4-20250514"
  def default_model(:openrouter), do: "anthropic/claude-3.5-sonnet"
  def default_model(:openai), do: "gpt-4o"
  def default_model(:local), do: "llama3.1-8b"
  def default_model(:ollama), do: "qwen3:8b"
  def default_model(:llm_cpp), do: "default"
  def default_model(:lm_studio), do: "default"
  def default_model(_), do: "unknown"
end
