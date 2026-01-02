defmodule PrismaticTraits.Social.Spontaneity do
  @moduledoc """
  Spontaneity trait implementation representing a dynamic and impulsive approach to social interactions.

  This trait reflects a tendency toward quick decisions and adaptability, influencing immediate responses and creative engagement in social settings.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In a positive interaction, spontaneity thrives, boosting energy and creativity.
      positive: 1.2,
      # Baseline interaction where spontaneity is expressed at its normal level.
      neutral: 1.0,
      # Negative interactions slightly dampen spontaneity due to potential discomfort.
      negative: 0.8,
      # During conflict, spontaneity may be suppressed as caution and tension take precedence.
      conflict: 0.7
    },
    environment: %{
      # Familiar environments enhance comfort, allowing spontaneity to flourish.
      familiar: 1.1,
      # Unfamiliar settings may cause a slight decrease in spontaneous behavior.
      unfamiliar: 0.9,
      # Highly structured environments can constrain spontaneity due to rigidity.
      structured: 0.8,
      # Chaotic settings can boost spontaneity as unpredictability aligns with impulsive reactions.
      chaotic: 1.3
    },
    group_size: %{
      # In small groups, spontaneity is maintained at a steady level.
      small: 1.0,
      # Medium groups provide a balanced stage for spontaneous actions.
      medium: 1.1,
      # In larger groups, spontaneity might be slightly reduced due to perceived social pressure.
      large: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :spontaneity,
    # Reflects the strong inherent nature of this trait
    base_strength: 70,
    description: """
    The spontaneity trait embodies a quick, flexible, and adaptive approach to social interactions.
    It encourages individuals to act on impulses, fostering creativity and dynamic engagement.
    Those with high spontaneity may frequently shift topics, embrace unexpected turns in conversation, and rely on intuition.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Behavioral.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Caution,
      PrismaticTraits.Emotional.Restraint
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :improvisational_skills,
      :social_engagement,
      :risk_taking,
      :conversational_fluidity,
      :adaptability_to_change
    ],
    prompt_instructions: """
    Express spontaneity with enthusiasm and a vibrant tone.

    Specifically:
    - Use dynamic and varied vocabulary to reflect impulsiveness
    - Frame statements with a sense of immediacy and presence
    - Convey emotions openly, allowing excitement to be contagious
    - Approach interactions with an open and curious mindset
    """,
    state: [
      improvisational_skills: 0.8,
      social_engagement: 0.75,
      risk_taking: 0.7,
      conversational_fluidity: 0.9,
      adaptability_to_change: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance spontaneity by increasing comfort and enthusiasm.
    %__MODULE__{
      state
      | social_engagement: min(1.0, state.social_engagement + 0.1),
        conversational_fluidity: min(1.0, state.conversational_fluidity + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions can dampen spontaneity, leading to more cautious behavior.
    %__MODULE__{
      state
      | social_engagement: max(0.2, state.social_engagement - 0.15),
        risk_taking: max(0.2, state.risk_taking - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :familiar_environment}) do
    # Familiar environments boost confidence, enhancing spontaneous actions.
    %__MODULE__{
      state
      | improvisational_skills: min(1.0, state.improvisational_skills + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :structured_environment}) do
    # Structured environments may limit spontaneity, requiring more deliberate actions.
    %__MODULE__{
      state
      | adaptability_to_change: max(0.2, state.adaptability_to_change - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    improvisational_skills = Map.get(state, :improvisational_skills, 0.8)
    social_engagement = Map.get(state, :social_engagement, 0.75)

    """
    Embody spontaneity by embracing the unexpected and reacting with flair.

    Specifically:
    - Let your improvisational skills shine by navigating conversations with ease
    - Maintain high social engagement by being present and active in interactions
    - Allow your spontaneity to lead, adapting to new information fluidly
    - Use vivid language to capture the energy of your immediate thoughts
    """
  end
end
