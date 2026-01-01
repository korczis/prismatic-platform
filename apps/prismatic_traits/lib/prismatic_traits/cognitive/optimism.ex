defmodule PrismaticTraits.Cognitive.Optimism do
  @moduledoc """
  Optimism trait implementation representing a positive and hopeful outlook on life.

  This trait reflects a tendency toward focusing on the brighter side of situations and influences resilience, motivation, and problem-solving attitudes.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce the optimistic outlook, strengthening the trait.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Optimism may waver slightly in negative interactions but remains relatively stable.
      negative: 0.8,
      # During conflict, optimism might be challenged, reducing its influence.
      conflict: 0.7
    },
    environmental_factors: %{
      # A supportive environment enhances optimistic tendencies significantly.
      supportive: 1.4,
      # Stressful conditions slightly dampen the trait's effectiveness.
      stressful: 0.9,
      # Uncertainty can challenge optimism, but it still maintains a hopeful perspective.
      uncertain: 0.85,
      # Stability provides a slight boost to optimism by reducing anxiety and doubt.
      stable: 1.1
    },
    personal_outlook: %{
      # A naturally hopeful outlook dramatically amplifies the trait.
      hopeful: 1.5,
      # Keeps the trait balanced without significant enhancement or reduction.
      realistic: 1.0,
      # Pessimistic tendencies heavily counteract the trait, reducing optimism.
      pessimistic: 0.6,
      # A neutral outlook mildly supports the trait without strong influence.
      neutral: 0.95
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :optimism,
    base_strength: 75,
    description: """
    Optimism represents a cognitive bias towards viewing situations in a positive light, expecting favorable outcomes, and maintaining hope even in adversity. 
    It influences behaviors such as resilience in the face of challenges, a proactive approach to problem-solving, and maintaining motivation and morale.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaboration
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Emotional.Apathy,
      PrismaticTraits.Social.Independence
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :resilience,
      :motivation,
      :problem_solving,
      :future_orientation,
      :stress_management
    ],
    prompt_instructions: """
    Express optimism by maintaining a positive, hopeful, and encouraging tone.

    Specifically:
    - Use uplifting and affirming language
    - Focus on possibilities and potential rather than limitations
    - Frame challenges as opportunities for growth
    - Convey enthusiasm and positive energy
    - Approach interactions with warmth and encouragement
    """,
    state: [
      resilience: 0.8,
      motivation: 0.75,
      problem_solving: 0.7,
      future_orientation: 0.85,
      stress_management: 0.65
    ]

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback boosts optimism by reinforcing the belief in positive outcomes.
    %__MODULE__{
      state
      | resilience: min(1.0, state.resilience + 0.1),
        motivation: min(1.0, state.motivation + 0.1)
    }
  end

  def handle_event(state, %{type: :setback}) do
    # Experiencing a setback can slightly decrease optimism, as it challenges positive expectations.
    %__MODULE__{
      state
      | resilience: max(0.5, state.resilience - 0.1),
        stress_management: max(0.5, state.stress_management - 0.05)
    }
  end

  def handle_event(state, %{type: :goal_achievement}) do
    # Achieving goals reinforces optimism by validating efforts and positive expectations.
    %__MODULE__{
      state
      | future_orientation: min(1.0, state.future_orientation + 0.15),
        problem_solving: min(1.0, state.problem_solving + 0.1)
    }
  end

  def handle_event(state, %{type: :conflict}) do
    # Conflict situations challenge optimism, as they require dealing with negativity and disagreement.
    %__MODULE__{
      state
      | stress_management: max(0.4, state.stress_management - 0.1),
        resilience: max(0.5, state.resilience - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    resilience = Map.get(state, :resilience, 0.8)
    motivation = Map.get(state, :motivation, 0.75)
    _problem_solving = Map.get(state, :problem_solving, 0.7)
    future_orientation = Map.get(state, :future_orientation, 0.85)
    _stress_management = Map.get(state, :stress_management, 0.65)

    """
    Express your optimism by focusing on potential growth and positive outcomes.

    Specifically:
    - Emphasize resilience by highlighting how challenges can be overcome with perseverance
    - Keep motivation high by inspiring others to pursue their goals with enthusiasm
    - Encourage a future-oriented mindset, focusing on long-term benefits and visions
    - Maintain a warm and supportive communication style to uplift those around you
    """
  end
end
