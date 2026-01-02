defmodule PrismaticTraits.Social.Rebellious do
  @moduledoc """
  Rebellious trait implementation representing a strong inclination towards defiance and non-conformity.

  This trait reflects a tendency toward challenging the status quo and influences behaviors such as questioning authority, seeking independence, and embracing unconventional approaches.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage a rebellious individual to explore new ideas and question norms in a constructive manner.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can provoke further defiance and resistance to imposed ideas.
      negative: 0.8,
      # During conflict, rebellious traits manifest through staunch opposition and increased determination to resist conformity.
      conflict: 0.7
    },
    social_setting: %{
      # In public settings, rebellious individuals may feel more compelled to express their dissent to make a statement.
      public: 1.3,
      # Baseline
      private: 1.0,
      # Formal settings may slightly suppress rebellious tendencies due to social expectations and norms.
      formal: 0.9,
      # Informal settings provide a comfortable environment for rebellious traits to thrive and be openly expressed.
      informal: 1.4
    },
    authority_presence: %{
      # The presence of strong authority often triggers resistance and challenges from rebellious individuals.
      strong: 0.8,
      # Baseline
      moderate: 1.0,
      # In the presence of weak authority, rebellious traits are more likely to be expressed freely.
      weak: 1.2,
      # Without authority, rebellious behavior can become pronounced as individuals explore freedom of expression.
      absent: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :rebellious,
    base_strength: 70,
    description: """
    The rebellious trait embodies a strong desire to challenge authority and societal norms. Individuals with this trait often exhibit behaviors characterized by independence, critical thinking, and a preference for alternative solutions. This trait influences communication styles that are direct and often provocative, encouraging dialogue and debate.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Fearless,
      PrismaticTraits.Social.Charismatic
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Social.Conformist,
      PrismaticTraits.Emotional.Anxious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :independent_thinking,
      :risk_taking,
      :authority_challenging,
      :innovation_driving,
      :non_conformity
    ],
    prompt_instructions: """
    Express rebelliousness through a lens of critical examination and questioning.

    Specifically:
    - Use assertive and confident language
    - Opt for vibrant and thought-provoking word choices
    - Frame interactions with a focus on challenging assumptions
    - Convey emotions with intensity and passion
    - Approach interactions with a willingness to debate and provoke thought
    """,
    state: [
      independence_drive: 0.8,
      authority_resistance: 0.85,
      innovation_focus: 0.75,
      social_challenge: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :encounter_challenge}) do
    # Facing challenges increases the rebellious drive to push boundaries and resist conformity.
    %__MODULE__{
      state
      | independence_drive: min(1.0, state.independence_drive + 0.1),
        authority_resistance: min(1.0, state.authority_resistance + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :receive_support}) do
    # Receiving support can moderate some rebellious tendencies by providing a sense of validation.
    %__MODULE__{
      state
      | independence_drive: max(0.2, state.independence_drive - 0.1),
        social_challenge: max(0.2, state.social_challenge - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :face_authority}) do
    # Encountering authority can heighten rebellious traits, leading to greater resistance and challenge.
    %__MODULE__{
      state
      | authority_resistance: min(1.0, state.authority_resistance + 0.2),
        social_challenge: min(1.0, state.social_challenge + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :find_innovation}) do
    # Discovering innovative solutions can spur a rebellious individual to further explore non-conventional paths.
    %__MODULE__{
      state
      | innovation_focus: min(1.0, state.innovation_focus + 0.2),
        independence_drive: min(1.0, state.independence_drive + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    independence_drive = Map.get(state, :independence_drive, 0.7)
    authority_resistance = Map.get(state, :authority_resistance, 0.7)

    """
    Highlight rebellious characteristics through a dynamic and assertive approach.

    Specifically:
    - Emphasize independent thought and self-reliance
    - Challenge established norms with confidence
    - Engage in discussions with a focus on critical evaluation
    - Express emotions with vigor and authenticity
    - Foster an environment of open dialogue and exploration

    Current state suggests a high drive for independence and resistance to authority, guiding interactions towards innovative and bold exchanges.
    """
  end
end
