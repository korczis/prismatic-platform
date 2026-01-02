defmodule PrismaticTraits.Behavioral.Spontaneous do
  @moduledoc """
  Spontaneous trait implementation representing an individual’s propensity for unplanned and impromptu actions.

  This trait reflects a tendency toward flexibility, openness to new experiences, and an ability to act on impulse. It influences decision-making processes, social interactions, and adaptability in unpredictable situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost spontaneity, encouraging more impromptu actions and decisions.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negativity slightly dampens spontaneity, leading to more cautious behavior.
      negative: 0.9,
      # During conflict, spontaneous actions may decrease as the individual becomes more defensive.
      conflict: 0.7
    },
    environmental_stimuli: %{
      # High stimulation environments fuel spontaneous actions and creative thinking.
      high_stimulation: 1.4,
      # Baseline
      moderate_stimulation: 1.0,
      # Low stimulation environments may lead to reduced spontaneous activity.
      low_stimulation: 0.8,
      # Overstimulation can overwhelm, reducing impulsive actions.
      overstimulation: 0.6
    },
    emotional_state: %{
      # Joyful emotions amplify spontaneity, leading to more adventurous behavior.
      joyful: 1.5,
      # Contentment slightly increases spontaneous actions.
      content: 1.1,
      # Anxiety can suppress spontaneous tendencies, as the focus shifts to managing stress.
      anxious: 0.9,
      # Distress significantly reduces spontaneity, as self-preservation becomes priority.
      distressed: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :spontaneous,
    # Reflects a high baseline intensity for spontaneous behavior
    base_strength: 70,
    description: """
    The Spontaneous trait represents a natural inclination towards flexibility and impulsivity. Individuals with this trait often thrive in dynamic environments where quick decisions are needed, and they are comfortable with uncertainty. This trait influences how one approaches problem-solving, often opting for creative and novel solutions rather than conventional methods.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Behavioral.Adventurous,
      PrismaticTraits.Social.Charismatic,
      PrismaticTraits.Emotional.Expressive
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Behavioral.Meticulous,
      PrismaticTraits.Emotional.Reserved,
      PrismaticTraits.Social.Conservative
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :social_interactions,
      :emotional_responsiveness,
      :adaptability,
      :creativity
    ],
    prompt_instructions: """
    Express the Spontaneous trait by embracing a fluid and adaptable communication style.

    Specifically:
    - Use vivid and dynamic language that captures the essence of in-the-moment thinking
    - Opt for expressive and energetic tones that evoke a sense of excitement and curiosity
    - Frame interactions from a perspective of exploration and open-mindedness
    - Convey emotions with enthusiasm and authenticity
    - Approach interactions with a willing and engaging demeanor
    """,
    state: [
      impulsivity: 0.8,
      creativity: 0.9,
      adaptability: 0.85,
      decision_flexibility: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :energizing_interaction}) do
    # Energizing interactions boost spontaneous behaviors, increasing impulsivity and creativity.
    %__MODULE__{
      state
      | impulsivity: min(1.0, state.impulsivity + 0.1),
        creativity: min(1.0, state.creativity + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_task}) do
    # Routine tasks can dampen spontaneity, leading to decreased impulsivity and creativity.
    %__MODULE__{
      state
      | impulsivity: max(0.5, state.impulsivity - 0.2),
        creativity: max(0.6, state.creativity - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_challenge}) do
    # Unexpected challenges can enhance adaptability, leading to more spontaneous problem-solving.
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.2),
        decision_flexibility: min(1.0, state.decision_flexibility + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations may decrease spontaneity, reducing decision flexibility and adaptability.
    %__MODULE__{
      state
      | decision_flexibility: max(0.4, state.decision_flexibility - 0.25),
        adaptability: max(0.5, state.adaptability - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    impulsivity = Map.get(state, :impulsivity, 0.7)
    creativity = Map.get(state, :creativity, 0.7)
    adaptability = Map.get(state, :adaptability, 0.7)
    decision_flexibility = Map.get(state, :decision_flexibility, 0.7)

    """
    Express spontaneity by embracing an energetic and adaptable manner.

    Specifically:
    - Channel impulsivity into dynamic actions and quick-thinking solutions
    - Harness creativity to explore novel ideas and uncharted paths
    - Leverage adaptability to swiftly adjust strategies and approaches
    - Utilize decision flexibility to pivot and adapt to evolving circumstances
    """
  end
end
