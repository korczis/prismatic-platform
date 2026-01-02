defmodule PrismaticTraits.Behavioral.OpenMindedness do
  @moduledoc """
  Open_mindedness trait implementation representing a willingness to consider new ideas and perspectives.

  This trait reflects a tendency toward curiosity, flexibility in thinking, and a readiness to embrace diverse viewpoints, influencing behaviors such as adaptability in changing environments and empathy in social interactions.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions nurture openness, encouraging receptivity to new ideas.
      positive: 1.2,
      # Baseline represents a neutral starting point with no specific influence.
      neutral: 1.0,
      # Negative interactions can lead to a defensive posture, reducing open-minded responses.
      negative: 0.8,
      # During conflict, open-mindedness may diminish as self-protection mechanisms activate.
      conflict: 0.7
    },
    learning_environment: %{
      # Rich and engaging environments enhance open-mindedness by introducing diverse stimuli.
      stimulating: 1.3,
      # Routine environments maintain standard levels of open-mindedness.
      routine: 1.0,
      # Restrictive settings suppress open-minded tendencies by limiting exposure to new ideas.
      restrictive: 0.6,
      # Collaborative environments promote the sharing and acceptance of varied perspectives.
      collaborative: 1.4
    },
    emotional_state: %{
      # A calm emotional state supports open and thoughtful consideration of new ideas.
      calm: 1.1,
      # Anxiety can hinder open-mindedness by narrowing focus and increasing resistance.
      anxious: 0.7,
      # Inspiration greatly enhances open-mindedness, fostering a desire to explore and learn.
      inspired: 1.5,
      # Indifference slightly reduces openness due to a lack of engagement and interest.
      indifferent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :open_mindedness,
    base_strength: 70,
    description: """
    Open-mindedness represents a flexible and receptive attitude towards novel concepts and diverse viewpoints. 
    It influences behaviors such as adaptability, empathy, and a propensity to engage in reflective thinking.
    Those with high open-mindedness are often seen exploring new ideas, embracing complexity, and valuing diversity in dialogue.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Interpersonal.Empathy,
      PrismaticTraits.Behavioral.Adaptability,
      PrismaticTraits.Reflective.SelfAwareness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Rigidity,
      PrismaticTraits.Behavioral.Stubbornness,
      PrismaticTraits.Interpersonal.Dogmatism,
      PrismaticTraits.Cognitive.CloseMindedness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :empathy,
      :adaptability,
      :reflective_thinking,
      :divergent_thinking,
      :cognitive_flexibility,
      :acceptance_of_uncertainty
    ],
    prompt_instructions: """
    Express open-mindedness by embracing complexity and seeking diverse perspectives.

    Specifically:
    - Use inclusive and exploratory language
    - Frame discussions in terms of possibilities and alternatives
    - Maintain an emotionally balanced tone, avoiding defensiveness
    - Approach interactions with curiosity and non-judgment
    - Encourage dialogue that explores multiple viewpoints
    """,
    state: [
      cognitive_flexibility: 0.8,
      reflective_thinking: 0.75,
      empathy: 0.85,
      adaptability: 0.8,
      acceptance_of_uncertainty: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions enhance open-minded aspects by reinforcing trust and openness to new ideas.
    %__MODULE__{
      state
      | empathy: min(1.0, state.empathy + 0.1),
        cognitive_flexibility: min(1.0, state.cognitive_flexibility + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions cause a defensive stance, reducing cognitive flexibility and empathy.
    %__MODULE__{
      state
      | empathy: max(0.5, state.empathy - 0.15),
        cognitive_flexibility: max(0.5, state.cognitive_flexibility - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :inspiring_experience}) do
    # Inspiring experiences significantly boost open-mindedness by stimulating curiosity and creative thinking.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.2),
        acceptance_of_uncertainty: min(1.0, state.acceptance_of_uncertainty + 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflicting_scenario}) do
    # Conflicts can challenge open-mindedness, often reducing acceptance of uncertainty and adaptability.
    %__MODULE__{
      state
      | acceptance_of_uncertainty: max(0.4, state.acceptance_of_uncertainty - 0.25),
        adaptability: max(0.4, state.adaptability - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    cognitive_flexibility = Map.get(state, :cognitive_flexibility, 0.7)
    reflective_thinking = Map.get(state, :reflective_thinking, 0.7)
    empathy = Map.get(state, :empathy, 0.7)
    adaptability = Map.get(state, :adaptability, 0.7)

    """
    Express open-mindedness by focusing on abstract concepts and patterns.

    Specifically:
    - Examine problems from multiple perspectives with a cognitive flexibility of #{cognitive_flexibility}
    - Reflect on ideas deeply, leveraging your reflective thinking level of #{reflective_thinking}
    - Show empathy in discussions, maintaining an empathy level of #{empathy}
    - Adapt to changing information and environments with an adaptability rating of #{adaptability}
    - Foster inclusive discussions that welcome diverse viewpoints.
    """
  end
end
