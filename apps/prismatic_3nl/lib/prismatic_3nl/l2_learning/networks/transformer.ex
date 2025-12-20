defmodule Prismatic3NL.L2Learning.Networks.Transformer do
  @moduledoc """
  Transformer Network Implementation

  Implements the Transformer architecture for sequence modeling tasks,
  including self-attention, multi-head attention, and positional encoding.

  ## Architecture

  ```
  Input Embedding + Positional Encoding
        |
  [Encoder Block] x N
    - Multi-Head Self-Attention
    - Add & Norm
    - Feed-Forward Network
    - Add & Norm
        |
  [Decoder Block] x N (optional)
    - Masked Multi-Head Self-Attention
    - Add & Norm
    - Multi-Head Cross-Attention
    - Add & Norm
    - Feed-Forward Network
    - Add & Norm
        |
  Output Layer
  ```

  ## Usage

      config = %{
        d_model: 512,
        num_heads: 8,
        num_layers: 6,
        d_ff: 2048,
        max_seq_len: 512,
        vocab_size: 30000
      }

      {:ok, model} = Transformer.build(config)

  """

  use Prismatic3NL.L2Learning.Core.Behaviour

  require Logger

  @default_config %{
    d_model: 256,
    num_heads: 8,
    num_layers: 4,
    d_ff: 1024,
    max_seq_len: 512,
    vocab_size: 10000,
    dropout: 0.1,
    output_size: 10,
    encoder_only: true
  }

  @impl true
  def build(config) do
    config = Map.merge(@default_config, config)

    try do
      model = build_transformer(config)
      {:ok, model}
    rescue
      e ->
        Logger.error("[Transformer] Build failed: #{inspect(e)}")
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

      loss = determine_loss(opts)

      loop =
        model
        |> Axon.Loop.trainer(loss, optimizer)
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
        Logger.error("[Transformer] Training failed: #{inspect(e)}")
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
        Logger.error("[Transformer] Prediction failed: #{inspect(e)}")
        {:error, {:prediction_failed, e}}
    end
  end

  @impl true
  def info(_model) do
    %{
      type: :transformer,
      architecture: "Transformer",
      description: "Self-attention based sequence model"
    }
  end

  # ============================================================================
  # Private Functions - Model Building
  # ============================================================================

  defp build_transformer(config) do
    %{
      d_model: d_model,
      num_heads: num_heads,
      num_layers: num_layers,
      d_ff: d_ff,
      max_seq_len: max_seq_len,
      dropout: dropout,
      output_size: output_size,
      encoder_only: encoder_only
    } = config

    # Input layer
    input = Axon.input("input", shape: {nil, max_seq_len, d_model})

    # Add positional encoding
    encoded = add_positional_encoding(input, max_seq_len, d_model)

    # Encoder layers
    encoded =
      Enum.reduce(1..num_layers, encoded, fn layer_idx, acc ->
        encoder_layer(acc, d_model, num_heads, d_ff, dropout, "encoder_#{layer_idx}")
      end)

    # Output projection
    if encoder_only do
      # Classification head
      encoded
      |> Axon.flatten()
      |> Axon.dense(d_ff, activation: :relu)
      |> Axon.dropout(rate: dropout)
      |> Axon.dense(output_size, activation: :softmax)
    else
      # Sequence-to-sequence output
      Axon.dense(encoded, output_size, activation: :softmax)
    end
  end

  defp add_positional_encoding(input, max_seq_len, d_model) do
    # Learnable positional embeddings
    pos_embedding = Axon.param("pos_embedding", {1, max_seq_len, d_model})

    Axon.layer(
      fn input, pos_emb, _opts ->
        Nx.add(input, pos_emb)
      end,
      [input, pos_embedding],
      name: "positional_encoding"
    )
  end

  defp encoder_layer(input, d_model, num_heads, d_ff, dropout, name) do
    # Multi-head self-attention
    attention_output = multi_head_attention(input, input, input, d_model, num_heads, "#{name}_attention")

    # Add & Norm
    normed1 = add_and_norm(input, attention_output, d_model, dropout, "#{name}_norm1")

    # Feed-forward network
    ff_output = feed_forward(normed1, d_model, d_ff, dropout, "#{name}_ff")

    # Add & Norm
    add_and_norm(normed1, ff_output, d_model, dropout, "#{name}_norm2")
  end

  defp multi_head_attention(query, key, value, d_model, num_heads, name) do
    d_k = div(d_model, num_heads)

    # Project Q, K, V
    q = Axon.dense(query, d_model, name: "#{name}_q")
    k = Axon.dense(key, d_model, name: "#{name}_k")
    v = Axon.dense(value, d_model, name: "#{name}_v")

    # Compute attention
    attention = Axon.layer(
      fn q_proj, k_proj, v_proj, _opts ->
        scaled_dot_product_attention(q_proj, k_proj, v_proj, d_k, num_heads)
      end,
      [q, k, v],
      name: "#{name}_scaled_attention"
    )

    # Output projection
    Axon.dense(attention, d_model, name: "#{name}_output")
  end

  defp scaled_dot_product_attention(q, k, v, d_k, num_heads) do
    batch_size = Nx.axis_size(q, 0)
    seq_len = Nx.axis_size(q, 1)
    d_model = Nx.axis_size(q, 2)

    # Reshape for multi-head: [batch, seq, heads, d_k]
    q_heads = Nx.reshape(q, {batch_size, seq_len, num_heads, d_k})
    k_heads = Nx.reshape(k, {batch_size, seq_len, num_heads, d_k})
    v_heads = Nx.reshape(v, {batch_size, seq_len, num_heads, d_k})

    # Transpose to [batch, heads, seq, d_k]
    q_heads = Nx.transpose(q_heads, axes: [0, 2, 1, 3])
    k_heads = Nx.transpose(k_heads, axes: [0, 2, 1, 3])
    v_heads = Nx.transpose(v_heads, axes: [0, 2, 1, 3])

    # Attention scores
    scale = :math.sqrt(d_k)
    scores = Nx.dot(q_heads, [3], k_heads, [3])
    scores = Nx.divide(scores, scale)

    # Softmax
    attention_weights = Nx.softmax(scores, axis: -1)

    # Apply attention
    output = Nx.dot(attention_weights, v_heads)

    # Reshape back to [batch, seq, d_model]
    output = Nx.transpose(output, axes: [0, 2, 1, 3])
    Nx.reshape(output, {batch_size, seq_len, d_model})
  end

  defp feed_forward(input, d_model, d_ff, dropout, name) do
    input
    |> Axon.dense(d_ff, activation: :relu, name: "#{name}_ff1")
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(d_model, name: "#{name}_ff2")
  end

  defp add_and_norm(input, sublayer_output, d_model, dropout, name) do
    # Residual connection
    residual = Axon.layer(
      fn x, y, _opts -> Nx.add(x, y) end,
      [input, Axon.dropout(sublayer_output, rate: dropout)],
      name: "#{name}_residual"
    )

    # Layer normalization
    Axon.layer_norm(residual, name: "#{name}_layer_norm", epsilon: 1.0e-6)
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp ensure_tensor(data) when is_list(data), do: Nx.tensor(data)
  defp ensure_tensor(%Nx.Tensor{} = tensor), do: tensor
  defp ensure_tensor(data), do: Nx.tensor(data)

  defp determine_loss(opts) do
    case Keyword.get(opts, :task, :classification) do
      :classification -> :categorical_cross_entropy
      :regression -> :mean_squared_error
      :sequence -> :categorical_cross_entropy
      _ -> :categorical_cross_entropy
    end
  end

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
