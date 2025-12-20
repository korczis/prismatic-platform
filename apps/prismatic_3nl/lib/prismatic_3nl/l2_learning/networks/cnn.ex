defmodule Prismatic3NL.L2Learning.Networks.CNN do
  @moduledoc """
  Convolutional Neural Network Implementation

  Implements CNN architectures for pattern recognition in spatial data
  such as images, 2D grids, and structured patterns.

  ## Architecture Options

  - **Simple CNN**: Basic conv layers for small tasks
  - **VGG-style**: Deep with small 3x3 filters
  - **ResNet-style**: Residual connections for very deep networks
  - **Custom**: User-defined layer configuration

  ## Usage

      config = %{
        input_shape: {28, 28, 1},
        output_size: 10,
        architecture: :simple,
        filters: [32, 64, 128]
      }

      {:ok, model} = CNN.build(config)

  """

  use Prismatic3NL.L2Learning.Core.Behaviour

  require Logger

  @default_config %{
    input_shape: {nil, 28, 28, 1},
    output_size: 10,
    architecture: :simple,
    filters: [32, 64],
    kernel_size: {3, 3},
    pool_size: {2, 2},
    dropout: 0.25,
    dense_units: [128]
  }

  @impl true
  def build(config) do
    config = Map.merge(@default_config, normalize_config(config))

    try do
      model =
        case config.architecture do
          :simple -> build_simple_cnn(config)
          :vgg -> build_vgg_style(config)
          :resnet -> build_resnet_style(config)
          :custom -> build_custom(config)
          _ -> build_simple_cnn(config)
        end

      {:ok, model}
    rescue
      e ->
        Logger.error("[CNN] Build failed: #{inspect(e)}")
        {:error, {:build_failed, e}}
    end
  end

  @impl true
  def train(model, data, labels, opts) do
    config = Types.merge_training_config(opts)

    try do
      data_tensor = ensure_tensor(data)
      labels_tensor = ensure_tensor(labels)

      optimizer =
        Polaris.Optimizers.adam(
          learning_rate: config.learning_rate
        )

      loop =
        model
        |> Axon.Loop.trainer(:categorical_cross_entropy, optimizer)
        |> Axon.Loop.metric(:accuracy)

      trained_state =
        Axon.Loop.run(
          loop,
          Stream.zip(Stream.cycle([data_tensor]), Stream.cycle([labels_tensor])),
          %{},
          epochs: config.epochs
        )

      {:ok, %{params: trained_state, metrics: %{}}}
    rescue
      e ->
        Logger.error("[CNN] Training failed: #{inspect(e)}")
        {:error, {:training_failed, e}}
    end
  end

  @impl true
  def predict(model, params, input, _opts) do
    try do
      input_tensor = ensure_tensor(input)
      start_time = System.monotonic_time(:microsecond)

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
        Logger.error("[CNN] Prediction failed: #{inspect(e)}")
        {:error, {:prediction_failed, e}}
    end
  end

  @impl true
  def info(_model) do
    %{
      type: :cnn,
      architecture: "Convolutional Neural Network",
      description: "Spatial pattern recognition with convolutions"
    }
  end

  # ============================================================================
  # Architecture Builders
  # ============================================================================

  defp build_simple_cnn(config) do
    %{
      input_shape: input_shape,
      output_size: output_size,
      filters: filters,
      kernel_size: kernel_size,
      pool_size: pool_size,
      dropout: dropout,
      dense_units: dense_units
    } = config

    # Build convolutional layers
    conv_layers =
      Axon.input("input", shape: input_shape)
      |> then(fn input ->
        Enum.reduce(filters, input, fn num_filters, acc ->
          acc
          |> Axon.conv(num_filters, kernel_size: kernel_size, activation: :relu, padding: :same)
          |> Axon.max_pool(kernel_size: pool_size)
          |> Axon.dropout(rate: dropout)
        end)
      end)

    # Flatten and dense layers
    conv_layers
    |> Axon.flatten()
    |> then(fn flattened ->
      Enum.reduce(dense_units, flattened, fn units, acc ->
        acc
        |> Axon.dense(units, activation: :relu)
        |> Axon.dropout(rate: dropout)
      end)
    end)
    |> Axon.dense(output_size, activation: :softmax)
  end

  defp build_vgg_style(config) do
    %{
      input_shape: input_shape,
      output_size: output_size,
      dropout: dropout
    } = config

    Axon.input("input", shape: input_shape)
    # Block 1
    |> conv_block(64, 2)
    |> Axon.max_pool(kernel_size: {2, 2})
    # Block 2
    |> conv_block(128, 2)
    |> Axon.max_pool(kernel_size: {2, 2})
    # Block 3
    |> conv_block(256, 3)
    |> Axon.max_pool(kernel_size: {2, 2})
    # Classifier
    |> Axon.flatten()
    |> Axon.dense(512, activation: :relu)
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(512, activation: :relu)
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(output_size, activation: :softmax)
  end

  defp conv_block(input, filters, num_convs) do
    Enum.reduce(1..num_convs, input, fn _i, acc ->
      Axon.conv(acc, filters, kernel_size: {3, 3}, activation: :relu, padding: :same)
    end)
  end

  defp build_resnet_style(config) do
    %{
      input_shape: input_shape,
      output_size: output_size,
      dropout: dropout
    } = config

    Axon.input("input", shape: input_shape)
    |> Axon.conv(64, kernel_size: {7, 7}, strides: [2, 2], padding: :same, activation: :relu)
    |> Axon.max_pool(kernel_size: {3, 3}, strides: [2, 2])
    # Residual blocks
    |> residual_block(64)
    |> residual_block(64)
    |> residual_block(128, downsample: true)
    |> residual_block(128)
    # Global average pooling
    |> Axon.global_avg_pool()
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(output_size, activation: :softmax)
  end

  defp residual_block(input, filters, opts \\ []) do
    downsample = Keyword.get(opts, :downsample, false)
    strides = if downsample, do: [2, 2], else: [1, 1]

    # Main path
    x =
      input
      |> Axon.conv(filters, kernel_size: {3, 3}, strides: strides, padding: :same)
      |> Axon.batch_norm()
      |> Axon.relu()
      |> Axon.conv(filters, kernel_size: {3, 3}, padding: :same)
      |> Axon.batch_norm()

    # Shortcut
    shortcut =
      if downsample do
        input
        |> Axon.conv(filters, kernel_size: {1, 1}, strides: strides)
        |> Axon.batch_norm()
      else
        input
      end

    # Add and activate
    Axon.add(x, shortcut)
    |> Axon.relu()
  end

  defp build_custom(config) do
    layers = Map.get(config, :layers, [])

    if Enum.empty?(layers) do
      build_simple_cnn(config)
    else
      build_from_layers(config, layers)
    end
  end

  defp build_from_layers(config, layers) do
    input = Axon.input("input", shape: config.input_shape)

    Enum.reduce(layers, input, fn layer, acc ->
      apply_layer(acc, layer)
    end)
  end

  defp apply_layer(input, %{type: :conv} = layer) do
    filters = Map.get(layer, :filters, 32)
    kernel_size = Map.get(layer, :kernel_size, {3, 3})
    activation = Map.get(layer, :activation, :relu)

    Axon.conv(input, filters, kernel_size: kernel_size, activation: activation, padding: :same)
  end

  defp apply_layer(input, %{type: :max_pool} = layer) do
    pool_size = Map.get(layer, :pool_size, {2, 2})
    Axon.max_pool(input, kernel_size: pool_size)
  end

  defp apply_layer(input, %{type: :dropout} = layer) do
    rate = Map.get(layer, :rate, 0.25)
    Axon.dropout(input, rate: rate)
  end

  defp apply_layer(input, %{type: :flatten}), do: Axon.flatten(input)

  defp apply_layer(input, %{type: :dense} = layer) do
    units = Map.get(layer, :units, 128)
    activation = Map.get(layer, :activation, :relu)
    Axon.dense(input, units, activation: activation)
  end

  defp apply_layer(input, %{type: :batch_norm}), do: Axon.batch_norm(input)

  defp apply_layer(input, _layer), do: input

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp normalize_config(config) do
    # Ensure input_shape is in correct format
    input_shape =
      case Map.get(config, :input_shape) do
        {h, w, c} -> {nil, h, w, c}
        {nil, h, w, c} -> {nil, h, w, c}
        shape -> shape
      end

    Map.put(config, :input_shape, input_shape)
  end

  defp ensure_tensor(data) when is_list(data), do: Nx.tensor(data)
  defp ensure_tensor(%Nx.Tensor{} = tensor), do: tensor
  defp ensure_tensor(data), do: Nx.tensor(data)

  defp compute_confidence(output) do
    if Nx.rank(output) > 0 and Nx.axis_size(output, -1) > 1 do
      Nx.reduce_max(output) |> Nx.to_number()
    else
      nil
    end
  end

  defp compute_class(output) do
    if Nx.rank(output) > 0 and Nx.axis_size(output, -1) > 1 do
      Nx.argmax(output, axis: -1) |> Nx.to_number()
    else
      nil
    end
  end

  defp compute_probabilities(output) do
    if Nx.rank(output) > 0 and Nx.axis_size(output, -1) > 1 do
      Nx.to_flat_list(output)
    else
      nil
    end
  end
end
