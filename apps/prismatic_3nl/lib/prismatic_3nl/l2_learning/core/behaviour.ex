defmodule Prismatic3NL.L2Learning.Core.Behaviour do
  @moduledoc """
  Behaviour definition for neural network components in the L2 Learning Layer.

  Provides a common interface for all neural network types (CNN, RNN, Transformer, etc.)
  ensuring consistent API across different architectures.

  ## Usage

      defmodule MyNetwork do
        use Prismatic3NL.L2Learning.Core.Behaviour

        @impl true
        def build(config) do
          # Build the network architecture
        end

        @impl true
        def train(model, data, labels, opts) do
          # Training implementation
        end
      end

  """

  alias Prismatic3NL.L2Learning.Core.Types

  @typedoc "Network configuration"
  @type config :: map()

  @typedoc "Model instance"
  @type model :: term()

  @typedoc "Training data"
  @type data :: Nx.Tensor.t() | [map()]

  @typedoc "Labels"
  @type labels :: Nx.Tensor.t() | [term()]

  @typedoc "Training options"
  @type train_opts :: keyword()

  @typedoc "Prediction options"
  @type predict_opts :: keyword()

  # ============================================================================
  # Required Callbacks
  # ============================================================================

  @doc """
  Build the neural network architecture.

  Returns an Axon model based on the provided configuration.
  """
  @callback build(config()) :: {:ok, model()} | {:error, term()}

  @doc """
  Train the model on provided data and labels.

  Returns trained model parameters and training metrics.
  """
  @callback train(model(), data(), labels(), train_opts()) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Make predictions using trained model parameters.
  """
  @callback predict(model(), term(), term(), predict_opts()) ::
              {:ok, Types.prediction()} | {:error, term()}

  @doc """
  Get model information and architecture summary.
  """
  @callback info(model()) :: map()

  # ============================================================================
  # Optional Callbacks
  # ============================================================================

  @doc """
  Validate model configuration.
  """
  @callback validate_config(config()) :: :ok | {:error, term()}

  @doc """
  Initialize model parameters.
  """
  @callback init_params(model(), keyword()) :: {:ok, term()} | {:error, term()}

  @doc """
  Evaluate model performance on test data.
  """
  @callback evaluate(model(), term(), data(), labels()) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Export model for serving.
  """
  @callback export(model(), term(), keyword()) :: {:ok, binary()} | {:error, term()}

  @doc """
  Import model from exported format.
  """
  @callback import(binary(), keyword()) :: {:ok, {model(), term()}} | {:error, term()}

  @optional_callbacks [
    validate_config: 1,
    init_params: 2,
    evaluate: 4,
    export: 3,
    import: 2
  ]

  # ============================================================================
  # __using__ macro
  # ============================================================================

  @doc """
  Use this module to implement a neural network component.

  Provides default implementations for optional callbacks.
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour Prismatic3NL.L2Learning.Core.Behaviour

      alias Prismatic3NL.L2Learning.Core.{Types, Behaviour}

      require Logger

      # Default validation - always passes
      @impl true
      def validate_config(_config), do: :ok

      # Default parameter initialization using Axon.build
      @impl true
      def init_params(model, opts) do
        try do
          key = Keyword.get(opts, :key, Nx.Random.key(42))
          input_shape = Keyword.fetch!(opts, :input_shape)

          template = Nx.template(input_shape, :f32)
          # Use Axon.build/2 instead of deprecated Axon.init/4
          {init_fn, _predict_fn} = Axon.build(model, compiler: EXLA)
          params = init_fn.(template, %{})

          {:ok, params}
        rescue
          e -> {:error, {:init_failed, e}}
        end
      end

      # Default evaluation
      @impl true
      def evaluate(model, params, test_data, test_labels) do
        try do
          predictions = Axon.predict(model, params, test_data)

          metrics = calculate_evaluation_metrics(predictions, test_labels)
          {:ok, metrics}
        rescue
          e -> {:error, {:evaluation_failed, e}}
        end
      end

      # Default export using Nx.serialize
      @impl true
      def export(model, params, opts) do
        try do
          format = Keyword.get(opts, :format, :nx)

          case format do
            :nx ->
              serialized = Nx.serialize(params)
              {:ok, serialized}

            :onnx ->
              {:error, :onnx_export_not_implemented}

            _ ->
              {:error, {:unsupported_format, format}}
          end
        rescue
          e -> {:error, {:export_failed, e}}
        end
      end

      # Default import using Nx.deserialize
      @impl true
      def import(binary, opts) do
        try do
          params = Nx.deserialize(binary)
          model = Keyword.get(opts, :model)

          if model do
            {:ok, {model, params}}
          else
            {:error, :model_required_for_import}
          end
        rescue
          e -> {:error, {:import_failed, e}}
        end
      end

      # Helper function for evaluation metrics
      defp calculate_evaluation_metrics(predictions, labels) do
        pred_tensor = ensure_tensor(predictions)
        label_tensor = ensure_tensor(labels)

        # Calculate MSE
        mse = Nx.mean(Nx.pow(Nx.subtract(pred_tensor, label_tensor), 2)) |> Nx.to_number()

        # Calculate MAE
        mae = Nx.mean(Nx.abs(Nx.subtract(pred_tensor, label_tensor))) |> Nx.to_number()

        # For classification, calculate accuracy
        accuracy =
          if classification_task?(predictions, labels) do
            pred_classes = Nx.argmax(pred_tensor, axis: -1)
            label_classes = if Nx.rank(label_tensor) > 1, do: Nx.argmax(label_tensor, axis: -1), else: label_tensor

            Nx.mean(Nx.equal(pred_classes, label_classes)) |> Nx.to_number()
          else
            nil
          end

        %{
          mse: mse,
          mae: mae,
          accuracy: accuracy,
          samples: Nx.axis_size(pred_tensor, 0)
        }
      end

      # Order: struct match first, then guard-based list match, then catch-all
      defp ensure_tensor(%Nx.Tensor{} = tensor), do: tensor
      defp ensure_tensor(data) when is_list(data), do: Nx.tensor(data)
      defp ensure_tensor(data), do: Nx.tensor([data])

      defp classification_task?(predictions, _labels) do
        # Heuristic: if predictions have more than 1 output dimension, likely classification
        pred_tensor = ensure_tensor(predictions)
        Nx.rank(pred_tensor) > 1 and Nx.axis_size(pred_tensor, -1) > 1
      end

      # Allow overriding defaults
      defoverridable [
        validate_config: 1,
        init_params: 2,
        evaluate: 4,
        export: 3,
        import: 2
      ]
    end
  end
end
