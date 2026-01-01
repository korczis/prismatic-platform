defmodule Sparkline.Vision.ProviderResolver do
  @moduledoc """
  Strategic provider resolution with Anthropic as default vision provider.

  Resolution logic (strict priority order):
  1. VISION_PROVIDER env var (explicit override)
  2. ANTHROPIC_API_KEY present → :anthropic (DEFAULT)
  3. OPENAI_API_KEY present → :openai (fallback only)
  4. No API keys → :mock mode

  Runtime fallback only enabled with VISION_FALLBACK_ENABLED=true
  """

  require Logger

  @doc """
  Resolve which vision provider to use based on configuration.

  Returns atom: :anthropic, :openai, or :mock

  ## Examples

      # With ANTHROPIC_API_KEY set
      iex> resolve_provider()
      :anthropic

      # With VISION_PROVIDER=openai override
      iex> resolve_provider()
      :openai

      # No API keys configured
      iex> resolve_provider()
      :mock
  """
  @spec resolve_provider(keyword()) :: atom()
  def resolve_provider(opts \\ []) do
    # Check for explicit override in options
    if provider = opts[:provider] do
      validate_and_return_provider(provider)
    else
      # Check environment configuration
      resolve_from_environment()
    end
  end

  @doc """
  Check if runtime fallback is enabled.
  """
  @spec fallback_enabled?() :: boolean()
  def fallback_enabled? do
    System.get_env("VISION_FALLBACK_ENABLED") == "true"
  end

  @doc """
  Get available providers based on configured API keys.
  """
  @spec available_providers() :: [atom()]
  def available_providers do
    providers = []

    providers = if has_anthropic_key?() do
      [:anthropic | providers]
    else
      providers
    end

    providers = if has_openai_key?() do
      [:openai | providers]
    else
      providers
    end

    # Always include mock as last resort
    [:mock | providers] |> Enum.reverse()
  end

  @doc """
  Get provider configuration including API keys and limits.
  """
  @spec get_provider_config(atom()) :: map()
  def get_provider_config(:anthropic) do
    %{
      provider: :anthropic,
      api_key: get_anthropic_key(),
      model: System.get_env("ANTHROPIC_VISION_MODEL", "claude-3-haiku-20240307"),
      max_tokens: String.to_integer(System.get_env("ANTHROPIC_MAX_TOKENS", "1024")),
      budget_limit: 0.30,
      has_key: has_anthropic_key?()
    }
  end

  def get_provider_config(:openai) do
    %{
      provider: :openai,
      api_key: get_openai_key(),
      model: System.get_env("OPENAI_VISION_MODEL", "gpt-4-vision-preview"),
      max_tokens: String.to_integer(System.get_env("OPENAI_MAX_TOKENS", "500")),
      budget_limit: 0.30,
      has_key: has_openai_key?()
    }
  end

  def get_provider_config(:mock) do
    %{
      provider: :mock,
      api_key: nil,
      model: "mock-vision",
      max_tokens: 1000,
      budget_limit: 0.0,
      has_key: true
    }
  end

  # Private functions

  defp resolve_from_environment do
    vision_provider = System.get_env("VISION_PROVIDER")

    cond do
      # Explicit provider specified
      vision_provider == "anthropic" ->
        if has_anthropic_key?() do
          Logger.info("Vision Provider: Anthropic (explicit configuration)")
          :anthropic
        else
          Logger.warning("VISION_PROVIDER=anthropic but no ANTHROPIC_API_KEY found, using mock")
          :mock
        end

      vision_provider == "openai" ->
        if has_openai_key?() do
          Logger.info("Vision Provider: OpenAI (explicit configuration)")
          :openai
        else
          Logger.warning("VISION_PROVIDER=openai but no OPENAI_API_KEY found, using mock")
          :mock
        end

      # DEFAULT: Anthropic if key present
      has_anthropic_key?() ->
        Logger.info("Vision Provider: Anthropic (default - API key detected)")
        :anthropic

      # Fallback to OpenAI if available
      has_openai_key?() ->
        Logger.info("Vision Provider: OpenAI (fallback - no Anthropic key)")
        :openai

      # No API keys available
      true ->
        Logger.warning("Vision Provider: Mock mode (no API keys configured)")
        :mock
    end
  end

  defp validate_and_return_provider(provider) when is_atom(provider) do
    if provider in [:anthropic, :openai, :mock] do
      provider
    else
      Logger.warning("Invalid provider #{provider}, defaulting to mock")
      :mock
    end
  end

  defp validate_and_return_provider(provider) when is_binary(provider) do
    validate_and_return_provider(String.to_existing_atom(provider))
  rescue
    ArgumentError ->
      Logger.warning("Unknown provider #{provider}, defaulting to mock")
      :mock
  end

  defp has_anthropic_key? do
    key = get_anthropic_key()
    key != nil and key != ""
  end

  defp has_openai_key? do
    key = get_openai_key()
    key != nil and key != ""
  end

  defp get_anthropic_key do
    System.get_env("ANTHROPIC_API_KEY") || Application.get_env(:sparkline, :anthropic_api_key)
  end

  defp get_openai_key do
    System.get_env("OPENAI_API_KEY") || Application.get_env(:sparkline, :openai_api_key)
  end
end