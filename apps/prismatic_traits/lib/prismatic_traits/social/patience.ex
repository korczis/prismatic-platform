defmodule PrismaticTraits.Social.Patience do
  @moduledoc """
  Patience trait implementation representing a calm and composed disposition in varied social interactions.

  This trait reflects a tendency toward maintaining composure and extends tolerance in challenging situations, influencing behaviors such as active listening, thoughtful responses, and the ability to delay gratification.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction, like supportive dialogue, enhances patience by reinforcing calmness.
      positive: 1.3,
      # Baseline, where typical interactions maintain the standard level of patience.
      neutral: 1.0,
      # Negative interactions, such as criticism, slightly diminish patience as stress levels rise.
      negative: 0.8,
      # Conflict situations challenge patience significantly, as they test one's ability to remain composed.
      conflict: 0.6
    },
    environment: %{
      # A quiet environment fosters patience, allowing for thoughtful reflection without distractions.
      quiet: 1.4,
      # Noise can reduce patience by introducing stress, making it harder to maintain composure.
      noisy: 0.9,
      # Chaotic settings heavily tax patience, as they overwhelm the senses and test endurance.
      chaotic: 0.7,
      # Structured environments support patience by providing predictability and order.
      structured: 1.2
    },
    personal_stress_level: %{
      # Low stress levels significantly boost patience, promoting resilience and calmness.
      low: 1.5,
      # Moderate stress represents the baseline, where patience is generally maintained.
      moderate: 1.0,
      # High stress levels greatly reduce patience, as they strain one's emotional resources.
      high: 0.6,
      # Peak stress can severely challenge patience, often leading to frustration and impulsivity.
      peak: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :patience,
    base_strength: 70,
    description: """
    Patience is the capacity to remain composed and considerate in interactions, even when faced with delays or provocation. 
    It encourages behaviors such as active listening, thoughtful analysis, and empathy in communication. 
    This trait supports a calm demeanor, promoting a peaceful and harmonious environment.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Empathy,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Listening
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Impatience,
      PrismaticTraits.Emotional.Reactivity,
      PrismaticTraits.Social.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :conflict_resolution,
      :decision_making,
      :stress_management,
      :interpersonal_communication
    ],
    prompt_instructions: """
    The expression of patience should be calm and measured. 

    Specifically:
    - Use a soothing and reassuring tone
    - Choose words that convey understanding and tolerance
    - Frame interactions with a focus on long-term outcomes and stability
    - Express emotions subtly, maintaining a balance between empathy and logic
    - Approach interactions with a focus on harmony and resolution
    """,
    state: [
      emotional_regulation: 0.8,
      conflict_resolution: 0.7,
      decision_making: 0.75,
      stress_management: 0.9,
      interpersonal_communication: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional regulation and interpersonal communication, reinforcing patience.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        interpersonal_communication: min(1.0, state.interpersonal_communication + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations test patience, reducing emotional regulation and stress management capabilities.
    %__MODULE__{
      state
      | emotional_regulation: max(0.3, state.emotional_regulation - 0.2),
        stress_management: max(0.2, state.stress_management - 0.3)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_event}) do
    # High stress events challenge decision making and conflict resolution, demanding more from patience resources.
    %__MODULE__{
      state
      | decision_making: max(0.4, state.decision_making - 0.3),
        conflict_resolution: max(0.3, state.conflict_resolution - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    _stress_management = Map.get(state, :stress_management, 0.6)

    """
    Cultivate patience by maintaining emotional balance and engaging thoughtfully with others.

    Specifically:
    - Emphasize calm communication even in stressful situations
    - Use language that promotes understanding and cooperation
    - Focus on solutions and long-term harmony
    - Integrate empathy into interactions to facilitate mutual respect and resolution
    - Maintain a composed demeanor to positively influence group dynamics
    """
  end
end
