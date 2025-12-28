defmodule PrismaticNabla.Levels.PatternRecognition do
  @moduledoc """
  # Level 11 - Pattern Recognition

  Identifies archetypal patterns, cross-modal abstractions, and
  emergent structures across the belief system.

  ## Core Functions

  - Archetypal pattern detection
  - Cross-modal abstraction
  - Emergent structure identification
  - Pattern-based insight generation

  ## Pattern Types

  - **Structural**: Recurring organizational patterns
  - **Behavioral**: Action/response patterns
  - **Narrative**: Story and meaning patterns
  - **Relational**: Relationship patterns
  - **Archetypal**: Universal human patterns

  ## Abstraction Levels

  From concrete instances to abstract archetypes,
  enabling generalization and transfer of understanding.
  """

  use PrismaticNabla.Levels.LevelBehaviour

  @archetypes [
    :hero,
    :mentor,
    :shadow,
    :trickster,
    :innocent,
    :sage,
    :explorer,
    :creator,
    :caregiver,
    :ruler,
    :rebel,
    :everyman
  ]

  @impl true
  def level, do: 11

  @impl true
  def name, do: "Pattern Recognition"

  @impl true
  def description do
    "Identifies archetypal patterns and cross-modal abstractions"
  end

  @impl true
  def process(input, _context \\ %{}) do
    beliefs = extract_beliefs(input)
    identity_model = extract_identity_model(input)
    crisis_analysis = extract_crisis_analysis(input)

    # Detect structural patterns
    structural_patterns = detect_structural_patterns(beliefs)

    # Detect behavioral patterns
    behavioral_patterns = detect_behavioral_patterns(beliefs)

    # Detect narrative patterns
    narrative_patterns = detect_narrative_patterns(beliefs, identity_model)

    # Detect archetypal patterns
    archetypal_patterns = detect_archetypal_patterns(beliefs, identity_model)

    # Generate cross-modal abstractions
    abstractions =
      generate_abstractions(structural_patterns, behavioral_patterns, narrative_patterns)

    # Identify emergent insights
    insights = generate_pattern_insights(abstractions, archetypal_patterns, crisis_analysis)

    {:ok,
     %{
       beliefs: beliefs,
       structural_patterns: structural_patterns,
       behavioral_patterns: behavioral_patterns,
       narrative_patterns: narrative_patterns,
       archetypal_patterns: archetypal_patterns,
       abstractions: abstractions,
       insights: insights,
       dominant_archetype: identify_dominant_archetype(archetypal_patterns),
       pattern_count:
         count_all_patterns(structural_patterns, behavioral_patterns, narrative_patterns),
       abstraction_depth: calculate_abstraction_depth(abstractions),
       confidence: calculate_confidence(abstractions, insights),
       metadata: %{
         processed_at: DateTime.utc_now(),
         archetypes_detected: length(archetypal_patterns)
       }
     }}
  end

  @doc """
  Returns all tracked archetypes.
  """
  @spec archetypes() :: [atom()]
  def archetypes, do: @archetypes

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{10 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp extract_identity_model(%{identity_model: model}), do: model
  defp extract_identity_model(%{previous_output: %{identity_model: model}}), do: model

  defp extract_identity_model(%{dependency_outputs: %{9 => output}}),
    do: Map.get(output, :identity_model)

  defp extract_identity_model(_), do: nil

  defp extract_crisis_analysis(%{crisis_analysis: analysis}), do: analysis
  defp extract_crisis_analysis(%{previous_output: %{crisis_analysis: analysis}}), do: analysis

  defp extract_crisis_analysis(%{dependency_outputs: %{10 => output}}),
    do: Map.get(output, :crisis_analysis)

  defp extract_crisis_analysis(_), do: nil

  defp detect_structural_patterns(beliefs) do
    patterns = []

    # Hierarchical pattern (beliefs organized in levels)
    levels = beliefs |> Enum.group_by(&Map.get(&1, :level, 1))

    patterns =
      if map_size(levels) > 2 do
        [
          %{
            type: :hierarchical,
            description: "Beliefs organized in #{map_size(levels)} levels",
            strength: min(1.0, map_size(levels) / 5),
            evidence: levels
          }
          | patterns
        ]
      else
        patterns
      end

    # Circular pattern (beliefs referencing each other)
    circular = detect_circular_references(beliefs)

    patterns =
      case circular do
        [] ->
          patterns

        _ ->
          count = length(circular)

          [
            %{
              type: :circular,
              description: "Circular belief references detected",
              strength: min(1.0, count / 3),
              evidence: circular
            }
            | patterns
          ]
      end

    # Clustering pattern
    clusters = cluster_beliefs_by_content(beliefs)

    patterns =
      case clusters do
        [] ->
          patterns

        [_single] ->
          patterns

        _ ->
          count = length(clusters)

          [
            %{
              type: :clustering,
              description: "#{count} belief clusters identified",
              strength: min(1.0, count / 5),
              evidence: Enum.map(clusters, fn {k, v} -> {k, length(v)} end)
            }
            | patterns
          ]
      end

    patterns
  end

  defp detect_behavioral_patterns(beliefs) do
    # Look for action-related beliefs
    action_beliefs =
      Enum.filter(beliefs, fn belief ->
        type = Map.get(belief, :type)
        content = Map.get(belief, :content, %{})
        content = if is_map(content), do: content, else: %{}
        pred = Map.get(content, :predicate) |> to_string()

        type in [:goal, :intention] or
          String.contains?(pred, ["does", "acts", "performs", "responds", "reacts"])
      end)

    patterns = []

    # Repetitive action pattern
    grouped =
      Enum.group_by(action_beliefs, fn b ->
        content = Map.get(b, :content, %{})
        content = if is_map(content), do: content, else: %{}
        Map.get(content, :predicate)
      end)

    repetitive = Enum.filter(grouped, fn {_k, v} -> length(v) > 1 end)

    patterns =
      case repetitive do
        [] ->
          patterns

        _ ->
          count = length(repetitive)

          [
            %{
              type: :repetitive_action,
              description: "Repetitive action patterns detected",
              strength: min(1.0, count / 3),
              actions: Map.keys(Map.new(repetitive))
            }
            | patterns
          ]
      end

    # Goal-directed pattern
    goal_beliefs = Enum.filter(beliefs, &(Map.get(&1, :type) == :goal))

    patterns =
      case goal_beliefs do
        [] ->
          patterns

        _ ->
          count = length(goal_beliefs)

          [
            %{
              type: :goal_directed,
              description: "Goal-directed behavior patterns",
              strength: min(1.0, count / 5),
              goal_count: count
            }
            | patterns
          ]
      end

    patterns
  end

  defp detect_narrative_patterns(beliefs, identity_model) do
    patterns = []
    text = beliefs_to_text(beliefs)

    # Journey pattern
    journey_indicators = ["journey", "path", "progress", "growth", "transform", "become"]

    patterns =
      if Enum.any?(journey_indicators, &String.contains?(text, &1)) do
        [
          %{
            type: :journey,
            description: "Hero's journey or transformation narrative",
            strength: 0.7
          }
          | patterns
        ]
      else
        patterns
      end

    # Conflict pattern
    conflict_indicators = ["struggle", "conflict", "challenge", "overcome", "fight", "resist"]

    patterns =
      if Enum.any?(conflict_indicators, &String.contains?(text, &1)) do
        [
          %{
            type: :conflict,
            description: "Central conflict narrative",
            strength: 0.6
          }
          | patterns
        ]
      else
        patterns
      end

    # Identity narrative
    patterns =
      if identity_model && Map.get(identity_model, :narrative) do
        narrative = Map.get(identity_model, :narrative, %{})

        [
          %{
            type: :identity,
            description: "Self-narrative pattern",
            strength: Map.get(narrative, :coherence_score, 0.5)
          }
          | patterns
        ]
      else
        patterns
      end

    patterns
  end

  defp detect_archetypal_patterns(beliefs, identity_model) do
    text = beliefs_to_text(beliefs)
    traits = if identity_model, do: Map.get(identity_model, :traits, []), else: []
    trait_names = Enum.map(traits, & &1.trait)

    archetype_indicators = %{
      hero: ["brave", "courage", "overcome", "save", "protect", "achieve"],
      mentor: ["guide", "teach", "wisdom", "advice", "help others"],
      shadow: ["dark", "fear", "hidden", "suppress", "deny"],
      trickster: ["trick", "deceive", "clever", "outsmart", "chaos"],
      innocent: ["pure", "simple", "trust", "naive", "good"],
      sage: ["knowledge", "understand", "truth", "wisdom", "insight"],
      explorer: ["discover", "explore", "adventure", "freedom", "journey"],
      creator: ["create", "build", "make", "design", "innovate"],
      caregiver: ["care", "nurture", "protect", "support", "help"],
      ruler: ["control", "lead", "order", "power", "authority"],
      rebel: ["rebel", "change", "revolution", "break", "challenge"],
      everyman: ["belong", "connect", "ordinary", "common", "together"]
    }

    Enum.flat_map(archetype_indicators, fn {archetype, indicators} ->
      text_matches = Enum.count(indicators, &String.contains?(text, &1))
      trait_matches = Enum.count(trait_names, fn t -> t in indicators end)
      total_matches = text_matches + trait_matches * 2

      if total_matches > 0 do
        [
          %{
            archetype: archetype,
            strength: min(1.0, total_matches / 5),
            indicators_matched: total_matches
          }
        ]
      else
        []
      end
    end)
    |> Enum.sort_by(& &1.strength, :desc)
  end

  defp generate_abstractions(structural, behavioral, narrative) do
    abstractions = []

    # Generate structural abstraction
    abstractions =
      case structural do
        [] ->
          abstractions

        [dominant_structural | _] ->
          [
            %{
              type: :structural_abstraction,
              from: :structural_patterns,
              abstraction: abstract_structural(dominant_structural),
              level: 1
            }
            | abstractions
          ]
      end

    # Generate behavioral abstraction
    abstractions =
      case behavioral do
        [] ->
          abstractions

        _ ->
          count = length(behavioral)

          [
            %{
              type: :behavioral_abstraction,
              from: :behavioral_patterns,
              abstraction: "Agent exhibits #{count} behavioral patterns",
              level: 1
            }
            | abstractions
          ]
      end

    # Generate narrative abstraction
    abstractions =
      case narrative do
        [] ->
          abstractions

        _ ->
          narrative_types = Enum.map(narrative, & &1.type)

          [
            %{
              type: :narrative_abstraction,
              from: :narrative_patterns,
              abstraction: "Narrative follows #{inspect(narrative_types)} patterns",
              level: 2
            }
            | abstractions
          ]
      end

    # Meta-abstraction if multiple types present
    case abstractions do
      [_, _ | _] ->
        [
          %{
            type: :meta_abstraction,
            from: :multiple,
            abstraction: "Integrated cognitive-behavioral-narrative system",
            level: 3
          }
          | abstractions
        ]

      _ ->
        abstractions
    end
  end

  defp abstract_structural(pattern) do
    case pattern.type do
      :hierarchical -> "Hierarchical belief organization"
      :circular -> "Self-referential belief system"
      :clustering -> "Clustered belief domains"
      _ -> "Complex structural organization"
    end
  end

  defp generate_pattern_insights(abstractions, archetypal_patterns, crisis_analysis) do
    insights = []

    # Insight from archetypes
    insights =
      case archetypal_patterns do
        [] ->
          insights

        [dominant | _] ->
          [
            %{
              type: :archetypal_insight,
              content:
                "Dominant archetype (#{dominant.archetype}) suggests #{archetype_meaning(dominant.archetype)}",
              confidence: dominant.strength
            }
            | insights
          ]
      end

    # Insight from abstractions
    insights =
      case abstractions do
        [] ->
          insights

        _ ->
          max_level = abstractions |> Enum.map(& &1.level) |> Enum.max()

          [
            %{
              type: :abstraction_insight,
              content:
                "Abstraction depth #{max_level} indicates #{abstraction_meaning(max_level)}",
              confidence: 0.6
            }
            | insights
          ]
      end

    # Insight from crisis analysis
    insights =
      if crisis_analysis && crisis_analysis.detected do
        [
          %{
            type: :crisis_pattern_insight,
            content:
              "Crisis pattern (#{crisis_analysis.primary_type}) may indicate need for belief reconstruction",
            confidence: 0.7
          }
          | insights
        ]
      else
        insights
      end

    insights
  end

  defp archetype_meaning(archetype) do
    case archetype do
      :hero -> "drive toward achievement and overcoming challenges"
      :mentor -> "orientation toward guidance and wisdom-sharing"
      :shadow -> "integration work needed with hidden aspects"
      :sage -> "pursuit of knowledge and understanding"
      :explorer -> "drive toward discovery and freedom"
      :creator -> "creative and generative tendencies"
      :caregiver -> "nurturing and protective orientation"
      _ -> "particular psychological orientation"
    end
  end

  defp abstraction_meaning(level) do
    case level do
      1 -> "basic pattern recognition"
      2 -> "cross-domain integration"
      3 -> "meta-cognitive awareness"
      _ -> "advanced abstract thinking"
    end
  end

  defp identify_dominant_archetype(archetypal_patterns) do
    case archetypal_patterns do
      [] -> nil
      [first | _] -> first.archetype
    end
  end

  defp count_all_patterns(structural, behavioral, narrative) do
    length(structural) + length(behavioral) + length(narrative)
  end

  defp calculate_abstraction_depth(abstractions) do
    if Enum.empty?(abstractions) do
      0
    else
      abstractions |> Enum.map(& &1.level) |> Enum.max()
    end
  end

  defp detect_circular_references(beliefs) do
    # Find beliefs that reference each other
    belief_map = Map.new(beliefs, &{Map.get(&1, :id), &1})

    Enum.flat_map(beliefs, fn belief ->
      id = Map.get(belief, :id)
      derived = Map.get(belief, :derived_from, [])

      Enum.flat_map(derived, fn source_id ->
        source = Map.get(belief_map, source_id)

        if source do
          source_derived = Map.get(source, :derived_from, [])

          if id in source_derived do
            [{id, source_id}]
          else
            []
          end
        else
          []
        end
      end)
    end)
    |> Enum.uniq()
  end

  defp cluster_beliefs_by_content(beliefs) do
    beliefs
    |> Enum.group_by(fn belief ->
      content = Map.get(belief, :content, %{})
      content = if is_map(content), do: content, else: %{}
      subject = Map.get(content, :subject, :unknown)
      to_string(subject)
    end)
    |> Enum.filter(fn {_k, v} -> length(v) > 1 end)
  end

  defp beliefs_to_text(beliefs) do
    beliefs
    |> Enum.map(fn b ->
      content = Map.get(b, :content, %{})
      content = if is_map(content), do: content, else: %{}
      inspect(content)
    end)
    |> Enum.join(" ")
    |> String.downcase()
  end

  defp calculate_confidence(abstractions, insights) do
    abstraction_factor = min(1.0, length(abstractions) / 3) * 0.5
    insight_factor = min(1.0, length(insights) / 3) * 0.5

    Float.round(abstraction_factor + insight_factor, 3)
  end
end
