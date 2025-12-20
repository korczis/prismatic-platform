defmodule Prismatic3NL.L2Learning.Core.Types do
  @moduledoc """
  Type definitions for the L2 Learning Layer.

  Provides core types used throughout the neural network and learning components.
  """

  @typedoc "Unique model identifier"
  @type model_id :: String.t()

  @typedoc "Model version string"
  @type model_version :: String.t()

  @typedoc "Model type classification"
  @type model_type ::
          :classifier
          | :regressor
          | :sequence
          | :autoencoder
          | :transformer
          | :cnn
          | :rnn
          | :attention
          | :custom

  @typedoc "Learning algorithm"
  @type learning_algorithm ::
          :supervised
          | :unsupervised
          | :reinforcement
          | :semi_supervised
          | :self_supervised
          | :transfer

  @typedoc "Optimizer type"
  @type optimizer ::
          :adam
          | :sgd
          | :rmsprop
          | :adamw
          | :adagrad
          | :adadelta
          | :lamb

  @typedoc "Activation function"
  @type activation ::
          :relu
          | :sigmoid
          | :tanh
          | :softmax
          | :leaky_relu
          | :elu
          | :selu
          | :gelu
          | :swish

  @typedoc "Loss function"
  @type loss_function ::
          :mse
          | :mae
          | :cross_entropy
          | :binary_cross_entropy
          | :categorical_cross_entropy
          | :sparse_categorical_cross_entropy
          | :huber
          | :kl_divergence
          | :cosine_similarity

  @typedoc "Training configuration"
  @type training_config :: %{
          optional(:epochs) => pos_integer(),
          optional(:batch_size) => pos_integer(),
          optional(:learning_rate) => float(),
          optional(:optimizer) => optimizer(),
          optional(:loss) => loss_function(),
          optional(:validation_split) => float(),
          optional(:early_stopping) => boolean(),
          optional(:patience) => pos_integer(),
          optional(:callbacks) => [callback()],
          optional(:shuffle) => boolean(),
          optional(:seed) => integer()
        }

  @typedoc "Training callback"
  @type callback :: (map() -> :ok | :stop)

  @typedoc "Model architecture specification"
  @type architecture :: %{
          type: model_type(),
          layers: [layer_spec()],
          input_shape: tuple(),
          output_shape: tuple()
        }

  @typedoc "Layer specification"
  @type layer_spec :: %{
          type: atom(),
          units: pos_integer() | nil,
          activation: activation() | nil,
          options: keyword()
        }

  @typedoc "Training metrics"
  @type training_metrics :: %{
          loss: float(),
          accuracy: float() | nil,
          val_loss: float() | nil,
          val_accuracy: float() | nil,
          epoch: pos_integer(),
          batch: pos_integer(),
          learning_rate: float()
        }

  @typedoc "Model state containing parameters and metadata"
  @type model_state :: %{
          id: model_id(),
          version: model_version(),
          type: model_type(),
          architecture: architecture(),
          params: term(),
          optimizer_state: term() | nil,
          metrics: training_metrics() | nil,
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          metadata: map()
        }

  @typedoc "Prediction result"
  @type prediction :: %{
          output: term(),
          confidence: float() | nil,
          class: term() | nil,
          probabilities: [float()] | nil,
          attention_weights: term() | nil,
          latency_ms: float()
        }

  @typedoc "Pattern recognition result"
  @type pattern :: %{
          id: String.t(),
          type: atom(),
          confidence: float(),
          features: map(),
          location: {integer(), integer()} | nil,
          metadata: map()
        }

  @typedoc "Memory entry for working memory"
  @type memory_entry :: %{
          key: term(),
          value: term(),
          embedding: term() | nil,
          attention_score: float(),
          created_at: DateTime.t(),
          accessed_at: DateTime.t(),
          access_count: non_neg_integer(),
          ttl: pos_integer() | nil
        }

  @typedoc "Attention result"
  @type attention_result :: %{
          output: term(),
          weights: term(),
          context: term() | nil
        }

  @typedoc "Backend type for tensor operations"
  @type backend :: :binary | :exla | :torchx

  @typedoc "Tensor type (from Nx)"
  @type tensor :: Nx.Tensor.t()

  @typedoc "Batch of tensors"
  @type batch :: {tensor(), tensor()} | tensor()

  @doc """
  Generate a unique model ID.
  """
  @spec generate_model_id(model_type()) :: model_id()
  def generate_model_id(type) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "#{type}_#{timestamp}_#{random}"
  end

  @doc """
  Generate a version string.
  """
  @spec generate_version() :: model_version()
  def generate_version do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:second)
    "v1.#{timestamp}"
  end

  @doc """
  Create initial model state.
  """
  @spec initial_model_state(model_id(), model_type(), architecture()) :: model_state()
  def initial_model_state(id, type, architecture) do
    now = DateTime.utc_now()

    %{
      id: id,
      version: generate_version(),
      type: type,
      architecture: architecture,
      params: nil,
      optimizer_state: nil,
      metrics: nil,
      created_at: now,
      updated_at: now,
      metadata: %{}
    }
  end

  @doc """
  Default training configuration.
  """
  @spec default_training_config() :: training_config()
  def default_training_config do
    %{
      epochs: 100,
      batch_size: 32,
      learning_rate: 0.001,
      optimizer: :adam,
      loss: :mse,
      validation_split: 0.2,
      early_stopping: true,
      patience: 10,
      callbacks: [],
      shuffle: true,
      seed: nil
    }
  end

  @doc """
  Merge user config with defaults.
  """
  @spec merge_training_config(keyword()) :: training_config()
  def merge_training_config(opts) do
    default_training_config()
    |> Map.merge(Map.new(opts))
  end
end
