defmodule Prismatic3NL.L2Learning.Networks.RNN do
  @moduledoc """
  Recurrent Neural Network Implementation

  Implements RNN architectures for temporal/sequential processing,
  including LSTM, GRU, and bidirectional variants.

  ## Architecture Options

  - **Simple RNN**: Basic recurrent network
  - **LSTM**: Long Short-Term Memory
  - **GRU**: Gated Recurrent Unit
  - **Bidirectional**: Forward and backward processing

  ## Usage

      config = %{
        input_shape: {100, 64},  # (seq_len, features)
        output_size: 10,
        cell_type: :lstm,
        hidden_size: 128,
        num_layers: 2
      }

      {:ok, model} = RNN.build(config)

  """

  use Prismatic3NL.L2Learning.Core.Behaviour

  require Logger

  @default_config %{
    input_shape: {nil, 100, 64},
    output_size: 10,
    cell_type: :lstm,
    hidden_size: 128,
    num_layers: 2,
    bidirectional: false,
    dropout: 0.2,
    return_sequences: false
  }

  @impl true
  def build(config) do
    config = Map.merge(@default_config, normalize_config(config))

    try do
      model = build_rnn(config)
      {:ok, model}
    rescue
      e ->
        Logger.error("[RNN] Build failed: #{inspect(e)}")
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
        Logger.error("[RNN] Training failed: #{inspect(e)}")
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
        Logger.error("[RNN] Prediction failed: #{inspect(e)}")
        {:error, {:prediction_failed, e}}
    end
  end

  @impl true
  def info(_model) do
    %{
      type: :rnn,
      architecture: "Recurrent Neural Network",
      description: "Temporal/sequential processing with recurrent connections"
    }
  end

  # ============================================================================
  # Architecture Builders
  # ============================================================================

  defp build_rnn(config) do
    %{
      input_shape: input_shape,
      output_size: output_size,
      cell_type: cell_type,
      hidden_size: hidden_size,
      num_layers: num_layers,
      bidirectional: bidirectional,
      dropout: dropout,
      return_sequences: return_sequences
    } = config

    # Input layer
    input = Axon.input("input", shape: input_shape)

    # Stack RNN layers
    rnn_output =
      Enum.reduce(1..num_layers, input, fn layer_idx, acc ->
        is_last = layer_idx == num_layers
        seq_output = if is_last, do: return_sequences, else: true

        acc
        |> add_rnn_layer(cell_type, hidden_size, bidirectional, seq_output, "rnn_#{layer_idx}")
        |> maybe_add_dropout(dropout, not is_last)
      end)

    # Output layer
    if return_sequences do
      # Sequence-to-sequence output
      Axon.dense(rnn_output, output_size, activation: :softmax)
    else
      # Sequence-to-label output
      rnn_output
      |> Axon.dense(hidden_size, activation: :relu)
      |> Axon.dropout(rate: dropout)
      |> Axon.dense(output_size, activation: :softmax)
    end
  end

  defp add_rnn_layer(input, cell_type, hidden_size, bidirectional, return_sequences, name) do
    # Build the recurrent layer
    rnn_layer =
      case cell_type do
        :lstm ->
          Axon.lstm(input, hidden_size, name: name, recurrent_initializer: :glorot_uniform)

        :gru ->
          Axon.gru(input, hidden_size, name: name, recurrent_initializer: :glorot_uniform)

        :simple ->
          # Simple RNN using a custom implementation
          simple_rnn(input, hidden_size, name)

        _ ->
          Axon.lstm(input, hidden_size, name: name, recurrent_initializer: :glorot_uniform)
      end

    # Handle LSTM/GRU output structure
    output =
      case rnn_layer do
        # LSTM returns {output_sequence, {hidden_state, cell_state}}
        %Axon{} = layer ->
          if return_sequences do
            # Get the output sequence from LSTM
            Axon.nx(layer, fn output ->
              case output do
                {seq, _states} -> seq
                other -> other
              end
            end)
          else
            # Get the last hidden state
            Axon.nx(layer, fn output ->
              case output do
                {_seq, {hidden, _cell}} -> hidden
                {seq, _} -> Nx.take(seq, -1, axis: 1)
                other -> other
              end
            end)
          end
      end

    if bidirectional do
      # Build backward pass
      backward =
        case cell_type do
          :lstm ->
            Axon.lstm(reverse_sequence(input), hidden_size,
              name: "#{name}_backward",
              recurrent_initializer: :glorot_uniform
            )

          :gru ->
            Axon.gru(reverse_sequence(input), hidden_size,
              name: "#{name}_backward",
              recurrent_initializer: :glorot_uniform
            )

          _ ->
            Axon.lstm(reverse_sequence(input), hidden_size,
              name: "#{name}_backward",
              recurrent_initializer: :glorot_uniform
            )
        end

      backward_output =
        Axon.nx(backward, fn output ->
          case output do
            {seq, _states} -> seq
            other -> other
          end
        end)

      # Concatenate forward and backward
      Axon.concatenate([output, backward_output], axis: -1)
    else
      output
    end
  end

  defp simple_rnn(input, hidden_size, name) do
    # Simple RNN implementation using dense layers and state
    # This is a simplified version - full implementation would be more complex
    Axon.lstm(input, hidden_size, name: name, recurrent_initializer: :glorot_uniform)
  end

  defp reverse_sequence(input) do
    Axon.nx(input, fn tensor ->
      seq_len = Nx.axis_size(tensor, 1)
      indices = Nx.subtract(seq_len - 1, Nx.iota({seq_len}))
      Nx.take(tensor, indices, axis: 1)
    end)
  end

  defp maybe_add_dropout(layer, rate, add) do
    if add and rate > 0 do
      Axon.dropout(layer, rate: rate)
    else
      layer
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp normalize_config(config) do
    # Ensure input_shape is in correct format (batch, seq_len, features)
    input_shape =
      case Map.get(config, :input_shape) do
        {seq_len, features} -> {nil, seq_len, features}
        {nil, seq_len, features} -> {nil, seq_len, features}
        shape -> shape
      end

    Map.put(config, :input_shape, input_shape)
  end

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
