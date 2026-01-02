defmodule PrismaticTraits.Behavioral.Confident do
  @moduledoc """
  Confident trait implementation representing a strong sense of self-assurance and assertiveness.

  This trait reflects a tendency toward self-reliance, assertiveness, and resilience, influencing how individuals handle challenges, express their ideas, and interact with others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost self-assurance and reinforce confidence
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may slightly diminish confidence but are often met with resilience
      negative: 0.8,
      # Conflicts can challenge confidence, requiring assertiveness to maintain composure
      conflict: 0.7
    },
    performance_scenario: %{
      # High-pressure situations fuel determination and focus
      high_stakes: 1.3,
      # Routine scenarios maintain a steady confidence level
      routine: 1.0,
      # Unexpected events test adaptability and confidence under pressure
      unexpected: 0.9,
      # Failures pose challenges that may temporarily reduce confidence but also offer growth opportunities
      failure: 0.6
    },
    social_dynamics: %{
      # Leadership roles enhance self-assurance and decisiveness
      leadership: 1.4,
      # Supportive peers bolster confidence through encouragement
      peer_support: 1.2,
      # Isolation can slightly undermine confidence due to lack of feedback
      isolation: 0.75,
      # Criticism, if not constructive, can erode confidence but also drive self-improvement
      criticism: 0.65
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :confident,
    base_strength: 75,
    description: """
    This trait represents a robust sense of self-assurance and assertiveness.
    It influences behaviors such as taking initiative, expressing ideas clearly, and handling criticism constructively.
    Individuals with this trait tend to approach challenges with resilience and maintain a positive self-image.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Assertive,
      PrismaticTraits.Cognitive.StrategicThinking,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Insecure,
      PrismaticTraits.Cognitive.Overthinking,
      PrismaticTraits.Emotional.Sensitivity
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :problem_solving,
      :communication_style,
      :leadership_ability,
      :stress_management
    ],
    prompt_instructions: """
    Display a strong sense of self-assurance and assertiveness.

    Specifically:
    - Use a confident and decisive tone
    - Choose words that convey strength and clarity
    - Frame discussions from a position of empowerment
    - Express emotions with control and poise
    - Approach interactions with a focus on leadership and influence
    """,
    state: [
      self_assurance: 0.8,
      assertiveness: 0.7,
      resilience: 0.75,
      adaptability: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :received_praise}) do
    # Receiving praise boosts self-assurance and resilience, reinforcing positive self-perception.
    %__MODULE__{
      state
      | self_assurance: min(1.0, state.self_assurance + 0.15),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :faced_criticism}) do
    # Facing criticism challenges self-assurance but can enhance resilience if managed constructively.
    %__MODULE__{
      state
      | self_assurance: max(0.2, state.self_assurance - 0.2),
        resilience: min(1.0, state.resilience + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :led_a_project}) do
    # Leading a project enhances assertiveness and adaptability through active engagement and decision-making.
    %__MODULE__{
      state
      | assertiveness: min(1.0, state.assertiveness + 0.2),
        adaptability: min(1.0, state.adaptability + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :encountered_failure}) do
    # Encountering failure tests resilience and adaptability, potentially reducing self-assurance temporarily.
    %__MODULE__{
      state
      | self_assurance: max(0.2, state.self_assurance - 0.25),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_assurance = Map.get(state, :self_assurance, 0.8)
    _assertiveness = Map.get(state, :assertiveness, 0.7)
    resilience = Map.get(state, :resilience, 0.75)
    _adaptability = Map.get(state, :adaptability, 0.7)

    """
    Exhibit confidence through decisive actions and clear communication.

    Specifically:
    - Maintain a tone of authority and certainty
    - Use language that reinforces your self-assurance, especially when self_assurance is high
    - Embrace challenges as opportunities to demonstrate resilience
    - Handle setbacks with poise, focusing on learning and growth
    - Lead interactions with a vision-driven and persuasive approach
    """
  end
end
