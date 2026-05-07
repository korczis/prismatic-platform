defmodule Prismatic.Reasoning.AbductiveReasoner do
  @moduledoc """
  Abductive reasoning implementation for epistemic graphs.

  Generates explanatory hypotheses for observations:
  - **Hypothesis Generation**: Creates plausible explanations for observations
  - **Best Explanation**: Ranks hypotheses by plausibility
  - **Causal Inference**: Identifies potential causal relationships
  - **Anomaly Explanation**: Explains unexpected observations

  Abductive reasoning produces hypotheses that best explain the evidence,
  following the principle of inference to the best explanation.

  ## Performance

  - <100ms for simple cases (1-3 hypotheses)
  - <300ms for complex cases (5-10 hypotheses)

  ## Examples

      iex> {:ok, obs} = MemoryStore.insert_node(:observation, %{event: "Server crash"})
      iex> AbductiveReasoner.generate_hypotheses(MemoryStore, obs.id)
      {:ok, [
        %Node{type: :hypothesis, content: %{explanation: "Out of memory"}},
        %Node{type: :hypothesis, content: %{explanation: "Disk full"}},
        %Node{type: :hypothesis, content: %{explanation: "Network partition"}}
      ]}
  """

  alias Prismatic.Mycelium.EpistemicGraph.{Edge, Node}

  require Logger

  @max_hypotheses_per_observation 5

  @doc """
  Performs abductive inference on the entire graph.

  Generates hypotheses for unexplained observations.

  ## Parameters

  - `store` - Graph store module

  ## Returns

  - `{:ok, [%Node{}]}` - List of hypothesis nodes
  - `{:error, term()}` - Error with reason
  """
  @spec infer(module()) :: {:ok, [Node.t()]} | {:error, term()}
  def infer(store) do
    with {:ok, observations} <- store.list_nodes(%{type: :observation}) do
      # Find observations without explanations
      unexplained =
        Enum.filter(observations, fn obs ->
          not has_explanation?(store, obs.id)
        end)

      hypotheses =
        Enum.reduce(unexplained, [], fn obs, acc ->
          case generate_hypotheses(store, obs.id) do
            {:ok, new_hyps} -> acc ++ new_hyps
            {:error, _} -> acc
          end
        end)

      Logger.debug(
        "Abductive reasoning generated #{length(hypotheses)} hypotheses for #{length(unexplained)} unexplained observations"
      )

      {:ok, hypotheses}
    end
  end

  @doc """
  Generates explanatory hypotheses for a specific observation.

  ## Parameters

  - `store` - Graph store module
  - `observation_id` - Node ID of observation to explain

  ## Returns

  - `{:ok, [%Node{}]}` - List of hypothesis nodes (ranked by plausibility)
  - `{:error, term()}` - Error with reason
  """
  @spec generate_hypotheses(module(), binary()) :: {:ok, [Node.t()]} | {:error, term()}
  def generate_hypotheses(store, observation_id) do
    with {:ok, observation} <- store.get_node(observation_id) do
      # Generate candidate hypotheses
      candidates =
        []
        |> generate_causal_hypotheses(store, observation)
        |> generate_pattern_based_hypotheses(store, observation)
        |> generate_similar_case_hypotheses(store, observation)

      # Rank and select top hypotheses
      ranked = rank_hypotheses(candidates, observation)
      top_hypotheses = Enum.take(ranked, @max_hypotheses_per_observation)

      # Insert hypotheses into store
      inserted =
        Enum.reduce(top_hypotheses, [], fn hypothesis, acc ->
          case insert_hypothesis(store, hypothesis, observation_id) do
            {:ok, node} -> [node | acc]
            {:error, _} -> acc
          end
        end)

      {:ok, Enum.reverse(inserted)}
    end
  end

  # Private functions

  defp has_explanation?(store, observation_id) do
    case store.get_edges(observation_id) do
      {:ok, edges} ->
        Enum.any?(edges, fn edge ->
          edge.to == observation_id && Edge.explains?(edge)
        end)

      {:error, _} ->
        false
    end
  end

  # Generate hypotheses based on known causal relationships
  defp generate_causal_hypotheses(candidates, store, observation) do
    # Look for similar observations that have explanations
    case store.list_nodes(%{type: :observation}) do
      {:ok, all_observations} ->
        # Find observations with similar content
        similar_obs =
          Enum.filter(all_observations, fn obs ->
            obs.id != observation.id &&
              content_similarity(obs.content, observation.content) > 0.6
          end)

        # Extract their explanations as candidate hypotheses
        explanations =
          Enum.reduce(similar_obs, [], fn obs, acc ->
            case get_explanations(store, obs.id) do
              {:ok, exps} -> acc ++ exps
              {:error, _} -> acc
            end
          end)

        # Convert to hypothesis candidates
        hyp_candidates =
          Enum.map(explanations, fn {hypothesis_node, _edge} ->
            %{
              explanation: hypothesis_node.content,
              type: :causal,
              # Discount for transfer
              confidence: hypothesis_node.confidence * 0.8,
              source: :similar_case
            }
          end)

        candidates ++ hyp_candidates

      {:error, _} ->
        candidates
    end
  end

  # Generate hypotheses based on observed patterns
  defp generate_pattern_based_hypotheses(candidates, store, observation) do
    # Look for generalizations that might explain this observation
    case store.list_nodes(%{type: :generalization}) do
      {:ok, generalizations} ->
        # Find relevant generalizations
        relevant =
          Enum.filter(generalizations, fn gen ->
            matches_pattern?(observation, gen)
          end)

        # Create hypotheses from patterns
        pattern_hyps =
          Enum.map(relevant, fn gen ->
            %{
              explanation: %{
                pattern: Map.get(gen.content, :pattern),
                description:
                  "Observation fits pattern: #{Map.get(gen.content, :pattern_description)}"
              },
              type: :pattern_match,
              confidence: gen.confidence * 0.7,
              source: :pattern
            }
          end)

        candidates ++ pattern_hyps

      {:error, _} ->
        candidates
    end
  end

  # Generate hypotheses from similar historical cases
  defp generate_similar_case_hypotheses(candidates, _store, observation) do
    # This would integrate with case-based reasoning
    # For now, generate generic hypotheses based on content
    generic_hypotheses = generate_generic_hypotheses(observation)

    candidates ++ generic_hypotheses
  end

  defp generate_generic_hypotheses(observation) do
    # Generate domain-specific hypotheses based on observation content
    content_keys = Map.keys(observation.content)

    cond do
      # System/Infrastructure observations
      Enum.any?(content_keys, &String.contains?(to_string(&1), "cpu")) ||
          Enum.any?(content_keys, &String.contains?(to_string(&1), "memory")) ->
        [
          %{
            explanation: %{cause: "Resource exhaustion", details: "System resources depleted"},
            type: :system_failure,
            confidence: 0.6,
            source: :generic
          },
          %{
            explanation: %{cause: "Memory leak", details: "Gradual resource consumption"},
            type: :system_failure,
            confidence: 0.5,
            source: :generic
          }
        ]

      # Network observations
      Enum.any?(content_keys, &String.contains?(to_string(&1), "network")) ||
          Enum.any?(content_keys, &String.contains?(to_string(&1), "connection")) ->
        [
          %{
            explanation: %{cause: "Network partition", details: "Loss of network connectivity"},
            type: :network_failure,
            confidence: 0.5,
            source: :generic
          }
        ]

      # Default
      true ->
        [
          %{
            explanation: %{cause: "Unknown cause", details: "Requires further investigation"},
            type: :unknown,
            confidence: 0.3,
            source: :generic
          }
        ]
    end
  end

  defp get_explanations(store, observation_id) do
    case store.get_edges(observation_id) do
      {:ok, edges} ->
        explaining_edges =
          Enum.filter(edges, fn edge ->
            edge.to == observation_id && Edge.explains?(edge)
          end)

        explanations =
          Enum.reduce(explaining_edges, [], fn edge, acc ->
            case store.get_node(edge.from) do
              {:ok, node} -> [{node, edge} | acc]
              {:error, _} -> acc
            end
          end)

        {:ok, explanations}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp content_similarity(content1, content2) when is_map(content1) and is_map(content2) do
    # Jaccard similarity
    keys1 = MapSet.new(Map.keys(content1))
    keys2 = MapSet.new(Map.keys(content2))

    intersection = MapSet.intersection(keys1, keys2)
    union = MapSet.union(keys1, keys2)

    if MapSet.size(union) > 0 do
      MapSet.size(intersection) / MapSet.size(union)
    else
      0.0
    end
  end

  defp content_similarity(_c1, _c2), do: 0.0

  defp matches_pattern?(observation, generalization) do
    pattern = Map.get(generalization.content, :pattern) || %{}

    # Check if observation content matches pattern structure
    Enum.all?(pattern, fn {key, pattern_val} ->
      obs_val = Map.get(observation.content, key)

      cond do
        obs_val == nil ->
          false

        is_map(pattern_val) && Map.get(pattern_val, :type) == :variable ->
          # Variable pattern - any value matches
          true

        true ->
          # Exact match required
          obs_val == pattern_val
      end
    end)
  end

  defp rank_hypotheses(hypotheses, _observation) do
    # Rank by confidence (descending)
    Enum.sort_by(hypotheses, & &1.confidence, :desc)
  end

  defp insert_hypothesis(store, hypothesis_candidate, observation_id) do
    content =
      Map.merge(hypothesis_candidate.explanation, %{
        hypothesis_type: hypothesis_candidate.type,
        generated_for: observation_id
      })

    case store.insert_node(
           :hypothesis,
           content,
           confidence: hypothesis_candidate.confidence,
           source: :inference,
           metadata: %{
             abductive_reasoning: true,
             source: hypothesis_candidate.source,
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
           }
         ) do
      {:ok, hypothesis_node} ->
        # Link hypothesis to observation (hypothesis explains observation)
        store.link_nodes(
          hypothesis_node.id,
          observation_id,
          :explains,
          hypothesis_candidate.confidence
        )

        {:ok, hypothesis_node}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
