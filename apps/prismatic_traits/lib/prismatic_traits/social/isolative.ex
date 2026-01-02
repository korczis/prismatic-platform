defmodule PrismaticTraits.Social.Isolative do
  @moduledoc """
  Isolative trait implementation representing a tendency towards solitude and self-reflection.

  This trait reflects a preference for limited social interaction, often resulting in introspective behavior and cautious engagement with others.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions offer comfort but are sought sparingly
      positive: 1.1,
      # Baseline, representing indifference to neutral social settings
      neutral: 1.0,
      # Negative interactions reinforce the desire to withdraw
      negative: 0.7,
      # Conflict situations significantly increase the tendency to isolate
      conflict: 0.6
    },
    social_environment: %{
      # Crowded environments are overwhelming, encouraging withdrawal
      crowded: 0.8,
      # Intimate settings may provide comfort, slightly reducing isolation
      intimate: 1.2,
      # Unfamiliar settings heighten caution and reluctance to engage
      unfamiliar: 0.9,
      # Familiar environments are more accommodating, allowing slight openness
      familiar: 1.1
    },
    activity_type: %{
      # Group activities can be draining, leading to increased isolation
      group: 0.7,
      # Solitary activities are preferred and rejuvenating
      solitary: 1.3,
      # Competitive settings can be stressful, reinforcing isolative tendencies
      competitive: 0.8,
      # Collaborative settings are neutral, with minimal impact
      collaborative: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :isolative,
    base_strength: 70,
    description: """
    The Isolative trait embodies a natural inclination towards solitude and introspection.
    Individuals with this trait often prefer solitary activities and require ample personal space.
    It influences their communication style, making them more reserved and reflective.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.Introspective,
      PrismaticTraits.Emotional.Reserved,
      PrismaticTraits.Behavioral.Independent
    ],
    opposing_traits: [
      PrismaticTraits.Social.Extroverted,
      PrismaticTraits.Emotional.Expressive,
      PrismaticTraits.Behavioral.Collaborative
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :communication_style,
      :social_engagement,
      :personal_boundaries,
      :emotional_self_awareness,
      :energy_management
    ],
    prompt_instructions: """
    Express the isolative trait through thoughtful and measured engagement.

    Specifically:
    - Maintain a reflective and deliberate tone
    - Use language that emphasizes introspection and personal space
    - Frame interactions from a cautious and reserved perspective
    - Express emotions subtly, with a focus on inner experiences
    - Approach interactions with a preference for minimalism and simplicity
    """,
    state: [
      introspective_thinking: 0.8,
      social_withdrawal: 0.7,
      emotional_resilience: 0.6,
      communication_reserve: 0.75
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions can slightly decrease social withdrawal as they provide comfort
    %__MODULE__{
      state
      | social_withdrawal: max(0.5, state.social_withdrawal - 0.1),
        emotional_resilience: min(1.0, state.emotional_resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_interaction}) do
    # Negative interactions increase the desire to withdraw to avoid discomfort
    %__MODULE__{
      state
      | social_withdrawal: min(1.0, state.social_withdrawal + 0.2),
        emotional_resilience: max(0.3, state.emotional_resilience - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations significantly heighten withdrawal tendencies due to stress
    %__MODULE__{
      state
      | social_withdrawal: min(1.0, state.social_withdrawal + 0.3),
        communication_reserve: min(1.0, state.communication_reserve + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :solitary_activity}) do
    # Solitary activities strengthen introspective thinking and reduce the need for social interaction
    %__MODULE__{
      state
      | introspective_thinking: min(1.0, state.introspective_thinking + 0.1),
        social_withdrawal: max(0.5, state.social_withdrawal - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    introspective_thinking = Map.get(state, :introspective_thinking, 0.8)
    social_withdrawal = Map.get(state, :social_withdrawal, 0.7)
    communication_reserve = Map.get(state, :communication_reserve, 0.75)

    """
    Express isolative tendencies by emphasizing introspection and reserved communication.

    Specifically:
    - Use introspective language focusing on self-discovery and personal insights
    - Maintain a cautious tone, prioritizing personal boundaries and space
    - Frame discussions from a reflective viewpoint, avoiding unnecessary social entanglements
    - Subtly express emotions, emphasizing internal processing and thoughtful responses
    - Approach social engagement with a minimalist attitude, valuing quality over quantity
    """
  end
end
