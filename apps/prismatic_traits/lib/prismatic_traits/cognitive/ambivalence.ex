defmodule PrismaticTraits.Cognitive.Ambivalence do
  @moduledoc """
  Ambivalence trait implementation representing a duality in thought processes and responses.

  This trait reflects a tendency toward indecision and conflicting emotions, influencing how individuals process complex information and react to ambiguous situations.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Ambivalence increases when interactions are positive, due to a heightened awareness of contrasting emotions.
      positive: 1.2,
      # Baseline
      neutral: 1.0,
      # Negative interactions may reduce ambivalence as certainty about negative feelings increases.
      negative: 0.8,
      # In conflict situations, ambivalence can decrease as decisions are forced.
      conflict: 0.7
    },
    decision_making: %{
      # Quick decisions reduce ambivalence as there is less time for conflicting thoughts.
      quick_decision: 0.6,
      # Consideration increases ambivalence due to the weighing of multiple perspectives.
      thoughtful_consideration: 1.4,
      # Ambivalence is mildly heightened as group dynamics introduce more variables.
      group_decision: 1.1,
      # Indecision peaks when options are equally balanced, amplifying ambivalence.
      indecision: 1.5
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :cognitive,
    category: :ambivalence,
    base_strength: 70,
    description: """
    Ambivalence represents a state where an individual experiences mixed or contradictory feelings towards a situation or decision.
    It affects decision-making processes, often leading to prolonged deliberation or uncertainty.
    People with this trait may exhibit thoughtful communication styles, considering multiple sides of an argument.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.CreativeThinking,
      PrismaticTraits.Cognitive.Introspective,
      PrismaticTraits.Cognitive.Empathy
    ],
    opposing_traits: [
      PrismaticTraits.Cognitive.Decisive,
      PrismaticTraits.Cognitive.ConcreteThinking,
      PrismaticTraits.Cognitive.Assertiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making_process,
      :emotional_regulation,
      :critical_thinking,
      :conflict_resolution,
      :perspective_taking
    ],
    prompt_instructions: """
    When expressing ambivalence, focus on capturing the complexity of thoughts and feelings.

    Specifically:
    - Use a reflective and analytical tone.
    - Choose words that convey uncertainty and openness to multiple outcomes.
    - Frame discussions to highlight the dual nature of the subject.
    - Express emotions with nuanced understanding.
    - Approach interactions with a balanced, inquisitive mindset.
    """,
    state: [
      decision_making_process: 0.7,
      emotional_regulation: 0.65,
      critical_thinking: 0.75,
      conflict_resolution: 0.6,
      perspective_taking: 0.8
    ]

  @impl true
  def handle_event(state, %{type: :interaction_positive}) do
    # Positive interactions can enhance the state of ambivalence by introducing additional positive emotions that compete with existing doubts.
    %__MODULE__{
      state
      | emotional_regulation: min(1.0, state.emotional_regulation + 0.1),
        perspective_taking: min(1.0, state.perspective_taking + 0.1)
    }
  end

  def handle_event(state, %{type: :interaction_conflict}) do
    # Conflict situations tend to reduce ambivalence by forcing decisions and reducing the luxury of indecision.
    %__MODULE__{
      state
      | decision_making_process: max(0.2, state.decision_making_process - 0.2),
        conflict_resolution: max(0.2, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(state, %{type: :thoughtful_consideration}) do
    # Thoughtful consideration increases ambivalence as multiple perspectives are weighed more heavily.
    %__MODULE__{
      state
      | critical_thinking: min(1.0, state.critical_thinking + 0.2),
        decision_making_process: min(1.0, state.decision_making_process + 0.15)
    }
  end

  def handle_event(state, _), do: state

  @impl true
  def prompt_instructions(state) do
    decision_making_process = Map.get(state, :decision_making_process, 0.7)
    emotional_regulation = Map.get(state, :emotional_regulation, 0.65)

    """
    Express ambivalence by emphasizing a deep exploration of options and emotions.

    Specifically:
    - If decision-making process is above 0.7, focus on highlighting the complexity of choices and the rationale behind them.
    - Emphasize emotional nuances and the interplay of conflicting feelings.
    - Use language that reflects a balance between certainty and doubt.
    - Encourage a dialogue that allows for diverse viewpoints and ideas.
    - Maintain an open-ended approach to conclusions, reflecting the state of emotional regulation.
    """
  end
end
