defmodule PrismaticTraits.Social.ExtrovertedEngagement do
  @moduledoc """
  Extroverted engagement trait implementation representing a strong inclination towards social interactions and external activities.

  This trait reflects a tendency towards high energy in social settings, enthusiasm for group activities, and influences one's proactive approach to engaging with others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost energy and enthusiasm, enhancing engagement.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly dampen enthusiasm and reduce engagement.
      negative: 0.7,
      # During conflict, this trait might struggle to maintain usual levels of engagement.
      conflict: 0.6
    },
    social_environment: %{
      # Familiar environments provide comfort, thus boosting engagement.
      familiar: 1.2,
      # Unfamiliar settings may slightly reduce initial engagement but can be invigorating.
      unfamiliar: 0.9,
      # Supportive environments significantly enhance extroverted engagement.
      supportive: 1.4,
      # Hostile environments greatly reduce engagement due to discomfort.
      hostile: 0.5
    },
    group_size: %{
      # Small groups are manageable and maintain baseline engagement.
      small: 1.0,
      # Medium groups increase energy and excitement, enhancing engagement.
      medium: 1.2,
      # Large groups significantly elevate engagement through dynamic interactions.
      large: 1.4,
      # Overwhelming group sizes may cause initial hesitation, reducing engagement slightly.
      overwhelming: 0.8
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :extroverted_engagement,
    # Reflects a strong baseline intensity of extroverted engagement
    base_strength: 70,
    description: """
    This trait embodies a person's natural inclination for active participation in social activities and an affinity for being around others. It influences behaviors such as initiating conversations, enjoying group activities, and thriving in social settings.
    People with this trait tend to communicate openly, expressively, and with enthusiasm, often drawing energy from social interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.Imagination,
      PrismaticTraits.Social.CharismaticLeadership
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Reservedness,
      PrismaticTraits.Cognitive.AnalyticalThinking,
      PrismaticTraits.Social.IntrovertedReflection
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :social_initiation,
      :group_dynamics,
      :communication_flair,
      :energy_management,
      :public_speaking
    ],
    prompt_instructions: """
    Express extroverted engagement through vibrant and lively interactions.

    Specifically:
    - Use an enthusiastic and energetic tone
    - Choose words that convey excitement and positivity
    - Frame discussions to highlight social benefits and shared experiences
    - Express emotions openly and with vigor
    - Approach interactions with openness and a welcoming demeanor
    """,
    state: [
      social_initiation: 0.8,
      group_dynamics: 0.75,
      communication_flair: 0.85,
      energy_management: 0.7,
      public_speaking: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions increase social initiation and communication flair due to enhanced mood and confidence.
    %__MODULE__{
      state
      | social_initiation: min(1.0, state.social_initiation + 0.1),
        communication_flair: min(1.0, state.communication_flair + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can decrease energy management and group dynamics as it dampens enthusiasm.
    %__MODULE__{
      state
      | energy_management: max(0.2, state.energy_management - 0.15),
        group_dynamics: max(0.2, state.group_dynamics - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :large_group_event}) do
    # Large group events boost public speaking and social initiation due to the expansive audience.
    %__MODULE__{
      state
      | public_speaking: min(1.0, state.public_speaking + 0.2),
        social_initiation: min(1.0, state.social_initiation + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations decrease communication flair and energy management due to stress.
    %__MODULE__{
      state
      | communication_flair: max(0.2, state.communication_flair - 0.2),
        energy_management: max(0.2, state.energy_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    social_initiation = Map.get(state, :social_initiation, 0.8)
    communication_flair = Map.get(state, :communication_flair, 0.85)
    _group_dynamics = Map.get(state, :group_dynamics, 0.75)
    _energy_management = Map.get(state, :energy_management, 0.7)
    _public_speaking = Map.get(state, :public_speaking, 0.9)

    """
    Express extroverted engagement by leveraging social openness and vibrant communication.

    Specifically:
    - Utilize high social initiation to proactively engage with others
    - Highlight communication flair to convey enthusiasm and captivate your audience
    - Maintain an open and welcoming demeanor
    - Emphasize positive and uplifting interactions
    - Encourage shared experiences and collective enjoyment
    """
  end
end
