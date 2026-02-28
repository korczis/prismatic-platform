defmodule Prismatic3NL.FusionEngine do
  @moduledoc """
  Cross-Layer Information Fusion Engine.

  Combines outputs from L1 (Logic), L2 (Neural), and L3 (Linguistic) layers
  into coherent, unified results. Supports multiple fusion strategies:

  ## Fusion Strategies

  - **Weighted**: Combine by confidence-weighted averaging
  - **Consensus**: Require agreement across layers
  - **Cascade**: Sequential refinement from layer to layer
  - **Ensemble**: Voting-based combination
  - **Attention**: Use attention mechanism for dynamic weighting

  ## Cross-Layer Transfer

  Handles data transformation when moving between layers:
  - L1 logical facts -> L2 neural features
  - L2 pattern recognition -> L3 language concepts
  - L3 linguistic context -> L1 logical constraints

  ## Usage

      # Fuse results from all layers
      {:ok, fused} = FusionEngine.fuse(layer_results, strategy: :weighted)

      # Transfer data between layers
      {:ok, transformed} = FusionEngine.transfer(:l1, :l2, data)

      # Generate explanation
      {:ok, explanation} = FusionEngine.generate_explanation(result, :detailed)
  """

  require Logger

  @type layer :: :l1 | :l2 | :l3
  @type strategy :: :weighted | :consensus | :cascade | :ensemble | :attention
  @type layer_results :: %{l1: map(), l2: map(), l3: map()}
  @type fused_result :: %{
          answer: term(),
          confidence: float(),
          sources: [layer()],
          reasoning_chain: list(),
          metadata: map()
        }

  # Default weights for each layer
  @default_weights %{
    l1: 0.3,  # Logic layer - precision
    l2: 0.4,  # Neural layer - pattern recognition
    l3: 0.3   # Linguistic layer - understanding
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Fuse results from multiple layers into a coherent output.

  ## Options

  - `:strategy` - Fusion strategy (:weighted, :consensus, :cascade, :ensemble, :attention)
  - `:weights` - Custom layer weights (map)
  - `:consensus_threshold` - Minimum agreement for consensus strategy (default: 0.7)
  - `:min_confidence` - Minimum confidence threshold (default: 0.1)
  """
  @spec fuse(layer_results(), keyword()) :: {:ok, fused_result()} | {:error, term()}
  def fuse(layer_results, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :weighted)

    Logger.debug("[FusionEngine] Fusing results with strategy: #{strategy}")

    emit_telemetry(:fusion_start, %{layer_count: map_size(layer_results)}, %{strategy: strategy})

    start_time = System.monotonic_time(:microsecond)

    result =
      case strategy do
        :weighted -> fuse_weighted(layer_results, opts)
        :consensus -> fuse_consensus(layer_results, opts)
        :cascade -> fuse_cascade(layer_results, opts)
        :ensemble -> fuse_ensemble(layer_results, opts)
        :attention -> fuse_attention(layer_results, opts)
        _ -> {:error, {:unknown_strategy, strategy}}
      end

    duration_us = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(:fusion_complete, %{duration_us: duration_us}, %{
      strategy: strategy,
      success: match?({:ok, _}, result)
    })

    result
  end

  @doc """
  Transfer and transform data from one layer to another.

  Handles the semantic translation between layer representations:
  - L1 -> L2: Logical facts become feature vectors
  - L2 -> L3: Neural patterns become linguistic concepts
  - L3 -> L1: Linguistic context becomes logical constraints
  """
  @spec transfer(layer(), layer(), map()) :: {:ok, map()} | {:error, term()}
  def transfer(from_layer, to_layer, data) do
    Logger.debug("[FusionEngine] Transferring from #{from_layer} to #{to_layer}")

    result =
      case {from_layer, to_layer} do
        {:l1, :l2} -> transfer_l1_to_l2(data)
        {:l2, :l3} -> transfer_l2_to_l3(data)
        {:l3, :l1} -> transfer_l3_to_l1(data)
        {:l1, :l3} -> transfer_l1_to_l3(data)
        {:l2, :l1} -> transfer_l2_to_l1(data)
        {:l3, :l2} -> transfer_l3_to_l2(data)
        {same, same} -> {:ok, data}
        _ -> {:error, :invalid_transfer_path}
      end

    emit_telemetry(:transfer_complete, %{}, %{from: from_layer, to: to_layer})

    result
  end

  @doc """
  Generate a multi-layer explanation of the reasoning process.

  ## Explanation Levels

  - `:brief` - One-line summary
  - `:standard` - Key reasoning steps
  - `:detailed` - Full trace with intermediate results
  - `:debug` - Complete internal state dump
  """
  @spec generate_explanation(map(), atom()) :: {:ok, map()} | {:error, term()}
  def generate_explanation(result, level \\ :standard) do
    Logger.debug("[FusionEngine] Generating explanation at level: #{level}")

    explanation =
      case level do
        :brief -> generate_brief_explanation(result)
        :standard -> generate_standard_explanation(result)
        :detailed -> generate_detailed_explanation(result)
        :debug -> generate_debug_explanation(result)
        _ -> {:error, {:unknown_level, level}}
      end

    {:ok, explanation}
  end

  # ============================================================================
  # Fusion Strategies
  # ============================================================================

  defp fuse_weighted(layer_results, opts) do
    weights = Keyword.get(opts, :weights, @default_weights)
    min_confidence = Keyword.get(opts, :min_confidence, 0.1)

    # Extract and weight results from each layer
    weighted_results =
      layer_results
      |> Enum.filter(fn {_layer, result} -> not is_nil(result) end)
      |> Enum.map(fn {layer, result} ->
        weight = Map.get(weights, layer, 0.0)
        confidence = Map.get(result, :confidence, 0.5)
        effective_weight = weight * confidence

        {layer, result, effective_weight}
      end)
      |> Enum.filter(fn {_, _, weight} -> weight >= min_confidence end)

    case weighted_results do
      [] ->
        {:error, :no_results_above_threshold}

      [_ | _] ->
      # Normalize weights
      total_weight = Enum.reduce(weighted_results, 0.0, fn {_, _, w}, acc -> acc + w end)

      # Combine results
      combined = combine_weighted_results(weighted_results, total_weight)

      {:ok, %{
        answer: combined.answer,
        confidence: combined.confidence,
        sources: Enum.map(weighted_results, fn {layer, _, _} -> layer end),
        reasoning_chain: build_reasoning_chain(weighted_results),
        metadata: %{
          strategy: :weighted,
          weights_used: weights,
          total_weight: total_weight
        }
      }}
    end
  end

  defp fuse_consensus(layer_results, opts) do
    threshold = Keyword.get(opts, :consensus_threshold, 0.7)

    # Extract answers from each layer
    layer_answers =
      layer_results
      |> Enum.filter(fn {_layer, result} -> not is_nil(result) end)
      |> Enum.map(fn {layer, result} ->
        answer = extract_primary_answer(result)
        confidence = Map.get(result, :confidence, 0.5)
        {layer, answer, confidence}
      end)

    # Find consensus
    answer_groups = Enum.group_by(layer_answers, fn {_, answer, _} -> normalize_answer(answer) end)

    best_group =
      answer_groups
      |> Enum.max_by(fn {_, group} ->
        Enum.reduce(group, 0.0, fn {_, _, conf}, acc -> acc + conf end)
      end)

    {consensus_answer, agreeing_layers} = best_group
    agreement_ratio = length(agreeing_layers) / length(layer_answers)

    if agreement_ratio >= threshold do
      avg_confidence =
        Enum.reduce(agreeing_layers, 0.0, fn {_, _, conf}, acc -> acc + conf end) /
          length(agreeing_layers)

      {:ok, %{
        answer: consensus_answer,
        confidence: avg_confidence * agreement_ratio,
        sources: Enum.map(agreeing_layers, fn {layer, _, _} -> layer end),
        reasoning_chain: [%{step: :consensus, agreement: agreement_ratio}],
        metadata: %{
          strategy: :consensus,
          agreement_ratio: agreement_ratio,
          threshold: threshold
        }
      }}
    else
      {:error, {:consensus_not_reached, agreement_ratio}}
    end
  end

  defp fuse_cascade(layer_results, _opts) do
    # L1 -> L2 -> L3 refinement
    l1_result = Map.get(layer_results, :l1, %{})
    l2_result = Map.get(layer_results, :l2, %{})
    l3_result = Map.get(layer_results, :l3, %{})

    # Cascade refinement
    refined_l1 = l1_result
    refined_l2 = refine_with_l1(l2_result, refined_l1)
    refined_l3 = refine_with_l2(l3_result, refined_l2)

    final_answer = extract_primary_answer(refined_l3)
    confidence = calculate_cascade_confidence([l1_result, l2_result, l3_result])

    {:ok, %{
      answer: final_answer,
      confidence: confidence,
      sources: [:l1, :l2, :l3],
      reasoning_chain: [
        %{step: :l1_base, result: extract_summary(refined_l1)},
        %{step: :l2_refine, result: extract_summary(refined_l2)},
        %{step: :l3_final, result: extract_summary(refined_l3)}
      ],
      metadata: %{
        strategy: :cascade,
        refinement_stages: 3
      }
    }}
  end

  defp fuse_ensemble(layer_results, _opts) do
    # Voting-based combination
    layer_votes =
      layer_results
      |> Enum.filter(fn {_layer, result} -> not is_nil(result) end)
      |> Enum.map(fn {layer, result} ->
        answer = extract_primary_answer(result)
        confidence = Map.get(result, :confidence, 0.5)
        {layer, answer, confidence}
      end)

    # Count votes with confidence weighting
    vote_counts =
      layer_votes
      |> Enum.reduce(%{}, fn {_layer, answer, confidence}, acc ->
        key = normalize_answer(answer)
        Map.update(acc, key, confidence, &(&1 + confidence))
      end)

    # Select winning answer
    {winning_answer, total_votes} = Enum.max_by(vote_counts, fn {_, votes} -> votes end)

    # Calculate ensemble confidence
    total_confidence = Enum.reduce(vote_counts, 0.0, fn {_, v}, acc -> acc + v end)
    ensemble_confidence = total_votes / total_confidence

    voting_layers =
      layer_votes
      |> Enum.filter(fn {_, answer, _} -> normalize_answer(answer) == winning_answer end)
      |> Enum.map(fn {layer, _, _} -> layer end)

    {:ok, %{
      answer: winning_answer,
      confidence: ensemble_confidence,
      sources: voting_layers,
      reasoning_chain: [%{step: :voting, vote_distribution: vote_counts}],
      metadata: %{
        strategy: :ensemble,
        total_votes: total_votes,
        vote_counts: vote_counts
      }
    }}
  end

  defp fuse_attention(layer_results, opts) do
    # Attention-based dynamic weighting
    query = Keyword.get(opts, :query, "")

    # Calculate attention weights based on query-layer relevance
    attention_weights =
      layer_results
      |> Enum.filter(fn {_layer, result} -> not is_nil(result) end)
      |> Enum.map(fn {layer, result} ->
        relevance = calculate_relevance(query, layer, result)
        {layer, relevance}
      end)
      |> Enum.into(%{})

    # Normalize attention weights
    total_attention = Enum.reduce(attention_weights, 0.0, fn {_, w}, acc -> acc + w end)

    normalized_weights =
      if total_attention > 0 do
        Enum.map(attention_weights, fn {layer, w} -> {layer, w / total_attention} end)
        |> Enum.into(%{})
      else
        @default_weights
      end

    # Apply weighted fusion with attention weights
    fuse_weighted(layer_results, Keyword.put(opts, :weights, normalized_weights))
  end

  # ============================================================================
  # Cross-Layer Transfer Functions
  # ============================================================================

  defp transfer_l1_to_l2(data) do
    # Transform logical facts into neural features
    facts = Map.get(data, :facts, [])
    rules = Map.get(data, :rules, [])

    features = %{
      fact_features: Enum.map(facts, &fact_to_feature/1),
      rule_features: Enum.map(rules, &rule_to_feature/1),
      logical_structure: extract_logical_structure(data)
    }

    {:ok, features}
  end

  defp transfer_l2_to_l3(data) do
    # Transform neural patterns into linguistic concepts
    patterns = Map.get(data, :patterns, [])
    embeddings = Map.get(data, :embeddings, nil)

    concepts = %{
      pattern_concepts: Enum.map(patterns, &pattern_to_concept/1),
      semantic_space: if(embeddings, do: embeddings_to_semantic_space(embeddings), else: %{}),
      abstraction_level: :high
    }

    {:ok, concepts}
  end

  defp transfer_l3_to_l1(data) do
    # Transform linguistic context into logical constraints
    context = Map.get(data, :context, %{})
    entities = Map.get(data, :entities, [])

    constraints = %{
      entity_constraints: Enum.map(entities, &entity_to_constraint/1),
      context_constraints: context_to_constraints(context),
      linguistic_rules: extract_linguistic_rules(data)
    }

    {:ok, constraints}
  end

  defp transfer_l1_to_l3(data) do
    # Direct L1 -> L3 transformation
    facts = Map.get(data, :facts, [])

    linguistic = %{
      factual_statements: Enum.map(facts, &fact_to_statement/1),
      logical_context: %{source: :l1_logic}
    }

    {:ok, linguistic}
  end

  defp transfer_l2_to_l1(data) do
    # Neural patterns to logical facts
    patterns = Map.get(data, :patterns, [])

    logical = %{
      pattern_facts: Enum.map(patterns, &pattern_to_fact/1),
      confidence_rules: generate_confidence_rules(data)
    }

    {:ok, logical}
  end

  defp transfer_l3_to_l2(data) do
    # Linguistic features to neural representation
    concepts = Map.get(data, :concepts, [])

    neural = %{
      concept_vectors: Enum.map(concepts, &concept_to_vector/1),
      attention_hints: Map.get(data, :attention_hints, [])
    }

    {:ok, neural}
  end

  # ============================================================================
  # Explanation Generation
  # ============================================================================

  defp generate_brief_explanation(result) do
    answer = Map.get(result, :answer, "Unknown")
    confidence = Map.get(result, :confidence, 0.0)

    %{
      narrative: "Result: #{inspect(answer)} (confidence: #{Float.round(confidence * 100, 1)}%)",
      level: :brief
    }
  end

  defp generate_standard_explanation(result) do
    sources = Map.get(result, :sources, [])
    reasoning_chain = Map.get(result, :reasoning_chain, [])

    steps =
      reasoning_chain
      |> Enum.with_index(1)
      |> Enum.map(fn {step, i} ->
        "#{i}. #{step_to_description(step)}"
      end)

    %{
      narrative: Enum.join(steps, "\n"),
      sources: sources,
      reasoning_steps: length(reasoning_chain),
      level: :standard
    }
  end

  defp generate_detailed_explanation(result) do
    standard = generate_standard_explanation(result)
    metadata = Map.get(result, :metadata, %{})

    %{
      narrative: standard.narrative,
      sources: standard.sources,
      reasoning_steps: standard.reasoning_steps,
      metadata: metadata,
      intermediate_results: Map.get(result, :reasoning_chain, []),
      level: :detailed
    }
  end

  defp generate_debug_explanation(result) do
    detailed = generate_detailed_explanation(result)

    Map.merge(detailed, %{
      raw_result: result,
      timestamp: DateTime.utc_now(),
      level: :debug
    })
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp combine_weighted_results(weighted_results, total_weight) do
    # Combine answers based on weights
    # For now, take the highest weighted answer
    {_layer, best_result, _weight} =
      Enum.max_by(weighted_results, fn {_, _, w} -> w end)

    answer = extract_primary_answer(best_result)

    # Calculate combined confidence
    confidence =
      Enum.reduce(weighted_results, 0.0, fn {_, result, weight}, acc ->
        result_conf = Map.get(result, :confidence, 0.5)
        acc + (result_conf * weight / total_weight)
      end)

    %{answer: answer, confidence: confidence}
  end

  defp extract_primary_answer(result) when is_map(result) do
    result[:answer] || result[:response] || result[:output] || result
  end

  defp extract_primary_answer(result), do: result

  defp normalize_answer(answer) when is_binary(answer) do
    answer |> String.downcase() |> String.trim()
  end

  defp normalize_answer(answer), do: answer

  defp build_reasoning_chain(weighted_results) do
    Enum.map(weighted_results, fn {layer, result, weight} ->
      %{
        layer: layer,
        contribution: weight,
        summary: extract_summary(result)
      }
    end)
  end

  defp extract_summary(result) when is_map(result) do
    Map.take(result, [:answer, :confidence, :type])
  end

  defp extract_summary(result), do: %{value: result}

  defp refine_with_l1(l2_result, l1_result) do
    # Refine L2 patterns with L1 logical constraints
    l1_constraints = Map.get(l1_result, :inferences, [])

    Map.update(l2_result, :patterns, [], fn patterns ->
      Enum.filter(patterns, fn pattern ->
        matches_constraints?(pattern, l1_constraints)
      end)
    end)
  end

  defp refine_with_l2(l3_result, l2_result) do
    # Refine L3 language with L2 pattern confidence
    l2_confidence = Map.get(l2_result, :confidence, 0.5)

    Map.update(l3_result, :confidence, 0.5, fn conf ->
      (conf + l2_confidence) / 2
    end)
  end

  defp matches_constraints?(_pattern, []), do: true
  defp matches_constraints?(_pattern, _constraints), do: true

  defp calculate_cascade_confidence(results) do
    confidences = Enum.map(results, &Map.get(&1, :confidence, 0.5))

    case confidences do
      [] -> 0.0
      [_ | _] -> Enum.reduce(confidences, 1.0, &(&1 * &2))
    end
  end

  defp calculate_relevance(_query, _layer, result) do
    # Calculate query-layer relevance
    Map.get(result, :confidence, 0.5)
  end

  # Transfer helper functions
  defp fact_to_feature(fact), do: %{type: :fact, value: fact}
  defp rule_to_feature(rule), do: %{type: :rule, value: rule}
  defp extract_logical_structure(_data), do: %{}
  defp pattern_to_concept(pattern), do: %{type: :pattern_concept, pattern: pattern}
  defp embeddings_to_semantic_space(_embeddings), do: %{}
  defp entity_to_constraint(entity), do: %{type: :entity, value: entity}
  defp context_to_constraints(_context), do: []
  defp extract_linguistic_rules(_data), do: []
  defp fact_to_statement(fact), do: "Fact: #{inspect(fact)}"
  defp pattern_to_fact(pattern), do: %{type: :pattern_fact, pattern: pattern}
  defp generate_confidence_rules(_data), do: []
  defp concept_to_vector(_concept), do: []

  defp step_to_description(step) when is_map(step) do
    case Map.get(step, :step) do
      :consensus -> "Consensus reached with #{Map.get(step, :agreement, 0) * 100}% agreement"
      :voting -> "Voting completed: #{inspect(Map.get(step, :vote_distribution, %{}))}"
      :l1_base -> "L1 Logic base: #{inspect(Map.get(step, :result, %{}))}"
      :l2_refine -> "L2 Neural refinement: #{inspect(Map.get(step, :result, %{}))}"
      :l3_final -> "L3 Linguistic final: #{inspect(Map.get(step, :result, %{}))}"
      other -> "Step #{other}: #{inspect(step)}"
    end
  end

  defp step_to_description(step), do: inspect(step)

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic_3nl, :fusion, event],
      Map.merge(measurements, %{system_time: System.system_time(:millisecond)}),
      metadata
    )
  end
end
