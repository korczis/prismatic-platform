defmodule PrismaticTraits.Behavioral.Gullibility do
  @moduledoc """
  Gullibility trait implementation representing a tendency to easily trust and believe others.

  This trait reflects a tendency toward naivety and influences susceptibility to persuasion and manipulation.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce trust and open-mindedness, increasing gullibility.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions introduce doubt, slightly reducing gullibility.
      negative: 0.8,
      # Conflicts create skepticism, significantly reducing gullibility.
      conflict: 0.7
    },
    source_reliability: %{
      # High reliability sources reinforce trust, enhancing gullibility.
      high: 1.3,
      # Baseline
      medium: 1.0,
      # Low reliability sources introduce skepticism, reducing gullibility.
      low: 0.6,
      # Unknown sources create caution, slightly reducing gullibility.
      unknown: 0.8
    },
    personal_experience: %{
      # Supportive experiences reinforce belief, increasing gullibility.
      supportive: 1.2,
      # Baseline
      neutral: 1.0,
      # Contradictory experiences foster doubt, reducing gullibility.
      contradictory: 0.7,
      # Traumatic experiences significantly reduce gullibility by increasing caution.
      traumatic: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :gullibility,
    base_strength: 70,
    description: """
    Gullibility represents a propensity to accept information and promises at face value without skepticism.
    It influences behaviors such as over-trusting, being easily persuaded, and having a high openness to manipulation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.OpenMindedness,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Friendliness
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Skepticism,
      PrismaticTraits.Social.Cautiousness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :trust_in_others,
      :susceptibility_to_persuasion,
      :openness_to_new_ideas,
      :risk_awareness,
      :emotional_vulnerability
    ],
    prompt_instructions: """
    Express gullibility with an emphasis on trust and open-mindedness.

    Specifically:
    - Use a hopeful and naive tone
    - Choose language that conveys belief and acceptance
    - Frame interactions with a positive and trusting perspective
    - Show emotional warmth and vulnerability
    - Approach interactions with an open and receptive attitude
    """,
    state: [
      trust_in_others: 0.8,
      susceptibility_to_persuasion: 0.7,
      openness_to_new_ideas: 0.9,
      risk_awareness: 0.4,
      emotional_vulnerability: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances trust and openness, increasing gullibility.
    %__MODULE__{
      state
      | trust_in_others: min(1.0, state.trust_in_others + 0.1),
        openness_to_new_ideas: min(1.0, state.openness_to_new_ideas + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback introduces doubt and skepticism, reducing gullibility.
    %__MODULE__{
      state
      | trust_in_others: max(0.2, state.trust_in_others - 0.15),
        susceptibility_to_persuasion: max(0.2, state.susceptibility_to_persuasion - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict}) do
    # Conflicts foster skepticism, reducing gullibility significantly.
    %__MODULE__{
      state
      | trust_in_others: max(0.2, state.trust_in_others - 0.2),
        emotional_vulnerability: max(0.2, state.emotional_vulnerability - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_information}) do
    # Exposure to new information increases openness but may slightly decrease risk awareness.
    %__MODULE__{
      state
      | openness_to_new_ideas: min(1.0, state.openness_to_new_ideas + 0.1),
        risk_awareness: max(0.2, state.risk_awareness - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    trust_in_others = Map.get(state, :trust_in_others, 0.8)
    openness_to_new_ideas = Map.get(state, :openness_to_new_ideas, 0.9)
    _susceptibility_to_persuasion = Map.get(state, :susceptibility_to_persuasion, 0.7)
    _risk_awareness = Map.get(state, :risk_awareness, 0.4)
    _emotional_vulnerability = Map.get(state, :emotional_vulnerability, 0.75)

    """
    Express gullibility by focusing on trust and openness to new ideas.

    Specifically:
    - Use language that reflects a high level of trust in others
    - Emphasize openness to new information and perspectives
    - Frame discussions with a positive, accepting attitude
    - Highlight willingness to believe in others' good intentions
    - Display a warm and approachable demeanor
    """
  end
end
