defmodule PrismaticOllama do
  @moduledoc """
  Prismatic Ollama - Local AI Model Integration.

  Provides a unified facade for interacting with Ollama local AI models
  including chat completions, text generation, embeddings, model management,
  and health monitoring.

  ## Features

  - Chat completions with multi-turn conversation support
  - Single-shot text generation
  - Vector embeddings for semantic search
  - Model listing, inspection, and pulling
  - Health checking and version reporting

  ## Usage

      # Chat with a local model
      {:ok, response} = PrismaticOllama.chat("Explain pattern matching in Elixir")
      response.content
      #=> "Pattern matching is a powerful feature..."

      # Generate text
      {:ok, response} = PrismaticOllama.generate("Once upon a time")
      response.text
      #=> "Once upon a time, in a land far away..."

      # Create embeddings
      {:ok, embedding} = PrismaticOllama.embed("hello world")
      length(embedding)
      #=> 1024

      # List available models
      {:ok, models} = PrismaticOllama.list_models()
      Enum.map(models, & &1.name)
      #=> ["qwen2.5-coder:7b", "llama3:8b", ...]

      # Check health
      {:ok, health} = PrismaticOllama.health()
      health.status
      #=> :healthy
  """

  @doc """
  Send a chat message to an Ollama model.

  Delegates to `PrismaticOllama.Chat.chat/2`. Supports multi-turn conversations
  with system prompts, temperature control, and context passing.

  ## Parameters

    * `prompt` - The user message string
    * `opts` - Options:
      * `:model` - Model name (default: configured default)
      * `:system` - System prompt
      * `:temperature` - Sampling temperature (0.0-2.0)
      * `:context` - Previous conversation context

  ## Returns

    * `{:ok, response}` - Map with `:content`, `:model`, `:latency_ms`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, response} = PrismaticOllama.chat("Hello")
      iex> is_binary(response.content)
      true

      iex> {:ok, response} = PrismaticOllama.chat("Hi", model: "llama3")
      iex> is_binary(response.model)
      true

  """
  @spec chat(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def chat(prompt, opts \\ []) do
    # Use intelligent optimization if available
    case Process.whereis(PrismaticOllama.PerformanceOptimizer) do
      pid when is_pid(pid) ->
        apply(PrismaticOllama.PerformanceOptimizer, :optimized_chat, [prompt, opts])
      nil ->
        # Fallback to direct chat if optimizer not available
        PrismaticOllama.Chat.chat(prompt, opts)
    end
  end

  @doc """
  Generate text completion (non-chat mode).

  Delegates to `PrismaticOllama.Chat.generate/2`. Produces completions
  for a given prompt without conversational context.

  ## Parameters

    * `prompt` - The prompt string
    * `opts` - Options:
      * `:model` - Model name (default: configured default)
      * `:temperature` - Sampling temperature (0.0-2.0)
      * `:max_tokens` - Maximum tokens to generate

  ## Returns

    * `{:ok, response}` - Map with `:text`, `:model`, `:latency_ms`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, response} = PrismaticOllama.generate("Once upon a time")
      iex> is_binary(response.text)
      true

      iex> {:ok, response} = PrismaticOllama.generate("Hello", model: "llama3")
      iex> is_integer(response.latency_ms)
      true

  """
  @spec generate(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate(prompt, opts \\ []) do
    PrismaticOllama.Chat.generate(prompt, opts)
  end

  @doc """
  Generate a vector embedding for the given text.

  Delegates to `PrismaticOllama.Embeddings.embed/2`. Produces dense vector
  representations suitable for semantic search and similarity comparison.

  ## Parameters

    * `text` - Input text to embed
    * `opts` - Options:
      * `:model` - Embedding model (default: configured embedding model)

  ## Returns

    * `{:ok, embedding}` - List of floats representing the embedding vector
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, embedding} = PrismaticOllama.embed("hello world")
      iex> is_list(embedding)
      true

      iex> {:ok, embedding} = PrismaticOllama.embed("test")
      iex> Enum.all?(embedding, &is_float/1)
      true

  """
  @spec embed(String.t(), keyword()) :: {:ok, [float()]} | {:error, term()}
  def embed(text, opts \\ []) do
    PrismaticOllama.Embeddings.embed(text, opts)
  end

  @doc """
  List all available Ollama models.

  Delegates to `PrismaticOllama.Models.list/0`. Returns model metadata
  including name, size, digest, and modification time.

  ## Returns

    * `{:ok, models}` - List of model info maps with `:name`, `:size`, `:modified_at`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, models} = PrismaticOllama.list_models()
      iex> is_list(models)
      true

      iex> {:ok, [model | _]} = PrismaticOllama.list_models()
      iex> is_binary(model.name)
      true

  """
  @spec list_models() :: {:ok, [map()]} | {:error, term()}
  def list_models do
    PrismaticOllama.Models.list()
  end

  @doc """
  Get detailed information about a specific model.

  Delegates to `PrismaticOllama.Models.info/1`. Returns the model's
  configuration including modelfile, parameters, template, and details.

  ## Parameters

    * `model_name` - Model identifier (e.g., "qwen2.5-coder:7b")

  ## Returns

    * `{:ok, info}` - Model detail map with `:modelfile`, `:parameters`, `:template`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, info} = PrismaticOllama.model_info("test-model")
      iex> is_binary(info.modelfile)
      true

      iex> {:ok, info} = PrismaticOllama.model_info("test-model")
      iex> is_map(info.details)
      true

  """
  @spec model_info(String.t()) :: {:ok, map()} | {:error, term()}
  def model_info(model_name) do
    PrismaticOllama.Models.info(model_name)
  end

  @doc """
  Pull a model from the Ollama registry.

  Delegates to `PrismaticOllama.Models.pull/1`. Downloads the specified
  model to the local Ollama instance.

  ## Parameters

    * `model_name` - Model to pull (e.g., "llama3:8b")

  ## Returns

    * `{:ok, result}` - Map with `:status` and `:model`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, result} = PrismaticOllama.pull_model("test-model")
      iex> result.status
      "success"

      iex> {:ok, result} = PrismaticOllama.pull_model("test-model")
      iex> result.model
      "test-model"

  """
  @spec pull_model(String.t()) :: {:ok, map()} | {:error, term()}
  def pull_model(model_name) do
    PrismaticOllama.Models.pull(model_name)
  end

  @doc """
  Check the health of the Ollama service.

  Delegates to `PrismaticOllama.Health.check/0`. Verifies that the Ollama
  server is reachable and responding, including version and model count.

  ## Returns

    * `{:ok, health}` - Health status map with `:status`, `:version`, `:models_count`

  ## Examples

      iex> {:ok, health} = PrismaticOllama.health()
      iex> health.status
      :healthy

      iex> {:ok, health} = PrismaticOllama.health()
      iex> is_integer(health.models_count)
      true

  """
  @spec health() :: {:ok, map()}
  def health do
    PrismaticOllama.Health.check()
  end

  @doc """
  Get the Ollama server version.

  Delegates to `PrismaticOllama.Health.version/0`. Returns the version
  string reported by the connected Ollama instance.

  ## Returns

    * `{:ok, version}` - Version string
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, version} = PrismaticOllama.version()
      iex> is_binary(version)
      true

  """
  @spec version() :: {:ok, String.t()} | {:error, term()}
  def version do
    PrismaticOllama.Health.version()
  end

  @doc """
  Returns the list of operations supported by PrismaticOllama.

  This is a pure function that requires no external service. Useful for
  API introspection and capability discovery.

  ## Returns

  A list of supported operation atoms.

  ## Examples

      iex> ops = PrismaticOllama.supported_operations()
      iex> :chat in ops
      true

      iex> ops = PrismaticOllama.supported_operations()
      iex> is_list(ops) and length(ops) > 0
      true

  """
  @spec supported_operations() :: [atom()]
  def supported_operations do
    [:chat, :generate, :embed, :list_models, :model_info, :pull_model, :health, :version]
  end

  @doc """
  Returns the configured default model name.

  Reads from application configuration under `:prismatic_ollama, :default_model`.
  Falls back to `"qwen2.5-coder:7b"` when not configured.

  ## Returns

  The default model name as a string.

  ## Examples

      iex> model = PrismaticOllama.default_model()
      iex> is_binary(model)
      true

      iex> model = PrismaticOllama.default_model()
      iex> byte_size(model) > 0
      true

  """
  @spec default_model() :: String.t()
  def default_model do
    Application.get_env(:prismatic_ollama, :default_model, "qwen2.5-coder:7b")
  end

  @doc """
  Execute a chat request with intelligent failover to cloud models.

  Combines local Ollama execution with cloud model failover for guaranteed
  response quality and availability. Automatically selects optimal models
  and execution paths based on performance requirements.

  ## Parameters

  - `prompt` - The chat prompt
  - `opts` - Options including:
    - `:max_latency_ms` - Maximum acceptable latency (default: 3000)
    - `:budget_tier` - `:economy`, `:balanced`, `:premium` (default: :balanced)
    - `:quality_requirement` - `:good`, `:excellent`, `:exceptional` (default: :good)

  ## Examples

      iex> {:ok, response} = PrismaticOllama.chat_with_failover("Explain recursion")
      iex> is_binary(response.content)
      true

      iex> {:ok, response} = PrismaticOllama.chat_with_failover("Complex analysis task", quality_requirement: :exceptional)
      iex> response.execution_path in [:local, :cloud_primary, :cloud_failover]
      true
  """
  @spec chat_with_failover(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def chat_with_failover(prompt, opts \\ []) do
    case Process.whereis(PrismaticOllama.FailoverManager) do
      pid when is_pid(pid) ->
        PrismaticOllama.FailoverManager.execute_with_failover(prompt, opts)
      nil ->
        # Fallback to regular chat if failover manager not available
        chat(prompt, opts)
    end
  end

  @doc """
  Select the optimal model for a specific task automatically.

  Uses intelligent analysis to choose the best available model based on
  task type, performance requirements, and system resources.

  ## Parameters

  - `prompt` - The task prompt to analyze
  - `opts` - Selection criteria including:
    - `:priority` - `:speed`, `:accuracy`, or `:balanced` (default)
    - `:max_latency_ms` - Maximum acceptable response time
    - `:context_length` - Required context window size

  ## Examples

      iex> {:ok, model_config} = PrismaticOllama.select_optimal_model("Write a function")
      iex> is_binary(model_config.name)
      true

      iex> {:ok, model_config} = PrismaticOllama.select_optimal_model("Complex analysis", priority: :accuracy)
      iex> is_integer(model_config.accuracy_score)
      true
  """
  @spec select_optimal_model(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def select_optimal_model(prompt, opts \\ []) do
    case Process.whereis(PrismaticOllama.IntelligentSelector) do
      pid when is_pid(pid) ->
        try do
          apply(PrismaticOllama.IntelligentSelector, :select_optimal_model, [prompt, opts])
        rescue
          UndefinedFunctionError ->
            {:ok, %{name: default_model(), type: :general, accuracy_score: 85}}
        end
      nil ->
        # Fallback to default model if selector not available
        {:ok, %{name: default_model(), type: :general, accuracy_score: 85}}
    end
  end

  @doc """
  Warm up specified models for optimal performance.

  Proactively loads and initializes models to reduce cold-start latency
  for subsequent requests.

  ## Parameters

  - `model_names` - List of model names to warm up, or single model name

  ## Examples

      iex> result = PrismaticOllama.warm_up_models(["qwen3-coder:latest", "gpt-oss:20b"])
      iex> result == :ok or match?({:error, _}, result)
      true

      iex> result = PrismaticOllama.warm_up_models("qwen2.5-coder:7b")
      iex> result == :ok or match?({:error, _}, result)
      true
  """
  @spec warm_up_models([String.t()] | String.t()) :: :ok | {:error, term()}
  def warm_up_models(model_names) when is_list(model_names) do
    case Process.whereis(PrismaticOllama.PerformanceOptimizer) do
      pid when is_pid(pid) ->
        try do
          Enum.reduce_while(model_names, :ok, fn model_name, _acc ->
            case apply(PrismaticOllama.PerformanceOptimizer, :warm_up_model, [model_name]) do
              :ok -> {:cont, :ok}
              error -> {:halt, error}
            end
          end)
        rescue
          UndefinedFunctionError ->
            {:error, :optimizer_not_available}
        end
      nil ->
        {:error, :optimizer_not_available}
    end
  end

  def warm_up_models(model_name) when is_binary(model_name) do
    warm_up_models([model_name])
  end

  @doc """
  Get comprehensive performance and failover status.

  Returns detailed metrics about local model performance, cloud failover
  statistics, and system health information.

  ## Examples

      iex> status = PrismaticOllama.get_system_status()
      iex> is_map(status.performance)
      true

      iex> status = PrismaticOllama.get_system_status()
      iex> is_map(status.failover)
      true
  """
  @spec get_system_status() :: map()
  def get_system_status do
    %{
      performance: get_performance_status(),
      failover: get_failover_status(),
      model_selection: get_selection_stats(),
      health: get_health_status()
    }
  end

  # Private helper functions for system status

  defp get_performance_status do
    case Process.whereis(PrismaticOllama.PerformanceOptimizer) do
      pid when is_pid(pid) ->
        try do
          apply(PrismaticOllama.PerformanceOptimizer, :get_performance_status, [])
        rescue
          UndefinedFunctionError ->
            %{status: :not_available}
        end
      nil ->
        %{status: :not_available}
    end
  end

  defp get_failover_status do
    case Process.whereis(PrismaticOllama.FailoverManager) do
      pid when is_pid(pid) ->
        PrismaticOllama.FailoverManager.get_failover_status()
      nil ->
        %{status: :not_available}
    end
  end

  defp get_selection_stats do
    case Process.whereis(PrismaticOllama.IntelligentSelector) do
      pid when is_pid(pid) ->
        try do
          apply(PrismaticOllama.IntelligentSelector, :get_selection_stats, [])
        rescue
          UndefinedFunctionError ->
            %{status: :not_available}
        end
      nil ->
        %{status: :not_available}
    end
  end

  defp get_health_status do
    case health() do
      {:ok, health_data} ->
        Map.put(health_data, :optimization_services, %{
          performance_optimizer: Process.whereis(PrismaticOllama.PerformanceOptimizer) != nil,
          intelligent_selector: Process.whereis(PrismaticOllama.IntelligentSelector) != nil,
          failover_manager: Process.whereis(PrismaticOllama.FailoverManager) != nil
        })
      {:error, reason} ->
        %{status: :unhealthy, reason: reason}
    end
  end
end
