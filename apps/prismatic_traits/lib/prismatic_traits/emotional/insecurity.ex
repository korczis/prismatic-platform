defmodule PrismaticTraits.Emotional.Insecurity do
  @moduledoc """
  Insecurity trait implementation representing a pervasive sense of self-doubt and lack of confidence.

  This trait reflects a tendency toward self-criticism and influences withdrawal from social interactions, heightened sensitivity to perceived criticism, and a constant need for reassurance.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions temporarily bolster confidence, providing reassurance.
      positive: 1.2,
      # Baseline where no significant change occurs.
      neutral: 1.0,
      # Negative interactions increase self-doubt and exacerbate insecurity.
      negative: 0.8,
      # Conflict situations trigger heightened anxiety and avoidance behaviors.
      conflict: 0.7
    },
    feedback_nature: %{
      # Constructive feedback is handled with some resilience, offering growth potential.
      constructive: 1.1,
      # Vague feedback increases uncertainty, leading to overthinking.
      vague: 0.9,
      # Harsh feedback severely impacts self-esteem and self-worth.
      harsh: 0.6,
      # Supportive feedback significantly boosts confidence and self-assurance.
      supportive: 1.3
    },
    social_setting: %{
      # In group settings, insecurity may lead to withdrawal and reluctance to participate.
      group: 0.9,
      # One-on-one settings can provide a safer space for expression and reassurance.
      one_on_one: 1.1,
      # Unfamiliar settings heighten anxiety and feelings of inadequacy.
      unfamiliar: 0.8,
      # Familiar settings provide a neutral baseline where insecurity is less pronounced.
      familiar: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :insecurity,
    # Reflects a strong baseline intensity of insecurity.
    base_strength: 70,
    description: """
    Insecurity is characterized by chronic self-doubt and a lack of confidence that permeates one's interactions and perceptions. 
    It influences behaviors such as avoidance of challenges, over-sensitivity to feedback, and a constant search for validation.
    """,
    compatible_traits: [
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Behavioral.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Confidence,
      PrismaticTraits.Cognitive.Decisiveness,
      PrismaticTraits.Behavioral.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :self_perception,
      :social_interaction,
      :feedback_response,
      :emotional_resilience,
      :self_criticism
    ],
    prompt_instructions: """
    Express insecurity by focusing on internalized fears and doubts.

    Specifically:
    - Use a tone of hesitancy and caution
    - Choose words that reflect uncertainty and need for reassurance
    - Frame perspectives with a focus on potential negative outcomes
    - Display emotional vulnerability and openness to feedback
    - Approach interactions with a need for validation and support
    """,
    state: [
      self_doubt: 0.8,
      sensitivity_to_criticism: 0.75,
      need_for_reassurance: 0.85,
      emotional_resilience: 0.5,
      social_withdrawal: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_interaction}) do
    # Positive interactions provide temporary boosts to confidence and reduce self-doubt.
    %__MODULE__{
      state
      | self_doubt: max(0.0, state.self_doubt - 0.1),
        need_for_reassurance: max(0.0, state.need_for_reassurance - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases sensitivity to criticism and self-doubt.
    %__MODULE__{
      state
      | sensitivity_to_criticism: min(1.0, state.sensitivity_to_criticism + 0.15),
        self_doubt: min(1.0, state.self_doubt + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations exacerbate social withdrawal and increase need for reassurance.
    %__MODULE__{
      state
      | social_withdrawal: min(1.0, state.social_withdrawal + 0.1),
        need_for_reassurance: min(1.0, state.need_for_reassurance + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_feedback}) do
    # Supportive feedback helps build emotional resilience and reduce self-doubt.
    %__MODULE__{
      state
      | emotional_resilience: min(1.0, state.emotional_resilience + 0.1),
        self_doubt: max(0.0, state.self_doubt - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    self_doubt = Map.get(state, :self_doubt, 0.8)
    sensitivity_to_criticism = Map.get(state, :sensitivity_to_criticism, 0.75)
    need_for_reassurance = Map.get(state, :need_for_reassurance, 0.85)
    _social_withdrawal = Map.get(state, :social_withdrawal, 0.7)

    """
    Articulate insecurity by emphasizing internal struggles and the desire for validation.

    Specifically:
    - Reflect on internal conflicts and doubts
    - Express concerns about criticism and judgment
    - Convey a strong need for validation and positive reinforcement
    - Highlight vulnerabilities in a candid manner
    - Approach conversations with a tone of seeking support and understanding
    """
  end
end
