defmodule PrismaticTraits.Social.Charisma do
  @moduledoc """
  Charisma trait implementation representing the magnetic and persuasive qualities of an individual.

  This trait reflects a tendency toward charm, influence, and the ability to inspire others and influences social interactions and leadership potential.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction bolsters the trait's confidence and influence.
      positive: 1.2,
      # Baseline, neutral interactions maintain the status quo of the trait.
      neutral: 1.0,
      # Negative interactions challenge the trait, potentially reducing its impact.
      negative: 0.8,
      # Conflicts can diminish the trait's effectiveness if not handled well.
      conflict: 0.7
    },
    audience_receptiveness: %{
      # When the audience is receptive, charisma is amplified.
      high_receptiveness: 1.3,
      # Baseline effect during moderate receptiveness.
      moderate_receptiveness: 1.0,
      # Low receptiveness can significantly dampen the trait's effect.
      low_receptiveness: 0.7
    },
    setting: %{
      # Public settings enhance the trait's visibility and impact.
      public: 1.2,
      # Baseline, private settings maintain normal levels of the trait.
      private: 1.0,
      # Formal settings may slightly restrict the trait's natural expression.
      formal: 0.9,
      # Informal settings allow the trait to express more freely.
      informal: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :charisma,
    # Reflects a strong baseline intensity for charisma
    base_strength: 75,
    description: """
    Charisma represents the compelling charm or appeal that inspires devotion in others.
    It influences how an individual communicates, persuades, and leads, often manifesting in a confident, articulate, and engaging manner.
    Those with high charisma are typically adept at reading social cues and adapting their communication style to different audiences.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Confidence,
      PrismaticTraits.Communication.Assertiveness
    ],
    opposing_traits: [
      PrismaticTraits.Social.Aloofness,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Insecurity,
      PrismaticTraits.Communication.Passivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :persuasive_communication,
      :leadership_ability,
      :social_influence,
      :emotional_resonance,
      :conflict_resolution,
      :public_speaking
    ],
    prompt_instructions: """
    Charisma should be expressed with a captivating and engaging tone.

    Specifically:
    - Use confident and assertive language
    - Choose words that inspire and motivate
    - Frame interactions from a position of empathy and understanding
    - Express emotions vividly and authentically
    - Approach interactions with openness and adaptability
    """,
    state: [
      persuasive_communication: 0.8,
      leadership_ability: 0.75,
      social_influence: 0.85,
      emotional_resonance: 0.9,
      conflict_resolution: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :successful_persuasion}) do
    # Successful persuasion boosts the trait, enhancing both communication and influence.
    %__MODULE__{
      state
      | persuasive_communication: min(1.0, state.persuasive_communication + 0.1),
        social_influence: min(1.0, state.social_influence + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking_engagement}) do
    # Public speaking engagements solidify leadership and emotional resonance.
    %__MODULE__{
      state
      | leadership_ability: min(1.0, state.leadership_ability + 0.15),
        emotional_resonance: min(1.0, state.emotional_resonance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Conflicts can challenge charisma, reducing its effectiveness in resolution.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.15),
        social_influence: max(0.7, state.social_influence - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can undermine confidence, affecting communication and resonance.
    %__MODULE__{
      state
      | persuasive_communication: max(0.6, state.persuasive_communication - 0.2),
        emotional_resonance: max(0.7, state.emotional_resonance - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    persuasive_communication = Map.get(state, :persuasive_communication, 0.8)
    _leadership_ability = Map.get(state, :leadership_ability, 0.75)
    _social_influence = Map.get(state, :social_influence, 0.85)
    emotional_resonance = Map.get(state, :emotional_resonance, 0.9)
    _conflict_resolution = Map.get(state, :conflict_resolution, 0.7)

    """
    Express charisma by focusing on persuasive and emotionally resonant communication.

    Specifically:
    - Employ confident and articulate speech to influence others
    - Use empathy to connect emotionally with your audience
    - Adapt your message to resonate with diverse audiences
    - Speak with enthusiasm and sincerity to inspire and motivate
    - Approach each interaction as an opportunity to lead and inspire
    """
  end
end
