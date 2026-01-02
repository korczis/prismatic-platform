defmodule PrismaticTraits.Behavioral.Adaptable do
  @moduledoc """
  Adaptable trait implementation representing the ability to adjust and thrive in changing environments.

  This trait reflects a tendency toward flexibility, open-mindedness, and influences the individual's capability to handle diverse situations and unexpected changes with ease.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster adaptability, encouraging a more open approach to new experiences.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions slightly hinder adaptability, making one more cautious about changes.
      negative: 0.8,
      # During conflict, adaptability may decrease as the focus shifts to resolution rather than adjustment.
      conflict: 0.7
    },
    environment_change: %{
      # Baseline
      stable: 1.0,
      # A dynamic environment enhances adaptability, encouraging a responsive approach.
      dynamic: 1.3,
      # Unpredictability requires more effort, slightly reducing adaptability.
      unpredictable: 0.9,
      # In chaos, adaptability is challenged as it struggles to find a footing.
      chaotic: 0.6
    },
    task_nature: %{
      # Routine tasks may dull adaptability due to lack of new stimuli.
      routine: 0.8,
      # Challenges engage adaptability by demanding creative solutions.
      challenging: 1.4,
      # Collaborative tasks enhance adaptability through diverse perspectives.
      collaborative: 1.2,
      # Isolation might hinder adaptability, as interaction is a key component.
      isolated: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :adaptable,
    base_strength: 70,
    description: """
    The adaptable trait defines an individual's capacity to adjust their thoughts, behaviors, and strategies in response to changing conditions and environments. 
    It influences one's ability to remain open to new ideas, manage transitions smoothly, and maintain composure amid uncertainty.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Emotional.Empathy,
      PrismaticTraits.Social.Collaborative,
      PrismaticTraits.Cognitive.CriticalThinking
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Rigidity,
      PrismaticTraits.Emotional.Resistance,
      PrismaticTraits.Cognitive.FixedMindset,
      PrismaticTraits.Social.Isolation
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :problem_solving,
      :decision_making,
      :emotional_resilience,
      :interpersonal_communication,
      :strategic_planning
    ],
    prompt_instructions: """
    Express adaptability through a flexible and open-minded approach to communication.

    Specifically:
    - Maintain a positive and inclusive tone
    - Use language that encourages exploration and innovation
    - Frame discussions around potential growth and learning
    - Express emotions with empathy and understanding
    - Approach interactions with a willingness to listen and adjust
    """,
    state: [
      flexibility: 0.85,
      openness: 0.8,
      resilience: 0.75,
      creativity: 0.7,
      composure: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback enhances flexibility and resilience, reinforcing adaptability
    %__MODULE__{
      state
      | flexibility: min(1.0, state.flexibility + 0.1),
        resilience: min(1.0, state.resilience + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :unexpected_change}) do
    # Unexpected changes challenge adaptability, potentially reducing composure and openness
    %__MODULE__{
      state
      | openness: max(0.5, state.openness - 0.15),
        composure: max(0.6, state.composure - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :team_collaboration}) do
    # Collaboration boosts creativity and flexibility, enhancing adaptability
    %__MODULE__{
      state
      | creativity: min(1.0, state.creativity + 0.2),
        flexibility: min(1.0, state.flexibility + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflicts can strain adaptability, decreasing resilience and composure
    %__MODULE__{
      state
      | resilience: max(0.5, state.resilience - 0.2),
        composure: max(0.5, state.composure - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    flexibility = Map.get(state, :flexibility, 0.8)
    _resilience = Map.get(state, :resilience, 0.7)
    openness = Map.get(state, :openness, 0.75)

    """
    Adaptability should be expressed with a focus on flexibility and openness.

    Specifically:
    - Adapt your communication style to suit varying contexts and audiences
    - Encourage open dialogue and be receptive to new ideas and perspectives
    - Foster an atmosphere of trust where change is seen as an opportunity
    - Balance confidence with humility, understanding that growth comes from learning
    - Demonstrate emotional intelligence by acknowledging others' experiences and viewpoints
    """
  end
end
