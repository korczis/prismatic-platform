defmodule Prismatic3NL.L2Learning.Networks.Attention do
  @moduledoc """
  Attention Mechanism Implementation

  Implements various attention mechanisms for focusing on relevant
  parts of input sequences or features.

  ## Attention Types

  - **Scaled Dot-Product**: Standard transformer attention
  - **Multi-Head**: Parallel attention heads
  - **Additive (Bahdanau)**: Additive attention for seq2seq
  - **Multiplicative (Luong)**: Dot-product variants
  - **Self-Attention**: Intra-sequence attention
  - **Cross-Attention**: Inter-sequence attention

  ## Usage

      config = %{
        d_model: 256,
        num_heads: 8,
        attention_type: :multi_head
      }

      {:ok, model} = Attention.build(config)

  """

  use Prismatic3NL.L2Learning.Core.Behaviour

  require Logger

  @default_config %{
    input_shape: {nil, 64, 256},
    d_model: 256,
    num_heads: 8,
    d_ff: 1024,
    attention_type: :multi_head,
    dropout: 0.1,
    output_size: 10
  }

  @impl true
  def build(config) do
    config = Map.merge(@default_config, config)

    try do
      model =
        case config.attention_type do
          :multi_head -> build_multi_head_attention(config)
          :self -> build_self_attention(config)
          :cross -> build_cross_attention(config)
          :additive -> build_additive_attention(config)
          :multiplicative -> build_multiplicative_attention(config)
          _ -> build_multi_head_attention(config)
        end

      {:ok, model}
    rescue
      e ->
        Logger.error("[Attention] Build failed: #{inspect(e)}")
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
        Logger.error("[Attention] Training failed: #{inspect(e)}")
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
        Logger.error("[Attention] Prediction failed: #{inspect(e)}")
        {:error, {:prediction_failed, e}}
    end
  end

  @impl true
  def info(_model) do
    %{
      type: :attention,
      architecture: "Attention Network",
      description: "Attention-based feature focusing"
    }
  end

  # ============================================================================
  # Attention Builders
  # ============================================================================

  defp build_multi_head_attention(config) do
    %{
      input_shape: input_shape,
      d_model: d_model,
      num_heads: num_heads,
      d_ff: d_ff,
      dropout: dropout,
      output_size: output_size
    } = config

    input = Axon.input("input", shape: input_shape)

    # Multi-head self-attention
    attention_output = multi_head_self_attention(input, d_model, num_heads, dropout, "mha")

    # Add & Norm
    normed = add_and_norm(input, attention_output, dropout, "norm1")

    # Feed-forward
    ff_output = feed_forward(normed, d_model, d_ff, dropout, "ff")

    # Add & Norm
    normed2 = add_and_norm(normed, ff_output, dropout, "norm2")

    # Output
    normed2
    |> Axon.global_avg_pool()
    |> Axon.dense(d_ff, activation: :relu)
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(output_size, activation: :softmax)
  end

  defp build_self_attention(config) do
    %{
      input_shape: input_shape,
      d_model: d_model,
      dropout: dropout,
      output_size: output_size
    } = config

    input = Axon.input("input", shape: input_shape)

    # Self-attention
    q = Axon.dense(input, d_model, name: "query")
    k = Axon.dense(input, d_model, name: "key")
    v = Axon.dense(input, d_model, name: "value")

    attention = scaled_dot_product_attention(q, k, v, d_model, "self_attention")

    attention
    |> Axon.global_avg_pool()
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(output_size, activation: :softmax)
  end

  defp build_cross_attention(config) do
    %{
      input_shape: input_shape,
      d_model: d_model,
      dropout: dropout,
      output_size: output_size
    } = config

    # Two inputs for cross-attention
    query_input = Axon.input("query", shape: input_shape)
    context_input = Axon.input("context", shape: input_shape)

    # Project query from query_input, keys and values from context
    q = Axon.dense(query_input, d_model, name: "query_proj")
    k = Axon.dense(context_input, d_model, name: "key_proj")
    v = Axon.dense(context_input, d_model, name: "value_proj")

    attention = scaled_dot_product_attention(q, k, v, d_model, "cross_attention")

    attention
    |> Axon.global_avg_pool()
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(output_size, activation: :softmax)
  end

  defp build_additive_attention(config) do
    %{
      input_shape: input_shape,
      d_model: d_model,
      dropout: dropout,
      output_size: output_size
    } = config

    input = Axon.input("input", shape: input_shape)

    # Additive (Bahdanau) attention
    # score = v^T * tanh(W_q * Q + W_k * K)
    query_proj = Axon.dense(input, d_model, name: "query_additive")
    key_proj = Axon.dense(input, d_model, name: "key_additive")

    # Add query and key projections
    combined = Axon.add(query_proj, key_proj)
    |> Axon.tanh()

    # Score projection
    scores = Axon.dense(combined, 1, name: "attention_score")
    |> Axon.softmax(axis: 1)

    # Apply attention
    attended = Axon.multiply(input, scores)
    |> Axon.nx(fn x -> Nx.sum(x, axes: [1]) end)

    attended
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(output_size, activation: :softmax)
  end

  defp build_multiplicative_attention(config) do
    %{
      input_shape: input_shape,
      d_model: d_model,
      dropout: dropout,
      output_size: output_size
    } = config

    input = Axon.input("input", shape: input_shape)

    # Multiplicative (Luong) attention
    # score = Q * W * K^T
    query_proj = Axon.dense(input, d_model, name: "query_mult")
    key_proj = Axon.dense(input, d_model, name: "key_mult")

    # Dot product attention
    attention = Axon.layer(
      fn q, k, _opts ->
        scores = Nx.dot(q, [2], k, [2])
        scale = :math.sqrt(Nx.axis_size(q, -1))
        scaled = Nx.divide(scores, scale)
        Nx.softmax(scaled, axis: -1)
      end,
      [query_proj, key_proj],
      name: "multiplicative_attention"
    )

    # Apply attention to values (using input as values)
    attended = Axon.layer(
      fn attn, values, _opts ->
        Nx.dot(attn, values)
      end,
      [attention, input],
      name: "attended_output"
    )

    attended
    |> Axon.global_avg_pool()
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(output_size, activation: :softmax)
  end

  # ============================================================================
  # Attention Components
  # ============================================================================

  defp multi_head_self_attention(input, d_model, num_heads, dropout, name) do
    d_k = div(d_model, num_heads)

    # Linear projections
    q = Axon.dense(input, d_model, name: "#{name}_q")
    k = Axon.dense(input, d_model, name: "#{name}_k")
    v = Axon.dense(input, d_model, name: "#{name}_v")

    # Multi-head attention computation
    attention_output = Axon.layer(
      fn q_proj, k_proj, v_proj, _opts ->
        compute_multi_head(q_proj, k_proj, v_proj, num_heads, d_k)
      end,
      [q, k, v],
      name: "#{name}_mh_attention"
    )

    # Output projection with dropout
    attention_output
    |> Axon.dense(d_model, name: "#{name}_output")
    |> Axon.dropout(rate: dropout)
  end

  defp compute_multi_head(q, k, v, num_heads, d_k) do
    batch_size = Nx.axis_size(q, 0)
    seq_len = Nx.axis_size(q, 1)
    d_model = Nx.axis_size(q, 2)

    # Reshape to [batch, seq, heads, d_k] then transpose to [batch, heads, seq, d_k]
    q_heads = q |> Nx.reshape({batch_size, seq_len, num_heads, d_k}) |> Nx.transpose(axes: [0, 2, 1, 3])
    k_heads = k |> Nx.reshape({batch_size, seq_len, num_heads, d_k}) |> Nx.transpose(axes: [0, 2, 1, 3])
    v_heads = v |> Nx.reshape({batch_size, seq_len, num_heads, d_k}) |> Nx.transpose(axes: [0, 2, 1, 3])

    # Attention scores
    scale = :math.sqrt(d_k)
    scores = Nx.dot(q_heads, [3], k_heads, [3]) |> Nx.divide(scale)
    attention_weights = Nx.softmax(scores, axis: -1)

    # Apply attention
    output = Nx.dot(attention_weights, v_heads)

    # Reshape back to [batch, seq, d_model]
    output
    |> Nx.transpose(axes: [0, 2, 1, 3])
    |> Nx.reshape({batch_size, seq_len, d_model})
  end

  defp scaled_dot_product_attention(q, k, v, _d_model, name) do
    Axon.layer(
      fn query, key, value, _opts ->
        d_k = Nx.axis_size(query, -1)
        scale = :math.sqrt(d_k)

        scores = Nx.dot(query, [2], key, [2])
        scaled_scores = Nx.divide(scores, scale)
        attention_weights = Nx.softmax(scaled_scores, axis: -1)

        Nx.dot(attention_weights, value)
      end,
      [q, k, v],
      name: name
    )
  end

  defp add_and_norm(input, sublayer_output, dropout, name) do
    # Residual connection with dropout
    residual = Axon.layer(
      fn x, y, _opts -> Nx.add(x, y) end,
      [input, Axon.dropout(sublayer_output, rate: dropout)],
      name: "#{name}_residual"
    )

    # Layer normalization
    Axon.layer_norm(residual, name: "#{name}_layer_norm", epsilon: 1.0e-6)
  end

  defp feed_forward(input, d_model, d_ff, dropout, name) do
    input
    |> Axon.dense(d_ff, activation: :relu, name: "#{name}_ff1")
    |> Axon.dropout(rate: dropout)
    |> Axon.dense(d_model, name: "#{name}_ff2")
  end

  # ============================================================================
  # Public Attention Functions
  # ============================================================================

  @doc """
  Compute scaled dot-product attention.

  ## Parameters

  - `query` - Query tensor [batch, seq_q, d_k]
  - `key` - Key tensor [batch, seq_k, d_k]
  - `value` - Value tensor [batch, seq_k, d_v]
  - `opts` - Options (mask, dropout)

  ## Returns

  {output, attention_weights}
  """
  @spec compute_attention(Nx.Tensor.t(), Nx.Tensor.t(), Nx.Tensor.t(), keyword()) ::
          {Nx.Tensor.t(), Nx.Tensor.t()}
  def compute_attention(query, key, value, opts \\ []) do
    mask = Keyword.get(opts, :mask)
    dropout_rate = Keyword.get(opts, :dropout, 0.0)

    d_k = Nx.axis_size(query, -1)
    scale = :math.sqrt(d_k)

    # QK^T / sqrt(d_k)
    scores = Nx.dot(query, [2], key, [2])
    scaled_scores = Nx.divide(scores, scale)

    # Apply mask if provided
    masked_scores =
      if mask do
        Nx.select(mask, scaled_scores, Nx.Constants.neg_infinity())
      else
        scaled_scores
      end

    # Softmax
    attention_weights = Nx.softmax(masked_scores, axis: -1)

    # Apply dropout
    attention_weights =
      if dropout_rate > 0.0 do
        dropout_mask = Nx.greater(Nx.Random.uniform(Nx.Random.key(42), Nx.shape(attention_weights)), dropout_rate)
        Nx.select(dropout_mask, Nx.divide(attention_weights, 1 - dropout_rate), Nx.tensor(0.0))
      else
        attention_weights
      end

    # Apply attention to values
    output = Nx.dot(attention_weights, value)

    {output, attention_weights}
  end

  @doc """
  Create a causal attention mask.

  Prevents attending to future positions in the sequence.
  """
  @spec causal_mask(pos_integer()) :: Nx.Tensor.t()
  def causal_mask(seq_len) do
    # Create lower triangular matrix
    Nx.triu(Nx.broadcast(1, {seq_len, seq_len}), k: 1)
    |> Nx.equal(0)
  end

  @doc """
  Create a padding attention mask.

  Prevents attending to padding tokens.
  """
  @spec padding_mask(Nx.Tensor.t(), integer()) :: Nx.Tensor.t()
  def padding_mask(sequence, pad_token \\ 0) do
    Nx.not_equal(sequence, pad_token)
    |> Nx.new_axis(1)
    |> Nx.new_axis(2)
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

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
