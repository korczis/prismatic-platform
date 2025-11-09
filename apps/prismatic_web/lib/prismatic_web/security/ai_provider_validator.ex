defmodule PrismaticWeb.Security.AIProviderValidator do
  @moduledoc """
  ARCHER SUPREME SECURITY: AI/LLM Provider Validation Module

  Provides secure AI provider and agent type validation to prevent atom table
  exhaustion attacks from user-controlled AI configuration.

  ## Security Considerations

  AI provider selection is exposed through UI dropdowns and API parameters, making
  it a potential attack vector. This module prevents atom table exhaustion by
  validating against strict whitelists before atom conversion.

  ## Usage

      iex> alias PrismaticWeb.Security.AIProviderValidator
      iex> AIProviderValidator.validate_provider("openai")
      {:ok, :openai}
      iex> AIProviderValidator.validate_agent_type("conversational")
      {:ok, :conversational}

  ## Telemetry

  Security violations are logged and emit telemetry events for monitoring:
  - `[:prismatic_web, :security, :ai_provider_validation]`
  """

  require Logger

  # Valid LLM/AI providers supported by the platform
  @valid_providers [
    # OpenAI family
    "openai",
    "openai_compatible",

    # Anthropic family
    "anthropic",
    "claude",

    # Local LLM servers
    "ollama",
    "lm_studio",
    "llamacpp",

    # Cloud providers
    "azure_openai",
    "google_ai",
    "cohere",

    # Open source models
    "huggingface",
    "replicate",

    # Mock/test providers
    "mock",
    "test"
  ]

  # Valid agent types in the system
  @valid_agent_types [
    # Conversation agents
    "conversational",
    "chat",
    "assistant",

    # Task-specific agents
    "research",
    "analysis",
    "coding",
    "debugging",

    # Specialized agents
    "osint",
    "investigation",
    "due_diligence",
    "financial_analysis",

    # Orchestration agents
    "coordinator",
    "orchestrator",
    "planner",

    # Testing/development
    "mock",
    "test",
    "development"
  ]

  @typedoc "Valid AI provider atoms"
  @type provider ::
          :openai
          | :openai_compatible
          | :anthropic
          | :claude
          | :ollama
          | :lm_studio
          | :llamacpp
          | :azure_openai
          | :google_ai
          | :cohere
          | :huggingface
          | :replicate
          | :mock
          | :test

  @typedoc "Valid agent type atoms"
  @type agent_type ::
          :conversational
          | :chat
          | :assistant
          | :research
          | :analysis
          | :coding
          | :debugging
          | :osint
          | :investigation
          | :due_diligence
          | :financial_analysis
          | :coordinator
          | :orchestrator
          | :planner
          | :mock
          | :test
          | :development

  @doc """
  Validates an AI provider string and safely converts to atom.

  Returns `{:ok, atom}` for valid providers, `{:error, :invalid_provider}` otherwise.

  ## Examples

      iex> AIProviderValidator.validate_provider("openai")
      {:ok, :openai}

      iex> AIProviderValidator.validate_provider("malicious_provider")
      {:error, :invalid_provider}
  """
  @spec validate_provider(String.t()) :: {:ok, provider()} | {:error, :invalid_provider}
  def validate_provider(provider_string) when is_binary(provider_string) do
    if provider_string in @valid_providers do
      # Safe to convert - provider is whitelisted
      # Use String.to_atom/1 for whitelisted values only (bounded atom creation)
      atom = String.to_atom(provider_string)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :ai_provider_validation],
        %{count: 1},
        %{provider: provider_string, result: :valid, type: :provider}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown providers
      Logger.warning(
        "SECURITY: Invalid AI provider validation attempted",
        provider: provider_string,
        valid_providers: @valid_providers,
        type: :provider
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :ai_provider_validation],
        %{count: 1},
        %{provider: provider_string, result: :invalid, severity: :warning, type: :provider}
      )

      {:error, :invalid_provider}
    end
  end

  def validate_provider(_), do: {:error, :invalid_provider}

  @doc """
  Validates an agent type string and safely converts to atom.

  Returns `{:ok, atom}` for valid types, `{:error, :invalid_agent_type}` otherwise.

  ## Examples

      iex> AIProviderValidator.validate_agent_type("conversational")
      {:ok, :conversational}

      iex> AIProviderValidator.validate_agent_type("malicious_type")
      {:error, :invalid_agent_type}
  """
  @spec validate_agent_type(String.t()) :: {:ok, agent_type()} | {:error, :invalid_agent_type}
  def validate_agent_type(type_string) when is_binary(type_string) do
    if type_string in @valid_agent_types do
      # Safe to convert - type is whitelisted
      atom = String.to_atom(type_string)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :ai_provider_validation],
        %{count: 1},
        %{agent_type: type_string, result: :valid, type: :agent_type}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown agent types
      Logger.warning(
        "SECURITY: Invalid agent type validation attempted",
        agent_type: type_string,
        valid_types: @valid_agent_types,
        type: :agent_type
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :ai_provider_validation],
        %{count: 1},
        %{agent_type: type_string, result: :invalid, severity: :warning, type: :agent_type}
      )

      {:error, :invalid_agent_type}
    end
  end

  def validate_agent_type(_), do: {:error, :invalid_agent_type}

  @doc """
  Returns the list of valid AI provider types.
  """
  @spec valid_providers() :: [String.t()]
  def valid_providers, do: @valid_providers

  @doc """
  Returns the list of valid agent types.
  """
  @spec valid_agent_types() :: [String.t()]
  def valid_agent_types, do: @valid_agent_types

  @doc """
  Validates a provider with fallback to default.

  Returns the validated atom for valid providers, or the default atom for invalid ones.
  """
  @spec validate_provider_with_fallback(String.t(), provider()) :: provider()
  def validate_provider_with_fallback(provider_string, default_provider)
      when is_binary(provider_string) and is_atom(default_provider) do
    case validate_provider(provider_string) do
      {:ok, provider_atom} -> provider_atom
      {:error, :invalid_provider} -> default_provider
    end
  end

  def validate_provider_with_fallback(_, default_provider) when is_atom(default_provider), do: default_provider

  @doc """
  Validates an agent type with fallback to default.

  Returns the validated atom for valid types, or the default atom for invalid ones.
  """
  @spec validate_agent_type_with_fallback(String.t(), agent_type()) :: agent_type()
  def validate_agent_type_with_fallback(type_string, default_type)
      when is_binary(type_string) and is_atom(default_type) do
    case validate_agent_type(type_string) do
      {:ok, type_atom} -> type_atom
      {:error, :invalid_agent_type} -> default_type
    end
  end

  def validate_agent_type_with_fallback(_, default_type) when is_atom(default_type), do: default_type
end
