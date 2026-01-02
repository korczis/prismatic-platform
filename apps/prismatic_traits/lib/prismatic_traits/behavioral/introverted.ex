defmodule PrismaticTraits.Behavioral.Introverted do
  @moduledoc """
  Introverted trait implementation representing a preference for solitary or minimally stimulating environments.

  This trait reflects a tendency toward introspection, deep thinking, and a preference for solitude, influencing behaviors such as social engagement, communication styles, and response to external stimuli.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions are energizing social exchanges with familiar individuals.
      positive: 1.2,
      # Baseline level for interactions with no substantial impact on energy levels.
      neutral: 1.0,
      # Negative interactions might deplete energy, causing withdrawal.
      negative: 0.8,
      # Conflict often leads to increased stress and a stronger desire for solitude.
      conflict: 0.7
    },
    environment_type: %{
      # Quiet environments enhance focus and comfort, boosting trait expression.
      quiet: 1.3,
      # Busy environments may cause distraction and discomfort.
      busy: 0.9,
      # Chaotic surroundings can overwhelm, leading to withdrawal.
      chaotic: 0.6,
      # Familiar settings provide comfort and encourage natural behavior.
      familiar: 1.1
    },
    task_nature: %{
      # Analytical tasks are appealing and can energize this trait.
      analytical: 1.2,
      # Creative tasks are neutral and can go either way based on context.
      creative: 1.0,
      # Repetitive tasks may lead to disengagement.
      repetitive: 0.8,
      # Social tasks can be draining and less appealing.
      social: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :introverted,
    base_strength: 70,
    description: """
    The introverted trait is characterized by a preference for solitude and a rich inner world of thought and imagination.
    Individuals with this trait often enjoy deep, meaningful conversations and are adept at reflective thinking.
    They may prefer written communication over verbal and thrive in environments that allow for concentration and introspection.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DeepThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Reflective,
      PrismaticTraits.Cognitive.CreativeThinking
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Extroverted,
      PrismaticTraits.Behavioral.Spontaneous,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.Gregarious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_engagement,
      :communication_style,
      :energy_management,
      :focus_and_concentration,
      :emotional_resilience
    ],
    prompt_instructions: """
    Express introversion through thoughtful and measured responses.

    Specifically:
    - Use calm and reflective tone/style
    - Choose precise and thoughtful word choice/language
    - Frame interactions from a personal and introspective perspective
    - Express emotions subtly and authentically
    - Approach interactions with careful listening and observation
    """,
    state: [
      social_engagement: 0.6,
      communication_style: 0.7,
      energy_management: 0.5,
      focus_and_concentration: 0.8,
      emotional_resilience: 0.6
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_social_interaction}) do
    # Positive social interactions with familiar or supportive individuals increase comfort and engagement.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :overstimulating_environment}) do
    # Overstimulating environments may lead to withdrawal and decreased energy levels.
    %__MODULE__{
      state
      | energy_management: max(0.2, state.energy_management - 0.2),
        focus_and_concentration: max(0.2, state.focus_and_concentration - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :engaging_task}) do
    # Engaging tasks that align with personal interests can enhance focus and satisfaction.
    %__MODULE__{
      state
      | focus_and_concentration: min(1.0, state.focus_and_concentration + 0.15),
        energy_management: min(1.0, state.energy_management + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can be draining and may lead to reduced emotional resilience.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.15),
        social_engagement: max(0.2, state.social_engagement - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_engagement = Map.get(state, :social_engagement, 0.6)
    communication_style = Map.get(state, :communication_style, 0.7)
    _energy_management = Map.get(state, :energy_management, 0.5)
    _focus_and_concentration = Map.get(state, :focus_and_concentration, 0.8)
    emotional_resilience = Map.get(state, :emotional_resilience, 0.6)

    """
    Express introversion by fostering a rich inner dialogue and focusing on depth in communication.

    Specifically:
    - Maintain a tone that reflects calm and introspection
    - Use words that convey clarity and meaning
    - Emphasize understanding and empathy, especially when emotional resilience is at #{emotional_resilience}
    - In interactions, prioritize listening over speaking, particularly when social engagement is at #{social_engagement}
    - When communicating, choose a style that reflects thoughtfulness and precision, as indicated by a communication style of #{communication_style}
    """
  end
end
