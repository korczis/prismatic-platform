defmodule PrismaticWeb.LLM.Config do
  @moduledoc """
  Configuration validation and helpers for LLM streaming.

  This module provides runtime configuration validation and helper functions
  for the LLM streaming system.
  """

  require Logger

  @doc """
  Validates the LLM streaming configuration at application startup.

  Raises an error if configuration is invalid, otherwise returns :ok.

  ## Configuration Keys

  - `:streaming_enabled` - Boolean flag to enable/disable streaming (default: true)
  - `:streaming_timeout` - Timeout in milliseconds for streaming operations (default: 60000)
  - `:max_retries` - Maximum number of retry attempts (default: 3)
  - `:default_provider` - Default provider to use if not specified (default: "openai")

  ## Examples

      # In application.ex or config files
      PrismaticWeb.LLM.Config.validate_streaming_config!()
  """
  def validate_streaming_config! do
    config = Application.get_env(:prismatic_web, :llm, [])

    # Validate streaming_enabled
    streaming_enabled = Keyword.get(config, :streaming_enabled, true)

    if !is_boolean(streaming_enabled) do
      raise ArgumentError, "LLM :streaming_enabled must be a boolean, got: #{inspect(streaming_enabled)}"
    end

    # Validate streaming_timeout
    streaming_timeout = Keyword.get(config, :streaming_timeout, 60_000)

    if !(is_integer(streaming_timeout) and streaming_timeout > 0) do
      raise ArgumentError,
            "LLM :streaming_timeout must be a positive integer (milliseconds), got: #{inspect(streaming_timeout)}"
    end

    # Validate max_retries
    max_retries = Keyword.get(config, :max_retries, 3)

    if !(is_integer(max_retries) and max_retries >= 0) do
      raise ArgumentError, "LLM :max_retries must be a non-negative integer, got: #{inspect(max_retries)}"
    end

    # Validate default_provider
    default_provider = Keyword.get(config, :default_provider, "openai")
    valid_providers = ["openai", "anthropic", "ollama", "lmstudio"]

    if default_provider not in valid_providers do
      raise ArgumentError,
            "LLM :default_provider must be one of #{inspect(valid_providers)}, got: #{inspect(default_provider)}"
    end

    Logger.info("LLM streaming configuration validated successfully")
    :ok
  end

  @doc """
  Returns whether streaming is enabled in the configuration.

  ## Examples

      iex> PrismaticWeb.LLM.Config.streaming_enabled?()
      true
  """
  def streaming_enabled? do
    :prismatic_web
    |> Application.get_env(:llm, [])
    |> Keyword.get(:streaming_enabled, true)
  end

  @doc """
  Returns the configured streaming timeout in milliseconds.

  ## Examples

      iex> PrismaticWeb.LLM.Config.streaming_timeout()
      60000
  """
  @spec streaming_timeout() :: term()
  def streaming_timeout do
    :prismatic_web
    |> Application.get_env(:llm, [])
    |> Keyword.get(:streaming_timeout, 60_000)
  end

  @doc """
  Returns the configured maximum number of retries.

  ## Examples

      iex> PrismaticWeb.LLM.Config.max_retries()
      3
  """
  @spec max_retries() :: term()
  def max_retries do
    :prismatic_web
    |> Application.get_env(:llm, [])
    |> Keyword.get(:max_retries, 3)
  end

  @doc """
  Returns the configured default provider.

  ## Examples

      iex> PrismaticWeb.LLM.Config.default_provider()
      "openai"
  """
  @spec default_provider() :: term()
  def default_provider do
    :prismatic_web
    |> Application.get_env(:llm, [])
    |> Keyword.get(:default_provider, "openai")
  end
end
