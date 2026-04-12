defmodule Prismatic3NL.L2Learning.NeuralEngine do
  @moduledoc """
  Neural Engine - Axon-based Neural Network Management

  The Neural Engine is the core component for building, training, and serving
  neural networks in the L2 Learning Layer.

  ## Features

  - Build neural network architectures using Axon
  - GPU-accelerated training with EXLA
  - Streaming inference for real-time applications
  - Model versioning and hot-swapping
  - Automatic batching and optimization

  ## Supported Architectures

  - Dense/MLP networks
  - Convolutional Neural Networks (CNN)
  - Recurrent Neural Networks (RNN/LSTM/GRU)
  - Transformer architectures
  - Custom hybrid architectures

  ## Usage

      # Build a classifier
      {:ok, model_id} = NeuralEngine.build_and_train(:classifier, data, labels,
        architecture: :mlp,
        layers: [64, 32],
        epochs: 100
      )

      # Make predictions
      {:ok, result} = NeuralEngine.predict(model_id, input)

      # Stream predictions
      stream = NeuralEngine.predict_stream(model_id, input_stream)

  """

  use GenServer

  alias Prismatic3NL.L2Learning.Core.{ModelRegistry, Types}
  alias Prismatic3NL.L2Learning.Networks

  require Logger

  @type state :: %{
          training_jobs: map(),
          inference_cache: map(),
          backend_config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Neural Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Build a neural network model.

  ## Options

  - `:architecture` - Network architecture (:mlp, :cnn, :rnn, :transformer)
  - `:input_shape` - Input tensor shape
  - `:output_size` - Number of output units
  - `:layers` - Layer configuration
  - `:activation` - Activation function (default: :relu)
  - `:dropout` - Dropout rate (default: 0.0)

  ## Examples

      {:ok, model} = NeuralEngine.build(:classifier,
        architecture: :mlp,
        input_shape: {784},
        output_size: 10,
        layers: [256, 128, 64]
      )

  """
  @spec build(atom(), keyword()) :: {:ok, term()} | {:error, term()}
  def build(model_type, opts \\ []) do
    GenServer.call(__MODULE__, {:build, model_type, opts}, 15_000)
  end

  @doc """
  Train a model on provided data.

  ## Options

  - `:epochs` - Number of training epochs (default: 100)
  - `:batch_size` - Batch size (default: 32)
  - `:learning_rate` - Learning rate (default: 0.001)
  - `:optimizer` - Optimizer (:adam, :sgd, :rmsprop)
  - `:loss` - Loss function (:mse, :cross_entropy, etc.)
  - `:validation_split` - Validation data fraction (default: 0.2)
  - `:early_stopping` - Enable early stopping (default: true)
  - `:patience` - Early stopping patience (default: 10)
  - `:callbacks` - Training callbacks

  ## Examples

      {:ok, model_id} = NeuralEngine.train(model, data, labels,
        epochs: 50,
        batch_size: 64,
        optimizer: :adam
      )

  """
  @spec train(term(), term(), term(), keyword()) ::
          {:ok, Types.model_id()} | {:error, term()}
  def train(model, data, labels, opts \\ []) do
    # Use 10 minute timeout for training operations (configurable via opts)
    timeout = Keyword.get(opts, :timeout, to_timeout(minute: 10))
    GenServer.call(__MODULE__, {:train, model, data, labels, opts}, timeout)
  end

  @doc """
  Build and train a model in one operation.

  Combines build/2 and train/4 for convenience.

  ## Examples

      {:ok, model_id} = NeuralEngine.build_and_train(:classifier, data, labels,
        architecture: :mlp,
        layers: [128, 64],
        epochs: 100
      )

  """
  @spec build_and_train(atom(), term(), term(), keyword()) ::
          {:ok, Types.model_id()} | {:error, term()}
  def build_and_train(model_type, data, labels, opts \\ []) do
    # Use 10 minute timeout for build and train operations (configurable via opts)
    timeout = Keyword.get(opts, :timeout, to_timeout(minute: 10))
    GenServer.call(__MODULE__, {:build_and_train, model_type, data, labels, opts}, timeout)
  end

  @doc """
  Make predictions using a trained model.

  ## Examples

      {:ok, prediction} = NeuralEngine.predict(model_id, input)
      # %{
      #   output: tensor,
      #   confidence: 0.95,
      #   class: 3,
      #   latency_ms: 1.5
      # }

  """
  @spec predict(Types.model_id(), term()) ::
          {:ok, Types.prediction()} | {:error, term()}
  def predict(model_id, input) do
    GenServer.call(__MODULE__, {:predict, model_id, input}, 15_000)
  end

  @doc """
  Stream predictions for real-time processing.

  Returns an Enumerable that yields predictions for each input in the stream.

  ## Examples

      input_stream = Stream.map(data_source, &preprocess/1)
      prediction_stream = NeuralEngine.predict_stream(model_id, input_stream)

      Enum.each(prediction_stream, fn {:ok, pred} ->
        process_prediction(pred)
      end)

  """
  @spec predict_stream(Types.model_id(), Enumerable.t()) :: Enumerable.t()
  def predict_stream(model_id, input_stream) do
    Stream.map(input_stream, fn input ->
      predict(model_id, input)
    end)
  end

  @doc """
  Batch predictions for efficiency.

  ## Examples

      {:ok, predictions} = NeuralEngine.predict_batch(model_id, inputs, batch_size: 32)

  """
  @spec predict_batch(Types.model_id(), [term()], keyword()) ::
          {:ok, [Types.prediction()]} | {:error, term()}
  def predict_batch(model_id, inputs, opts \\ []) do
    GenServer.call(__MODULE__, {:predict_batch, model_id, inputs, opts}, 15_000)
  end

  @doc """
  Get model version.
  """
  @spec model_version(Types.model_id()) :: {:ok, Types.model_version()} | {:error, term()}
  def model_version(model_id) do
    ModelRegistry.get_version(model_id)
  end

  @doc """
  Hot-swap a model with a new version.
  """
  @spec hot_swap_model(Types.model_id(), Types.model_id()) :: :ok | {:error, term()}
  def hot_swap_model(old_model_id, new_model_id) do
    ModelRegistry.hot_swap(old_model_id, new_model_id)
  end

  @doc """
  Save a model to persistent storage.

  ## Options

  - `:format` - Export format (:nx, :onnx) (default: :nx)
  - `:include_optimizer` - Include optimizer state (default: false)

  """
  @spec save_model(Types.model_id(), String.t(), keyword()) :: :ok | {:error, term()}
  def save_model(model_id, path, opts \\ []) do
    GenServer.call(__MODULE__, {:save_model, model_id, path, opts}, 15_000)
  end

  @doc """
  Load a model from persistent storage.
  """
  @spec load_model(String.t(), keyword()) ::
          {:ok, Types.model_id()} | {:error, term()}
  def load_model(path, opts \\ []) do
    GenServer.call(__MODULE__, {:load_model, path, opts}, 15_000)
  end

  @doc """
  Check if GPU acceleration is available.
  """
  @spec gpu_available?() :: boolean()
  def gpu_available? do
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

  @doc """
  Get backend information.
  """
  @spec backend_info() :: map()
  def backend_info do
    %{
      default_backend: Nx.default_backend(),
      exla_available: Code.ensure_loaded?(EXLA),
      gpu_available: gpu_available?(),
      devices: list_devices()
    }
  end

  @doc """
  Set the compute backend.

  ## Examples

      :ok = NeuralEngine.set_backend(:exla)
      :ok = NeuralEngine.set_backend(:binary)

  """
  @spec set_backend(atom()) :: :ok | {:error, term()}
  def set_backend(backend) do
    GenServer.call(__MODULE__, {:set_backend, backend}, 15_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    # Configure default backend
    configure_backend(opts)

    state = %{
      training_jobs: %{},
      inference_cache: %{},
      backend_config: %{
        default: Keyword.get(opts, :backend, :binary),
        training: Keyword.get(opts, :training_backend, :exla),
        inference: Keyword.get(opts, :inference_backend, :exla)
      }
    }

    Logger.info("[NeuralEngine] Started with backend config: #{inspect(state.backend_config)}")

    {:ok, state}
  end

  @impl true
  def handle_call({:build, model_type, opts}, _from, state) do
    result = do_build(model_type, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:train, model, data, labels, opts}, _from, state) do
    result = do_train(model, data, labels, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:build_and_train, model_type, data, labels, opts}, _from, state) do
    with {:ok, model} <- do_build(model_type, opts),
         {:ok, model_id} <- do_train(model, data, labels, opts) do
      {:reply, {:ok, model_id}, state}
    else
      error -> {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:predict, model_id, input}, _from, state) do
    result = do_predict(model_id, input)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:predict_batch, model_id, inputs, opts}, _from, state) do
    batch_size = Keyword.get(opts, :batch_size, 32)

    results =
      inputs
      |> Enum.chunk_every(batch_size)
      |> Enum.flat_map(fn batch ->
        Enum.map(batch, &do_predict(model_id, &1))
      end)

    if Enum.all?(results, &match?({:ok, _}, &1)) do
      predictions = Enum.map(results, fn {:ok, pred} -> pred end)
      {:reply, {:ok, predictions}, state}
    else
      {:reply, {:error, :batch_prediction_failed}, state}
    end
  end

  @impl true
  def handle_call({:save_model, model_id, path, opts}, _from, state) do
    result = do_save_model(model_id, path, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:load_model, path, opts}, _from, state) do
    result = do_load_model(path, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:set_backend, backend}, _from, state) do
    result = configure_backend([{:backend, backend}])
    new_state = put_in(state, [:backend_config, :default], backend)
    {:reply, result, new_state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp configure_backend(opts) do
    backend = Keyword.get(opts, :backend, :binary)

    case backend do
      :exla ->
        if Code.ensure_loaded?(EXLA) do
          Nx.default_backend(EXLA.Backend)
          :ok
        else
          Logger.warning("[NeuralEngine] EXLA not available, using binary backend")
          Nx.default_backend(Nx.BinaryBackend)
          :ok
        end

      :binary ->
        Nx.default_backend(Nx.BinaryBackend)
        :ok

      _ ->
        {:error, {:unsupported_backend, backend}}
    end
  end

  defp do_build(model_type, opts) do
    architecture = Keyword.get(opts, :architecture, :mlp)
    input_shape = Keyword.get(opts, :input_shape, {nil, 784})
    output_size = Keyword.get(opts, :output_size, 10)
    layers = Keyword.get(opts, :layers, [128, 64])
    activation = Keyword.get(opts, :activation, :relu)
    dropout = Keyword.get(opts, :dropout, 0.0)

    config = %{
      model_type: model_type,
      input_shape: input_shape,
      output_size: output_size,
      layers: layers,
      activation: activation,
      dropout: dropout
    }

    try do
      model =
        case architecture do
          :mlp -> build_mlp(config)
          :cnn -> Networks.CNN.build(config)
          :rnn -> Networks.RNN.build(config)
          :transformer -> Networks.Transformer.build(config)
          :attention -> Networks.Attention.build(config)
          _ -> {:error, {:unsupported_architecture, architecture}}
        end

      case model do
        {:error, _} = error -> error
        model -> {:ok, model}
      end
    rescue
      e ->
        Logger.error("[NeuralEngine] Build failed: #{inspect(e)}")
        {:error, {:build_failed, e}}
    end
  end

  defp build_mlp(config) do
    %{
      model_type: model_type,
      input_shape: input_shape,
      output_size: output_size,
      layers: layers,
      activation: activation,
      dropout: dropout
    } = config

    # Build the network layer by layer
    model =
      Axon.input("input", shape: input_shape)
      |> then(fn input ->
        Enum.reduce(layers, input, fn units, acc ->
          acc
          |> Axon.dense(units, activation: activation)
          |> maybe_dropout(dropout)
        end)
      end)
      |> build_output_layer(model_type, output_size)

    model
  end

  defp maybe_dropout(layer, rate) when rate > 0.0 do
    Axon.dropout(layer, rate: rate)
  end

  defp maybe_dropout(layer, _rate), do: layer

  defp build_output_layer(layer, :classifier, output_size) do
    Axon.dense(layer, output_size, activation: :softmax)
  end

  defp build_output_layer(layer, :regressor, output_size) do
    Axon.dense(layer, output_size)
  end

  defp build_output_layer(layer, _type, output_size) do
    Axon.dense(layer, output_size)
  end

  defp do_train(model, data, labels, opts) do
    config = Types.merge_training_config(opts)

    try do
      # Prepare data
      {train_data, train_labels, val_data, val_labels} =
        prepare_training_data(data, labels, config.validation_split)

      # Build optimizer
      optimizer = build_optimizer(config.optimizer, config.learning_rate)

      # Build loss function
      loss = build_loss(config.loss)

      # Create training loop
      loop =
        model
        |> Axon.Loop.trainer(loss, optimizer)
        |> Axon.Loop.metric(:accuracy)
        |> maybe_add_validation(model, val_data, val_labels, config)
        |> maybe_add_early_stopping(config)

      # Run training
      start_time = System.monotonic_time(:millisecond)

      # Create batched data stream
      batch_size = Map.get(config, :batch_size, 32)
      batched_data = batch_data(train_data, train_labels, batch_size)

      trained_state =
        Axon.Loop.run(
          loop,
          batched_data,
          %{},
          epochs: config.epochs,
          compiler: EXLA
        )

      training_time = System.monotonic_time(:millisecond) - start_time

      # Register model
      {:ok, model_id} =
        ModelRegistry.register(model, trained_state, [
          {:type, infer_model_type(model)},
          {:metrics, %{training_time_ms: training_time}}
        ])

      emit_telemetry(:train_complete, %{
        model_id: model_id,
        epochs: config.epochs,
        training_time_ms: training_time
      })

      {:ok, model_id}
    rescue
      e ->
        Logger.error("[NeuralEngine] Training failed: #{inspect(e)}")
        {:error, {:training_failed, e}}
    end
  end

  defp prepare_training_data(data, labels, validation_split) do
    data_tensor = ensure_tensor(data)
    labels_tensor = ensure_tensor(labels)

    total_samples = Nx.axis_size(data_tensor, 0)
    val_samples = trunc(total_samples * validation_split)
    train_samples = total_samples - val_samples

    data_shape = Nx.shape(data_tensor) |> Tuple.to_list()
    labels_shape = Nx.shape(labels_tensor) |> Tuple.to_list()

    # Create proper start indices and lengths for slicing based on tensor shape
    # For training: take first train_samples rows
    data_start_train = List.duplicate(0, length(data_shape))
    data_length_train = [train_samples | tl(data_shape)]

    # For validation: start at train_samples, take val_samples rows
    data_start_val = [train_samples | List.duplicate(0, length(data_shape) - 1)]
    data_length_val = [val_samples | tl(data_shape)]

    labels_start_train = List.duplicate(0, length(labels_shape))
    labels_length_train = [train_samples | tl(labels_shape)]

    labels_start_val = [train_samples | List.duplicate(0, length(labels_shape) - 1)]
    labels_length_val = [val_samples | tl(labels_shape)]

    train_data = Nx.slice(data_tensor, data_start_train, data_length_train)
    train_labels = Nx.slice(labels_tensor, labels_start_train, labels_length_train)

    if val_samples > 0 do
      val_data = Nx.slice(data_tensor, data_start_val, data_length_val)
      val_labels = Nx.slice(labels_tensor, labels_start_val, labels_length_val)
      {train_data, train_labels, val_data, val_labels}
    else
      {train_data, train_labels, nil, nil}
    end
  end

  # Order: struct match first, then guard-based list match, then catch-all
  defp ensure_tensor(%Nx.Tensor{} = tensor), do: tensor
  defp ensure_tensor(data) when is_list(data), do: Nx.tensor(data)
  defp ensure_tensor(data), do: Nx.tensor(data)

  defp batch_data(data, labels, batch_size) do
    num_samples = Nx.axis_size(data, 0)
    # Ensure batch_size doesn't exceed num_samples
    actual_batch_size = min(batch_size, num_samples)
    num_batches = max(1, div(num_samples, actual_batch_size))

    # Create batches as a list of {data_batch, labels_batch} tuples
    0..(num_batches - 1)
    |> Enum.map(fn batch_idx ->
      start_idx = batch_idx * actual_batch_size
      # Handle the last batch which might be smaller
      current_batch_size = min(actual_batch_size, num_samples - start_idx)

      data_shape = Nx.shape(data) |> Tuple.to_list()
      labels_shape = Nx.shape(labels) |> Tuple.to_list()

      data_start = [start_idx | List.duplicate(0, length(data_shape) - 1)]
      data_length = [current_batch_size | tl(data_shape)]

      labels_start = [start_idx | List.duplicate(0, length(labels_shape) - 1)]
      labels_length = [current_batch_size | tl(labels_shape)]

      data_batch = Nx.slice(data, data_start, data_length)
      labels_batch = Nx.slice(labels, labels_start, labels_length)

      {data_batch, labels_batch}
    end)
  end

  defp build_optimizer(:adam, lr), do: Polaris.Optimizers.adam(learning_rate: lr)
  defp build_optimizer(:sgd, lr), do: Polaris.Optimizers.sgd(learning_rate: lr)
  defp build_optimizer(:rmsprop, lr), do: Polaris.Optimizers.rmsprop(learning_rate: lr)
  defp build_optimizer(:adamw, lr), do: Polaris.Optimizers.adamw(learning_rate: lr)
  defp build_optimizer(_, lr), do: Polaris.Optimizers.adam(learning_rate: lr)

  defp build_loss(:mse), do: :mean_squared_error
  defp build_loss(:mae), do: :mean_absolute_error
  defp build_loss(:cross_entropy), do: :categorical_cross_entropy
  defp build_loss(:binary_cross_entropy), do: :binary_cross_entropy
  defp build_loss(loss), do: loss

  defp maybe_add_validation(loop, _model, _val_data, val_labels, _config) when val_labels == nil or val_labels == [],
    do: loop

  defp maybe_add_validation(loop, model, val_data, val_labels, config) do
    # Implement proper validation using Axon.Loop.validate
    batch_size = Map.get(config, :batch_size, 32)
    val_batched = batch_data(val_data, val_labels, batch_size)

    # Add validation step that runs after each epoch
    loop
    |> Axon.Loop.validate(model, val_batched)
    |> Axon.Loop.metric(:accuracy, "val_accuracy")
  rescue
    # Fallback if validation fails (e.g., incompatible data shapes)
    _e -> loop
  end

  defp maybe_add_early_stopping(loop, %{early_stopping: false}), do: loop

  defp maybe_add_early_stopping(loop, %{early_stopping: true, patience: patience}) do
    # Use training loss instead of validation loss since we skip validation
    Axon.Loop.early_stop(loop, "loss", patience: patience, mode: :min)
  end

  defp maybe_add_early_stopping(loop, _config), do: loop

  defp infer_model_type(_model), do: :custom

  defp do_predict(model_id, input) do
    start_time = System.monotonic_time(:microsecond)

    with {:ok, {model, params}} <- ModelRegistry.get(model_id) do
      try do
        input_tensor = ensure_tensor(input)
        output = Axon.predict(model, params, input_tensor)

        latency = (System.monotonic_time(:microsecond) - start_time) / 1000

        prediction = %{
          output: output,
          confidence: compute_confidence(output),
          class: compute_class(output),
          probabilities: compute_probabilities(output),
          attention_weights: nil,
          latency_ms: latency
        }

        {:ok, prediction}
      rescue
        e ->
          Logger.error("[NeuralEngine] Prediction failed: #{inspect(e)}")
          {:error, {:prediction_failed, e}}
      end
    end
  end

  defp compute_confidence(output) do
    rank = Nx.rank(output)

    cond do
      rank == 0 ->
        nil

      rank == 1 ->
        # Single sample, single probability vector
        Nx.reduce_max(output) |> Nx.to_number()

      rank >= 2 ->
        # Batch of samples - return average max confidence or first sample's confidence
        Nx.reduce_max(output, axes: [-1]) |> Nx.mean() |> Nx.to_number()

      true ->
        nil
    end
  end

  defp compute_class(output) do
    rank = Nx.rank(output)

    cond do
      rank == 0 ->
        nil

      rank == 1 ->
        # Single sample
        Nx.argmax(output) |> Nx.to_number()

      rank >= 2 ->
        # Batch of samples - get argmax for each sample, return first
        Nx.argmax(output, axis: -1) |> Nx.slice([0], [1]) |> Nx.squeeze() |> Nx.to_number()

      true ->
        nil
    end
  end

  defp compute_probabilities(output) do
    rank = Nx.rank(output)
    output_shape = Nx.shape(output) |> Tuple.to_list()

    cond do
      rank == 0 ->
        nil

      rank == 1 ->
        Nx.to_flat_list(output)

      rank >= 2 ->
        # Return first sample's probabilities
        num_classes = List.last(output_shape)
        output |> Nx.slice([0, 0], [1, num_classes]) |> Nx.to_flat_list()

      true ->
        nil
    end
  end

  defp do_save_model(model_id, path, opts) do
    with {:ok, {model, params}} <- ModelRegistry.get(model_id) do
      try do
        format = Keyword.get(opts, :format, :nx)

        content =
          case format do
            :nx ->
              %{
                model: model,
                params: Nx.serialize(params),
                metadata: %{
                  format: :nx,
                  version: "1.0",
                  saved_at: DateTime.utc_now()
                }
              }
              |> :erlang.term_to_binary()

            _ ->
              {:error, {:unsupported_format, format}}
          end

        case content do
          {:error, _} = error ->
            error

          binary ->
            File.write!(path, binary)
            Logger.info("[NeuralEngine] Model saved to #{path}")
            :ok
        end
      rescue
        e ->
          Logger.error("[NeuralEngine] Save failed: #{inspect(e)}")
          {:error, {:save_failed, e}}
      end
    end
  end

  defp do_load_model(path, _opts) do
    binary = File.read!(path)
    %{model: model, params: params_binary, metadata: _} = :erlang.binary_to_term(binary, [:safe])
    params = Nx.deserialize(params_binary)

    {:ok, model_id} = ModelRegistry.register(model, params, type: :loaded)

    Logger.info("[NeuralEngine] Model loaded from #{path}")
    {:ok, model_id}
  rescue
    e ->
      Logger.error("[NeuralEngine] Load failed: #{inspect(e)}")
      {:error, {:load_failed, e}}
  end

  defp list_devices do
    exla_nif = Module.concat([:EXLA, :NIF])

    if Code.ensure_loaded?(exla_nif) do
      try do
        apply(exla_nif, :get_supported_platforms, [])
        |> Enum.map(fn {name, count} -> %{platform: name, devices: count} end)
      rescue
        _ -> []
      end
    else
      []
    end
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_3nl, :l2_learning, :neural_engine, event],
      %{system_time: System.system_time(:millisecond)},
      metadata
    )
  end
end
