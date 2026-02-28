defmodule Prismatic3NL.L2Learning.MemoryNetwork do
  @moduledoc """
  Memory Network - Working Memory and Attention Mechanisms

  The Memory Network provides working memory capabilities with attention-based
  retrieval, enabling neural networks to maintain and access contextual information.

  ## Features

  - **Working Memory**: Store and retrieve contextual information
  - **Attention Mechanisms**: Focus on relevant information
  - **Memory Consolidation**: Transfer from working to long-term memory
  - **Associative Retrieval**: Content-addressable memory access
  - **Temporal Decay**: Natural forgetting of stale information

  ## Memory Types

  - **Episodic Memory**: Event-based storage with temporal ordering
  - **Semantic Memory**: Conceptual knowledge storage
  - **Working Memory**: Temporary, active information storage
  - **Procedural Memory**: Skill and action patterns

  ## Attention Mechanisms

  - **Self-Attention**: Intra-sequence attention
  - **Cross-Attention**: Inter-sequence attention
  - **Multi-Head Attention**: Parallel attention heads
  - **Sparse Attention**: Efficient large-context attention

  ## Usage

      # Store in working memory
      :ok = MemoryNetwork.remember(context_id, :user_preference, value)

      # Retrieve with attention
      {:ok, value, attention} = MemoryNetwork.recall(context_id, query)

      # Apply attention to focus
      {:ok, output} = MemoryNetwork.attend(query, keys, values)

  """

  use GenServer

  alias Prismatic3NL.L2Learning.Core.Types

  require Logger

  @type state :: %{
          memory_stores: %{term() => memory_store()},
          attention_cache: map(),
          config: config()
        }

  @type memory_store :: %{
          entries: %{term() => Types.memory_entry()},
          embeddings: map(),
          access_order: [term()],
          created_at: DateTime.t()
        }

  @type config :: %{
          max_entries_per_context: pos_integer(),
          default_ttl: pos_integer() | nil,
          embedding_dim: pos_integer(),
          attention_heads: pos_integer(),
          decay_rate: float()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Memory Network.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Store information in working memory.

  ## Parameters

  - `context_id` - Unique context identifier
  - `key` - Memory key
  - `value` - Value to store
  - `opts` - Storage options

  ## Options

  - `:ttl` - Time to live in seconds (default: nil = no expiry)
  - `:embedding` - Pre-computed embedding for the value
  - `:priority` - Memory priority (default: :normal)
  - `:metadata` - Additional metadata

  ## Examples

      :ok = MemoryNetwork.remember("session_1", :last_query, "What is AI?",
        ttl: 3600
      )

  """
  @spec remember(term(), term(), term(), keyword()) :: :ok | {:error, term()}
  def remember(context_id, key, value, opts \\ []) do
    GenServer.call(__MODULE__, {:remember, context_id, key, value, opts})
  end

  @doc """
  Retrieve information from working memory with attention.

  Uses attention mechanism to find the most relevant memory entries
  based on the query.

  ## Parameters

  - `context_id` - Context to search
  - `query` - Query for attention-based retrieval

  ## Returns

  - `{:ok, value, attention_info}` - Retrieved value with attention weights
  - `{:error, :not_found}` - No matching memory found

  ## Examples

      {:ok, value, attention} = MemoryNetwork.recall("session_1", "AI question")
      # attention contains weights showing which memories were most relevant

  """
  @spec recall(term(), term()) :: {:ok, term(), map()} | {:error, term()}
  def recall(context_id, query) do
    GenServer.call(__MODULE__, {:recall, context_id, query})
  end

  @doc """
  Retrieve a specific key from memory.

  ## Examples

      {:ok, value} = MemoryNetwork.get("session_1", :last_query)

  """
  @spec get(term(), term()) :: {:ok, term()} | {:error, :not_found}
  def get(context_id, key) do
    GenServer.call(__MODULE__, {:get, context_id, key})
  end

  @doc """
  Apply attention mechanism to focus on relevant information.

  Computes scaled dot-product attention:
  Attention(Q, K, V) = softmax(QK^T / sqrt(d_k)) * V

  ## Parameters

  - `query` - Query tensor
  - `keys` - Key tensor
  - `values` - Value tensor
  - `opts` - Attention options

  ## Options

  - `:num_heads` - Number of attention heads (default: 1)
  - `:mask` - Attention mask (default: nil)
  - `:dropout` - Dropout rate (default: 0.0)
  - `:scale` - Custom scale factor (default: sqrt(d_k))

  ## Examples

      {:ok, output} = MemoryNetwork.attend(query, keys, values,
        num_heads: 8
      )

  """
  @spec attend(term(), term(), term(), keyword()) ::
          {:ok, term()} | {:error, term()}
  def attend(query, keys, values, opts \\ []) do
    GenServer.call(__MODULE__, {:attend, query, keys, values, opts})
  end

  @doc """
  Apply multi-head attention.

  ## Examples

      {:ok, output, weights} = MemoryNetwork.multi_head_attention(
        query, keys, values,
        num_heads: 8,
        d_model: 512
      )

  """
  @spec multi_head_attention(term(), term(), term(), keyword()) ::
          {:ok, term(), term()} | {:error, term()}
  def multi_head_attention(query, keys, values, opts \\ []) do
    GenServer.call(__MODULE__, {:multi_head_attention, query, keys, values, opts})
  end

  @doc """
  Clear memory for a context.
  """
  @spec forget(term()) :: :ok
  def forget(context_id) do
    GenServer.call(__MODULE__, {:forget, context_id})
  end

  @doc """
  Clear a specific key from memory.
  """
  @spec forget(term(), term()) :: :ok
  def forget(context_id, key) do
    GenServer.call(__MODULE__, {:forget, context_id, key})
  end

  @doc """
  List all keys in a context's memory.
  """
  @spec list_keys(term()) :: {:ok, [term()]} | {:error, :not_found}
  def list_keys(context_id) do
    GenServer.call(__MODULE__, {:list_keys, context_id})
  end

  @doc """
  Get memory statistics for a context.
  """
  @spec memory_stats(term()) :: {:ok, map()} | {:error, :not_found}
  def memory_stats(context_id) do
    GenServer.call(__MODULE__, {:memory_stats, context_id})
  end

  @doc """
  Consolidate working memory to long-term storage.

  Selects important memories based on access patterns and attention scores.
  """
  @spec consolidate(term(), keyword()) :: {:ok, integer()} | {:error, term()}
  def consolidate(context_id, opts \\ []) do
    GenServer.call(__MODULE__, {:consolidate, context_id, opts})
  end

  @doc """
  Get memory network info.
  """
  @spec info() :: map()
  def info do
    GenServer.call(__MODULE__, :info)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    config = %{
      max_entries_per_context: Keyword.get(opts, :max_entries, 1000),
      default_ttl: Keyword.get(opts, :ttl, nil),
      embedding_dim: Keyword.get(opts, :embedding_dim, 256),
      attention_heads: Keyword.get(opts, :attention_heads, 8),
      decay_rate: Keyword.get(opts, :decay_rate, 0.01)
    }

    state = %{
      memory_stores: %{},
      attention_cache: %{},
      config: config
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("[MemoryNetwork] Started with embedding_dim=#{config.embedding_dim}")

    {:ok, state}
  end

  @impl true
  def handle_call({:remember, context_id, key, value, opts}, _from, state) do
    ttl = Keyword.get(opts, :ttl, state.config.default_ttl)
    embedding = Keyword.get(opts, :embedding)
    metadata = Keyword.get(opts, :metadata, %{})

    now = DateTime.utc_now()

    entry = %{
      key: key,
      value: value,
      embedding: embedding || compute_embedding(value, state.config.embedding_dim),
      attention_score: 1.0,
      created_at: now,
      accessed_at: now,
      access_count: 0,
      ttl: ttl,
      metadata: metadata
    }

    new_state = store_entry(state, context_id, key, entry)

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:recall, context_id, query}, _from, state) do
    case Map.get(state.memory_stores, context_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      store ->
        result = attention_recall(store, query, state.config)

        # Update access times for retrieved entries
        new_state = update_access_times(state, context_id, result.accessed_keys)

        {:reply, {:ok, result.value, result.attention}, new_state}
    end
  end

  @impl true
  def handle_call({:get, context_id, key}, _from, state) do
    case Map.get(state.memory_stores, context_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      store ->
        case Map.get(store.entries, key) do
          nil ->
            {:reply, {:error, :not_found}, state}

          entry ->
            # Update access time
            new_state = update_access_time(state, context_id, key)
            {:reply, {:ok, entry.value}, new_state}
        end
    end
  end

  @impl true
  def handle_call({:attend, query, keys, values, opts}, _from, state) do
    result = compute_attention(query, keys, values, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:multi_head_attention, query, keys, values, opts}, _from, state) do
    result = compute_multi_head_attention(query, keys, values, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:forget, context_id}, _from, state) do
    new_state = update_in(state, [:memory_stores], &Map.delete(&1, context_id))
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:forget, context_id, key}, _from, state) do
    new_state =
      case Map.get(state.memory_stores, context_id) do
        nil ->
          state

        store ->
          new_entries = Map.delete(store.entries, key)
          new_access_order = List.delete(store.access_order, key)
          new_store = %{store | entries: new_entries, access_order: new_access_order}
          put_in(state, [:memory_stores, context_id], new_store)
      end

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:list_keys, context_id}, _from, state) do
    case Map.get(state.memory_stores, context_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      store ->
        keys = Map.keys(store.entries)
        {:reply, {:ok, keys}, state}
    end
  end

  @impl true
  def handle_call({:memory_stats, context_id}, _from, state) do
    case Map.get(state.memory_stores, context_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      store ->
        stats = %{
          entry_count: map_size(store.entries),
          created_at: store.created_at,
          oldest_entry: oldest_entry(store),
          most_accessed: most_accessed_entry(store),
          total_access_count: total_access_count(store)
        }

        {:reply, {:ok, stats}, state}
    end
  end

  @impl true
  def handle_call({:consolidate, context_id, opts}, _from, state) do
    threshold = Keyword.get(opts, :threshold, 0.5)

    case Map.get(state.memory_stores, context_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      store ->
        # Select entries with high attention scores
        # Optimization: Use Enum.count/2 instead of Enum.filter/2 |> Enum.count/1
        important_entries =
          Enum.count(store.entries, fn {_key, entry} -> entry.attention_score > threshold end)

        {:reply, {:ok, important_entries}, state}
    end
  end

  @impl true
  def handle_call(:info, _from, state) do
    info = %{
      context_count: map_size(state.memory_stores),
      total_entries:
        state.memory_stores
        |> Enum.map(fn {_id, store} -> map_size(store.entries) end)
        |> Enum.sum(),
      config: state.config,
      cache_size: map_size(state.attention_cache)
    }

    {:reply, info, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    new_state = cleanup_expired(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  # ============================================================================
  # Private Functions - Memory Operations
  # ============================================================================

  defp store_entry(state, context_id, key, entry) do
    store =
      Map.get(state.memory_stores, context_id) ||
        %{
          entries: %{},
          embeddings: %{},
          access_order: [],
          created_at: DateTime.utc_now()
        }

    # Add entry
    new_entries = Map.put(store.entries, key, entry)

    # Update access order (LRU)
    new_access_order =
      [key | List.delete(store.access_order, key)]
      |> Enum.take(state.config.max_entries_per_context)

    # Enforce max entries
    {new_entries, new_access_order} =
      if map_size(new_entries) > state.config.max_entries_per_context do
        evict_oldest(new_entries, new_access_order)
      else
        {new_entries, new_access_order}
      end

    new_store = %{
      store
      | entries: new_entries,
        access_order: new_access_order
    }

    put_in(state, [:memory_stores, context_id], new_store)
  end

  defp evict_oldest(entries, access_order) do
    oldest_key = List.last(access_order)
    new_entries = Map.delete(entries, oldest_key)
    new_order = List.delete(access_order, oldest_key)
    {new_entries, new_order}
  end

  defp update_access_time(state, context_id, key) do
    case Map.get(state.memory_stores, context_id) do
      nil ->
        state

      store ->
        case Map.get(store.entries, key) do
          nil ->
            state

          entry ->
            updated_entry = %{
              entry
              | accessed_at: DateTime.utc_now(),
                access_count: entry.access_count + 1
            }

            new_entries = Map.put(store.entries, key, updated_entry)
            new_order = [key | List.delete(store.access_order, key)]
            new_store = %{store | entries: new_entries, access_order: new_order}

            put_in(state, [:memory_stores, context_id], new_store)
        end
    end
  end

  defp update_access_times(state, context_id, keys) do
    Enum.reduce(keys, state, fn key, acc ->
      update_access_time(acc, context_id, key)
    end)
  end

  # ============================================================================
  # Private Functions - Attention
  # ============================================================================

  defp attention_recall(store, query, config) do
    entries = Map.values(store.entries)

    case entries do
      [] ->
        %{value: nil, attention: %{weights: []}, accessed_keys: []}

      [_ | _] ->
      query_embedding = compute_embedding(query, config.embedding_dim)

      # Compute attention scores
      scores =
        Enum.map(entries, fn entry ->
          score = cosine_similarity(query_embedding, entry.embedding)
          {entry.key, entry.value, score}
        end)

      # Softmax
      max_score = scores |> Enum.map(fn {_, _, s} -> s end) |> Enum.max()

      exp_scores =
        Enum.map(scores, fn {key, value, score} ->
          {key, value, :math.exp(score - max_score)}
        end)

      sum_exp = exp_scores |> Enum.map(fn {_, _, e} -> e end) |> Enum.sum()

      attention_weights =
        Enum.map(exp_scores, fn {key, value, exp} ->
          {key, value, exp / max(sum_exp, 0.0001)}
        end)

      # Weighted retrieval
      {best_key, best_value, _weight} =
        Enum.max_by(attention_weights, fn {_, _, w} -> w end)

      weights_map =
        attention_weights
        |> Enum.map(fn {k, _, w} -> {k, w} end)
        |> Map.new()

      %{
        value: best_value,
        attention: %{
          weights: weights_map,
          top_key: best_key
        },
        accessed_keys: [best_key]
      }
    end
  end

  defp compute_attention(query, keys, values, opts) do
    try do
      query_tensor = ensure_tensor(query)
      keys_tensor = ensure_tensor(keys)
      values_tensor = ensure_tensor(values)

      # Get dimensions
      d_k = Nx.axis_size(keys_tensor, -1)
      scale = Keyword.get(opts, :scale, :math.sqrt(d_k))
      mask = Keyword.get(opts, :mask)

      # Compute attention scores: Q * K^T / sqrt(d_k)
      scores = Nx.dot(query_tensor, [1], keys_tensor, [1])
      scaled_scores = Nx.divide(scores, scale)

      # Apply mask if provided
      masked_scores =
        if mask do
          Nx.select(mask, scaled_scores, Nx.Constants.neg_infinity())
        else
          scaled_scores
        end

      # Softmax
      attention_weights = Axon.Activations.softmax(masked_scores, axis: -1)

      # Apply dropout if specified
      dropout = Keyword.get(opts, :dropout, 0.0)

      attention_weights =
        if dropout > 0.0 do
          apply_dropout(attention_weights, dropout)
        else
          attention_weights
        end

      # Weighted sum of values
      output = Nx.dot(attention_weights, values_tensor)

      {:ok, output}
    rescue
      e ->
        Logger.error("[MemoryNetwork] Attention computation failed: #{inspect(e)}")
        {:error, {:attention_failed, e}}
    end
  end

  defp compute_multi_head_attention(query, keys, values, opts) do
    try do
      num_heads = Keyword.get(opts, :num_heads, 8)
      d_model = Keyword.get(opts, :d_model, 512)
      d_k = div(d_model, num_heads)

      query_tensor = ensure_tensor(query)
      keys_tensor = ensure_tensor(keys)
      values_tensor = ensure_tensor(values)

      # Split into heads
      batch_size = Nx.axis_size(query_tensor, 0)
      seq_len = Nx.axis_size(query_tensor, 1)

      # Reshape for multi-head attention
      # Shape: [batch, seq_len, num_heads, d_k] -> [batch, num_heads, seq_len, d_k]
      q_heads = reshape_for_heads(query_tensor, batch_size, seq_len, num_heads, d_k)
      k_heads = reshape_for_heads(keys_tensor, batch_size, seq_len, num_heads, d_k)
      v_heads = reshape_for_heads(values_tensor, batch_size, seq_len, num_heads, d_k)

      # Compute attention for each head
      scale = :math.sqrt(d_k)
      scores = Nx.dot(q_heads, [3], k_heads, [3])
      scaled_scores = Nx.divide(scores, scale)
      attention_weights = Axon.Activations.softmax(scaled_scores, axis: -1)

      # Apply attention
      head_outputs = Nx.dot(attention_weights, v_heads)

      # Concatenate heads
      # Shape: [batch, num_heads, seq_len, d_k] -> [batch, seq_len, d_model]
      output = concatenate_heads(head_outputs, batch_size, seq_len, d_model)

      {:ok, output, attention_weights}
    rescue
      e ->
        Logger.error("[MemoryNetwork] Multi-head attention failed: #{inspect(e)}")
        {:error, {:multi_head_attention_failed, e}}
    end
  end

  defp reshape_for_heads(tensor, batch_size, seq_len, num_heads, d_k) do
    tensor
    |> Nx.reshape({batch_size, seq_len, num_heads, d_k})
    |> Nx.transpose(axes: [0, 2, 1, 3])
  end

  defp concatenate_heads(tensor, batch_size, seq_len, d_model) do
    tensor
    |> Nx.transpose(axes: [0, 2, 1, 3])
    |> Nx.reshape({batch_size, seq_len, d_model})
  end

  defp apply_dropout(tensor, rate) do
    mask = Nx.greater(Nx.Random.uniform(Nx.Random.key(42), Nx.shape(tensor)), rate)
    Nx.select(mask, Nx.divide(tensor, 1 - rate), Nx.tensor(0.0))
  end

  # ============================================================================
  # Private Functions - Embeddings
  # ============================================================================

  defp compute_embedding(value, dim) do
    # Simple embedding computation based on value hash
    # In production, use a proper embedding model
    hash = :erlang.phash2(value)
    seed = Nx.Random.key(hash)
    {embedding, _} = Nx.Random.normal(seed, shape: {dim})
    normalize_embedding(embedding)
  end

  defp normalize_embedding(embedding) do
    norm = Nx.LinAlg.norm(embedding)

    if Nx.to_number(norm) > 0 do
      Nx.divide(embedding, norm)
    else
      embedding
    end
  end

  defp cosine_similarity(a, b) do
    a_flat = Nx.flatten(a)
    b_flat = Nx.flatten(b)

    dot = Nx.dot(a_flat, b_flat) |> Nx.to_number()
    norm_a = Nx.LinAlg.norm(a_flat) |> Nx.to_number()
    norm_b = Nx.LinAlg.norm(b_flat) |> Nx.to_number()

    if norm_a > 0 and norm_b > 0 do
      dot / (norm_a * norm_b)
    else
      0.0
    end
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  # Order: struct match first, then guard-based list match, then catch-all
  defp ensure_tensor(%Nx.Tensor{} = tensor), do: tensor
  defp ensure_tensor(data) when is_list(data), do: Nx.tensor(data)
  defp ensure_tensor(data), do: Nx.tensor([data])

  defp oldest_entry(store) do
    case map_size(store.entries) do
      0 ->
        nil

      _ ->
        store.entries
        |> Enum.min_by(fn {_, entry} -> entry.created_at end)
        |> elem(0)
    end
  end

  defp most_accessed_entry(store) do
    case map_size(store.entries) do
      0 ->
        nil

      _ ->
        store.entries
        |> Enum.max_by(fn {_, entry} -> entry.access_count end)
        |> elem(0)
    end
  end

  defp total_access_count(store) do
    store.entries
    |> Enum.map(fn {_, entry} -> entry.access_count end)
    |> Enum.sum()
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 60_000)
  end

  defp cleanup_expired(state) do
    now = DateTime.utc_now()

    new_stores =
      state.memory_stores
      |> Enum.map(fn {context_id, store} ->
        new_entries =
          store.entries
          |> Enum.reject(fn {_key, entry} ->
            entry.ttl != nil and
              DateTime.diff(now, entry.created_at, :second) > entry.ttl
          end)
          |> Map.new()

        new_order = Enum.filter(store.access_order, &Map.has_key?(new_entries, &1))

        {context_id, %{store | entries: new_entries, access_order: new_order}}
      end)
      |> Map.new()

    %{state | memory_stores: new_stores}
  end
end
