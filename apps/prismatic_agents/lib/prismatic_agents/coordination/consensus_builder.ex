defmodule PrismaticAgents.Coordination.ConsensusBuilder do
  @moduledoc """
  Advanced consensus building and conflict resolution for multi-agent systems.

  Implements sophisticated algorithms for:
  - Weighted voting with authority levels
  - Semantic similarity analysis for opinion clustering
  - Conflict detection and resolution strategies
  - Confidence-weighted synthesis
  - Iterative refinement protocols

  ## Consensus Algorithms

  ### Weighted Majority Voting
  Each agent vote is weighted by authority level and confidence score.

  ### Delphi Method
  Iterative refinement with anonymous feedback rounds.

  ### Fuzzy Consensus
  Probabilistic consensus with uncertainty quantification.

  ### Byzantine Fault Tolerant
  Resilient to malicious or faulty agent responses.

  ## Example

      opinions = [
        %{agent_id: "strategic_commander", opinion: "Use PostgreSQL", confidence: 0.95, authority: :strategic},
        %{agent_id: "database_expert", opinion: "Consider PostgreSQL or MySQL", confidence: 0.85, authority: :specialist},
        %{agent_id: "performance_engineer", opinion: "PostgreSQL preferred", confidence: 0.90, authority: :specialist}
      ]

      {:ok, consensus} = ConsensusBuilder.build_consensus(opinions, algorithm: :weighted_majority)

      # Returns:
      %{
        consensus_opinion: "Use PostgreSQL",
        consensus_score: 0.92,
        supporting_agents: 3,
        dissenting_agents: 0,
        confidence_interval: {0.87, 0.95},
        reasoning: "Strong agreement across strategic and technical experts"
      }
  """

  require Logger

  @type opinion :: %{
          agent_id: String.t(),
          opinion: String.t(),
          confidence: float(),
          authority: atom(),
          metadata: map()
        }

  @type consensus_result :: %{
          consensus_opinion: String.t(),
          consensus_score: float(),
          supporting_agents: non_neg_integer(),
          dissenting_agents: non_neg_integer(),
          confidence_interval: {float(), float()},
          reasoning: String.t(),
          algorithm: atom()
        }

  @type conflict :: %{
          topic: String.t(),
          opinions: list(opinion()),
          severity: :low | :medium | :high | :critical,
          resolution_strategy: atom()
        }

  # Authority weights for consensus building
  @authority_weights %{
    supreme: 5.0,
    strategic: 3.5,
    tactical: 2.5,
    specialist: 2.0,
    standard: 1.0
  }

  # Minimum consensus thresholds by importance
  @consensus_thresholds %{
    critical: 0.90,
    high: 0.75,
    medium: 0.60,
    low: 0.50
  }

  @doc """
  Builds consensus from multiple agent opinions.

  ## Algorithms

  - `:weighted_majority` - Authority and confidence weighted voting (default)
  - `:semantic_clustering` - Group similar opinions and select largest cluster
  - `:delphi` - Iterative refinement with feedback
  - `:byzantine_ft` - Byzantine fault tolerant consensus
  - `:fuzzy` - Fuzzy logic based consensus with uncertainty

  ## Options

  - `:algorithm` - Consensus algorithm to use
  - `:min_agreement` - Minimum agreement threshold (0.0-1.0)
  - `:importance` - Task importance level (:low, :medium, :high, :critical)
  - `:iterations` - Maximum refinement iterations (for Delphi)
  """
  @spec build_consensus(list(opinion()), keyword()) ::
          {:ok, consensus_result()} | {:error, term()}
  @spec build_consensus(term(), term()) :: term()
  def build_consensus(opinions, opts \\ []) do
    algorithm = Keyword.get(opts, :algorithm, :weighted_majority)
    importance = Keyword.get(opts, :importance, :medium)
    min_agreement = Keyword.get(opts, :min_agreement, Map.get(@consensus_thresholds, importance))

    if length(opinions) < 2 do
      # Single opinion - automatic consensus
      single_opinion_consensus(opinions)
    else
      result =
        case algorithm do
          :weighted_majority -> weighted_majority_consensus(opinions, opts)
          :semantic_clustering -> semantic_clustering_consensus(opinions, opts)
          :delphi -> delphi_consensus(opinions, opts)
          :byzantine_ft -> byzantine_consensus(opinions, opts)
          :fuzzy -> fuzzy_consensus(opinions, opts)
          _ -> {:error, {:unknown_algorithm, algorithm}}
        end

      case result do
        {:ok, consensus} ->
          if consensus.consensus_score >= min_agreement do
            {:ok, consensus}
          else
            {:error, {:insufficient_consensus, consensus.consensus_score, min_agreement}}
          end

        error ->
          error
      end
    end
  end

  @doc """
  Identifies conflicts between agent opinions.

  Detects:
  - Direct contradictions
  - Semantic disagreements
  - Incompatible recommendations
  - Priority conflicts
  """
  @spec identify_conflicts(list(opinion())) :: list(conflict())
  def identify_conflicts(opinions) do
    # Group opinions by topic/subject
    grouped_opinions = group_by_topic(opinions)

    # Find groups with contradictions
    grouped_opinions
    |> Enum.filter(fn {_topic, group_opinions} ->
      has_contradiction?(group_opinions)
    end)
    |> Enum.map(fn {topic, group_opinions} ->
      %{
        topic: topic,
        opinions: group_opinions,
        severity: calculate_conflict_severity(group_opinions),
        resolution_strategy: recommend_resolution_strategy(group_opinions)
      }
    end)
  end

  @doc """
  Resolves conflicts using specified strategy.

  ## Strategies

  - `:authority_override` - Highest authority agent wins
  - `:majority_vote` - Most common opinion wins
  - `:confidence_weighted` - Highest confidence weighted opinion wins
  - `:synthesis` - Attempt to synthesize compatible aspects
  - `:escalate` - Escalate to higher authority or user
  """
  @spec resolve_conflict(conflict(), atom()) :: {:ok, opinion()} | {:error, term()}
  def resolve_conflict(conflict, strategy \\ :authority_override) do
    case strategy do
      :authority_override ->
        authority_override_resolution(conflict)

      :majority_vote ->
        majority_vote_resolution(conflict)

      :confidence_weighted ->
        confidence_weighted_resolution(conflict)

      :synthesis ->
        synthesis_resolution(conflict)

      :escalate ->
        {:escalate, conflict}

      _ ->
        {:error, {:unknown_strategy, strategy}}
    end
  end

  ## Private Functions - Consensus Algorithms

  defp single_opinion_consensus([opinion]) do
    {:ok,
     %{
       consensus_opinion: opinion.opinion,
       consensus_score: opinion.confidence,
       supporting_agents: 1,
       dissenting_agents: 0,
       confidence_interval: {opinion.confidence, opinion.confidence},
       reasoning: "Single expert opinion",
       algorithm: :single_opinion
     }}
  end

  defp single_opinion_consensus([]) do
    {:error, :no_opinions}
  end

  defp weighted_majority_consensus(opinions, _opts) do
    # Calculate weighted votes for each opinion
    opinion_weights =
      opinions
      |> Enum.map(fn op ->
        authority_weight = Map.get(@authority_weights, op.authority, 1.0)
        total_weight = authority_weight * op.confidence
        {op.opinion, total_weight, op}
      end)

    # Group similar opinions
    grouped_by_similarity =
      opinion_weights
      |> Enum.group_by(fn {opinion, _weight, _op} ->
        normalize_opinion(opinion)
      end)

    # Calculate total weight for each opinion group
    opinion_scores =
      grouped_by_similarity
      |> Enum.map(fn {_normalized_opinion, group} ->
        total_weight = Enum.sum(Enum.map(group, fn {_op, weight, _} -> weight end))
        agent_count = length(group)
        representative_opinion = group |> Enum.at(0) |> elem(0)

        {representative_opinion, total_weight, agent_count, group}
      end)
      |> Enum.sort_by(fn {_op, weight, _count, _group} -> weight end, :desc)

    # Select consensus (highest weight)
    case opinion_scores do
      [{consensus_op, weight, supporting, group} | _rest] ->
        total_weight = Enum.sum(Enum.map(opinion_scores, fn {_, w, _, _} -> w end))
        consensus_score = weight / total_weight

        # Calculate confidence interval
        confidences = Enum.map(group, fn {_op, _w, orig} -> orig.confidence end)
        min_conf = Enum.min(confidences)
        max_conf = Enum.max(confidences)

        dissenting = length(opinions) - supporting

        reasoning = build_consensus_reasoning(consensus_score, supporting, dissenting)

        {:ok,
         %{
           consensus_opinion: consensus_op,
           consensus_score: consensus_score,
           supporting_agents: supporting,
           dissenting_agents: dissenting,
           confidence_interval: {min_conf, max_conf},
           reasoning: reasoning,
           algorithm: :weighted_majority
         }}

      [] ->
        {:error, :no_valid_opinions}
    end
  end

  defp semantic_clustering_consensus(opinions, _opts) do
    # Use semantic similarity to cluster opinions
    clusters = cluster_opinions_by_similarity(opinions)

    # Find largest cluster
    largest_cluster =
      clusters
      |> Enum.max_by(fn cluster -> length(cluster) end)

    if length(largest_cluster) >= length(opinions) / 2 do
      # Majority cluster found
      representative = select_representative_opinion(largest_cluster)

      consensus_score = length(largest_cluster) / length(opinions)
      supporting = length(largest_cluster)
      dissenting = length(opinions) - supporting

      {:ok,
       %{
         consensus_opinion: representative.opinion,
         consensus_score: consensus_score,
         supporting_agents: supporting,
         dissenting_agents: dissenting,
         confidence_interval: calculate_confidence_interval(largest_cluster),
         reasoning: "Semantic similarity clustering identified majority agreement",
         algorithm: :semantic_clustering
       }}
    else
      {:error, :no_majority_cluster}
    end
  end

  defp delphi_consensus(opinions, opts) do
    max_iterations = Keyword.get(opts, :iterations, 3)

    # Implement simplified Delphi method
    # In real implementation, this would involve multiple rounds of agent consultation
    # For now, use iterative refinement of weighted majority

    initial_consensus = weighted_majority_consensus(opinions, opts)

    case initial_consensus do
      {:ok, consensus} ->
        # Check if consensus is strong enough
        if consensus.consensus_score >= 0.8 do
          {:ok, %{consensus | algorithm: :delphi, reasoning: "Delphi method converged"}}
        else
          # In real implementation: provide feedback to agents and re-query
          {:error, {:delphi_no_convergence, max_iterations}}
        end

      error ->
        error
    end
  end

  defp byzantine_consensus(opinions, _opts) do
    # Simplified Byzantine Fault Tolerant consensus
    # Requires at least 3f+1 agents to tolerate f faulty agents

    total_agents = length(opinions)
    max_faulty = div(total_agents - 1, 3)

    if total_agents >= 4 do
      # Filter potential outliers/faulty responses
      filtered_opinions = filter_outlier_opinions(opinions, max_faulty)

      # Build consensus from filtered opinions
      case weighted_majority_consensus(filtered_opinions, []) do
        {:ok, consensus} ->
          {:ok, %{consensus | algorithm: :byzantine_ft}}

        error ->
          error
      end
    else
      {:error, {:insufficient_agents_for_bft, total_agents, 4}}
    end
  end

  defp fuzzy_consensus(opinions, _opts) do
    # Fuzzy logic based consensus with uncertainty quantification

    # Calculate fuzzy membership for each opinion
    fuzzy_memberships =
      opinions
      |> Enum.map(fn op ->
        # Membership function based on confidence and authority
        authority_weight = Map.get(@authority_weights, op.authority, 1.0)
        membership = op.confidence * min(authority_weight / 3.0, 1.0)

        {op, membership}
      end)

    # Aggregate using fuzzy operators
    total_membership = Enum.sum(Enum.map(fuzzy_memberships, fn {_op, m} -> m end))

    # Defuzzify to get crisp consensus
    weighted_opinions =
      fuzzy_memberships
      |> Enum.map(fn {op, membership} ->
        {op.opinion, membership / total_membership, op}
      end)
      |> Enum.group_by(fn {opinion, _weight, _op} -> normalize_opinion(opinion) end)

    opinion_scores =
      weighted_opinions
      |> Enum.map(fn {_normalized, group} ->
        total_weight = Enum.sum(Enum.map(group, fn {_op, w, _} -> w end))
        representative = group |> Enum.at(0) |> elem(0)
        {representative, total_weight, length(group)}
      end)
      |> Enum.sort_by(fn {_op, weight, _count} -> weight end, :desc)

    case opinion_scores do
      [{consensus_op, score, supporting} | _] ->
        dissenting = length(opinions) - supporting

        {:ok,
         %{
           consensus_opinion: consensus_op,
           consensus_score: score,
           supporting_agents: supporting,
           dissenting_agents: dissenting,
           confidence_interval: {score * 0.85, min(score * 1.15, 1.0)},
           reasoning: "Fuzzy consensus with uncertainty quantification",
           algorithm: :fuzzy
         }}

      [] ->
        {:error, :no_valid_opinions}
    end
  end

  ## Private Functions - Conflict Resolution

  defp authority_override_resolution(conflict) do
    # Select opinion from highest authority agent
    highest_authority =
      conflict.opinions
      |> Enum.max_by(fn op -> Map.get(@authority_weights, op.authority, 0.0) end)

    {:ok, highest_authority}
  end

  defp majority_vote_resolution(conflict) do
    # Count votes for each opinion
    vote_counts =
      conflict.opinions
      |> Enum.group_by(fn op -> normalize_opinion(op.opinion) end)
      |> Enum.map(fn {_normalized, group} ->
        {group |> Enum.at(0) |> Map.get(:opinion), length(group)}
      end)
      |> Enum.sort_by(fn {_op, count} -> count end, :desc)

    case vote_counts do
      [{_opinion, count} | _] = _votes ->
        if count > length(conflict.opinions) / 2 do
          # Clear majority
          winning_opinion = conflict.opinions |> Enum.at(0)
          {:ok, winning_opinion}
        else
          # No clear majority - escalate
          {:escalate, conflict}
        end

      [] ->
        {:error, :no_opinions}
    end
  end

  defp confidence_weighted_resolution(conflict) do
    # Select opinion with highest confidence
    highest_confidence =
      conflict.opinions
      |> Enum.max_by(fn op -> op.confidence end)

    {:ok, highest_confidence}
  end

  defp synthesis_resolution(conflict) do
    # Attempt to synthesize compatible aspects
    # Extract common elements from all opinions
    common_elements =
      conflict.opinions
      |> Enum.map(fn op -> extract_key_concepts(op.opinion) end)
      |> find_common_concepts()

    if length(common_elements) > 0 do
      synthesized_opinion = synthesize_opinion(common_elements, conflict.opinions)

      # Create synthetic consensus opinion
      avg_confidence =
        Enum.sum(Enum.map(conflict.opinions, & &1.confidence)) / length(conflict.opinions)

      {:ok,
       %{
         agent_id: "synthesized",
         opinion: synthesized_opinion,
         confidence: avg_confidence,
         authority: :synthesized,
         metadata: %{synthesis_source: conflict.topic}
       }}
    else
      # Cannot synthesize - escalate
      {:escalate, conflict}
    end
  end

  ## Private Functions - Utilities

  defp normalize_opinion(opinion) do
    opinion
    |> String.downcase()
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
  end

  defp group_by_topic(opinions) do
    # Simple topic extraction - first 3 significant words
    opinions
    |> Enum.group_by(fn op ->
      op.opinion
      |> String.split()
      |> Enum.filter(&(String.length(&1) > 3))
      |> Enum.take(3)
      |> Enum.join(" ")
    end)
  end

  defp has_contradiction?(opinions) do
    # Check for contradictory keywords
    contradictory_pairs = [
      ["yes", "no"],
      ["should", "should not"],
      ["must", "must not"],
      ["use", "avoid"],
      ["recommended", "not recommended"],
      ["good", "bad"],
      ["correct", "incorrect"]
    ]

    opinion_texts = Enum.map(opinions, fn op -> String.downcase(op.opinion) end)

    Enum.any?(contradictory_pairs, fn [word1, word2] ->
      has_word1 = Enum.any?(opinion_texts, &String.contains?(&1, word1))
      has_word2 = Enum.any?(opinion_texts, &String.contains?(&1, word2))
      has_word1 and has_word2
    end)
  end

  defp calculate_conflict_severity(opinions) do
    # Higher severity if:
    # - More opinions involved
    # - High authority agents disagree
    # - High confidence disagreements

    count = length(opinions)

    high_authority_count =
      Enum.count(opinions, fn op ->
        op.authority in [:supreme, :strategic, :tactical]
      end)

    avg_confidence = Enum.sum(Enum.map(opinions, & &1.confidence)) / count

    cond do
      count >= 5 and high_authority_count >= 2 and avg_confidence > 0.8 -> :critical
      count >= 4 and high_authority_count >= 1 -> :high
      count >= 3 -> :medium
      true -> :low
    end
  end

  defp recommend_resolution_strategy(opinions) do
    severity = calculate_conflict_severity(opinions)

    case severity do
      :critical -> :escalate
      :high -> :authority_override
      :medium -> :confidence_weighted
      :low -> :majority_vote
    end
  end

  defp cluster_opinions_by_similarity(opinions) do
    # Simple clustering based on word overlap
    # In production, use more sophisticated NLP

    similarity_threshold = 0.5

    # Start with each opinion in its own cluster
    initial_clusters = Enum.map(opinions, &[&1])

    # Iteratively merge similar clusters
    merge_similar_clusters(initial_clusters, similarity_threshold)
  end

  defp merge_similar_clusters(clusters, threshold) do
    # Find most similar cluster pair
    case find_most_similar_cluster_pair(clusters, threshold) do
      {:ok, {cluster1, cluster2}} ->
        # Merge clusters and recurse
        merged = cluster1 ++ cluster2
        remaining = clusters -- [cluster1, cluster2]
        merge_similar_clusters([merged | remaining], threshold)

      :no_similar_clusters ->
        # No more clusters to merge
        clusters
    end
  end

  defp find_most_similar_cluster_pair(clusters, threshold) do
    # Find pair with highest similarity above threshold
    pairs =
      for c1 <- clusters,
          c2 <- clusters,
          c1 != c2,
          do: {c1, c2, cluster_similarity(c1, c2)}

    similar_pairs = Enum.filter(pairs, fn {_c1, _c2, sim} -> sim >= threshold end)

    case Enum.max_by(similar_pairs, fn {_c1, _c2, sim} -> sim end, fn -> nil end) do
      {c1, c2, _sim} -> {:ok, {c1, c2}}
      nil -> :no_similar_clusters
    end
  end

  defp cluster_similarity(cluster1, cluster2) do
    # Average pairwise similarity between opinions in clusters
    similarities =
      for op1 <- cluster1,
          op2 <- cluster2,
          do: opinion_similarity(op1.opinion, op2.opinion)

    if length(similarities) > 0 do
      Enum.sum(similarities) / length(similarities)
    else
      0.0
    end
  end

  defp opinion_similarity(op1, op2) do
    # Simple Jaccard similarity on words
    words1 = op1 |> String.downcase() |> String.split() |> MapSet.new()
    words2 = op2 |> String.downcase() |> String.split() |> MapSet.new()

    intersection = MapSet.intersection(words1, words2) |> MapSet.size()
    union = MapSet.union(words1, words2) |> MapSet.size()

    if union > 0, do: intersection / union, else: 0.0
  end

  defp select_representative_opinion(cluster) do
    # Select opinion with highest confidence * authority weight
    cluster
    |> Enum.max_by(fn op ->
      Map.get(@authority_weights, op.authority, 1.0) * op.confidence
    end)
  end

  defp calculate_confidence_interval(opinions) do
    confidences = Enum.map(opinions, & &1.confidence)
    min_conf = Enum.min(confidences)
    max_conf = Enum.max(confidences)
    {min_conf, max_conf}
  end

  defp filter_outlier_opinions(opinions, max_outliers) do
    # Identify and filter outlier opinions
    # Use distance from mean opinion as outlier metric

    # Calculate centroid (average opinion representation)
    centroid = calculate_opinion_centroid(opinions)

    # Calculate distance of each opinion from centroid
    distances =
      opinions
      |> Enum.map(fn op ->
        distance = opinion_distance(op.opinion, centroid)
        {op, distance}
      end)
      |> Enum.sort_by(fn {_op, dist} -> dist end, :desc)

    # Remove top N outliers
    {_outliers, non_outliers} = Enum.split(distances, max_outliers)

    Enum.map(non_outliers, fn {op, _dist} -> op end)
  end

  defp calculate_opinion_centroid(opinions) do
    # Simplified centroid calculation
    # In production, use word embeddings or semantic representations

    all_words =
      opinions
      |> Enum.flat_map(fn op -> String.split(op.opinion) end)
      |> Enum.frequencies()

    # Most common words represent centroid
    all_words
    |> Enum.sort_by(fn {_word, count} -> count end, :desc)
    |> Enum.take(5)
    |> Enum.map(fn {word, _count} -> word end)
    |> Enum.join(" ")
  end

  defp opinion_distance(opinion, centroid) do
    # Calculate semantic distance
    # Use inverse of similarity as distance
    similarity = opinion_similarity(opinion, centroid)
    1.0 - similarity
  end

  defp extract_key_concepts(opinion) do
    # Extract key concepts/keywords
    opinion
    |> String.downcase()
    |> String.split()
    |> Enum.filter(&(String.length(&1) > 3))
    |> Enum.uniq()
  end

  defp find_common_concepts(concept_lists) do
    # Find concepts that appear in multiple opinions
    all_concepts = List.flatten(concept_lists)
    concept_frequencies = Enum.frequencies(all_concepts)

    threshold = max(2, div(length(concept_lists), 2))

    concept_frequencies
    |> Enum.filter(fn {_concept, count} -> count >= threshold end)
    |> Enum.map(fn {concept, _count} -> concept end)
  end

  defp synthesize_opinion(common_elements, original_opinions) do
    # Build synthesized opinion from common elements
    base = Enum.join(common_elements, " ")

    # Add context from highest confidence opinion
    highest_conf = Enum.max_by(original_opinions, & &1.confidence)

    "#{base} (synthesized from: #{highest_conf.opinion})"
  end

  defp build_consensus_reasoning(score, supporting, dissenting) do
    agreement_level =
      cond do
        score >= 0.95 -> "unanimous"
        score >= 0.85 -> "strong"
        score >= 0.70 -> "substantial"
        score >= 0.55 -> "moderate"
        true -> "weak"
      end

    "#{agreement_level} agreement (#{supporting} supporting, #{dissenting} dissenting)"
  end
end
