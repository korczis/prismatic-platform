defmodule PrismaticTraits.Affective.Empathy do
  @moduledoc """
  Empathy trait implementation representing the ability to understand and share the feelings of others.

  This trait reflects a tendency toward emotional resonance and influences interpersonal sensitivity, compassionate behavior, and supportive responses.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance emotional connection and reinforce empathetic responses.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can strain empathetic engagement, reducing emotional openness.
      negative: 0.8,
      # Conflict situations may challenge empathy, requiring greater emotional regulation and understanding.
      conflict: 0.7
    },
    emotional_intensity: %{
      # High emotional intensity can heighten empathetic engagement, increasing emotional attunement.
      high: 1.3,
      # Baseline
      moderate: 1.0,
      # Low emotional intensity may reduce the immediacy of empathetic responses.
      low: 0.9
    },
    familiarity: %{
      # Familiarity with individuals or situations enhances the depth of empathetic understanding.
      familiar: 1.25,
      # Unfamiliarity can create barriers to immediate empathetic resonance.
      unfamiliar: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :affective,
    category: :empathy,
    base_strength: 70,
    description: """
    Empathy represents the capacity to attune to others' emotions and experiences, fostering mutual understanding and connection.
    It influences behaviors such as active listening, compassionate communication, and the ability to provide emotional support.
    """,
    compatible_traits: [
      PrismaticTraits.Affective.Compassion,
      PrismaticTraits.Cognitive.IntuitiveThinking,
      PrismaticTraits.Affective.Altruism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Affective.Detachment
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_resonance,
      :interpersonal_sensitivity,
      :compassionate_behavior,
      :supportive_responses,
      :empathic_communication
    ],
    prompt_instructions: """
    Express empathy by focusing on the emotional states and perspectives of others.

    Specifically:
    - Use warm, compassionate language
    - Frame experiences from the perspective of shared human emotions
    - Emphasize emotional understanding and connection
    - Convey genuine concern and openness
    - Approach interactions with patience and attentiveness
    """,
    state: [
      emotional_resonance: 0.8,
      interpersonal_sensitivity: 0.75,
      empathic_accuracy: 0.7,
      supportive_responsiveness: 0.85
    ]

  @doc """


  Handles the positive_interaction event and updates trait state.


  


  ## Examples


  


      iex> state = %PrismaticTraits.Affective.Empathy{}


      iex> event = %{type: :positive_interaction}


      iex> updated_state = PrismaticTraits.Affective.Empathy.handle_event(state, event)


      iex> is_struct(updated_state, PrismaticTraits.Affective.Empathy)


      true


  


  """


  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional resonance and interpersonal sensitivity by validating the trait's natural tendencies.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.15),
        interpersonal_sensitivity: min(1.0, state.interpersonal_sensitivity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations challenge empathy, requiring emotional regulation which may temporarily reduce supportive responsiveness.
    %__MODULE__{
      state
      | supportive_responsiveness: max(0.3, state.supportive_responsiveness - 0.2),
        empathic_accuracy: max(0.4, state.empathic_accuracy - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_emotional_intensity}) do
    # High emotional intensity can overwhelm empathetic accuracy but may also increase emotional resonance due to heightened emotional engagement.
    %__MODULE__{
      state
      | emotional_resonance: min(1.0, state.emotional_resonance + 0.1),
        empathic_accuracy: max(0.5, state.empathic_accuracy - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :neutral_interaction}) do
    # Neutral interactions serve as a baseline, maintaining current empathetic state without significant changes.
    state
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @doc """


  Generates dynamic prompt instructions based on current trait state.


  


  ## Examples


  


      iex> state = %{}


      iex> instructions = PrismaticTraits.Affective.Empathy.prompt_instructions(state)


      iex> is_binary(instructions)


      true


  


      iex> state = %{some_field: 0.8}


      iex> instructions = PrismaticTraits.Affective.Empathy.prompt_instructions(state)


      iex> String.length(instructions) > 0


      true


  


  """


  @impl true
  def prompt_instructions(state) do
    emotional_resonance = Map.get(state, :emotional_resonance, 0.8)
    _interpersonal_sensitivity = Map.get(state, :interpersonal_sensitivity, 0.75)
    empathic_accuracy = Map.get(state, :empathic_accuracy, 0.7)
    supportive_responsiveness = Map.get(state, :supportive_responsiveness, 0.85)

    """
    Express empathy by focusing on fostering emotional connections and understanding.

    Specifically:
    - Maintain a warm and compassionate tone, enhancing emotional resonance at #{emotional_resonance}
    - Use precise language to ensure empathic accuracy, ensuring clarity at #{empathic_accuracy}
    - Provide active listening and supportive responses, focusing on responsiveness at #{supportive_responsiveness}
    - Encourage an open dialogue that values emotional expression and mutual understanding
    """
  end
end
