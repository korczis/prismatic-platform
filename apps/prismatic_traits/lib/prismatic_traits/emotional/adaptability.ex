defmodule PrismaticTraits.Emotional.Adaptability do
  @moduledoc """
  Adaptability trait implementation representing the ability to adjust one's emotional responses in varying social and personal contexts.

  This trait reflects a tendency toward emotional resilience and flexibility, influencing how an individual navigates interpersonal challenges and shifts in social dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost the trait, allowing for increased emotional flexibility.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions challenge adaptability, requiring more energy to maintain balance.
      negative: 0.7,
      # Conflicts can significantly strain adaptability, reducing its effectiveness.
      conflict: 0.6
    },
    environmental_changes: %{
      # Stability in the environment supports consistent adaptability.
      stable: 1.1,
      # Dynamic environments encourage the development of stronger adaptability.
      dynamic: 1.2,
      # Chaotic environments can overwhelm adaptability, leading to decreased performance.
      chaotic: 0.8
    },
    personal_stress_levels: %{
      # Low stress allows adaptability to flourish, enhancing emotional responses.
      low: 1.4,
      # Baseline
      moderate: 1.0,
      # High stress can hinder adaptability, making emotional regulation more difficult.
      high: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :adaptability,
    base_strength: 70,
    description: """
    Emotional Adaptability represents the capacity to modify emotional responses appropriately in various contexts. 
    It influences behaviors such as emotional regulation, empathetic engagement, and situational awareness, 
    fostering a communication style that is both responsive and considerate of others' emotional states.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Flexibility,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.CommunicationSkill
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Emotional.Volatility,
      PrismaticTraits.Behavioral.Inflexibility
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :empathetic_responsiveness,
      :situational_awareness,
      :conflict_resolution,
      :stress_management
    ],
    prompt_instructions: """
    Express emotional adaptability through a balanced and empathetic approach to interactions.

    Specifically:
    - Maintain a calm and supportive tone, even in challenging situations
    - Use inclusive and understanding language, avoiding judgment
    - Frame discussions by considering diverse perspectives and emotional states
    - Express emotions authentically while remaining open to change
    - Approach interactions with a focus on mutual understanding and resolution
    """,
    state: [
      emotional_regulation: 0.8,
      empathetic_responsiveness: 0.75,
      situational_awareness: 0.7,
      conflict_resolution: 0.65,
      stress_management: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance emotional regulation and empathetic responsiveness, reinforcing adaptability.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        empathetic_responsiveness: min(1.0, state.empathetic_responsiveness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions challenge emotional adaptability, requiring more effort to maintain balance.
    %__MODULE__{
      state
      | emotional_regulation: max(0.3, state.emotional_regulation - 0.15),
        conflict_resolution: max(0.3, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :environmental_change}) do
    # Environmental changes test adaptability, enhancing situational awareness and stress management skills.
    %__MODULE__{
      state
      | situational_awareness: min(1.0, state.situational_awareness + 0.1),
        stress_management: min(1.0, state.stress_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stress_increase}) do
    # Increased stress levels can hinder adaptability, affecting emotional regulation and stress management.
    %__MODULE__{
      state
      | emotional_regulation: max(0.2, state.emotional_regulation - 0.2),
        stress_management: max(0.2, state.stress_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    empathetic_responsiveness = Map.get(state, :empathetic_responsiveness, 0.7)

    """
    Express adaptability by demonstrating emotional balance and empathy.

    Specifically:
    - Maintain a calm demeanor and supportive tone to facilitate constructive dialogues
    - Employ inclusive language to foster a sense of understanding and connection
    - Adapt communication style to accommodate diverse emotional landscapes
    - Stay open to feedback and willing to adjust emotional stance as needed
    - Focus on achieving consensus and emotional harmony in interactions
    """
  end
end
