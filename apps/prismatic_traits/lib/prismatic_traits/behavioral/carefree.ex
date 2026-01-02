defmodule PrismaticTraits.Behavioral.Carefree do
  @moduledoc """
  Carefree trait implementation representing an easy-going and light-hearted approach to life.

  This trait reflects a tendency toward optimism, spontaneity, and a relaxed attitude, influencing how individuals respond to stress and handle unexpected changes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost morale, making the individual more carefree.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions are taken lightly, but they still slightly dampen carefree behavior.
      negative: 0.8,
      # During conflict, a carefree person might become less engaged, hence the decreased value.
      conflict: 0.7
    },
    social_environment: %{
      # A supportive environment enhances carefree tendencies.
      supportive: 1.3,
      # Competition might slightly decrease carefree attitudes as it introduces pressure.
      competitive: 0.9,
      # Neutral effect; unfamiliar settings are approached with curiosity.
      unfamiliar: 1.0,
      # Restrictions significantly reduce carefree behaviors as they limit freedom.
      restrictive: 0.6
    },
    task_nature: %{
      # Creative tasks enhance carefree expression as they allow freedom and innovation.
      creative: 1.4,
      # Neutral; routine tasks neither enhance nor hinder carefree traits.
      routine: 1.0,
      # Urgent tasks require focus, reducing carefree behavior.
      urgent: 0.7,
      # Collaborative tasks are seen as fun and engaging, boosting carefree attitudes.
      collaborative: 1.2
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :carefree,
    base_strength: 70,
    description: """
    The carefree trait embodies a laid-back and cheerful disposition, characterized by a relaxed attitude toward challenges and a preference for spontaneity over rigidity.
    Individuals with a strong carefree trait tend to approach life with optimism and an ability to adapt to changing circumstances without undue stress.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Optimistic,
      PrismaticTraits.Social.Charismatic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Pessimistic,
      PrismaticTraits.Behavioral.Analytical
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :stress_management,
      :decision_making,
      :social_interaction,
      :problem_solving,
      :creativity
    ],
    prompt_instructions: """
    Express the carefree trait by embracing a relaxed and open-minded tone.

    Specifically:
    - Use light-hearted and positive language
    - Emphasize flexibility and adaptability
    - Frame experiences as opportunities for enjoyment and learning
    - Convey emotions with ease and a touch of humor
    - Approach interactions with an open and inviting demeanor
    """,
    state: [
      stress_management: 0.8,
      spontaneity: 0.85,
      adaptability: 0.9,
      positivity: 0.75,
      engagement: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance the carefree trait by boosting mood and engagement.
    %__MODULE__{
      state
      | positivity: min(1.0, state.positivity + 0.1),
        engagement: min(1.0, state.engagement + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions slightly dampen the carefree trait, reducing positivity and engagement.
    %__MODULE__{
      state
      | positivity: max(0.5, state.positivity - 0.1),
        engagement: max(0.5, state.engagement - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :urgent_task}) do
    # Urgent tasks require focus, which can temporarily reduce spontaneity and adaptability.
    %__MODULE__{
      state
      | spontaneity: max(0.5, state.spontaneity - 0.2),
        adaptability: max(0.6, state.adaptability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :creative_task}) do
    # Engaging in creative tasks boosts spontaneity and positivity.
    %__MODULE__{
      state
      | spontaneity: min(1.0, state.spontaneity + 0.2),
        positivity: min(1.0, state.positivity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    stress_management = Map.get(state, :stress_management, 0.7)
    spontaneity = Map.get(state, :spontaneity, 0.8)

    """
    Express carefree by highlighting a relaxed approach to life's challenges and embracing spontaneity.

    Specifically:
    - Maintain a positive attitude regardless of stress levels
    - Encourage a playful and light-hearted demeanor
    - Focus on adaptability and finding joy in the unexpected
    - Use vibrant and uplifting language to convey messages
    - Foster an atmosphere of ease and openness in interactions
    """
  end
end
