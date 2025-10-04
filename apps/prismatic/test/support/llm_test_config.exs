defmodule Prismatic.LLMTestConfig do
  @moduledoc """
  Test configuration for LLM providers and fallback chain.

  Sets up mock providers for testing without requiring real API keys.
  """

  @doc """
  Setup test configuration for LLM fallback chain.

  This should be called in test setup blocks to configure
  mock providers for testing.
  """
  def setup_test_config do
    # Configure fallback chain with mock provider for testing
    Application.put_env(:prismatic, Prismatic.LLM.FallbackChain,
      providers: [
        {Prismatic.LLM.Client.Mock, [priority: 1, timeout: 5_000]}
      ],
      circuit_breaker: [
        failure_threshold: 3,
        timeout: 1_000,
        half_open_requests: 2
      ],
      retry: [
        max_attempts: 2,
        base_backoff: 100,
        max_backoff: 1_000
      ]
    )

    :ok
  end

  @doc """
  Reset test configuration to defaults.
  """
  def reset_test_config do
    Application.delete_env(:prismatic, Prismatic.LLM.FallbackChain)
    :ok
  end

  @doc """
  Get test provider configuration.
  """
  def get_test_providers do
    [
      {Prismatic.LLM.Client.Mock, [priority: 1, timeout: 5_000]}
    ]
  end

  @doc """
  Setup integration test configuration with real providers.

  Only used when running integration tests with feature flag.
  Requires environment variables:
  - ANTHROPIC_API_KEY
  - OPENAI_API_KEY
  """
  def setup_integration_config do
    providers =
      []
      |> maybe_add_provider(:openai, System.get_env("OPENAI_API_KEY"))
      |> maybe_add_provider(:anthropic, System.get_env("ANTHROPIC_API_KEY"))
      |> maybe_add_provider(:ollama, System.get_env("OLLAMA_BASE_URL"))
      |> maybe_add_provider(:lmstudio, System.get_env("LMSTUDIO_BASE_URL"))

    if providers == [] do
      # Fall back to mock if no providers configured
      setup_test_config()
    else
      Application.put_env(:prismatic, Prismatic.LLM.FallbackChain,
        providers: providers,
        circuit_breaker: [
          failure_threshold: 5,
          timeout: 30_000,
          half_open_requests: 3
        ],
        retry: [
          max_attempts: 3,
          base_backoff: 1_000,
          max_backoff: 10_000
        ]
      )

      :ok
    end
  end

  defp maybe_add_provider(providers, :openai, api_key) when is_binary(api_key) do
    providers ++
      [
        {Prismatic.LLM.Client.OpenAI,
         [priority: 1, timeout: 30_000, api_key: api_key]}
      ]
  end

  defp maybe_add_provider(providers, :anthropic, api_key) when is_binary(api_key) do
    providers ++
      [
        {Prismatic.LLM.Client.Anthropic,
         [priority: 2, timeout: 30_000, api_key: api_key]}
      ]
  end

  defp maybe_add_provider(providers, :ollama, base_url) when is_binary(base_url) do
    providers ++
      [
        {Prismatic.LLM.Client.Ollama,
         [priority: 3, timeout: 60_000, base_url: base_url]}
      ]
  end

  defp maybe_add_provider(providers, :lmstudio, base_url) when is_binary(base_url) do
    providers ++
      [
        {Prismatic.LLM.Client.LMStudio,
         [priority: 4, timeout: 60_000, base_url: base_url]}
      ]
  end

  defp maybe_add_provider(providers, _type, _nil), do: providers
end
