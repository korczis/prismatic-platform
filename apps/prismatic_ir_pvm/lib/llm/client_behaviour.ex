defmodule LLM.ClientBehaviour do
  @moduledoc """
  Behaviour for LLM clients.

  Defines the interface that all LLM clients must implement.

  ## Implementing Clients

  - `LLM.MockClient` - Mock client for testing
  - `LLM.ClaudeClient` - Anthropic Claude API
  - `LLM.GPT4Client` - OpenAI GPT-4 API

  ## Usage

      defmodule MyLLMClient do
        @behaviour LLM.ClientBehaviour

        @impl true
        def generate(prompt, opts \\\\ []) do
          # Implementation...
        end
      end
  """

  @type generation_result :: {:ok, String.t()} | {:error, String.t()}

  @doc """
  Generates text from prompt.

  Returns {:ok, generated_text} on success, {:error, reason} on failure.

  ## Options

  - `:max_retries` - Maximum retry attempts
  - `:timeout` - Request timeout in milliseconds
  - Any client-specific options
  """
  @callback generate(prompt :: String.t(), opts :: keyword()) :: generation_result()
end
