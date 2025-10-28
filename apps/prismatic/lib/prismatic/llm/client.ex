defmodule Prismatic.LLM.Client do
  @moduledoc """
  Unified LLM client dispatcher and behavior definition.

  Provides a single interface for all LLM providers with consistent
  API signatures and error handling.
  """

  @callback run(model :: String.t(), prompt :: String.t(), opts :: keyword()) ::
              {:ok, String.t(), map()} | {:error, term()}

  @type provider :: :claude | :openrouter | :local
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

  def run(:local, prompt, opts) do
    model = Keyword.get(opts, :model, "llama3.1-8b")
    Prismatic.LLM.Clients.Local.run(model, prompt, opts)
  end

  def run("claude", prompt, opts), do: run(:claude, prompt, opts)
  def run("openrouter", prompt, opts), do: run(:openrouter, prompt, opts)
  def run("local", prompt, opts), do: run(:local, prompt, opts)

  def run(unknown_provider, _prompt, _opts) do
    {:error, {:unknown_provider, unknown_provider}}
  end

  @doc """
  List available providers.
  """
  @spec list_providers() :: [provider()]
  def list_providers() do
    [:claude, :openrouter, :local]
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
  def default_model(:local), do: "llama3.1-8b"
  def default_model(_), do: "unknown"
end
