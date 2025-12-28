defmodule PrismaticNabla.Levels.ParadoxMapping do
  @moduledoc """
  # Level 7 - Paradox Mapping

  Handles contradictions, paradoxes, and frame conflicts through
  context separation and containment strategies.

  ## Core Functions

  - Paradox identification and classification
  - Context/frame separation
  - Contradiction containment strategies
  - Cognitive frame management

  ## Paradox Types

  - **Logical**: Self-referential paradoxes (liar's paradox)
  - **Pragmatic**: Action-belief inconsistencies
  - **Epistemic**: Knowledge paradoxes
  - **Doxastic**: Belief paradoxes

  ## Resolution Strategies

  Rather than resolving paradoxes (which may be impossible),
  this level maps and contains them within appropriate frames,
  preventing cognitive paralysis while preserving the information.
  """

  use PrismaticNabla.Levels.LevelBehaviour

  @paradox_types [:logical, :pragmatic, :epistemic, :doxastic, :temporal, :modal]
  # Suppress unused warning - reserved for future paradox classification
  _ = @paradox_types

  @impl true
  def level, do: 7

  @impl true
  def name, do: "Paradox Mapping"

  @impl true
  def description do
    "Maps paradoxes and manages context/frame separation"
  end

  @impl true
  def process(input, _context \\ %{}) do
    beliefs = extract_beliefs(input)
    contradictions = extract_contradictions(input)

    # Identify paradoxes (special class of contradictions)
    paradoxes = identify_paradoxes(beliefs, contradictions)

    # Create cognitive frames for containment
    frames = create_cognitive_frames(beliefs, paradoxes)

    # Map paradoxes to frames
    paradox_map = map_paradoxes_to_frames(paradoxes, frames)

    # Develop containment strategies
    containment = develop_containment_strategies(paradoxes, frames)

    # Update beliefs with frame assignments
    framed_beliefs = assign_beliefs_to_frames(beliefs, frames)

    {:ok,
     %{
       beliefs: framed_beliefs,
       paradoxes: paradoxes,
       frames: frames,
       paradox_map: paradox_map,
       containment_strategies: containment,
       frame_count: length(frames),
       paradox_count: length(paradoxes),
       cognitive_stability: calculate_stability(paradoxes, containment),
       confidence: calculate_confidence(paradoxes, frames),
       metadata: %{
         processed_at: DateTime.utc_now(),
         contradiction_count: length(contradictions),
         resolution_approach: :containment
       }
     }}
  end

  @doc """
  Identifies paradoxes from beliefs and contradictions.
  """
  @spec identify_paradoxes([map()], [map()]) :: [map()]
  def identify_paradoxes(beliefs, contradictions) do
    # Check for self-referential structures (logical paradoxes)
    logical = find_logical_paradoxes(beliefs)

    # Check for action-belief conflicts (pragmatic paradoxes)
    pragmatic = find_pragmatic_paradoxes(beliefs)

    # Elevate severe contradictions to paradox status
    elevated = elevate_contradictions(contradictions)

    (logical ++ pragmatic ++ elevated)
    |> Enum.uniq_by(& &1.id)
  end

  @doc """
  Creates cognitive frames for belief organization.
  """
  @spec create_cognitive_frames([map()], [map()]) :: [map()]
  def create_cognitive_frames(beliefs, paradoxes) do
    # Default frame for non-paradoxical beliefs
    default_frame = %{
      id: :default,
      name: "Default Frame",
      type: :primary,
      beliefs: [],
      constraints: []
    }

    # Create frames for each paradox type detected
    paradox_types =
      paradoxes
      |> Enum.map(& &1.type)
      |> Enum.uniq()

    type_frames =
      Enum.map(paradox_types, fn type ->
        %{
          id: :"#{type}_frame",
          name: "#{type |> to_string() |> String.capitalize()} Paradox Frame",
          type: :containment,
          paradox_type: type,
          beliefs: [],
          constraints: paradox_constraints(type)
        }
      end)

    # Context-based frames from belief content
    context_frames = extract_context_frames(beliefs)

    [default_frame | type_frames] ++ context_frames
  end

  # Private functions

  defp extract_beliefs(%{beliefs: beliefs}) when is_list(beliefs), do: beliefs
  defp extract_beliefs(%{previous_output: %{beliefs: beliefs}}), do: beliefs
  defp extract_beliefs(%{dependency_outputs: %{6 => output}}), do: Map.get(output, :beliefs, [])
  defp extract_beliefs(_), do: []

  defp extract_contradictions(%{contradictions: c}), do: c
  defp extract_contradictions(%{previous_output: %{contradictions: c}}), do: c

  defp extract_contradictions(%{dependency_outputs: %{4 => output}}),
    do: Map.get(output, :contradictions, [])

  defp extract_contradictions(_), do: []

  defp find_logical_paradoxes(beliefs) do
    # Look for self-referential belief chains
    beliefs
    |> Enum.filter(&self_referential_paradox?/1)
    |> Enum.map(fn belief ->
      %{
        id: generate_id(),
        type: :logical,
        involved_beliefs: [Map.get(belief, :id)],
        description: "Self-referential belief structure",
        severity: :high,
        detected_at: DateTime.utc_now()
      }
    end)
  end

  defp self_referential_paradox?(belief) do
    content = Map.get(belief, :content, %{})
    content = if is_map(content), do: content, else: %{}
    type = Map.get(belief, :type)

    # Check for beliefs about their own truth
    is_meta = type == :meta

    about_self =
      case content do
        %{about_belief: id} when not is_nil(id) ->
          id == Map.get(belief, :id)

        %{subject: :self, predicate: pred} ->
          to_string(pred) |> String.contains?(["believes", "knows", "thinks"])

        _ ->
          false
      end

    is_meta and about_self
  end

  defp find_pragmatic_paradoxes(beliefs) do
    # Look for intention-action conflicts
    intentions =
      Enum.filter(beliefs, fn b ->
        Map.get(b, :type) in [:goal, :intention]
      end)

    actions =
      Enum.filter(beliefs, fn b ->
        content = Map.get(b, :content, %{})
        content = if is_map(content), do: content, else: %{}
        pred = Map.get(content, :predicate) |> to_string()
        String.contains?(pred, ["does", "did", "acts", "performs"])
      end)

    # Check for conflicts between stated intentions and actions
    Enum.flat_map(intentions, fn intention ->
      conflicting =
        Enum.filter(actions, fn action ->
          intention_content = Map.get(intention, :content, %{})
          intention_content = if is_map(intention_content), do: intention_content, else: %{}
          action_content = Map.get(action, :content, %{})
          action_content = if is_map(action_content), do: action_content, else: %{}

          same_subject?(intention_content, action_content) and
            contradictory_values?(intention_content, action_content)
        end)

      case conflicting do
        [] ->
          []

        [_ | _] ->
          [
            %{
              id: generate_id(),
              type: :pragmatic,
              involved_beliefs: [Map.get(intention, :id) | Enum.map(conflicting, & &1.id)],
              description: "Intention-action conflict",
              severity: :medium,
              detected_at: DateTime.utc_now()
            }
          ]
      end
    end)
  end

  defp same_subject?(content_a, content_b) do
    Map.get(content_a, :subject) == Map.get(content_b, :subject)
  end

  defp contradictory_values?(content_a, content_b) do
    value_a = Map.get(content_a, :value) |> to_string()
    value_b = Map.get(content_b, :value) |> to_string()

    (String.contains?(value_a, "not") and not String.contains?(value_b, "not")) or
      (not String.contains?(value_a, "not") and String.contains?(value_b, "not"))
  end

  defp elevate_contradictions(contradictions) do
    # Elevate critical contradictions to paradox status
    contradictions
    |> Enum.filter(fn c ->
      severity = Map.get(c, :severity)
      severity == :critical
    end)
    |> Enum.map(fn c ->
      belief_a_id = Map.get(c, :belief_a_id)
      belief_b_id = Map.get(c, :belief_b_id)
      involved = Enum.reject([belief_a_id, belief_b_id], &is_nil/1)

      %{
        id: generate_id(),
        type: :doxastic,
        involved_beliefs: involved,
        description: "Critical contradiction elevated to paradox",
        severity: :high,
        source_contradiction: c,
        detected_at: DateTime.utc_now()
      }
    end)
  end

  defp paradox_constraints(:logical) do
    [
      "Do not attempt direct resolution",
      "Isolate self-referential chains",
      "Accept undecidability"
    ]
  end

  defp paradox_constraints(:pragmatic) do
    [
      "Track temporal context",
      "Distinguish intention from action frames",
      "Allow context-dependent truth"
    ]
  end

  defp paradox_constraints(:epistemic) do
    [
      "Acknowledge knowledge limits",
      "Separate knowledge from belief",
      "Track certainty levels"
    ]
  end

  defp paradox_constraints(:doxastic) do
    [
      "Preserve both beliefs",
      "Track provenance separately",
      "Allow superposition"
    ]
  end

  defp paradox_constraints(_) do
    ["Default containment", "Monitor for escalation"]
  end

  defp extract_context_frames(beliefs) do
    # Group beliefs by apparent context
    contexts =
      beliefs
      |> Enum.map(fn b ->
        metadata = Map.get(b, :metadata, %{})
        metadata = if is_map(metadata), do: metadata, else: %{}
        Map.get(metadata, :context, :general)
      end)
      |> Enum.uniq()
      |> Enum.reject(&(&1 == :general))

    Enum.map(contexts, fn ctx ->
      %{
        id: :"context_#{ctx}",
        name: "Context: #{ctx}",
        type: :contextual,
        context: ctx,
        beliefs: [],
        constraints: []
      }
    end)
  end

  defp map_paradoxes_to_frames(paradoxes, frames) do
    Enum.map(paradoxes, fn paradox ->
      # Find appropriate containment frame
      frame =
        Enum.find(frames, fn f ->
          f.type == :containment and Map.get(f, :paradox_type) == paradox.type
        end) || Enum.find(frames, &(&1.id == :default))

      %{
        paradox_id: paradox.id,
        frame_id: frame.id,
        containment_status: :contained,
        mapped_at: DateTime.utc_now()
      }
    end)
  end

  defp develop_containment_strategies(paradoxes, _frames) do
    Enum.map(paradoxes, fn paradox ->
      strategy =
        case paradox.type do
          :logical ->
            %{
              approach: :isolation,
              description: "Isolate self-referential chain from inference",
              allows_reasoning: false
            }

          :pragmatic ->
            %{
              approach: :temporal_separation,
              description: "Separate into different temporal frames",
              allows_reasoning: true
            }

          :epistemic ->
            %{
              approach: :uncertainty_acceptance,
              description: "Acknowledge as fundamental uncertainty",
              allows_reasoning: true
            }

          :doxastic ->
            %{
              approach: :superposition,
              description: "Maintain both beliefs in superposition",
              allows_reasoning: true
            }

          _ ->
            %{
              approach: :monitoring,
              description: "Monitor without active containment",
              allows_reasoning: true
            }
        end

      %{
        paradox_id: paradox.id,
        strategy: strategy,
        effectiveness_estimate: estimate_effectiveness(paradox.type),
        developed_at: DateTime.utc_now()
      }
    end)
  end

  defp estimate_effectiveness(type) do
    case type do
      :logical -> 0.6
      :pragmatic -> 0.8
      :epistemic -> 0.7
      :doxastic -> 0.75
      _ -> 0.5
    end
  end

  defp assign_beliefs_to_frames(beliefs, frames) do
    Enum.map(beliefs, fn belief ->
      frame = determine_belief_frame(belief, frames)
      Map.put(belief, :frame_id, frame.id)
    end)
  end

  defp determine_belief_frame(belief, frames) do
    metadata = Map.get(belief, :metadata, %{})
    metadata = if is_map(metadata), do: metadata, else: %{}
    context = Map.get(metadata, :context)

    # Check for context frame
    context_frame =
      if context do
        Enum.find(frames, fn f ->
          f.type == :contextual and Map.get(f, :context) == context
        end)
      else
        nil
      end

    context_frame || Enum.find(frames, &(&1.id == :default))
  end

  defp calculate_stability(paradoxes, containment) do
    case paradoxes do
      [] ->
        1.0

      [_ | _] ->
        # Calculate based on containment effectiveness
        contained = length(containment)
        total = length(paradoxes)

        avg_effectiveness =
          case containment do
            [] ->
              0.5

            [_ | _] ->
              containment
              |> Enum.map(fn c ->
                strategy = Map.get(c, :strategy, %{})
                Map.get(strategy, :effectiveness_estimate, 0.5)
              end)
              |> Enum.sum()
              |> Kernel./(length(containment))
          end

        containment_ratio = contained / max(1, total)
        Float.round(containment_ratio * avg_effectiveness, 3)
    end
  end

  defp calculate_confidence(paradoxes, frames) do
    paradox_penalty = min(0.3, length(paradoxes) * 0.05)
    frame_bonus = min(0.2, length(frames) * 0.03)

    Float.round(0.7 - paradox_penalty + frame_bonus, 3)
  end

  defp generate_id do
    "pdx-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
