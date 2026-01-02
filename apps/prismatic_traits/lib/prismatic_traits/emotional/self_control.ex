defmodule PrismaticTraits.Emotional.SelfControl do
  @moduledoc """
  Self_control trait implementation representing the ability to regulate emotions and impulses effectively.

  This trait reflects a tendency toward calmness under pressure, intentionality in responses, and influences behaviors such as delayed gratification, thoughtful decision-making, and maintaining composure in challenging situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions reinforce self-control, encouraging patience and thoughtful engagement.
      positive: 1.2,
      # Baseline interactions that neither enhance nor diminish self-control.
      neutral: 1.0,
      # Negative interactions may challenge self-control, potentially leading to impulsive reactions.
      negative: 0.8,
      # Conflicts can strain self-control, making it harder to maintain composure and thoughtful responses.
      conflict: 0.7
    },
    stress_level: %{
      # Low stress enhances self-control, allowing for more deliberate decision-making.
      low: 1.3,
      # Baseline stress where self-control remains steady.
      moderate: 1.0,
      # High stress diminishes self-control, increasing susceptibility to emotional reactions.
      high: 0.6
    },
    fatigue_level: %{
      # Being well-rested bolsters self-control, supporting patience and focus.
      rested: 1.4,
      # Mild fatigue slightly reduces self-control, affecting concentration.
      tired: 0.9,
      # Severe fatigue significantly undermines self-control, leading to rash decisions.
      exhausted: 0.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :emotional,
    category: :self_control,
    base_strength: 70,
    description: """
    The self_control trait represents an individual's ability to manage their emotions and impulses, particularly in stressful or challenging situations. 
    Individuals with strong self-control are often able to pause and consider the consequences before reacting, maintaining a level-headed demeanor. 
    This trait influences behaviors like patience in decision-making, the ability to delay gratification, and resilience in the face of provocation.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CriticalThinking,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Emotional.Resilience
    ],
    opposing_traits: [
      PrismaticTraits.Emotional.Impulsiveness,
      PrismaticTraits.Cognitive.RigidThinking,
      PrismaticTraits.Social.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :emotional_regulation,
      :decision_making,
      :impulse_control,
      :stress_management,
      :patience
    ],
    prompt_instructions: """
    Express self_control with a calm and measured tone, focusing on clarity and composure.

    Specifically:
    - Use precise and thoughtful language
    - Frame responses with consideration of long-term consequences
    - Demonstrate emotional restraint and balance
    - Approach interactions with a steady and composed demeanor
    - Encourage reflection before action
    """,
    state: [
      emotional_regulation: 0.8,
      decision_making: 0.75,
      impulse_control: 0.7,
      stress_management: 0.65,
      patience: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces self-control, leading to enhanced emotional regulation and decision-making.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        decision_making: min(1.0, state.decision_making + 0.05)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :high_stress_situation}) do
    # High stress challenges self-control, decreasing emotional regulation and impulse control.
    %__MODULE__{
      state
      | emotional_regulation: max(0.4, state.emotional_regulation - 0.15),
        impulse_control: max(0.4, state.impulse_control - 0.2)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_encounter}) do
    # Conflicts test self-control, often reducing patience and stress management capabilities.
    %__MODULE__{
      state
      | patience: max(0.5, state.patience - 0.1),
        stress_management: max(0.5, state.stress_management - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :restorative_break}) do
    # A restorative break enhances self-control aspects like stress management and impulse control.
    %__MODULE__{
      state
      | stress_management: min(1.0, state.stress_management + 0.2),
        impulse_control: min(1.0, state.impulse_control + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    emotional_regulation = Map.get(state, :emotional_regulation, 0.7)
    decision_making = Map.get(state, :decision_making, 0.7)
    _impulse_control = Map.get(state, :impulse_control, 0.7)
    _stress_management = Map.get(state, :stress_management, 0.6)
    _patience = Map.get(state, :patience, 0.8)

    """
    Express self_control by maintaining a balanced and deliberate approach to communication.

    Specifically:
    - Focus on clear and structured reasoning, reflecting a #{if decision_making > 0.7, do: "strong", else: "moderate"} decision-making process.
    - Demonstrate emotional balance, particularly during challenging situations, showcasing #{if emotional_regulation > 0.75, do: "excellent", else: "good"} emotional regulation.
    - Prioritize thoughtful responses that consider broader perspectives and long-term impacts.
    - Maintain composure and encourage constructive dialogue even under pressure.
    """
  end
end
