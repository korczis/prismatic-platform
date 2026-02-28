defmodule PrismaticNabla.Levels.PhilosophicalOverride do
  @moduledoc """
  # Level 12 - Philosophical Override

  Applies deep meaning structures and existential grounding to
  the cognitive system. Provides philosophical coherence that
  can override lower-level conflicts.

  ## Core Functions

  - Meaning structure construction
  - Existential grounding
  - Purpose alignment
  - Philosophical consistency checking

  ## Philosophical Frameworks

  - **Existential**: Meaning through authentic existence
  - **Teleological**: Meaning through purpose/goals
  - **Relational**: Meaning through connection
  - **Transcendent**: Meaning through larger narratives

  ## Override Capability

  This level can provide stabilizing meaning structures that
  help resolve lower-level conflicts and paradoxes.
  """

  use PrismaticNabla.Levels.LevelBehaviour

  @philosophical_frameworks [:existential, :teleological, :relational, :transcendent, :pragmatic]

  @impl true
  def level, do: 12

  @impl true
  def name, do: "Philosophical Override"

  @impl true
  def description do
    "Applies meaning structures and existential grounding"
  end

  @impl true
  def process(input, _context \\ %{}) do
    beliefs = extract_beliefs(input)
    identity_model = extract_identity_model(input)
    patterns = extract_patterns(input)
    crisis_analysis = extract_crisis_analysis(input)

    # Construct meaning structures
    meaning_structures = construct_meaning_structures(beliefs, identity_model, patterns)

    # Determine philosophical framework alignment
    framework_alignment = analyze_framework_alignment(beliefs, identity_model)

    # Check existential grounding
    grounding = assess_existential_grounding(meaning_structures, identity_model)

    # Generate philosophical overrides if needed
    overrides = generate_overrides(crisis_analysis, meaning_structures, grounding)

    # Calculate philosophical coherence
    coherence = calculate_philosophical_coherence(meaning_structures, framework_alignment)

    # Purpose assessment
    purpose = assess_purpose_alignment(beliefs, identity_model, meaning_structures)

    {:ok,
     %{
       beliefs: annotate_with_meaning(beliefs, meaning_structures),
       meaning_structures: meaning_structures,
       framework_alignment: framework_alignment,
       primary_framework: identify_primary_framework(framework_alignment),
       existential_grounding: grounding,
       philosophical_overrides: overrides,
       philosophical_coherence: coherence,
       purpose_alignment: purpose,
       meaning_score: calculate_meaning_score(meaning_structures, grounding),
       confidence: calculate_confidence(meaning_structures, coherence),
       metadata: %{
         processed_at: DateTime.utc_now(),
         frameworks_analyzed: @philosophical_frameworks,
         override_count: length(overrides)
       }
     }}
  end

  @doc """
  Returns all philosophical frameworks.
  """
  @spec philosophical_frameworks() :: [atom()]
  def philosophical_frameworks, do: @philosophical_frameworks

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{11 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp extract_identity_model(%{identity_model: model}), do: model

  defp extract_identity_model(%{dependency_outputs: %{9 => output}}),
    do: Map.get(output, :identity_model)

  defp extract_identity_model(_), do: nil

  defp extract_patterns(%{dependency_outputs: %{11 => output}}), do: output
  defp extract_patterns(%{previous_output: output}), do: output
  defp extract_patterns(_), do: %{}

  defp extract_crisis_analysis(%{dependency_outputs: %{10 => output}}),
    do: Map.get(output, :crisis_analysis)

  defp extract_crisis_analysis(_), do: nil

  defp construct_meaning_structures(beliefs, identity_model, patterns) do
    structures = []

    # Purpose-based meaning
    structures =
      if identity_model do
        goals = Map.get(identity_model, :goals, [])

        case goals do
          [] ->
            structures

          _ ->
            goal_count = length(goals)

            [
              %{
                type: :purpose,
                content: "Purpose derived from #{goal_count} active goals",
                strength: min(1.0, goal_count / 5),
                source: :goals
              }
              | structures
            ]
        end
      else
        structures
      end

    # Value-based meaning
    value_beliefs =
      Enum.filter(beliefs, fn b ->
        Map.get(b, :type) == :normative
      end)

    structures =
      case value_beliefs do
        [] ->
          structures

        _ ->
          count = length(value_beliefs)

          [
            %{
              type: :value,
              content: "Meaning through #{count} held values",
              strength: min(1.0, count / 5),
              source: :values
            }
            | structures
          ]
      end

    # Narrative-based meaning
    narrative_patterns = Map.get(patterns, :narrative_patterns, [])

    structures =
      case narrative_patterns do
        [] ->
          structures

        _ ->
          [
            %{
              type: :narrative,
              content: "Meaning through personal narrative",
              strength: 0.7,
              source: :narrative
            }
            | structures
          ]
      end

    # Connection-based meaning
    relationship_beliefs =
      Enum.filter(beliefs, fn b ->
        content = Map.get(b, :content) || %{}
        pred = Map.get(content, :predicate) |> to_string()
        String.contains?(pred, ["with", "to", "connect", "relate", "belong"])
      end)

    structures =
      case relationship_beliefs do
        [] ->
          structures

        _ ->
          count = length(relationship_beliefs)

          [
            %{
              type: :connection,
              content: "Meaning through relationships",
              strength: min(1.0, count / 5),
              source: :relationships
            }
            | structures
          ]
      end

    # Archetypal meaning
    archetypes = Map.get(patterns, :archetypal_patterns, [])

    structures =
      case archetypes do
        [] ->
          structures

        [dominant | _] ->
          [
            %{
              type: :archetypal,
              content: "Meaning through #{dominant.archetype} archetype",
              strength: dominant.strength,
              source: :archetypes
            }
            | structures
          ]
      end

    structures
  end

  defp analyze_framework_alignment(beliefs, identity_model) do
    text = beliefs_to_text(beliefs)
    traits = if identity_model, do: Map.get(identity_model, :traits, []), else: []

    framework_indicators = %{
      existential: ["authentic", "freedom", "choice", "responsibility", "existence", "being"],
      teleological: ["purpose", "goal", "aim", "intention", "meaning", "destiny"],
      relational: ["connection", "relationship", "together", "community", "belong", "care"],
      transcendent: ["beyond", "greater", "universal", "eternal", "sacred", "spiritual"],
      pragmatic: ["practical", "useful", "works", "effective", "results", "action"]
    }

    Enum.map(framework_indicators, fn {framework, indicators} ->
      text_matches = Enum.count(indicators, &String.contains?(text, &1))
      trait_matches = Enum.count(traits, fn t -> to_string(t.trait) in indicators end)
      total = text_matches + trait_matches

      %{
        framework: framework,
        alignment: min(1.0, total / 5),
        indicator_matches: total
      }
    end)
    |> Enum.sort_by(& &1.alignment, :desc)
  end

  defp identify_primary_framework(alignments) do
    case alignments do
      [] -> :pragmatic
      [first | _] -> first.framework
    end
  end

  defp assess_existential_grounding(meaning_structures, identity_model) do
    # Grounding requires meaning structures + stable identity
    meaning_factor =
      case meaning_structures do
        [] ->
          0.2

        structures ->
          count = length(structures)

          structures_strength =
            structures
            |> Enum.map(& &1.strength)
            |> Enum.sum()
            |> Kernel./(count)

          min(1.0, structures_strength)
      end

    identity_factor =
      if identity_model do
        coherence = Map.get(identity_model, :coherence, 0.5)
        stability = Map.get(identity_model, :stability, 0.5)
        (coherence + stability) / 2
      else
        0.3
      end

    overall = (meaning_factor + identity_factor) / 2

    %{
      score: Float.round(overall, 3),
      meaning_contribution: meaning_factor,
      identity_contribution: identity_factor,
      grounded: overall >= 0.5
    }
  end

  defp generate_overrides(crisis_analysis, meaning_structures, grounding) do
    overrides = []

    # Generate override if crisis detected
    overrides =
      if crisis_analysis && crisis_analysis.detected do
        primary_meaning = List.first(meaning_structures)

        override =
          if primary_meaning do
            %{
              type: :crisis_stabilization,
              content:
                "Despite #{crisis_analysis.primary_type} crisis, #{primary_meaning.type}-based meaning provides stability",
              priority: :high,
              source: primary_meaning.type
            }
          else
            %{
              type: :minimal_grounding,
              content: "Existence itself provides minimal grounding during crisis",
              priority: :high,
              source: :existential
            }
          end

        [override | overrides]
      else
        overrides
      end

    # Generate override if grounding is weak but meaning structures exist
    overrides =
      if not grounding.grounded and meaning_structures != [] do
        [
          %{
            type: :meaning_reinforcement,
            content: "Strengthen existing meaning structures for better grounding",
            priority: :medium,
            recommendations: Enum.map(meaning_structures, & &1.type)
          }
          | overrides
        ]
      else
        overrides
      end

    overrides
  end

  defp calculate_philosophical_coherence(meaning_structures, framework_alignment) do
    if meaning_structures == [] or framework_alignment == [] do
      0.5
    else
      # Coherence when meaning structures align with philosophical framework
      primary_framework = List.first(framework_alignment)

      structure_types = MapSet.new(Enum.map(meaning_structures, & &1.type))

      framework_relevant =
        case primary_framework.framework do
          :existential -> MapSet.member?(structure_types, :value)
          :teleological -> MapSet.member?(structure_types, :purpose)
          :relational -> MapSet.member?(structure_types, :connection)
          :transcendent -> MapSet.member?(structure_types, :archetypal)
          :pragmatic -> MapSet.member?(structure_types, :purpose)
        end

      alignment_bonus = if framework_relevant, do: 0.2, else: 0.0
      base_coherence = primary_framework.alignment

      Float.round(min(1.0, base_coherence + alignment_bonus), 3)
    end
  end

  defp assess_purpose_alignment(beliefs, identity_model, meaning_structures) do
    # Check if beliefs and identity align with identified purpose
    purpose_structure =
      Enum.find(meaning_structures, fn s -> s.type == :purpose end)

    goals = if identity_model, do: Map.get(identity_model, :goals, []), else: []
    goal_beliefs = Enum.filter(beliefs, &(Map.get(&1, :type) == :goal))

    if purpose_structure do
      %{
        aligned: true,
        goal_count: length(goals),
        goal_belief_count: length(goal_beliefs),
        strength: purpose_structure.strength
      }
    else
      %{
        aligned: false,
        goal_count: length(goals),
        goal_belief_count: length(goal_beliefs),
        strength: 0.0
      }
    end
  end

  defp calculate_meaning_score(meaning_structures, grounding) do
    case meaning_structures do
      [] ->
        grounding.score * 0.5

      [_ | _] ->
        avg_strength =
          meaning_structures
          |> Enum.map(& &1.strength)
          |> Enum.sum()
          |> Kernel./(length(meaning_structures))

        # Combine meaning structure strength with grounding
        combined = (avg_strength + grounding.score) / 2
        Float.round(combined, 3)
    end
  end

  defp annotate_with_meaning(beliefs, meaning_structures) do
    meaning_map =
      meaning_structures
      |> Enum.map(&{&1.source, &1})
      |> Map.new()

    Enum.map(beliefs, fn belief ->
      type = Map.get(belief, :type)

      relevant_meaning =
        cond do
          type == :normative -> Map.get(meaning_map, :values)
          type == :goal -> Map.get(meaning_map, :goals)
          true -> nil
        end

      if relevant_meaning do
        Map.put(belief, :meaning_context, relevant_meaning)
      else
        belief
      end
    end)
  end

  defp beliefs_to_text(beliefs) do
    beliefs
    |> Enum.map(fn b -> (Map.get(b, :content) || %{}) |> inspect() end)
    |> Enum.join(" ")
    |> String.downcase()
  end

  defp calculate_confidence(meaning_structures, coherence) do
    structure_factor = min(1.0, length(meaning_structures) / 3) * 0.5
    coherence_factor = coherence * 0.5

    Float.round(structure_factor + coherence_factor, 3)
  end
end
