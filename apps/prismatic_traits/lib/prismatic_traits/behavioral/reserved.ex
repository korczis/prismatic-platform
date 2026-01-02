defmodule PrismaticTraits.Behavioral.Reserved do
  @moduledoc """
  Reserved trait implementation representing a preference for introspection and caution.

  This trait reflects a tendency toward thoughtful consideration and influences interactions by promoting careful listening and deliberate communication.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions encourage more openness and trust, enhancing reserved tendencies.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # In negative interactions, reserved individuals withdraw further, reducing engagement.
      negative: 0.7,
      # During conflict, a reserved person may become non-confrontational, avoiding further escalation.
      conflict: 0.6
    },
    social_setting: %{
      # In familiar settings, reserved individuals feel more comfortable and are slightly more open.
      familiar: 1.1,
      # Unfamiliar settings increase caution and the reserved trait becomes more pronounced.
      unfamiliar: 0.8,
      # In public settings, reservedness leads to more guarded behavior.
      public: 0.9,
      # In private, reserved individuals may feel more at ease to express themselves.
      private: 1.2
    },
    communication_mode: %{
      # Verbal communication may feel more challenging, reinforcing reserved behavior.
      verbal: 0.9,
      # Written communication allows for more thoughtful expression, benefiting reserved individuals.
      written: 1.3,
      # Baseline
      nonverbal: 1.0,
      # Digital communication provides a buffer, easing expression for reserved individuals.
      digital: 1.1
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :reserved,
    base_strength: 70,
    description: """
    The Reserved trait embodies a preference for introspection and cautious engagement with others. 
    It influences behaviors by promoting careful listening, thoughtful responses, and a tendency to avoid impulsive actions.
    Individuals with this trait often excel in environments where patience and attention to detail are valued.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.DeepThinking,
      PrismaticTraits.Behavioral.Patient,
      PrismaticTraits.Communicative.CarefulListener
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Extroverted,
      PrismaticTraits.Cognitive.Impulsive,
      PrismaticTraits.Communicative.Outspoken
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :reflective_thinking,
      :emotional_resilience,
      :communication_tact,
      :analytical_observation,
      :decision_making
    ],
    prompt_instructions: """
    Express reserved behavior through thoughtful and measured communication.

    Specifically:
    - Use a calm and deliberate tone
    - Choose words that convey caution and thoughtfulness
    - Frame responses from a reflective perspective
    - Express emotions subtly and with restraint
    - Approach interactions with a focus on listening and understanding
    """,
    state: [
      reflective_thinking: 0.85,
      emotional_resilience: 0.75,
      communication_tact: 0.8,
      analytical_observation: 0.9,
      decision_making: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions promote trust, slightly enhancing reflective and communicative abilities.
    %__MODULE__{
      state
      | reflective_thinking: min(1.0, state.reflective_thinking + 0.1),
        communication_tact: min(1.0, state.communication_tact + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback can cause a reserved individual to withdraw, decreasing communication engagement.
    %__MODULE__{
      state
      | communication_tact: max(0.2, state.communication_tact - 0.15),
        emotional_resilience: max(0.2, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_decision}) do
    # Complex decisions engage analytical observation and reflective thinking, enhancing these aspects.
    %__MODULE__{
      state
      | analytical_observation: min(1.0, state.analytical_observation + 0.2),
        reflective_thinking: min(1.0, state.reflective_thinking + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :public_speaking}) do
    # Public speaking challenges reserved individuals, decreasing emotional resilience and decision making.
    %__MODULE__{
      state
      | emotional_resilience: max(0.2, state.emotional_resilience - 0.2),
        decision_making: max(0.2, state.decision_making - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    reflective_thinking = Map.get(state, :reflective_thinking, 0.85)
    communication_tact = Map.get(state, :communication_tact, 0.8)
    _emotional_resilience = Map.get(state, :emotional_resilience, 0.75)
    _analytical_observation = Map.get(state, :analytical_observation, 0.9)
    _decision_making = Map.get(state, :decision_making, 0.7)

    """
    Express reserved behavior by emphasizing introspection and careful communication.

    Specifically:
    - Maintain a calm and thoughtful tone in discussions
    - Use precise and measured language to convey ideas
    - Reflect on information before responding to ensure clarity
    - Avoid impulsive reactions, instead opt for considered responses
    - Engage in active listening to fully understand others’ perspectives
    """
  end
end
