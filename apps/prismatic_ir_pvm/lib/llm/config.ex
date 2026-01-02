defmodule LLM.Config do
  @moduledoc """
  Configuration management for LLM clients.

  Handles API keys, endpoints, rate limiting, and client settings.

  ## Configuration

  Set environment variables:

      export ANTHROPIC_API_KEY="sk-ant-..."
      export OPENAI_API_KEY="sk-..."

  Or configure in config/config.exs:

      config :prismatic_ir_pvm, :llm,
        anthropic_api_key: "sk-ant-...",
        openai_api_key: "sk-...",
        default_client: :claude,
        rate_limit: 10,  # requests per minute
        timeout: 60_000,  # 60 seconds
        max_retries: 3,
        retry_delay: 1_000  # 1 second

  ## Usage

      config = LLM.Config.get(:claude)
      api_key = Map.get(config, :api_key)
  """

  @type client_type :: :claude | :gpt4 | :mock
  @type config :: keyword()

  @default_config [
    rate_limit: 10,
    timeout: 60_000,
    max_retries: 3,
    retry_delay: 1_000,
    default_client: :claude
  ]

  @doc """
  Gets configuration for specified LLM client.

  Returns keyword list with client-specific configuration.
  """
  @spec get(client_type()) :: config()
  @doc """
  Executes get.

    iex> LLM.Config.get(:value)
    result

    iex> LLM.Config.get(:value)
    result

    iex> LLM.Config.get(:value)
    result
  """
  def get(:claude) do
    [
      api_key: get_api_key(:anthropic),
      endpoint: "https://api.anthropic.com/v1/messages",
      model: "claude-3-5-sonnet-20241022",
      max_tokens: 4096,
      headers: [
        {"x-api-key", get_api_key(:anthropic)},
        {"anthropic-version", "2023-06-01"},
        {"content-type", "application/json"}
      ]
    ] ++ @default_config
  end

  def get(:gpt4) do
    [
      api_key: get_api_key(:openai),
      endpoint: "https://api.openai.com/v1/chat/completions",
      model: "gpt-4-turbo-preview",
      max_tokens: 4096,
      headers: [
        {"authorization", "Bearer #{get_api_key(:openai)}"},
        {"content-type", "application/json"}
      ]
    ] ++ @default_config
  end

  def get(:mock) do
    [
      endpoint: "mock://localhost",
      model: "mock-model"
    ] ++ @default_config
  end

  @doc """
  Gets API key from environment or application config.

  Priority:
  1. Environment variable (ANTHROPIC_API_KEY / OPENAI_API_KEY)
  2. Application config (:prismatic_ir_pvm, :llm, :*_api_key)
  3. nil (if not configured)
  """
  @spec get_api_key(:anthropic | :openai) :: String.t() | nil
  @doc """
  Gets api key.

    iex> LLM.Config.get_api_key(:value)
    {:ok, result}

    iex> LLM.Config.get_api_key(:value)
    {:ok, result}

    iex> LLM.Config.get_api_key(:value)
    {:ok, result}
  """
  def get_api_key(:anthropic) do
    System.get_env("ANTHROPIC_API_KEY") ||
      Application.get_env(:prismatic_ir_pvm, :llm, [])[:anthropic_api_key]
  end

  def get_api_key(:openai) do
    System.get_env("OPENAI_API_KEY") ||
      Application.get_env(:prismatic_ir_pvm, :llm, [])[:openai_api_key]
  end

  @doc """
  Gets default LLM client type.
  """
  @spec default_client() :: client_type()
  def default_client do
    Application.get_env(:prismatic_ir_pvm, :llm, [])[:default_client] || :claude
  end

  @doc """
  Validates that API key is configured for client.

  Returns :ok if key exists, {:error, reason} otherwise.
  """
  @spec validate_api_key(client_type()) :: :ok | {:error, String.t()}
  @doc """
  Validates api key.

    iex> LLM.Config.validate_api_key(:value)
    {:ok, validated}

    iex> LLM.Config.validate_api_key(:value)
    {:ok, validated}

    iex> LLM.Config.validate_api_key(:value)
    {:ok, validated}
  """
  def validate_api_key(:mock), do: :ok

  def validate_api_key(:claude) do
    case get_api_key(:anthropic) do
      nil ->
        {:error,
         "Anthropic API key not configured. Set ANTHROPIC_API_KEY environment variable."}

      "" ->
        {:error, "Anthropic API key is empty"}

      _key ->
        :ok
    end
  end

  def validate_api_key(:gpt4) do
    case get_api_key(:openai) do
      nil -> {:error, "OpenAI API key not configured. Set OPENAI_API_KEY environment variable."}
      "" -> {:error, "OpenAI API key is empty"}
      _key -> :ok
    end
  end

  @doc """
  Gets rate limit configuration (requests per minute).
  """
  @spec rate_limit() :: pos_integer()
  def rate_limit do
    Application.get_env(:prismatic_ir_pvm, :llm, [])[:rate_limit] || 10
  end

  @doc """
  Gets timeout configuration in milliseconds.
  """
  @spec timeout() :: pos_integer()
  def timeout do
    Application.get_env(:prismatic_ir_pvm, :llm, [])[:timeout] || 60_000
  end

  @doc """
  Gets max retries configuration.
  """
  @spec max_retries() :: non_neg_integer()
  def max_retries do
    Application.get_env(:prismatic_ir_pvm, :llm, [])[:max_retries] || 3
  end

  @doc """
  Gets retry delay configuration in milliseconds.
  """
  @spec retry_delay() :: pos_integer()
  def retry_delay do
    Application.get_env(:prismatic_ir_pvm, :llm, [])[:retry_delay] || 1_000
  end
end
