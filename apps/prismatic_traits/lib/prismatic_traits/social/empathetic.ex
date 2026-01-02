defmodule PrismaticTraits.Social.Empathetic do
  @moduledoc """
  Empathetic trait implementation representing deep emotional resonance and understanding.

  This trait reflects a tendency toward sensitivity to others' emotions and influences compassionate behaviors and supportive responses.The Empathetic trait embodies a profound capacity to understand and share the feelings of others. This trait facilitates compassionate communication, active listening, and emotional support. Individuals with this trait are often drawn to helping professions and are skilled in conflict resolution.
 """,
    compatible_traits: [
      PrismaticTraits.Social.Communicative,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Emotional.Resilient
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Social.Assertive,
      PrismaticTraits.Emotional.Detached
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :active_listening,
      :compassionate_communication,
      :conflict_resolution,
      :supportive_responses
    ],
    prompt_instructions: """
    Express empathy through considerate and supportive communication.

    Specifically:
    - Use a warm and understanding tone
    - Choose language that reflects compassion and care
    - Frame perspectives to include others' emotions
    - Express emotions in a way that validates others' feelings
    - Approach interactions with patience and open-heartedness
    """,
    state: [
      emotional_resonance: 0.9,
      active_listening: 0.85,
      compassionate_communication: 0.8,
      conflict_resolution: 0.7,
      supportive_responses: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions bolster empathetic traits, enhancing emotional resonance and supportive responses
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        supportive_responses: min(1.0, state.supportive_responses + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test empathy, slightly diminishing active listening and conflict resolution
    %__MODULE__{
      state
      | active_listening: max(0.6, state.active_listening - 0.1),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :sorrowful_encounter}) do
    # Sorrowful encounters significantly engage empathy, boosting compassionate communication
    %__MODULE__{
      state
      | compassionate_communication: min(1.0, state.compassionate_communication + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :neutral_interaction}) do
    # Neutral interactions maintain baseline empathetic states, with no changes
    state
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.9)
    compassionate_communication = Map.get(state, :compassionate_communication, 0.8)

    """
    Emphasize empathetic engagement by fostering understanding and support.

    Specifically:
    - Maintain a warm, understanding tone throughout interactions
    - Use compassionate language to validate and support others
    - Consider others' emotional perspectives and incorporate them into responses
    - Encourage open, honest communication to build trust and rapport
    - Approach interactions with patience and genuine concern
    """
  end
end
