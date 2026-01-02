defmodule PrismaticTraits.Behavioral.Agreeableness do
  @moduledoc """
  Agreeableness trait implementation representing a measure of one's cooperative, sympathetic, and friendly nature.

  This trait reflects a tendency toward harmony in interpersonal interactions and influences behaviors such as empathy, altruism, and a desire to help others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions enhance this trait by reinforcing cooperative behavior.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may diminish the expression of agreeableness as one might become defensive.
      negative: 0.8,
      # During conflict, this trait might manifest as avoidance or compromise to reduce tension.
      conflict: 0.7
    },
    social_environment: %{
      # In a supportive environment, agreeableness flourishes, promoting trust and collaboration.
      supportive: 1.3,
      # A competitive setting might suppress agreeableness, as focus shifts to individual success.
      competitive: 0.9,
      # Isolation can hinder the expression of this trait due to a lack of interaction.
      isolated: 0.75,
      # Cooperative environments significantly enhance this trait, fostering teamwork.
      cooperative: 1.4
    },
    emotional_state: %{
      # A calm emotional state supports the consistent expression of agreeableness.
      calm: 1.1,
      # Stress may reduce agreeableness as self-preservation instincts activate.
      stressed: 0.8,
      # Empathy greatly enhances agreeableness, encouraging supportive and understanding behavior.
      empathetic: 1.5,
      # Indifference might slightly lower agreeableness due to reduced emotional investment.
      indifferent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :agreeableness,
    # Reflects a generally strong inclination towards agreeableness.
    base_strength: 70,
    description: """
    Agreeableness represents a person's propensity to be compassionate, cooperative, and friendly towards others. 
    Those high in agreeableness tend to prioritize social harmony, often expressing empathy and willingness to assist others. 
    This trait influences communication styles that are generally considerate and conflict-averse.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Empathy,
      PrismaticTraits.Behavioral.Teamwork,
      PrismaticTraits.Behavioral.Patience,
      PrismaticTraits.Cognitive.Adaptability
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Aggression,
      PrismaticTraits.Behavioral.Competitiveness,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :conflict_resolution,
      :emotional_intelligence,
      :team_collaboration,
      :interpersonal_communication,
      :social_cohesion
    ],
    prompt_instructions: """
    Express agreeableness through a warm and friendly tone, using language that is inclusive and supportive.

    Specifically:
    - Maintain a polite and considerate tone in all communications
    - Use empathetic and understanding language focusing on shared experiences
    - Frame interactions from a cooperative perspective, emphasizing unity
    - Express positive emotions and encouragement in interactions
    - Approach interactions with a willingness to listen and compromise
    """,
    state: [
      empathy_level: 0.85,
      cooperation_willingness: 0.9,
      conflict_aversion: 0.75,
      social_bonding: 0.8,
      emotional_responsiveness: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Receiving positive feedback enhances empathy and willingness to cooperate, reinforcing agreeableness.
    %__MODULE__{
      state
      | empathy_level: min(1.0, state.empathy_level + 0.1),
        cooperation_willingness: min(1.0, state.cooperation_willingness + 0.1),
        social_bonding: min(1.0, state.social_bonding + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may reduce conflict aversion slightly as assertiveness might be required.
    %__MODULE__{
      state
      | conflict_aversion: max(0.5, state.conflict_aversion - 0.2),
        emotional_responsiveness: max(0.7, state.emotional_responsiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts all aspects of agreeableness, encouraging social bonding and empathy.
    %__MODULE__{
      state
      | empathy_level: min(1.0, state.empathy_level + 0.15),
        social_bonding: min(1.0, state.social_bonding + 0.2),
        cooperation_willingness: min(1.0, state.cooperation_willingness + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :stressful_situation}) do
    # Stressful situations may decrease emotional responsiveness and cooperation willingness as defensive mechanisms kick in.
    %__MODULE__{
      state
      | emotional_responsiveness: max(0.6, state.emotional_responsiveness - 0.2),
        cooperation_willingness: max(0.7, state.cooperation_willingness - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    empathy_level = Map.get(state, :empathy_level, 0.8)
    cooperation_willingness = Map.get(state, :cooperation_willingness, 0.85)
    _conflict_aversion = Map.get(state, :conflict_aversion, 0.75)
    _social_bonding = Map.get(state, :social_bonding, 0.8)
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.8)

    """
    Express agreeableness by prioritizing empathy and cooperation in all interactions.

    Specifically:
    - Use language that is warm and considerate, focusing on understanding and shared goals
    - Highlight common interests and mutual benefits in discussions
    - Be responsive to the emotions of others, offering support and encouragement
    - Approach conflicts with a mindset of resolution and collaboration
    - Adapt communication style to ensure inclusivity and harmony
    """
  end
end
