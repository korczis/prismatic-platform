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
  Or {:error, reason} in strict mode when requirements aren't met

  ## Strict Mode (VISION_NO_MOCK=1)

  When VISION_NO_MOCK=1, this function returns an error if:
  - No API key is configured
  - Provider would resolve to :mock
  - Explicit provider is requested but key is missing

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

      # Strict mode with no keys
      iex> System.put_env("VISION_NO_MOCK", "1")
      iex> resolve_provider()
      {:error, :vision_provider_required}
  """
  @spec resolve_provider(keyword()) :: atom() | {:error, atom()}
  def resolve_provider(opts \\ []) do
    # Check for explicit override in options
    if provider = opts[:provider] do
      result = validate_and_return_provider(provider)

      # In strict mode, verify non-mock provider has key
      if strict_mode?() and result == :mock do
        {:error, :vision_provider_required}
      else
        result
      end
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
  Check if strict mode is enabled (no mock fallback).

  When VISION_NO_MOCK=1, the system will fail hard instead of
  falling back to mock provider.
  """
  @spec strict_mode?() :: boolean()
  def strict_mode? do
    # Default to strict mode unless explicitly disabled
    System.get_env("VISION_ALLOW_MOCK") != "1"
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
    is_strict = strict_mode?()

    # Log strict mode at startup
    if is_strict do
      Logger.info("VISION STRICT MODE ENABLED - No mock fallback allowed")
    end

    cond do
      # Explicit provider specified
      vision_provider == "anthropic" ->
        if has_anthropic_key?() do
          Logger.info("Vision Provider: Anthropic (explicit configuration)")
          :anthropic
        else
          if is_strict do
            Logger.error("VISION_PROVIDER=anthropic but no ANTHROPIC_API_KEY found - strict mode prevents fallback")
            {:error, :anthropic_api_key_missing}
          else
            Logger.warning("VISION_PROVIDER=anthropic but no ANTHROPIC_API_KEY found, using mock")
            :mock
          end
        end

      vision_provider == "openai" ->
        if has_openai_key?() do
          Logger.info("Vision Provider: OpenAI (explicit configuration)")
          :openai
        else
          if is_strict do
            Logger.error("VISION_PROVIDER=openai but no OPENAI_API_KEY found - strict mode prevents fallback")
            {:error, :openai_api_key_missing}
          else
            Logger.warning("VISION_PROVIDER=openai but no OPENAI_API_KEY found, using mock")
            :mock
          end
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
        if is_strict do
          Logger.error("No vision API keys configured - strict mode prevents mock fallback")
          {:error, :vision_provider_required}
        else
          Logger.warning("Vision Provider: Mock mode (no API keys configured)")
          :mock
        end
    end
  end

  defp validate_and_return_provider(provider) when is_atom(provider) do
    cond do
      provider == :mock ->
        # In strict mode, :mock is never allowed
        if strict_mode?() do
          Logger.error("Mock provider requested but strict mode prevents it")
          {:error, :vision_provider_required}
        else
          :mock
        end

      provider == :anthropic ->
        # Verify key in strict mode
        if strict_mode?() and not has_anthropic_key?() do
          Logger.error("Anthropic provider requested but no API key - strict mode")
          {:error, :anthropic_api_key_missing}
        else
          provider
        end

      provider == :openai ->
        # Verify key in strict mode
        if strict_mode?() and not has_openai_key?() do
          Logger.error("OpenAI provider requested but no API key - strict mode")
          {:error, :openai_api_key_missing}
        else
          provider
        end

      provider in [:anthropic, :openai] ->
        provider

      true ->
        if strict_mode?() do
          Logger.error("Invalid provider #{provider} - strict mode prevents fallback")
          {:error, :vision_provider_required}
        else
          Logger.warning("Invalid provider #{provider}, defaulting to mock")
          :mock
        end
    end
  end

  defp validate_and_return_provider(provider) when is_binary(provider) do
    validate_and_return_provider(String.to_existing_atom(provider))
  rescue
    ArgumentError ->
      if strict_mode?() do
        Logger.error("Unknown provider #{provider} - strict mode prevents fallback")
        {:error, :vision_provider_required}
      else
        Logger.warning("Unknown provider #{provider}, defaulting to mock")
        :mock
      end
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