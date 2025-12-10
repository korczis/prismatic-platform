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
  Execute a prompt using the specified provider (backwards compatibility).
  """
  @spec run(provider(), prompt(), options()) :: result()
  def run(provider, prompt, opts \\ [])

  def run(:claude, prompt, opts) do
    model = Keyword.get(opts, :model, "claude-3-5-sonnet-20241022")
    Prismatic.LLM.Clients.Claude.run(model, prompt, opts)
  end

  def run(:openrouter, prompt, opts) do
    model = Keyword.get(opts, :model, "anthropic/claude-3.5-sonnet")
    Prismatic.LLM.Clients.OpenRouter.run(model, prompt, opts)
  end

  def run(:openai, prompt, opts) do
    model = Keyword.get(opts, :model, "gpt-4o")
    Prismatic.LLM.Clients.OpenAI.run(model, prompt, opts)
  end

  def run(:local, prompt, opts) do
    model = Keyword.get(opts, :model, "llama3.1-8b")
    Prismatic.LLM.Clients.Local.run(model, prompt, opts)
  end

  def run("claude", prompt, opts), do: run(:claude, prompt, opts)
  def run("openrouter", prompt, opts), do: run(:openrouter, prompt, opts)
  def run("openai", prompt, opts), do: run(:openai, prompt, opts)
  def run("local", prompt, opts), do: run(:local, prompt, opts)

  def run(unknown_provider, _prompt, _opts) do
    {:error, {:unknown_provider, unknown_provider}}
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
    provider = Keyword.get(opts, :provider, :claude)

    case run(provider, prompt, opts) do
      {:ok, response, _usage} -> {:ok, response}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  List available providers.
  """
  @spec list_providers() :: [provider()]
  def list_providers do
    [:claude, :openrouter, :openai, :local]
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
  def default_model(:claude), do: "claude-3-5-sonnet-20241022"
  def default_model(:openrouter), do: "anthropic/claude-3.5-sonnet"
  def default_model(:openai), do: "gpt-4o"
  def default_model(:local), do: "llama3.1-8b"
  def default_model(_), do: "unknown"
end
