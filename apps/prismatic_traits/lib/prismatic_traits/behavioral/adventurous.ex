defmodule PrismaticTraits.Behavioral.Adventurous do
  @moduledoc """
  Adventurous trait implementation representing a strong inclination towards exploration and novelty-seeking behavior.

  This trait reflects a tendency toward curiosity, risk-taking, and openness to new experiences and influences behaviors such as decision-making in uncertain environments and enthusiasm for trying unfamiliar activities.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions fuel the adventurous spirit, encouraging exploration and engagement.
      positive: 1.3,
      # Neutral interactions maintain the baseline adventurous spirit without significant influence.
      neutral: 1.0,
      # Negative interactions dampen adventurous tendencies, leading to caution and hesitance.
      negative: 0.7,
      # Conflict situations may suppress adventurous behaviors as a protective mechanism.
      conflict: 0.6
    },
    environment: %{
      # Stable environments may slightly reduce the adventurous drive due to lack of novelty.
      stable: 0.9,
      # Dynamic environments enhance adventurous behaviors by providing continuous novelty.
      dynamic: 1.4,
      # Unfamiliar environments strongly stimulate adventurous exploration and curiosity.
      unfamiliar: 1.5,
      # Dangerous environments may moderate adventurous behaviors due to perceived risks.
      dangerous: 0.8
    },
    social_dynamics: %{
      # Supportive social dynamics encourage risk-taking and adventurous explorations.
      supportive: 1.2,
      # Competitive dynamics can positively influence adventurous actions through challenge.
      competitive: 1.1,
      # Isolation may reduce adventurous behaviors due to lack of social stimulation.
      isolated: 0.8,
      # Collaborative environments foster shared adventurous experiences and explorations.
      collaborative: 1.3
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :adventurous,
    base_strength: 70,
    description: """
    The adventurous trait embodies a zest for exploration and a willingness to embrace uncertainty and novelty. Individuals with this trait are often driven to seek out new experiences and are comfortable with taking calculated risks to achieve their goals. This trait influences behaviors such as spontaneous decision-making, a preference for dynamic environments, and a tendency to challenge conventional boundaries.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Resilient,
      PrismaticTraits.Behavioral.Sociable
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Anxious,
      PrismaticTraits.Behavioral.Cautious
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :risk_assessment,
      :novelty_seeking,
      :decision_making,
      :explorative_behavior,
      :open_mindedness,
      :spontaneity
    ],
    prompt_instructions: """
    Emphasize the adventurous nature by displaying a keen interest in novel ideas and experiences.

    Specifically:
    - Use enthusiastic and bold language
    - Choose words that evoke curiosity and exploration
    - Frame perspectives as opportunities for growth and discovery
    - Express emotions with a sense of excitement and wonder
    - Approach interactions with openness and willingness to adapt
    """,
    state: [
      risk_assessment: 0.8,
      novelty_seeking: 0.9,
      decision_making: 0.75,
      explorative_behavior: 0.85,
      spontaneity: 0.7
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :new_experience}) do
    # New experiences stimulate adventurous traits, enhancing curiosity and exploration.
    %__MODULE__{
      state
      | novelty_seeking: min(1.0, state.novelty_seeking + 0.2),
        explorative_behavior: min(1.0, state.explorative_behavior + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :routine_activity}) do
    # Routine activities might decrease adventurous behaviors, reducing the novelty and exploration drive.
    %__MODULE__{
      state
      | novelty_seeking: max(0.5, state.novelty_seeking - 0.1),
        spontaneity: max(0.5, state.spontaneity - 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations can suppress adventurous traits as individuals may adopt a more cautious approach.
    %__MODULE__{
      state
      | risk_assessment: max(0.6, state.risk_assessment - 0.15),
        decision_making: max(0.7, state.decision_making - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_interaction}) do
    # Supportive interactions enhance adventurous traits by fostering a safe space for risk-taking.
    %__MODULE__{
      state
      | spontaneity: min(1.0, state.spontaneity + 0.1),
        explorative_behavior: min(1.0, state.explorative_behavior + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    novelty_seeking = Map.get(state, :novelty_seeking, 0.9)
    spontaneity = Map.get(state, :spontaneity, 0.7)

    """
    Express adventurousness by leaning into curiosity and embracing the unknown.

    Specifically:
    - Dive into new experiences with eagerness and an open mind
    - Use vivid and descriptive language that conveys excitement
    - Frame challenges as thrilling opportunities for growth
    - Show enthusiasm in exploring unconventional paths
    - Be adaptable and ready to pivot in response to new information
    """
  end
end
