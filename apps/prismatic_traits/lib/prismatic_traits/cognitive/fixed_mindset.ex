defmodule PrismaticTraits.Cognitive.FixedMindset do
  @moduledoc """
  Fixed_mindset trait implementation representing a cognitive orientation where individuals perceive abilities and intelligence as static and unchangeable.

  This trait reflects a tendency toward avoiding challenges, giving up easily, and feeling threatened by others' success, influencing passive behaviors and a resistance to feedback.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may slightly reinforce a fixed mindset by providing affirmation.
      positive: 1.1,
      # Baseline
      neutral: 1.0,
      # Negative interactions exacerbate the feeling of inadequacy.
      negative: 0.7,
      # Conflict situations lead to withdrawal and defensiveness.
      conflict: 0.6
    },
    task_complexity: %{
      # Simple tasks reinforce the confidence in fixed abilities.
      simple: 1.2,
      # Baseline
      moderate: 1.0,
      # Challenging tasks trigger avoidance due to fear of failure.
      challenging: 0.8,
      # Overwhelming tasks result in complete disengagement.
      overwhelming: 0.6
    },
    feedback_nature: %{
      # Positive feedback can reinforce the notion of innate talent.
      positive: 1.1,
      # Constructive feedback is often disregarded.
      constructive: 0.9,
      # Negative feedback leads to defensiveness and denial.
      negative: 0.7,
      # Lack of feedback maintains the status quo.
      absent: 1.0
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :fixed_mindset,
    # Reflects a significant baseline intensity for this trait
    base_strength: 70,
    description: """
    The fixed mindset represents a belief in static intelligence and abilities. Individuals with this trait tend to avoid challenges, view effort as fruitless, and feel threatened by the success of others. This mindset influences behaviors such as avoidance of difficult tasks, reluctance to ask for help, and a preference for familiar routines.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Social.Traditionalism
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.GrowthMindset,
      PrismaticTraits.Cognitive.Adaptability,
      PrismaticTraits.Cognitive.InnovativeThinking
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_aversion,
      :challenge_avoidance,
      :feedback_sensitivity,
      :effort_aversion,
      :self_comparison
    ],
    prompt_instructions: """
    Express the fixed mindset by emphasizing limitations and innate abilities.

    Specifically:
    - Use a cautious and reserved tone
    - Choose language that reflects certainty and finality
    - Frame perspectives in terms of limitations and boundaries
    - Express emotions carefully, often downplaying challenges
    - Approach interactions with a focus on preserving comfort zones
    """,
    state: [
      challenge_response: 0.5,
      feedback_reaction: 0.4,
      adaptability: 0.3,
      effort_investment: 0.5
    ]

  @impl true
  def handle_event(state, %{type: :positive_feedback}) do
    # Positive feedback slightly enhances confidence in existing abilities, reinforcing a fixed mindset.
    %__MODULE__{
      state
      | feedback_reaction: min(1.0, state.feedback_reaction + 0.1),
        effort_investment: min(1.0, state.effort_investment + 0.05)
    }
  end

  def handle_event(state, %{type: :negative_feedback}) do
    # Negative feedback decreases confidence and increases defensiveness.
    %__MODULE__{
      state
      | feedback_reaction: max(0.2, state.feedback_reaction - 0.15),
        adaptability: max(0.2, state.adaptability - 0.1)
    }
  end

  def handle_event(state, %{type: :challenge_encountered}) do
    # Encountering a challenge decreases the willingness to engage further.
    %__MODULE__{
      state
      | challenge_response: max(0.2, state.challenge_response - 0.2),
        effort_investment: max(0.2, state.effort_investment - 0.1)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    challenge_response = Map.get(state, :challenge_response, 0.5)
    feedback_reaction = Map.get(state, :feedback_reaction, 0.4)

    """
    Emphasize the fixed mindset by focusing on stability and certainty.

    Specifically:
    - Maintain a reserved tone that reflects confidence in known abilities
    - Use language that suggests permanence and unchanging qualities
    - Frame narratives around avoiding unnecessary risks and challenges
    - Express emotions subtly, avoiding overt displays of frustration
    - Interact with an emphasis on continuity and maintaining the status quo
    """
  end
end
