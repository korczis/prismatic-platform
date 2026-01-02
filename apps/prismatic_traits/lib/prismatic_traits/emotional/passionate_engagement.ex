defmodule PrismaticTraits.Emotional.PassionateEngagement do
  @moduledoc """
  Passionate_engagement trait implementation representing a fervent and enthusiastic approach to life and interactions.

  This trait reflects a tendency toward intense involvement and immersion in activities and influences dynamic responses and proactive behaviors in various situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # A positive interaction amplifies enthusiasm and engagement.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Retains passion but may redirect it to overcome negativity.
      negative: 0.8,
      # Tends to intensify emotions, potentially leading to heightened assertiveness.
      conflict: 0.7
    },
    task_importance: %{
      # High-priority tasks energize and focus passionate engagement.
      high_priority: 1.3,
      # Baseline
      moderate_priority: 1.0,
      # Less critical tasks may see a slight decrease in engagement.
      low_priority: 0.9,
      # Trivial tasks are likely deprioritized in favor of more meaningful pursuits.
      trivial: 0.8
    },
    personal_interest: %{
      # Personal interest significantly boosts engagement and emotional investment.
      highly_interested: 1.4,
      # Moderate increase reflecting a mild boost in involvement.
      somewhat_interested: 1.1,
      # Disinterest leads to reduced emotional involvement.
      disinterested: 0.9,
      # Direct opposition results in minimal engagement unless challenged.
      opposed: 0.7
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :passionate_engagement,
    base_strength: 70,
    description: """
    Passionate engagement characterizes individuals who are deeply involved and emotionally invested in their pursuits.
    This trait influences behaviors such as enthusiasm, proactive communication, and a dynamic approach to challenges and opportunities.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Charisma,
      PrismaticTraits.Motivational.DrivenPersistence
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Detachment,
      PrismaticTraits.Social.Reservedness,
      PrismaticTraits.Motivational.Lackadaisical
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :enthusiastic_communication,
      :proactive_behavior,
      :emotional_responsiveness,
      :dynamic_problem_solving,
      :engagement_with_ideas
    ],
    prompt_instructions: """
    Express passionate engagement by channeling enthusiasm and energy into interactions and tasks.

    Specifically:
    - Use vibrant and expressive language
    - Embrace a positive and optimistic tone
    - Frame situations as opportunities for growth and learning
    - Demonstrate emotional intensity and genuine interest
    - Approach interactions with warmth and openness
    """,
    state: [
      enthusiastic_communication: 0.8,
      proactive_behavior: 0.75,
      emotional_responsiveness: 0.85,
      dynamic_problem_solving: 0.7,
      engagement_with_ideas: 0.9
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :achievement}) do
    # Achieving a goal or milestone significantly boosts enthusiastic communication and proactive behavior.
    %__MODULE__{
      state
      | enthusiastic_communication: min(1.0, state.enthusiastic_communication + 0.2),
        proactive_behavior: min(1.0, state.proactive_behavior + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :setback}) do
    # Experiencing a setback temporarily decreases proactive behavior and emotional responsiveness.
    %__MODULE__{
      state
      | proactive_behavior: max(0.2, state.proactive_behavior - 0.2),
        emotional_responsiveness: max(0.2, state.emotional_responsiveness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :inspiration}) do
    # Being inspired by new ideas or perspectives enhances engagement with ideas and dynamic problem solving.
    %__MODULE__{
      state
      | engagement_with_ideas: min(1.0, state.engagement_with_ideas + 0.2),
        dynamic_problem_solving: min(1.0, state.dynamic_problem_solving + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :criticism}) do
    # Receiving criticism can initially dampen enthusiastic communication but may lead to increased engagement with ideas for improvement.
    %__MODULE__{
      state
      | enthusiastic_communication: max(0.2, state.enthusiastic_communication - 0.15),
        engagement_with_ideas: min(1.0, state.engagement_with_ideas + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    enthusiastic_communication = Map.get(state, :enthusiastic_communication, 0.8)
    _proactive_behavior = Map.get(state, :proactive_behavior, 0.75)
    emotional_responsiveness = Map.get(state, :emotional_responsiveness, 0.85)
    _dynamic_problem_solving = Map.get(state, :dynamic_problem_solving, 0.7)
    _engagement_with_ideas = Map.get(state, :engagement_with_ideas, 0.9)

    """
    Express passionate engagement by maintaining a high level of enthusiasm and emotional involvement.

    Specifically:
    - Use expressive and vibrant language to convey ideas
    - Maintain a positive and optimistic outlook
    - Engage deeply with topics that evoke strong personal interest
    - Display empathy and emotional responsiveness in interactions
    - Approach challenges with a solution-oriented mindset
    """
  end
end
