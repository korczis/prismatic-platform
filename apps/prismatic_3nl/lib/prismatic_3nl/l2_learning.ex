defmodule Prismatic3NL.L2Learning do
  @moduledoc """
  L2 Learning Layer - Neural Network and Adaptive Learning System

  The L2 Learning Layer is the neural computation component of the 3NL system,
  providing deep learning capabilities, pattern recognition, and adaptive learning.

  ## Architecture

  ```
  L2 Learning Layer
  ├── NeuralEngine      - Axon-based neural network management
  ├── PatternRecognizer - Pattern detection and classification
  ├── AdaptiveLearner   - Online learning and adaptation
  └── MemoryNetwork     - Working memory and attention mechanisms
  ```

  ## Features

  - **Neural Networks**: Transformer, CNN, RNN, Attention mechanisms
  - **Learning Modes**: Supervised, Unsupervised, Reinforcement, Transfer
  - **GPU Acceleration**: EXLA backend for high-performance training
  - **Streaming Inference**: Real-time prediction pipelines
  - **Model Management**: Versioning, hot-swapping, persistence

  ## Usage

      # Supervised learning
      {:ok, model_id} = L2Learning.train(:classifier, data, labels,
        epochs: 100,
        optimizer: :adam
      )

      # Make predictions
      {:ok, result} = L2Learning.predict(model_id, input)

      # Pattern recognition
      {:ok, patterns} = L2Learning.recognize_patterns(image_data)

  ## Integration with L1 Logic Layer

  The L2 layer integrates with L1 Logic for neuro-symbolic reasoning:

      # Neural predictions inform logical reasoning
      {:ok, prediction} = L2Learning.predict(model_id, input)
      L1Logic.assert_fact({:prediction, prediction.class, prediction.confidence})

  """

  alias Prismatic3NL.L2Learning.Core.Types

  # Type exports
  @type model_id :: Types.model_id()
  @type model_version :: Types.model_version()
  @type model_type :: Types.model_type()
  @type training_config :: Types.training_config()
  @type prediction :: Types.prediction()
  @type pattern :: Types.pattern()

  @doc """
  Get L2 Learning Layer status.

  Returns current status including:
  - Registered models count
  - Active training jobs
  - GPU availability
  - Memory usage

  ## Examples

      status = L2Learning.status()
      # %{
      #   models: 5,
      #   active_training: 2,
      #   gpu_available: true,
      #   memory_mb: 1024
      # }

  """
  @spec status() :: map()
  def status do
    %{
      layer: :l2_learning,
      version: "1.0.0",
      models: registry_stats().total_models,
      active_training: active_training_count(),
      gpu_available: gpu_available?(),
      backend: current_backend(),
      memory_usage: memory_usage(),
      components: %{
        neural_engine: component_status(:neural_engine),
        pattern_recognizer: component_status(:pattern_recognizer),
        adaptive_learner: component_status(:adaptive_learner),
        memory_network: component_status(:memory_network)
      }
    }
  end

  @doc """
  Train a model with supervised learning.

  ## Parameters

  - `model_type` - Type of model to train
  - `data` - Training data
  - `labels` - Training labels
  - `opts` - Training options

  ## Examples

      {:ok, model_id} = L2Learning.train(:classifier, data, labels,
        epochs: 50,
        batch_size: 64,
        learning_rate: 0.001
      )

  """
  @spec train(model_type(), term(), term(), keyword()) ::
          {:ok, model_id()} | {:error, term()}
  def train(model_type, data, labels, opts \\ []) do
    Prismatic3NL.L2Learning.AdaptiveLearner.supervised_learning(
      model_type,
      data,
      labels,
      opts
    )
  end

  @doc """
  Make predictions using a trained model.

  ## Examples

      {:ok, prediction} = L2Learning.predict(model_id, input)

  """
  @spec predict(model_id(), term()) :: {:ok, prediction()} | {:error, term()}
  def predict(model_id, input) do
    Prismatic3NL.L2Learning.NeuralEngine.predict(model_id, input)
  end

  @doc """
  Recognize patterns in input data.

  ## Examples

      {:ok, patterns} = L2Learning.recognize_patterns(image_data,
        method: :cnn,
        threshold: 0.8
      )

  """
  @spec recognize_patterns(term(), keyword()) :: {:ok, [pattern()]} | {:error, term()}
  def recognize_patterns(data, opts \\ []) do
    Prismatic3NL.L2Learning.PatternRecognizer.recognize_patterns(data, opts)
  end

  @doc """
  Store value in working memory.

  ## Examples

      :ok = L2Learning.remember("context_1", :last_prediction, prediction)

  """
  @spec remember(term(), term(), term(), keyword()) :: :ok | {:error, term()}
  def remember(context_id, key, value, opts \\ []) do
    Prismatic3NL.L2Learning.MemoryNetwork.remember(context_id, key, value, opts)
  end

  @doc """
  Retrieve value from working memory with attention.

  ## Examples

      {:ok, value, attention} = L2Learning.recall("context_1", query)

  """
  @spec recall(term(), term()) :: {:ok, term(), map()} | {:error, term()}
  def recall(context_id, query) do
    Prismatic3NL.L2Learning.MemoryNetwork.recall(context_id, query)
  end

  @doc """
  Get model version.
  """
  @spec model_version(model_id()) :: {:ok, model_version()} | {:error, term()}
  def model_version(model_id) do
    Prismatic3NL.L2Learning.Core.ModelRegistry.get_version(model_id)
  end

  @doc """
  List all registered models.
  """
  @spec list_models(keyword()) :: [map()]
  def list_models(opts \\ []) do
    Prismatic3NL.L2Learning.Core.ModelRegistry.list(opts)
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp registry_stats do
    if Process.whereis(Prismatic3NL.L2Learning.Core.ModelRegistry) do
      Prismatic3NL.L2Learning.Core.ModelRegistry.stats()
    else
      %{total_models: 0}
    end
  end

  defp active_training_count do
    if Process.whereis(Prismatic3NL.L2Learning.TrainingSupervisor) do
      DynamicSupervisor.count_children(Prismatic3NL.L2Learning.TrainingSupervisor).active
    else
      0
    end
  end

  defp gpu_available? do
    exla_nif = Module.concat([:EXLA, :NIF])

    case Code.ensure_loaded(exla_nif) do
      {:module, mod} ->
        try do
          apply(mod, :get_supported_platforms, [])
          |> Enum.any?(fn {name, _} -> name in [:cuda, :rocm] end)
        rescue
          _ -> false
        end

      _ ->
        false
    end
  end

  defp current_backend do
    Nx.default_backend()
    |> case do
      {EXLA.Backend, _} -> :exla
      {Nx.BinaryBackend, _} -> :binary
      {backend, _} -> backend
      backend -> backend
    end
  end

  defp memory_usage do
    {:memory, memory} = :erlang.process_info(self(), :memory)
    div(memory, 1024 * 1024)
  end

  defp component_status(component) do
    process_name =
      case component do
        :neural_engine -> Prismatic3NL.L2Learning.NeuralEngine
        :pattern_recognizer -> Prismatic3NL.L2Learning.PatternRecognizer
        :adaptive_learner -> Prismatic3NL.L2Learning.AdaptiveLearner
        :memory_network -> Prismatic3NL.L2Learning.MemoryNetwork
      end

    if Process.whereis(process_name), do: :running, else: :stopped
  end
end
