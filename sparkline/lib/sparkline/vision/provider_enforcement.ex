defmodule Sparkline.Vision.ProviderEnforcement do
  @moduledoc """
  Runtime enforcement module for vision provider security.

  This module provides runtime assertions and guards to ensure
  only Anthropic Claude Vision is used throughout the platform.

  SECURITY CRITICAL: This module prevents unauthorized vision provider usage.
  """

  require Logger

  @enforced_provider :anthropic

  @doc """
  Assert that a provider is Anthropic.
  Raises RuntimeError if not Anthropic.
  """
  @spec assert_provider!(atom()) :: :ok
  def assert_provider!(@enforced_provider), do: :ok

  def assert_provider!(provider) do
    error_msg = "SECURITY VIOLATION: Non-Anthropic provider #{inspect(provider)} detected"
    Logger.error(error_msg)
    raise RuntimeError, message: error_msg
  end

  @doc """
  Guard to check if provider is valid (only Anthropic).
  """
  defguard is_valid_provider(provider) when provider == :anthropic

  @doc """
  Sanitize provider input - always returns :anthropic or error.
  """
  @spec sanitize_provider(any()) :: :anthropic | {:error, :invalid_provider}
  def sanitize_provider(:anthropic), do: :anthropic

  def sanitize_provider(provider) do
    Logger.error("SECURITY: Blocked invalid provider #{inspect(provider)}")
    {:error, :invalid_provider}
  end

  @doc """
  Validate provider configuration at runtime.
  """
  @spec validate_config(map()) :: {:ok, map()} | {:error, :invalid_config}
  def validate_config(%{provider: :anthropic} = config), do: {:ok, config}

  def validate_config(%{provider: provider}) do
    Logger.error("SECURITY: Invalid provider in config: #{inspect(provider)}")
    {:error, :invalid_config}
  end

  def validate_config(config) do
    # No provider specified - add Anthropic
    {:ok, Map.put(config, :provider, :anthropic)}
  end

  @doc """
  Get the enforced provider name for display.
  """
  @spec enforced_provider_name() :: String.t()
  def enforced_provider_name, do: "anthropic"

  @doc """
  Check if system has required Anthropic API key.
  """
  @spec has_required_api_key?() :: boolean()
  def has_required_api_key? do
    key =
      System.get_env("ANTHROPIC_API_KEY") || Application.get_env(:sparkline, :anthropic_api_key)

    key != nil and key != ""
  end

  @doc """
  Log security violation for audit trail.
  """
  @spec log_violation(String.t(), map()) :: :ok
  def log_violation(violation_type, metadata \\ %{}) do
    Logger.error("SECURITY VIOLATION [#{violation_type}]: #{inspect(metadata)}",
      security_event: true,
      violation_type: violation_type,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    )

    :ok
  end
end
