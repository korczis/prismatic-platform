defmodule PrismaticNabla.Bridges.ThreeNLBridge do
  @moduledoc """
  3NL-NABLA Integration Bridge
  ============================

  Production bridge connecting the Three-Layer Neural Learning (3NL) system
  to the NABLA 14-level epistemic pipeline for enhanced cognitive processing.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────┐
  │                    3NL-NABLA INTEGRATION BRIDGE                     │
  ├─────────────────┬─────────────────────┬────────────────────────────┤
  │ 3NL Layer       │ NABLA Level         │ Integration Purpose         │
  ├─────────────────┼─────────────────────┼────────────────────────────┤
  │ L1 Logic        │ L1 Belief Formation │ Prolog fact → Belief       │
  │                 │ L4 Contradiction    │ Logical consistency check   │
  │                 │ L13 Formal Valid.   │ Lean4 proof integration     │
  ├─────────────────┼─────────────────────┼────────────────────────────┤
  │ L2 Neural       │ L0 Raw Perception   │ Pattern detection           │
  │                 │ L11 Pattern Recog.  │ Similarity matching         │
  │                 │ L6 Metacognitive    │ Pattern learning            │
  ├─────────────────┼─────────────────────┼────────────────────────────┤
  │ L3 Linguistic   │ L1 Belief Formation │ NLP → structured beliefs    │
  │                 │ L5 Social Inference │ Context understanding       │
  │                 │ L3 Emotional Mod.   │ Sentiment → emotion state   │
  └─────────────────┴─────────────────────┴────────────────────────────┘
  ```

  ## Features

  - **Bidirectional Integration**: 3NL ↔ NABLA data flow
  - **Layer-Level Mapping**: Each 3NL layer connects to specific NABLA levels
  - **Fusion Engine**: Combine 3NL analysis with NABLA epistemic processing
  - **Telemetry**: Full observability of bridge operations
  - **Fallback Support**: Graceful degradation when components unavailable

  ## Usage

      # Enhance NABLA with 3NL analysis
      {:ok, enhanced_state} = ThreeNLBridge.enhance_epistemic_state(input, nabla_state)

      # Get 3NL-augmented perception
      {:ok, perception} = ThreeNLBridge.augment_perception(raw_input)

      # Validate beliefs with 3NL logic
      {:ok, validated} = ThreeNLBridge.validate_beliefs_with_logic(beliefs)
  """

  require Logger

  alias PrismaticNabla.Core.LevelCoordinator
  alias PrismaticNabla.Types.EpistemicState

  @type integration_result :: %{
          source: :three_nl | :nabla,
          layer_mappings: [layer_mapping()],
          combined_confidence: float(),
          processing_time_ms: non_neg_integer()
        }

  @type layer_mapping :: %{
          three_nl_layer: :l1_logic | :l2_neural | :l3_linguistic,
          nabla_level: 0..13 | :infinity,
          contribution: map(),
          weight: float()
        }

  @doc """
  Enhance NABLA epistemic state with 3NL analysis.

  Runs 3NL fusion analysis and integrates results into the NABLA
  epistemic processing pipeline.

  ## Parameters

    * `input` - Raw input for analysis
    * `epistemic_state` - Current NABLA epistemic state
    * `opts` - Options including `:strategy`, `:weights`, `:context`

  ## Returns

    * `{:ok, enhanced_state}` - Enhanced epistemic state
    * `{:error, reason}` - If enhancement fails
  """
  @spec enhance_epistemic_state(term(), EpistemicState.t(), keyword()) ::
          {:ok, EpistemicState.t()} | {:error, term()}
  def enhance_epistemic_state(input, epistemic_state, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, three_nl_analysis} <- run_three_nl_analysis(input, opts),
         {:ok, layer_mappings} <- map_to_nabla_levels(three_nl_analysis),
         {:ok, enhanced} <- integrate_into_epistemic_state(layer_mappings, epistemic_state) do
      duration = System.monotonic_time(:millisecond) - start_time

      emit_telemetry(:enhance_epistemic_state, %{duration_ms: duration}, %{success: true})

      {:ok, enhanced}
    else
      {:error, reason} ->
        emit_telemetry(:enhance_epistemic_state, %{}, %{success: false, error: reason})
        {:error, reason}
    end
  end

  @doc """
  Augment raw perception with 3NL neural analysis.

  Uses 3NL L2 Neural layer to enhance NABLA Level 0 (Raw Perception)
  with pattern detection and embeddings.

  ## Parameters

    * `raw_input` - Raw input data
    * `opts` - Options including `:analysis_type`, `:threshold`

  ## Returns

    * `{:ok, augmented_perception}` - Enhanced perception with patterns
    * `{:error, reason}` - If augmentation fails
  """
  @spec augment_perception(term(), keyword()) :: {:ok, map()} | {:error, term()}
  def augment_perception(raw_input, opts \\ []) do
    analysis_type = Keyword.get(opts, :analysis_type, "embedding")
    threshold = Keyword.get(opts, :threshold, 0.7)

    with {:ok, l2_result} <- execute_l2_analysis(raw_input, analysis_type, threshold),
         {:ok, perception} <- transform_to_perception(l2_result, raw_input) do
      {:ok, perception}
    else
      {:error, _} = error -> error
    end
  end

  @doc """
  Validate beliefs using 3NL L1 Logic layer.

  Uses Prolog-based logical reasoning to check consistency
  of NABLA beliefs at L1 and L4.

  ## Parameters

    * `beliefs` - List of belief structures to validate
    * `opts` - Options including `:rules`, `:context`

  ## Returns

    * `{:ok, validation_result}` - Validation with consistency status
    * `{:error, reason}` - If validation fails
  """
  @spec validate_beliefs_with_logic([map()], keyword()) :: {:ok, map()} | {:error, term()}
  def validate_beliefs_with_logic(beliefs, opts \\ []) do
    rules = Keyword.get(opts, :rules, [])
    context = Keyword.get(opts, :context, %{})

    # Convert beliefs to facts for L1 analysis
    facts = beliefs_to_facts(beliefs)

    with {:ok, l1_result} <- execute_l1_analysis(facts, rules, context),
         {:ok, validation} <- assess_logical_consistency(l1_result, beliefs) do
      {:ok, validation}
    else
      {:error, _} = error -> error
    end
  end

  @doc """
  Extract entities and sentiment for NABLA social inference.

  Uses 3NL L3 Linguistic layer to enhance NABLA Level 5 (Social Inference)
  with NLP-based entity extraction and sentiment analysis.

  ## Parameters

    * `text` - Input text for analysis
    * `opts` - Options including `:language`, `:analysis_type`

  ## Returns

    * `{:ok, linguistic_features}` - Extracted linguistic features
    * `{:error, reason}` - If extraction fails
  """
  @spec extract_linguistic_features(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def extract_linguistic_features(text, opts \\ []) do
    language = Keyword.get(opts, :language, "auto")
    analysis_type = Keyword.get(opts, :analysis_type, "full")

    with {:ok, l3_result} <- execute_l3_analysis(text, analysis_type, language),
         {:ok, features} <- transform_to_social_features(l3_result) do
      {:ok, features}
    else
      {:error, _} = error -> error
    end
  end

  @doc """
  Run full 3NL fusion and map to NABLA levels.

  Executes 3NL fusion analysis and returns mappings to all
  relevant NABLA levels with confidence scores.

  ## Parameters

    * `input` - Input for analysis
    * `opts` - Options including `:strategy`, `:weights`

  ## Returns

    * `{:ok, integration_result}` - Complete integration result
    * `{:error, reason}` - If fusion fails
  """
  @spec full_integration(term(), keyword()) :: {:ok, integration_result()} | {:error, term()}
  def full_integration(input, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    strategy = Keyword.get(opts, :strategy, "weighted")
    weights = Keyword.get(opts, :weights, default_weights())
    context = Keyword.get(opts, :context, %{})

    with {:ok, fusion_result} <- run_three_nl_fusion(input, strategy, weights, context),
         {:ok, layer_mappings} <- generate_layer_mappings(fusion_result) do
      duration = System.monotonic_time(:millisecond) - start_time

      result = %{
        source: :three_nl,
        layer_mappings: layer_mappings,
        combined_confidence: calculate_combined_confidence(layer_mappings),
        processing_time_ms: duration
      }

      {:ok, result}
    else
      {:error, _} = error -> error
    end
  end

  @doc """
  Process input through NABLA pipeline with 3NL augmentation.

  Runs the full NABLA pipeline with 3NL integration at each
  compatible level for enhanced epistemic processing.

  ## Parameters

    * `input` - Input for processing
    * `opts` - Options including `:max_level`, `:context`

  ## Returns

    * `{:ok, pipeline_result}` - Full pipeline result with 3NL augmentation
    * `{:error, reason}` - If processing fails
  """
  @spec process_with_augmentation(term(), keyword()) :: {:ok, map()} | {:error, term()}
  def process_with_augmentation(input, opts \\ []) do
    max_level = Keyword.get(opts, :max_level, 13)
    context = Keyword.get(opts, :context, %{})

    # First, run 3NL analysis
    with {:ok, three_nl_result} <- run_three_nl_analysis(input, opts),
         # Inject 3NL results into context
         augmented_context <- Map.put(context, :three_nl_analysis, three_nl_result),
         # Run NABLA pipeline with augmented context
         {:ok, nabla_result} <- run_nabla_pipeline(input, max_level, augmented_context) do
      # Combine results
      combined = %{
        nabla_result: nabla_result,
        three_nl_analysis: three_nl_result,
        integration_successful: true,
        augmentation_levels: get_augmented_levels(three_nl_result)
      }

      {:ok, combined}
    else
      {:error, _} = error -> error
    end
  end

  # ========================================================================
  # Private Implementation
  # ========================================================================

  defp run_three_nl_analysis(input, opts) do
    context = Keyword.get(opts, :context, %{})
    strategy = Keyword.get(opts, :strategy, "weighted")
    weights = Keyword.get(opts, :weights, default_weights())

    run_three_nl_fusion(input, strategy, weights, context)
  end

  defp run_three_nl_fusion(input, strategy, weights, context) do
    # Use MCP tools if available, otherwise fallback
    if three_nl_mcp_available?() do
      execute_via_mcp(input, strategy, weights, context)
    else
      execute_fallback_fusion(input, strategy, weights, context)
    end
  end

  defp three_nl_mcp_available? do
    Code.ensure_loaded?(Prismatic.MCP.Tools.ThreeNL) and
      function_exported?(Prismatic.MCP.Tools.ThreeNL, :execute_tool, 2)
  end

  defp execute_via_mcp(input, strategy, weights, context) do
    params = %{
      "input" => to_string(input),
      "strategy" => strategy,
      "weights" => weights,
      "context" => context
    }

    case apply(Prismatic.MCP.Tools.ThreeNL, :execute_tool, ["three_nl.fuse", params]) do
      {:ok, result} -> {:ok, result["data"]["result"]}
      {:error, error} -> {:error, {:mcp_error, error}}
    end
  end

  defp execute_fallback_fusion(input, strategy, weights, _context) do
    # Fallback implementation when MCP not available
    input_str = to_string(input)

    l1_result = %{
      "extracted_facts" =>
        input_str
        |> String.split(~r/[.!?]/)
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))
        |> Enum.map(&%{"statement" => &1, "confidence" => 0.8}),
      "confidence" => 0.85
    }

    l2_result = %{
      "classifications" => [
        %{"label" => "informational", "confidence" => 0.7}
      ],
      "confidence" => 0.7
    }

    l3_result = %{
      "detected_language" => detect_language(input_str),
      "sentiment" => "neutral",
      "entities" => extract_basic_entities(input_str),
      "confidence" => 0.75
    }

    l1_weight = Map.get(weights, "l1", 0.3)
    l2_weight = Map.get(weights, "l2", 0.4)
    l3_weight = Map.get(weights, "l3", 0.3)

    fused_confidence =
      l1_result["confidence"] * l1_weight +
        l2_result["confidence"] * l2_weight +
        l3_result["confidence"] * l3_weight

    {:ok,
     %{
       "strategy" => strategy,
       "layer_results" => %{
         "l1_logic" => l1_result,
         "l2_neural" => l2_result,
         "l3_linguistic" => l3_result
       },
       "fused_confidence" => fused_confidence,
       "method" => "fallback"
     }}
  end

  defp map_to_nabla_levels(three_nl_analysis) do
    layer_results = three_nl_analysis["layer_results"]

    mappings = [
      # L1 Logic → NABLA L1 (Belief Formation)
      %{
        three_nl_layer: :l1_logic,
        nabla_level: 1,
        contribution: layer_results["l1_logic"],
        weight: 0.4
      },
      # L1 Logic → NABLA L4 (Contradiction Detection)
      %{
        three_nl_layer: :l1_logic,
        nabla_level: 4,
        contribution: layer_results["l1_logic"],
        weight: 0.3
      },
      # L2 Neural → NABLA L0 (Raw Perception)
      %{
        three_nl_layer: :l2_neural,
        nabla_level: 0,
        contribution: layer_results["l2_neural"],
        weight: 0.5
      },
      # L2 Neural → NABLA L11 (Pattern Recognition)
      %{
        three_nl_layer: :l2_neural,
        nabla_level: 11,
        contribution: layer_results["l2_neural"],
        weight: 0.4
      },
      # L3 Linguistic → NABLA L1 (Belief Formation)
      %{
        three_nl_layer: :l3_linguistic,
        nabla_level: 1,
        contribution: layer_results["l3_linguistic"],
        weight: 0.3
      },
      # L3 Linguistic → NABLA L5 (Social Inference)
      %{
        three_nl_layer: :l3_linguistic,
        nabla_level: 5,
        contribution: layer_results["l3_linguistic"],
        weight: 0.5
      },
      # L3 Linguistic → NABLA L3 (Emotional Modulation)
      %{
        three_nl_layer: :l3_linguistic,
        nabla_level: 3,
        contribution: layer_results["l3_linguistic"],
        weight: 0.3
      }
    ]

    {:ok, mappings}
  end

  defp integrate_into_epistemic_state(layer_mappings, epistemic_state) do
    enhanced =
      Enum.reduce(layer_mappings, epistemic_state, fn mapping, state ->
        EpistemicState.update_level_state(
          state,
          mapping.nabla_level,
          %{
            three_nl_contribution: mapping.contribution,
            three_nl_layer: mapping.three_nl_layer,
            weight: mapping.weight
          },
          get_in(mapping.contribution, ["confidence"]) || 0.7
        )
      end)

    {:ok, enhanced}
  end

  defp execute_l2_analysis(input, analysis_type, threshold) do
    if three_nl_mcp_available?() do
      params = %{
        "input" => to_string(input),
        "analysis_type" => analysis_type,
        "threshold" => threshold
      }

      case apply(Prismatic.MCP.Tools.ThreeNL, :execute_tool, ["three_nl.analyze_l2", params]) do
        {:ok, result} -> {:ok, result["data"]["result"]}
        {:error, error} -> {:error, {:mcp_error, error}}
      end
    else
      # Fallback
      {:ok,
       %{
         "analysis_type" => analysis_type,
         "classifications" => [%{"label" => "general", "confidence" => 0.7}],
         "method" => "fallback"
       }}
    end
  end

  defp transform_to_perception(l2_result, raw_input) do
    {:ok,
     %{
       raw_input: raw_input,
       patterns: l2_result["classifications"] || [],
       embeddings: l2_result["embedding_preview"] || [],
       confidence: l2_result["confidence"] || 0.7,
       source: :three_nl_l2
     }}
  end

  defp execute_l1_analysis(facts, rules, context) do
    if three_nl_mcp_available?() do
      params = %{
        "input" => inspect(facts),
        "facts" => facts,
        "rules" => rules,
        "context" => context
      }

      case apply(Prismatic.MCP.Tools.ThreeNL, :execute_tool, ["three_nl.analyze_l1", params]) do
        {:ok, result} -> {:ok, result["data"]["result"]}
        {:error, error} -> {:error, {:mcp_error, error}}
      end
    else
      # Fallback
      {:ok,
       %{
         "extracted_facts" => facts,
         "inferences" => [],
         "logical_consistency" => true,
         "confidence" => 0.8,
         "method" => "fallback"
       }}
    end
  end

  defp beliefs_to_facts(beliefs) do
    Enum.map(beliefs, fn belief ->
      %{
        "statement" => Map.get(belief, :content) || Map.get(belief, "content") || inspect(belief),
        "source" => "belief",
        "confidence" => Map.get(belief, :confidence) || Map.get(belief, "confidence") || 0.7
      }
    end)
  end

  defp assess_logical_consistency(l1_result, beliefs) do
    {:ok,
     %{
       is_consistent: l1_result["logical_consistency"] || true,
       extracted_facts: l1_result["extracted_facts"] || [],
       inferences: l1_result["inferences"] || [],
       belief_count: length(beliefs),
       confidence: l1_result["confidence"] || 0.8
     }}
  end

  defp execute_l3_analysis(text, analysis_type, language) do
    if three_nl_mcp_available?() do
      params = %{
        "input" => text,
        "analysis_type" => analysis_type,
        "language" => language
      }

      case apply(Prismatic.MCP.Tools.ThreeNL, :execute_tool, ["three_nl.analyze_l3", params]) do
        {:ok, result} -> {:ok, result["data"]["result"]}
        {:error, error} -> {:error, {:mcp_error, error}}
      end
    else
      # Fallback
      {:ok,
       %{
         "detected_language" => detect_language(text),
         "entities" => extract_basic_entities(text),
         "sentiment" => "neutral",
         "method" => "fallback"
       }}
    end
  end

  defp transform_to_social_features(l3_result) do
    {:ok,
     %{
       language: l3_result["detected_language"] || "en",
       entities: l3_result["entities"] || %{},
       sentiment: l3_result["sentiment"] || "neutral",
       sentiment_score: l3_result["sentiment_score"] || 0.0,
       social_indicators: extract_social_indicators(l3_result)
     }}
  end

  defp extract_social_indicators(l3_result) do
    entities = l3_result["entities"] || %{}

    %{
      potential_names: get_in(entities, ["potential_names"]) || [],
      mentioned_entities: count_entities(entities),
      formality_level: infer_formality(l3_result)
    }
  end

  defp count_entities(entities) when is_map(entities) do
    entities
    |> Map.values()
    |> Enum.flat_map(fn
      v when is_list(v) -> v
      _ -> []
    end)
    |> length()
  end

  defp count_entities(_), do: 0

  defp infer_formality(_l3_result) do
    # Simple heuristic - could be enhanced
    :neutral
  end

  defp generate_layer_mappings(fusion_result) do
    map_to_nabla_levels(fusion_result)
  end

  defp calculate_combined_confidence(layer_mappings) do
    if Enum.empty?(layer_mappings) do
      0.0
    else
      total_weight = Enum.reduce(layer_mappings, 0.0, &(&1.weight + &2))

      weighted_sum =
        Enum.reduce(layer_mappings, 0.0, fn mapping, acc ->
          confidence = get_in(mapping.contribution, ["confidence"]) || 0.7
          acc + confidence * mapping.weight
        end)

      if total_weight > 0 do
        Float.round(weighted_sum / total_weight, 4)
      else
        0.0
      end
    end
  end

  defp run_nabla_pipeline(input, max_level, context) do
    if Code.ensure_loaded?(LevelCoordinator) do
      try do
        LevelCoordinator.process_pipeline(input, max_level: max_level, context: context)
      rescue
        _ -> {:error, :nabla_pipeline_failed}
      catch
        :exit, _ -> {:error, :nabla_pipeline_unavailable}
      end
    else
      {:ok,
       %{
         epistemic_state: %{},
         level_results: %{},
         max_level_reached: 0,
         note: "NABLA pipeline not available"
       }}
    end
  end

  defp get_augmented_levels(_three_nl_result) do
    # Return which NABLA levels were augmented
    [0, 1, 3, 4, 5, 11]
  end

  defp default_weights do
    %{"l1" => 0.3, "l2" => 0.4, "l3" => 0.3}
  end

  defp detect_language(input) do
    cond do
      String.match?(input, ~r/[čďěňřšťůžČĎĚŇŘŠŤŮŽ]/) -> "cs"
      String.match?(input, ~r/[äöüßÄÖÜ]/) -> "de"
      String.match?(input, ~r/[éèêëàâôùûçÉÈÊËÀÂÔÙÛÇ]/) -> "fr"
      true -> "en"
    end
  end

  defp extract_basic_entities(input) do
    emails = Regex.scan(~r/[\w.-]+@[\w.-]+\.\w+/, input) |> List.flatten()

    capitalized =
      Regex.scan(~r/\b[A-Z][a-z]+(?:\s+[A-Z][a-z]+)*\b/, input)
      |> List.flatten()
      |> Enum.uniq()

    %{
      "emails" => Enum.map(emails, &%{"value" => &1, "type" => "email"}),
      "potential_names" => Enum.map(capitalized, &%{"value" => &1, "type" => "potential_entity"})
    }
  end

  defp emit_telemetry(event, measurements, metadata) do
    try do
      :telemetry.execute(
        [:prismatic_nabla, :three_nl_bridge, event],
        measurements,
        metadata
      )
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end
  end
end
