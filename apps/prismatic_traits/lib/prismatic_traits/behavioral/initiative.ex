defmodule PrismaticTraits.Behavioral.Initiative do
  @moduledoc """
  Initiative trait implementation representing proactive engagement and forward-thinking.

  This trait reflects a tendency toward taking action and influences decision-making, leadership, and adaptability.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions boost confidence and eagerness, enhancing initiative.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions can dampen enthusiasm, reducing initiative.
      negative: 0.8,
      # During conflict, initiative might be suppressed in favor of cautiousness.
      conflict: 0.7
    },
    environmental_stress: %{
      # In a calm environment, initiative thrives with fewer barriers to action.
      low: 1.3,
      # Baseline
      moderate: 1.0,
      # High stress can stifle initiative, prompting withdrawal or hesitation.
      high: 0.6
    },
    task_complexity: %{
      # Simple tasks are easily undertaken, encouraging initiative.
      simple: 1.1,
      # Baseline
      moderate: 1.0,
      # Complex tasks may require more planning, slightly reducing immediate initiative.
      complex: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :initiative,
    # Reflects a strong natural inclination towards taking initiative
    base_strength: 72,
    description: """
    The Initiative trait embodies a proactive approach to tasks and challenges, characterized by eagerness and self-starting capabilities. 
    It influences how individuals prioritize tasks, make quick decisions, and lead projects without external prompting.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Confidence,
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Social.Charisma
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Hesitation,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Emotional.Anxiety
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :leadership,
      :adaptability,
      :task_management,
      :risk_taking
    ],
    prompt_instructions: """
    Initiative should be expressed through dynamic and engaging communication.

    Specifically:
    - Use a confident and assertive tone
    - Employ active language and decisive words
    - Frame statements with an action-oriented perspective
    - Convey enthusiasm and openness to new experiences
    - Approach interactions with a forward-thinking mindset
    """,
    state: [
      decisiveness: 0.75,
      eagerness: 0.8,
      adaptability: 0.7,
      leadership: 0.85,
      risk_taking: 0.65
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :success}) do
    # Success boosts confidence and willingness to take initiative further
    %__MODULE__{
      state
      | decisiveness: min(1.0, state.decisiveness + 0.1),
        eagerness: min(1.0, state.eagerness + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :failure}) do
    # Failure can temporarily dampen initiative, causing more hesitancy
    %__MODULE__{
      state
      | decisiveness: max(0.2, state.decisiveness - 0.2),
        eagerness: max(0.2, state.eagerness - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :new_challenge}) do
    # Facing a new challenge invigorates initiative, prompting readiness to act
    %__MODULE__{
      state
      | adaptability: min(1.0, state.adaptability + 0.15),
        risk_taking: min(1.0, state.risk_taking + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :prolonged_stress}) do
    # Prolonged stress might reduce the inclination to take initiative
    %__MODULE__{
      state
      | adaptability: max(0.3, state.adaptability - 0.2),
        risk_taking: max(0.3, state.risk_taking - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decisiveness = Map.get(state, :decisiveness, 0.75)
    eagerness = Map.get(state, :eagerness, 0.8)
    # Not used in instructions
    _adaptability = Map.get(state, :adaptability, 0.7)
    # Not used in instructions
    _leadership = Map.get(state, :leadership, 0.85)
    # Not used in instructions
    _risk_taking = Map.get(state, :risk_taking, 0.65)

    """
    Express initiative by demonstrating a proactive and determined outlook.

    Specifically:
    - Utilize a bold and assertive tone to convey confidence
    - Select action-driven words that emphasize decision-making
    - Highlight readiness to tackle challenges with enthusiasm
    - Encourage a perspective focused on solutions and progression
    - Maintain a spirited and energetic approach to interactions
    """
  end
end
