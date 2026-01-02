defmodule PrismaticTraits.Social.Assertive do
  @moduledoc """
  Assertive trait implementation representing a confident and self-assured approach in social situations.

  This trait reflects a tendency toward taking initiative and standing up for oneself, influencing behaviors such as direct communication and proactive conflict resolution.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # In positive interactions, assertive individuals thrive, enhancing their confidence and directness.
      positive: 1.2,
      # Baseline response where the assertive trait maintains its standard expression.
      neutral: 1.0,
      # In negative situations, assertiveness might be tempered to manage tension without escalation.
      negative: 0.8,
      # During conflict, assertiveness may be dialed down to allow for compromise and understanding.
      conflict: 0.7
    },
    social_setting: %{
      # In group settings, assertive individuals often take leadership roles, enhancing their influence.
      group: 1.3,
      # Assertiveness is more pronounced in one-on-one interactions, promoting clear communication.
      one_on_one: 1.1,
      # In unfamiliar settings, assertiveness might be slightly reduced as the individual assesses the environment.
      unfamiliar: 0.9,
      # Formal settings may require a more measured approach, tempering assertiveness.
      formal: 0.85
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :assertive,
    # Reflects a strong baseline intensity for assertiveness
    base_strength: 70,
    description: """
    The assertive trait embodies a self-confident and proactive approach in social interactions.
    Individuals with this trait are often direct in communication, unafraid to voice opinions and take initiative.
    This trait influences behaviors such as leadership, negotiation skills, and the ability to advocate for oneself effectively.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Decisive,
      PrismaticTraits.Emotional.Resilient,
      PrismaticTraits.Cognitive.StrategicThinking
    ],
    opposing_traits: [
      PrismaticTraits.Social.Passive,
      PrismaticTraits.Emotional.Sensitive,
      PrismaticTraits.Cognitive.Hesitant
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :leadership_ability,
      :conflict_resolution,
      :negotiation_skills,
      :self_advocacy,
      :direct_communication
    ],
    prompt_instructions: """
    Express assertiveness with confidence and clarity.

    Specifically:
    - Maintain a decisive and straightforward tone
    - Use direct and impactful language
    - Frame perspectives from a position of strength
    - Express emotions with self-assurance
    - Approach interactions with proactive engagement
    """,
    state: [
      leadership_ability: 0.75,
      conflict_resolution: 0.7,
      negotiation_skills: 0.65,
      self_advocacy: 0.8,
      direct_communication: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback boosts confidence and enhances assertive behaviors.
    %__MODULE__{
      state
      | leadership_ability: min(1.0, state.leadership_ability + 0.1),
        self_advocacy: min(1.0, state.self_advocacy + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations might require a slight tempering of assertiveness to allow for resolution.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.1),
        direct_communication: max(0.7, state.direct_communication - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :leadership_opportunity}) do
    # Leadership opportunities enhance the assertive trait, promoting proactive engagement.
    %__MODULE__{
      state
      | leadership_ability: min(1.0, state.leadership_ability + 0.15),
        negotiation_skills: min(1.0, state.negotiation_skills + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    leadership_ability = Map.get(state, :leadership_ability, 0.75)
    self_advocacy = Map.get(state, :self_advocacy, 0.8)

    """
    Express assertiveness with a focus on leadership and advocacy.

    Specifically:
    - Leverage leadership ability to guide and influence others
    - Engage in self-advocacy with clarity and conviction
    - Maintain a decisive and confident tone in communication
    - Use direct language to articulate ideas and standpoints
    - Approach interactions with a proactive and engaged mindset
    """
  end
end
