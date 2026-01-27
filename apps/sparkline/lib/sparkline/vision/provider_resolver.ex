defmodule Sparkline.Vision.ProviderResolver do
  @moduledoc """
  SECURITY ENFORCEMENT: Anthropic Claude Vision is the ONLY permitted vision provider.

  ZERO-TOLERANCE ENFORCEMENT:
  - OpenAI vision is COMPLETELY DISABLED
  - No fallback mechanisms permitted
  - No auto-selection allowed
  - Mock mode DISABLED in production

  This module enforces Anthropic as the sole vision provider for:
  - Data sovereignty compliance
  - API standardization
  - Security requirements
  """

  require Logger

  @doc """
  Resolve vision provider - ALWAYS returns :anthropic or error.

  ENFORCED BEHAVIOR:
  - ALWAYS returns :anthropic if ANTHROPIC_API_KEY is set
  - NEVER returns :openai (completely disabled)
  - Returns error if Anthropic API key missing

  ## Examples

      # With ANTHROPIC_API_KEY set
      iex> resolve_provider()
      :anthropic

      # Without ANTHROPIC_API_KEY
      iex> resolve_provider()
      {:error, :anthropic_api_key_missing}
  """
  @spec resolve_provider(keyword()) :: :anthropic | {:error, atom()}
  def resolve_provider(_opts \\ []) do
    # ENFORCEMENT: Only check for Anthropic API key
    # Ignore all options - no provider switching allowed
    if has_anthropic_key?() do
      Logger.info("Vision Provider: Anthropic Claude (enforced)")
      :anthropic
    else
      Logger.error("VISION ENFORCEMENT: Anthropic API key required - no alternatives permitted")
      {:error, :anthropic_api_key_missing}
    end
  end

  @doc """
  Check if runtime fallback is enabled.
  ENFORCEMENT: Always returns false - no fallback permitted.
  """
  @spec fallback_enabled?() :: false
  def fallback_enabled? do
    # ENFORCEMENT: Fallback is NEVER enabled
    false
  end

  @doc """
  Check if strict mode is enabled.
  ENFORCEMENT: Always returns true - strict mode permanently enforced.
  """
  @spec strict_mode?() :: true
  def strict_mode? do
    # ENFORCEMENT: Always in strict mode - no mock, no alternatives
    true
  end

  @doc """
  Get available providers.
  ENFORCEMENT: Only Anthropic is ever available.
  """
  @spec available_providers() :: [:anthropic] | []
  def available_providers do
    if has_anthropic_key?() do
      [:anthropic]
    else
      []
    end
  end

  @doc """
  Get provider configuration.
  ENFORCEMENT: Only Anthropic configuration is valid.
  """
  @spec get_provider_config(atom()) :: map() | {:error, :provider_disabled}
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
    # ENFORCEMENT: OpenAI is completely disabled
    Logger.error(
      "SECURITY VIOLATION: Attempted to access OpenAI provider configuration - BLOCKED"
    )

    {:error, :provider_disabled}
  end

  def get_provider_config(:mock) do
    # ENFORCEMENT: Mock provider is disabled
    Logger.error("SECURITY VIOLATION: Attempted to access mock provider configuration - BLOCKED")
    {:error, :provider_disabled}
  end

  def get_provider_config(provider) do
    # ENFORCEMENT: Unknown providers are blocked
    Logger.error(
      "SECURITY VIOLATION: Attempted to access unknown provider #{inspect(provider)} - BLOCKED"
    )

    {:error, :provider_disabled}
  end

  # Private functions

  defp has_anthropic_key? do
    key = get_anthropic_key()
    key != nil and key != ""
  end

  defp get_anthropic_key do
    System.get_env("ANTHROPIC_API_KEY") || Application.get_env(:sparkline, :anthropic_api_key)
  end
end
