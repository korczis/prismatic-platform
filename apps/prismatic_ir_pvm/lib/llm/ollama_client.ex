defmodule LLM.OllamaClient do
  @moduledoc """
  Ollama-specific LLM client with optimized defaults and features.

  Ollama is a local LLM runtime that makes it easy to run models like:
  - Llama 3.1 (Meta's latest)
  - Mixtral (Mistral AI's mixture of experts)
  - CodeLlama (specialized for code generation)
  - Mistral (fast and efficient)
  - And many more...

  ## Setup

  1. Install Ollama: https://ollama.ai/download
  2. Pull a model: `ollama pull llama3.1`
  3. Verify it's running: `ollama list`

  ## Configuration

  Configure via application config:

      config :prismatic_ir_pvm, :llm,
        ollama_endpoint: "http://localhost:11434/v1/chat/completions",
        ollama_model: "llama3.1",
        ollama_timeout: 120_000

  Or pass options directly:

      OllamaClient.generate(prompt, model: "mixtral")

  ## Recommended Models

  **For IR Generation (Best Quality)**:
  - `llama3.1:70b` - Best quality, requires 48GB+ RAM
  - `llama3.1` (8b) - Good quality, 8GB RAM
  - `mixtral` - Great quality, 26GB RAM

  **For Fast Prototyping**:
  - `llama3.1` - Good balance
  - `mistral` - Fast, 4GB RAM
  - `phi3` - Very fast, 2.3GB RAM

  **For Code Generation**:
  - `codellama:34b` - Best for code
  - `codellama` (7b) - Fast code generation

  ## Example

      # Basic usage
      OllamaClient.generate("Explain recursion in simple terms")

      # Specify model
      OllamaClient.generate("Write a sorting algorithm", model: "codellama")

      # Custom endpoint (e.g., remote Ollama server)
      OllamaClient.generate(prompt,
        endpoint: "http://192.168.1.100:11434/v1/chat/completions",
        model: "llama3.1:70b"
      )

  ## Quality vs Cloud LLMs

  **Llama 3.1 70B**: Comparable to GPT-4 for many tasks
  **Mixtral**: Similar to GPT-3.5 Turbo
  **Llama 3.1 8B**: Good for most tasks, faster than cloud APIs
  **Smaller models**: May produce less consistent IR, use for prototyping

  ## Hardware Requirements

  - **8B models**: 8GB RAM minimum
  - **13B models**: 16GB RAM minimum
  - **34B models**: 32GB RAM minimum
  - **70B models**: 48GB RAM minimum (64GB recommended)

  Apple Silicon Macs (M1/M2/M3) can run these efficiently due to unified memory.
  """

  require Logger
  alias LLM.LocalClient

  @behaviour LLM.ClientBehaviour

  @type generation_result :: {:ok, String.t()} | {:error, String.t()}

  @default_endpoint "http://localhost:11434/v1/chat/completions"
  @default_model "llama3.1"
  @default_timeout 120_000

  @doc """
  List of recommended models for different use cases.
  """
  @spec recommended_models() :: map()
  def recommended_models do
    %{
      best_quality: ["llama3.1:70b", "mixtral"],
      balanced: ["llama3.1", "mistral"],
      fast: ["phi3", "mistral"],
      code: ["codellama:34b", "codellama"]
    }
  end

  @impl true
  @spec generate(String.t(), keyword()) :: generation_result()
  @doc """
  Executes generate.

    iex> LLM.OllamaClient.generate(arg_1, arg_1)
    result

    iex> LLM.OllamaClient.generate(arg_2, arg_2)
    result

    iex> LLM.OllamaClient.generate(arg_3, arg_3)
    result
  """
  def generate(prompt, opts \\ []) do
    # Merge Ollama-specific defaults with provided options
    ollama_opts =
      [
        endpoint: get_endpoint(opts),
        model: get_model(opts),
        timeout: get_timeout(opts)
      ]
      |> Keyword.merge(opts)

    Logger.info("Ollama request: model=#{Keyword.get(ollama_opts, :model)}")

    LocalClient.generate(prompt, ollama_opts)
  end

  @doc """
  Test connection to Ollama server.

  Returns :ok if Ollama is running and responding,
  or {:error, reason} otherwise.
  """
  @spec test_connection(keyword()) :: :ok | {:error, String.t()}
  @doc """
  Executes test connection.

    iex> LLM.OllamaClient.test_connection(arg_1)
    result

    iex> LLM.OllamaClient.test_connection(arg_2)
    result

    iex> LLM.OllamaClient.test_connection(arg_3)
    result
  """
  def test_connection(opts \\ []) do
    ollama_opts =
      [
        endpoint: get_endpoint(opts),
        model: get_model(opts),
        timeout: get_timeout(opts)
      ]
      |> Keyword.merge(opts)

    Logger.info("Testing Ollama connection: #{Keyword.get(ollama_opts, :endpoint)}")

    case LocalClient.test_connection(ollama_opts) do
      :ok ->
        Logger.info("Ollama connection successful")
        :ok

      {:error, reason} ->
        Logger.error("Ollama connection failed: #{reason}")

        {:error,
         """
         Ollama connection failed: #{reason}

         Troubleshooting:
         1. Is Ollama installed? Download from https://ollama.ai
         2. Is Ollama running? Check with: ollama list
         3. Is the model pulled? Run: ollama pull #{Keyword.get(ollama_opts, :model)}
         4. Is the endpoint correct? Currently: #{Keyword.get(ollama_opts, :endpoint)}
         """}
    end
  end

  @doc """
  Check if a specific model is available locally.

  Note: This uses the Ollama-specific API, not OpenAI-compatible endpoint.
  """
  @spec model_available?(String.t(), keyword()) :: boolean()
  def model_available?(model_name, opts \\ []) do
    endpoint = get_base_endpoint(opts)
    models_endpoint = "#{endpoint}/api/tags"

    case Req.get(models_endpoint) do
      {:ok, %{status: 200, body: %{"models" => models}}} when is_list(models) ->
        Enum.any?(models, fn model ->
          model_name_val = Map.get(model, "name")
          model_name_val == model_name or String.starts_with?(model_name_val || "", model_name <> ":")
        end)

      _ ->
        false
    end
  end

  @doc """
  List all locally available Ollama models.

  Returns {:ok, models} or {:error, reason}.
  """
  @spec list_models(keyword()) :: {:ok, list(map())} | {:error, String.t()}
  @doc """
  Lists models.

    iex> LLM.OllamaClient.list_models(arg_1)
    [...]

    iex> LLM.OllamaClient.list_models(arg_2)
    [...]

    iex> LLM.OllamaClient.list_models(arg_3)
    [...]
  """
  def list_models(opts \\ []) do
    endpoint = get_base_endpoint(opts)
    models_endpoint = "#{endpoint}/api/tags"

    case Req.get(models_endpoint) do
      {:ok, %{status: 200, body: %{"models" => models}}} when is_list(models) ->
        model_info =
          Enum.map(models, fn model ->
            %{
              name: Map.get(model, "name"),
              size: format_size(Map.get(model, "size")),
              modified: Map.get(model, "modified_at")
            }
          end)

        {:ok, model_info}

      {:ok, %{status: status}} ->
        {:error, "Ollama API returned HTTP #{status}"}

      {:error, reason} ->
        {:error, "Failed to list models: #{inspect(reason)}"}
    end
  end

  @doc """
  Pull a model from Ollama registry.

  Note: This is a synchronous operation that may take several minutes
  for large models. Consider running this in a separate process.

  Returns :ok or {:error, reason}.
  """
  @spec pull_model(String.t(), keyword()) :: :ok | {:error, String.t()}
  @doc """
  Executes pull model.

    iex> LLM.OllamaClient.pull_model("name_1", arg_1)
    result

    iex> LLM.OllamaClient.pull_model("name_2", arg_2)
    result

    iex> LLM.OllamaClient.pull_model("name_3", arg_3)
    result
  """
  def pull_model(model_name, opts \\ []) do
    endpoint = get_base_endpoint(opts)
    pull_endpoint = "#{endpoint}/api/pull"
    timeout = Keyword.get(opts, :timeout, 600_000)

    Logger.info("Pulling Ollama model: #{model_name} (this may take several minutes)")

    body = %{name: model_name, stream: false}

    case Req.post(pull_endpoint, json: body, receive_timeout: timeout) do
      {:ok, %{status: 200}} ->
        Logger.info("Model pulled successfully: #{model_name}")
        :ok

      {:ok, %{status: status, body: error_body}} ->
        {:error, "Failed to pull model (HTTP #{status}): #{inspect(error_body)}"}

      {:error, reason} ->
        {:error, "Failed to pull model: #{inspect(reason)}"}
    end
  end

  # Private functions

  defp get_endpoint(opts) do
    llm_config = Application.get_env(:prismatic_ir_pvm, :llm, [])

    Keyword.get(opts, :endpoint) ||
      Keyword.get(llm_config, :ollama_endpoint) ||
      @default_endpoint
  end

  defp get_model(opts) do
    llm_config = Application.get_env(:prismatic_ir_pvm, :llm, [])

    Keyword.get(opts, :model) ||
      Keyword.get(llm_config, :ollama_model) ||
      @default_model
  end

  defp get_timeout(opts) do
    llm_config = Application.get_env(:prismatic_ir_pvm, :llm, [])

    Keyword.get(opts, :timeout) ||
      Keyword.get(llm_config, :ollama_timeout) ||
      @default_timeout
  end

  defp get_base_endpoint(opts) do
    endpoint = get_endpoint(opts)

    # Remove /v1/chat/completions suffix to get base Ollama endpoint
    endpoint
    |> String.replace(~r{/v1/.*$}, "")
    |> String.trim_trailing("/")
  end

  defp format_size(nil), do: "unknown"

  defp format_size(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 1)}GB"
      bytes >= 1_000_000 -> "#{Float.round(bytes / 1_000_000, 1)}MB"
      true -> "#{Float.round(bytes / 1000, 1)}KB"
    end
  end

  defp format_size(_), do: "unknown"
end
