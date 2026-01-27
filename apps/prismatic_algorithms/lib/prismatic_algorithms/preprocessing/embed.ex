defmodule PrismaticAlgorithms.Preprocessing.Embed do
  @moduledoc """
  Simple embedding utilities for categorical and discrete data.
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc """
  One-hot encode categorical labels.

  ## Examples

      {:ok, encoded} = PrismaticAlgorithms.Preprocessing.Embed.one_hot([0, 1, 2, 1])
      # Returns: [[1, 0, 0], [0, 1, 0], [0, 0, 1], [0, 1, 0]]

  """
  @spec one_hot(list(non_neg_integer()) | Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def one_hot(labels) when is_list(labels) do
    if Enum.all?(labels, &(is_integer(&1) and &1 >= 0)) do
      max_label = Enum.max(labels, fn -> 0 end)
      num_classes = max_label + 1

      encoded =
        labels
        |> Enum.map(fn label ->
          row = List.duplicate(0, num_classes)
          List.replace_at(row, label, 1)
        end)
        |> Nx.tensor()

      {:ok, encoded}
    else
      {:error, "Labels must be non-negative integers"}
    end
  end

  def one_hot(labels) do
    with {:ok, labels} <- Validate.tensor(labels),
         {:ok, labels} <- Validate.tensor_rank(labels, 1) do
      labels_list = Nx.to_list(labels)
      one_hot(labels_list)
    end
  end

  @doc """
  Positional encoding for sequence data.

  Creates sinusoidal positional encodings commonly used in transformers.

  ## Parameters

  - `seq_length` - Length of the sequence
  - `d_model` - Dimension of the model/embedding
  - `max_freq` - Maximum frequency for positional encoding

  """
  @spec positional_encoding(pos_integer(), pos_integer(), number()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def positional_encoding(seq_length, d_model, max_freq \\ 10_000.0) do
    with {:ok, seq_length} <- Validate.positive_integer(seq_length),
         {:ok, d_model} <- Validate.positive_integer(d_model),
         {:ok, max_freq} <- Validate.number_range(max_freq, 1.0, 1.0e6) do
      try do
        # Create position indices
        positions = Nx.iota({seq_length, 1}) |> Nx.as_type(:f32)

        # Create dimension indices
        dims = Nx.iota({1, div(d_model, 2)}) |> Nx.as_type(:f32)

        # Compute frequencies
        freqs = Nx.pow(max_freq, Nx.multiply(dims, -2.0 / d_model))

        # Compute angles
        angles = Nx.multiply(positions, freqs)

        # Apply sin and cos
        sin_encoding = Nx.sin(angles)
        cos_encoding = Nx.cos(angles)

        # Interleave sin and cos
        encoding = Nx.concatenate([sin_encoding, cos_encoding], axis: 1)

        # Trim to exact d_model size if needed
        encoding =
          if Nx.axis_size(encoding, 1) > d_model do
            encoding[[0..-1//1, 0..(d_model - 1)]]
          else
            encoding
          end

        {:ok, encoding}
      rescue
        e -> {:error, "Positional encoding failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Simple learned embedding lookup.

  Creates a random embedding matrix for vocabulary-based lookups.
  Note: This creates random embeddings, not learned ones.

  ## Parameters

  - `vocab_size` - Size of the vocabulary
  - `embed_dim` - Dimension of embeddings
  - `rng_key` - RNG key for reproducible random generation

  """
  @spec random_embedding_table(pos_integer(), pos_integer(), Nx.Random.key()) ::
          {:ok, Nx.t()} | {:error, String.t()}
  def random_embedding_table(vocab_size, embed_dim, rng_key) do
    with {:ok, vocab_size} <- Validate.positive_integer(vocab_size),
         {:ok, embed_dim} <- Validate.positive_integer(embed_dim),
         {:ok, rng_key} <- Validate.rng_state(rng_key) do
      try do
        # Create random embedding table with Xavier initialization
        scale = :math.sqrt(2.0 / (vocab_size + embed_dim))
        {embeddings, _new_key} =
          Nx.Random.normal(rng_key, shape: {vocab_size, embed_dim})

        embeddings = Nx.multiply(embeddings, scale)
        {:ok, embeddings}
      rescue
        e -> {:error, "Embedding table creation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Lookup embeddings from a table.

  ## Parameters

  - `embedding_table` - The embedding matrix [vocab_size, embed_dim]
  - `indices` - Token indices to look up [batch_size] or [batch_size, seq_len]

  """
  @spec lookup(Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def lookup(embedding_table, indices) do
    with {:ok, embedding_table} <- Validate.tensor(embedding_table),
         {:ok, embedding_table} <- Validate.tensor_rank(embedding_table, 2),
         {:ok, indices} <- Validate.tensor(indices) do
      try do
        # Use Nx.take for embedding lookup
        embeddings = Nx.take(embedding_table, indices)
        {:ok, embeddings}
      rescue
        e -> {:error, "Embedding lookup failed: #{Exception.message(e)}"}
      end
    end
  end
end
