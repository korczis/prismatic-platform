defmodule LLM.LMStudioClient do
  @moduledoc """
  LM Studio-specific LLM client with optimized defaults and features.

  LM Studio is a desktop application for running local LLMs with a user-friendly
  interface for model management, testing, and fine-tuning.

  Supports GGUF format models from Hugging Face, including:
  - Llama 3.1 (Meta's latest)
  - Mistral (fast and efficient)
  - Mixtral (mixture of experts)
  - Phi-3 (Microsoft's small model)
  - CodeLlama (code generation)
  - And thousands more from Hugging Face

  ## Setup

  1. Download LM Studio: https://lmstudio.ai/
  2. Open LM Studio and download a model (Search for "llama-3.1", "mistral", etc.)
  3. Click "Local Server" tab and start the server (default port: 1234)
  4. Verify it's running: http://localhost:1234/v1/models

  ## Configuration

  Configure via application config:

      config :prismatic_ir_pvm, :llm,
        lm_studio_endpoint: "http://localhost:1234/v1/chat/completions",
        lm_studio_model: "llama-3.1-8b-instruct",
        lm_studio_timeout: 120_000

  Or pass options directly:

      LMStudioClient.generate(prompt, model: "mistral-7b-instruct")

  ## Recommended Models (GGUF Format)

  **Best Quality (Requires 16GB+ RAM)**:
  - `llama-3.1-70b-instruct` - GPT-4 level quality
  - `mixtral-8x7b-instruct` - Excellent reasoning
  - `codellama-34b-instruct` - Best for code

  **Balanced (8-16GB RAM)**:
  - `llama-3.1-8b-instruct` - Great quality, fast
  - `mistral-7b-instruct-v0.2` - Very good, efficient
  - `codellama-13b-instruct` - Good for code

  **Fast (4-8GB RAM)**:
  - `phi-3-mini-128k-instruct` - Surprisingly good for size
  - `mistral-7b-instruct` - Fast inference
  - `tinyllama-1.1b` - Fastest, limited quality

  ## Example

      # Basic usage
      LMStudioClient.generate("What is functional programming?")

      # Specify model (must be loaded in LM Studio)
      LMStudioClient.generate("Write a quicksort", model: "codellama-13b-instruct")

      # With options
      LMStudioClient.generate(prompt,
        model: "llama-3.1-8b-instruct",
        temperature: 0.7,
        max_tokens: 2048
      )

  ## Quality vs Cloud LLMs

  **70B+ models**: Comparable to GPT-4
  **30B models**: Similar to GPT-3.5 Turbo
  **7-13B models**: Good for most tasks, faster than APIs
  **<7B models**: Fast prototyping, may need validation

  ## Hardware Requirements

  LM Studio efficiently manages model loading/unloading:
  - **Mini models (1-3B)**: 4GB RAM
  - **Small models (7B)**: 8GB RAM
  - **Medium models (13-34B)**: 16-32GB RAM
  - **Large models (70B+)**: 48GB+ RAM

  Apple Silicon Macs excel at running these models efficiently.

  ## LM Studio Features

  - **Automatic quantization**: Optimize models for your hardware
  - **Model marketplace**: Browse and download from Hugging Face
  - **Built-in testing**: Test prompts before integration
  - **GPU acceleration**: CUDA, Metal, or CPU inference
  - **Model switching**: Load different models without restart
  """

  require Logger
  alias LLM.LocalClient

  @behaviour LLM.ClientBehaviour

  @type generation_result :: {:ok, String.t()} | {:error, String.t()}

  @default_endpoint "http://localhost:1234/v1/chat/completions"
  @default_model "llama-3.1-8b-instruct"
  @default_timeout 120_000

  @doc """
  List of recommended models for different use cases.
  """
  @spec recommended_models() :: map()
  def recommended_models do
    %{
      best_quality: [
        "llama-3.1-70b-instruct",
        "mixtral-8x7b-instruct",
        "codellama-34b-instruct"
      ],
      balanced: [
        "llama-3.1-8b-instruct",
        "mistral-7b-instruct-v0.2",
        "codellama-13b-instruct"
      ],
      fast: [
        "phi-3-mini-128k-instruct",
        "mistral-7b-instruct",
        "tinyllama-1.1b"
      ],
      code: [
        "codellama-34b-instruct",
        "codellama-13b-instruct",
        "deepseek-coder-6.7b-instruct"
      ]
    }
  end

  @impl true
  @spec generate(String.t(), keyword()) :: generation_result()
  @doc """
  Executes generate.

    iex> LLM.LMStudioClient.generate(arg_1, arg_1)
    result

    iex> LLM.LMStudioClient.generate(arg_2, arg_2)
    result

    iex> LLM.LMStudioClient.generate(arg_3, arg_3)
    result
  """
  def generate(prompt, opts \\ []) do
    # Merge LM Studio-specific defaults with provided options
    lm_studio_opts =
      [
        endpoint: get_endpoint(opts),
        model: get_model(opts),
        timeout: get_timeout(opts)
      ]
      |> Keyword.merge(opts)

    Logger.info("LM Studio request: model=#{Keyword.get(lm_studio_opts, :model)}")

    LocalClient.generate(prompt, lm_studio_opts)
  end

  @doc """
  Test connection to LM Studio server.

  Returns :ok if LM Studio is running and responding,
  or {:error, reason} otherwise.
  """
  @spec test_connection(keyword()) :: :ok | {:error, String.t()}
  @doc """
  Executes test connection.

    iex> LLM.LMStudioClient.test_connection(arg_1)
    result

    iex> LLM.LMStudioClient.test_connection(arg_2)
    result

    iex> LLM.LMStudioClient.test_connection(arg_3)
    result
  """
  def test_connection(opts \\ []) do
    lm_studio_opts =
      [
        endpoint: get_endpoint(opts),
        model: get_model(opts),
        timeout: get_timeout(opts)
      ]
      |> Keyword.merge(opts)

    Logger.info("Testing LM Studio connection: #{Keyword.get(lm_studio_opts, :endpoint)}")

    case LocalClient.test_connection(lm_studio_opts) do
      :ok ->
        Logger.info("LM Studio connection successful")
        :ok

      {:error, reason} ->
        Logger.error("LM Studio connection failed: #{reason}")

        {:error,
         """
         LM Studio connection failed: #{reason}

         Troubleshooting:
         1. Is LM Studio installed? Download from https://lmstudio.ai
         2. Is LM Studio running?
         3. Is the local server started? (Click "Local Server" tab in LM Studio)
         4. Is a model loaded? (Load a model in the "Local Server" tab)
         5. Is the endpoint correct? Currently: #{Keyword.get(lm_studio_opts, :endpoint)}
         6. Check the port (default 1234) - may be different in your setup
         """}
    end
  end

  @doc """
  List all loaded models in LM Studio.

  Returns {:ok, models} or {:error, reason}.
  """
  @spec list_models(keyword()) :: {:ok, list(map())} | {:error, String.t()}
  @doc """
  Lists models.

    iex> LLM.LMStudioClient.list_models(arg_1)
    [...]

    iex> LLM.LMStudioClient.list_models(arg_2)
    [...]

    iex> LLM.LMStudioClient.list_models(arg_3)
    [...]
  """
  def list_models(opts \\ []) do
    endpoint = get_base_endpoint(opts)
    models_endpoint = "#{endpoint}/v1/models"

    case Req.get(models_endpoint) do
      {:ok, %{status: 200, body: %{"data" => models}}} when is_list(models) ->
        model_info =
          Enum.map(models, fn model ->
            %{
              id: model["id"],
              type: model["object"],
              created: model["created"]
            }
          end)

        {:ok, model_info}

      {:ok, %{status: status}} ->
        {:error, "LM Studio API returned HTTP #{status}"}

      {:error, reason} ->
        {:error, "Failed to list models: #{inspect(reason)}"}
    end
  end

  @doc """
  Get the currently loaded model in LM Studio.

  Returns {:ok, model_name} or {:error, reason}.
  """
  @spec current_model(keyword()) :: {:ok, String.t()} | {:error, String.t()}
  @doc """
  Executes current model.

    iex> LLM.LMStudioClient.current_model(arg_1)
    result

    iex> LLM.LMStudioClient.current_model(arg_2)
    result

    iex> LLM.LMStudioClient.current_model(arg_3)
    result
  """
  def current_model(opts \\ []) do
    case list_models(opts) do
      {:ok, []} ->
        {:error, "No model loaded in LM Studio"}

      {:ok, [model | _]} ->
        {:ok, model.id}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Check if LM Studio server is running.

  Returns true if server is accessible, false otherwise.
  """
  @spec server_running?(keyword()) :: boolean()
  def server_running?(opts \\ []) do
    endpoint = get_base_endpoint(opts)
    models_endpoint = "#{endpoint}/v1/models"

    case Req.get(models_endpoint, receive_timeout: 2000) do
      {:ok, %{status: 200}} -> true
      _ -> false
    end
  end

  @doc """
  Check if a specific model is currently loaded.

  Returns true if the model is loaded, false otherwise.
  """
  @spec model_loaded?(String.t(), keyword()) :: boolean()
  def model_loaded?(model_name, opts \\ []) do
    case list_models(opts) do
      {:ok, models} ->
        Enum.any?(models, fn model ->
          model.id == model_name or String.contains?(model.id, model_name)
        end)

      _ ->
        false
    end
  end

  # Private functions

  defp get_endpoint(opts) do
    llm_config = Application.get_env(:prismatic_ir_pvm, :llm, [])

    Keyword.get(opts, :endpoint) ||
      Keyword.get(llm_config, :lm_studio_endpoint) ||
      @default_endpoint
  end

  defp get_model(opts) do
    llm_config = Application.get_env(:prismatic_ir_pvm, :llm, [])

    Keyword.get(opts, :model) ||
      Keyword.get(llm_config, :lm_studio_model) ||
      @default_model
  end

  defp get_timeout(opts) do
    llm_config = Application.get_env(:prismatic_ir_pvm, :llm, [])

    Keyword.get(opts, :timeout) ||
      Keyword.get(llm_config, :lm_studio_timeout) ||
      @default_timeout
  end

  defp get_base_endpoint(opts) do
    endpoint = get_endpoint(opts)

    # Remove /v1/chat/completions suffix to get base endpoint
    endpoint
    |> String.replace(~r{/v1/.*$}, "")
    |> String.trim_trailing("/")
  end
end
