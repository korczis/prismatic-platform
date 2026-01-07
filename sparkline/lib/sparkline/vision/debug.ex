defmodule Sparkline.Vision.Debug do
  @moduledoc """
  Debug utilities for Vision provider selection.

  Provides runtime introspection of provider selection logic.
  """

  alias Sparkline.Vision.ProviderResolver

  @doc """
  Debug the current provider selection and API key detection.

  Returns comprehensive debug information about provider selection logic.

  ## Example

      iex> Sparkline.Vision.Debug.debug_provider()
      %{
        selected_provider: :anthropic,
        env_vars: %{
          anthropic_api_key: "sk-ant-...",
          vision_provider: nil
        },
        provider_logic: "ANTHROPIC_API_KEY detected",
        available_providers: [:anthropic, :mock]
      }
  """
  @spec debug_provider() :: map()
  def debug_provider do
    # Get environment variables (masked for security)
    anthropic_key = System.get_env("ANTHROPIC_API_KEY")
    openai_key = System.get_env("OPENAI_API_KEY")
    vision_provider = System.get_env("VISION_PROVIDER")

    # Get application config
    app_anthropic = Application.get_env(:sparkline, :anthropic_api_key)
    app_openai = Application.get_env(:sparkline, :openai_api_key)

    # Resolve provider
    selected = ProviderResolver.resolve_provider()
    available = ProviderResolver.available_providers()

    # Determine selection logic
    logic =
      determine_selection_logic(
        anthropic_key,
        openai_key,
        vision_provider,
        app_anthropic,
        app_openai
      )

    %{
      selected_provider: selected,
      provider_logic: logic,
      available_providers: available,
      env_vars: %{
        anthropic_api_key: mask_key(anthropic_key),
        openai_api_key: mask_key(openai_key),
        vision_provider: vision_provider || "not set"
      },
      app_config: %{
        anthropic_api_key: mask_key(app_anthropic),
        openai_api_key: mask_key(app_openai)
      },
      runtime_checks: %{
        has_anthropic_from_env: anthropic_key != nil && anthropic_key != "",
        has_openai_from_env: openai_key != nil && openai_key != "",
        has_anthropic_from_config: app_anthropic != nil && app_anthropic != "",
        has_openai_from_config: app_openai != nil && app_openai != ""
      },
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Test provider selection with different configurations.

  Useful for verifying provider selection logic without modifying environment.
  """
  @spec test_provider_selection(keyword()) :: atom()
  def test_provider_selection(opts \\ []) do
    ProviderResolver.resolve_provider(opts)
  end

  @doc """
  Get provider configuration with debug info.
  """
  @spec debug_provider_config(atom()) :: map()
  def debug_provider_config(provider) do
    config = ProviderResolver.get_provider_config(provider)

    Map.merge(config, %{
      has_valid_key: config.has_key && config.api_key != nil && config.api_key != "",
      key_source: determine_key_source(provider, config.api_key)
    })
  end

  # Private functions

  defp mask_key(nil), do: "not set"
  defp mask_key(""), do: "empty string"

  defp mask_key(key) when is_binary(key) do
    len = String.length(key)
    prefix = String.slice(key, 0, 6)
    "#{prefix}...#{len} chars total"
  end

  defp mask_key(_), do: "invalid"

  defp determine_selection_logic(
         anthropic_key,
         openai_key,
         vision_provider,
         app_anthropic,
         app_openai
       ) do
    cond do
      vision_provider == "anthropic" && (anthropic_key || app_anthropic) ->
        "VISION_PROVIDER=anthropic (explicit override)"

      vision_provider == "openai" && (openai_key || app_openai) ->
        "VISION_PROVIDER=openai (explicit override)"

      vision_provider == "mock" ->
        "VISION_PROVIDER=mock (forced mock mode)"

      anthropic_key && anthropic_key != "" ->
        "ANTHROPIC_API_KEY detected in environment"

      app_anthropic && app_anthropic != "" ->
        "anthropic_api_key in application config"

      openai_key && openai_key != "" ->
        "OPENAI_API_KEY detected (fallback)"

      app_openai && app_openai != "" ->
        "openai_api_key in application config (fallback)"

      true ->
        "No API keys configured - using mock mode"
    end
  end

  defp determine_key_source(provider, key) do
    env_key =
      case provider do
        :anthropic -> System.get_env("ANTHROPIC_API_KEY")
        :openai -> System.get_env("OPENAI_API_KEY")
        _ -> nil
      end

    cond do
      env_key && env_key == key -> "environment variable"
      key != nil -> "application config"
      true -> "not configured"
    end
  end
end
