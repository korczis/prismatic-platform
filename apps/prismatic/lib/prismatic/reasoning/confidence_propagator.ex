defmodule Prismatic.Reasoning.ConfidencePropagator do
  @moduledoc """
  Confidence propagation algorithm for epistemic graphs.

  Implements iterative confidence updates with:
  - Sigmoid activation function for bounded confidence
  - Temporal decay for time-sensitive knowledge
  - Support/contradiction aggregation
  - Convergence detection

  ## Algorithm

  For each node:
  1. Aggregate support: `support_sum = Σ(weight * confidence)` for supporting edges
  2. Aggregate contradiction: `contra_sum = Σ(weight * confidence)` for contradicting edges
  3. Apply sigmoid: `confidence_new = sigmoid(support_sum - contra_sum)`
  4. Apply temporal decay: `c(t) = c0 * exp(-λ * Δt)`
  5. Repeat until convergence (|Δconfidence| < threshold)

  ## Performance

  - <10ms per node for simple graphs
  - <100ms for graphs with 100 nodes
  - Convergence typically in 3-10 iterations

  ## Examples

      iex> ConfidencePropagator.propagate(MemoryStore, node_id)
      {:ok, %{updated_nodes: [id1, id2], iterations: 5, converged: true}}

      iex> ConfidencePropagator.propagate(MemoryStore, node_id,
      ...>   max_iterations: 50,
      ...>   convergence_threshold: 0.001,
      ...>   decay_lambda: 0.0005
      ...> )
      {:ok, %{updated_nodes: [...], iterations: 12, converged: true}}
  """

  alias Prismatic.Mycelium.EpistemicGraph.Edge

  require Logger

  @default_max_iterations 100
  @default_convergence_threshold 0.01
  @default_decay_lambda 0.001
  @sigmoid_steepness 1.0

  @type propagation_result :: %{
          updated_nodes: [binary()],
          iterations: non_neg_integer(),
          converged: boolean(),
          final_confidences: %{binary() => float()}
        }

  @doc """
  Propagates confidence updates starting from a given node.

  ## Parameters

  - `store` - Graph store module
  - `start_node_id` - Starting node UUID
  - `opts` - Options:
    - `:max_iterations` - Maximum iterations (default: 100)
    - `:convergence_threshold` - Convergence threshold (default: 0.01)
    - `:decay_lambda` - Temporal decay factor (default: 0.001)
    - `:visited` - Set of visited nodes (internal, for recursion)

  ## Returns

  - `{:ok, propagation_result}` - Propagation results with statistics
  - `{:error, term()}` - Error with reason
  """
  @spec propagate(module(), binary(), keyword()) ::
          {:ok, propagation_result()} | {:error, term()}
  @spec propagate(term(), term(), term()) :: term()
  def propagate(store, start_node_id, opts \\ []) do
    max_iterations = Keyword.get(opts, :max_iterations, @default_max_iterations)
    threshold = Keyword.get(opts, :convergence_threshold, @default_convergence_threshold)
    decay_lambda = Keyword.get(opts, :decay_lambda, @default_decay_lambda)

    # Get all nodes reachable from start node
    case get_reachable_nodes(store, start_node_id) do
      {:ok, reachable_ids} ->
        Logger.debug(
          "Propagating confidence from #{start_node_id} to #{length(reachable_ids)} nodes"
        )

        result =
          iterative_propagation(
            store,
            reachable_ids,
            max_iterations,
            threshold,
            decay_lambda
          )

        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Calculates new confidence for a node based on its edges.

  ## Parameters

  - `store` - Graph store module
  - `node_id` - Node UUID
  - `decay_lambda` - Temporal decay factor

  ## Returns

  - `{:ok, new_confidence}` - Updated confidence value
  - `{:error, term()}` - Error with reason
  """
  @spec calculate_node_confidence(module(), binary(), float()) ::
          {:ok, float()} | {:error, term()}
  @spec calculate_node_confidence(term(), term(), term()) :: term()
  def calculate_node_confidence(store, node_id, decay_lambda \\ @default_decay_lambda) do
    with {:ok, node} <- store.get_node(node_id),
         {:ok, edges} <- store.get_edges(node_id) do
      # Separate supporting and contradicting edges
      {supporting, contradicting} =
        Enum.split_with(edges, fn edge ->
          edge.to == node_id && Edge.supports?(edge)
        end)

      # Also check for contradicting edges
      contradicting =
        contradicting ++
          Enum.filter(edges, fn edge ->
            edge.to == node_id && Edge.contradicts?(edge)
          end)

      # Calculate support sum
      support_sum =
        Enum.reduce(supporting, 0.0, fn edge, acc ->
          case store.get_node(edge.from) do
            {:ok, source_node} -> acc + edge.weight * source_node.confidence
            _ -> acc
          end
        end)

      # Calculate contradiction sum
      contra_sum =
        Enum.reduce(contradicting, 0.0, fn edge, acc ->
          case store.get_node(edge.from) do
            {:ok, source_node} -> acc + edge.weight * source_node.confidence
            _ -> acc
          end
        end)

      # Apply sigmoid activation
      net_influence = support_sum - contra_sum
      base_confidence = sigmoid(net_influence, @sigmoid_steepness)

      # Apply temporal decay
      time_delta =
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), node.timestamp, :second)

      decayed_confidence = base_confidence * :math.exp(-decay_lambda * time_delta)

      # Clamp to [0.0, 1.0]
      final_confidence = max(0.0, min(1.0, decayed_confidence))

      {:ok, final_confidence}
    end
  end

  # Private functions

  defp iterative_propagation(store, node_ids, max_iterations, threshold, decay_lambda) do
    initial_confidences = get_current_confidences(store, node_ids)

    do_propagation(
      store,
      node_ids,
      initial_confidences,
      0,
      max_iterations,
      threshold,
      decay_lambda
    )
  end

  defp do_propagation(
         store,
         node_ids,
         current_confidences,
         iteration,
         max_iterations,
         threshold,
         decay_lambda
       ) do
    if iteration >= max_iterations do
      build_non_converged_result(node_ids, iteration, current_confidences, max_iterations)
    else
      new_confidences =
        calculate_new_confidences(store, node_ids, current_confidences, decay_lambda)

      max_change = calculate_max_change(node_ids, current_confidences, new_confidences)

      if max_change < threshold do
        build_converged_result(store, node_ids, iteration, new_confidences, max_change)
      else
        do_propagation(
          store,
          node_ids,
          new_confidences,
          iteration + 1,
          max_iterations,
          threshold,
          decay_lambda
        )
      end
    end
  end

  defp build_non_converged_result(node_ids, iteration, current_confidences, max_iterations) do
    Logger.warning("Confidence propagation did not converge after #{max_iterations} iterations")

    %{
      updated_nodes: node_ids,
      iterations: iteration,
      converged: false,
      final_confidences: current_confidences
    }
  end

  defp calculate_new_confidences(store, node_ids, current_confidences, decay_lambda) do
    Enum.reduce(node_ids, %{}, fn node_id, acc ->
      case calculate_node_confidence(store, node_id, decay_lambda) do
        {:ok, new_conf} -> Map.put(acc, node_id, new_conf)
        {:error, _} -> Map.put(acc, node_id, Map.get(current_confidences, node_id, 0.5))
      end
    end)
  end

  defp calculate_max_change(node_ids, current_confidences, new_confidences) do
    Enum.reduce(node_ids, 0.0, fn node_id, max_acc ->
      old_conf = Map.get(current_confidences, node_id, 0.5)
      new_conf = Map.get(new_confidences, node_id, 0.5)
      change = abs(new_conf - old_conf)
      max(max_acc, change)
    end)
  end

  defp build_converged_result(store, node_ids, iteration, new_confidences, max_change) do
    updated_nodes =
      Enum.filter(node_ids, fn node_id ->
        new_conf = Map.get(new_confidences, node_id)

        case store.update_confidence(node_id, new_conf) do
          {:ok, _} -> true
          {:error, _} -> false
        end
      end)

    Logger.debug(
      "Confidence propagation converged in #{iteration + 1} iterations (max_change: #{Float.round(max_change, 4)})"
    )

    %{
      updated_nodes: updated_nodes,
      iterations: iteration + 1,
      converged: true,
      final_confidences: new_confidences
    }
  end

  defp get_current_confidences(store, node_ids) do
    Enum.reduce(node_ids, %{}, fn node_id, acc ->
      case store.get_node(node_id) do
        {:ok, node} -> Map.put(acc, node_id, node.confidence)
        {:error, _} -> Map.put(acc, node_id, 0.5)
      end
    end)
  end

  defp get_reachable_nodes(store, start_node_id) do
    case store.get_node(start_node_id) do
      {:ok, _node} ->
        visited = MapSet.new([start_node_id])
        {:ok, traverse_graph(store, [start_node_id], visited)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp traverse_graph(_store, [], visited) do
    MapSet.to_list(visited)
  end

  defp traverse_graph(store, [current_id | rest], visited) do
    case store.get_edges(current_id) do
      {:ok, edges} ->
        # Get all connected nodes
        neighbors =
          Enum.reduce(edges, [], fn edge, acc ->
            neighbor_id = if edge.from == current_id, do: edge.to, else: edge.from

            if MapSet.member?(visited, neighbor_id) do
              acc
            else
              [neighbor_id | acc]
            end
          end)

        new_visited =
          Enum.reduce(neighbors, visited, fn id, acc ->
            MapSet.put(acc, id)
          end)

        traverse_graph(store, neighbors ++ rest, new_visited)

      {:error, _} ->
        traverse_graph(store, rest, visited)
    end
  end

  @doc """
  Sigmoid activation function.

  ## Formula

  `sigmoid(x) = 1 / (1 + exp(-steepness * x))`

  ## Parameters

  - `x` - Input value
  - `steepness` - Sigmoid steepness (default: 1.0)

  ## Returns

  - Float in range [0.0, 1.0]

  ## Examples

      iex> ConfidencePropagator.sigmoid(0.0)
      0.5

      iex> ConfidencePropagator.sigmoid(5.0)
      0.9933...
  """
  @spec sigmoid(float(), float()) :: float()
  def sigmoid(x, steepness \\ @sigmoid_steepness) do
    1.0 / (1.0 + :math.exp(-steepness * x))
  end
end
