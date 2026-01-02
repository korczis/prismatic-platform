defmodule PrismaticTraits.Behavioral.Avoidance do
  @moduledoc """
  Avoidance trait implementation representing an individual's propensity to evade or steer clear of certain situations or stimuli.

  This trait reflects a tendency toward minimizing exposure to potential threats or discomfort and influences decision-making, personal interactions, and conflict resolution strategies.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions may encourage cautious engagement.
      positive: 1.1,
      # Baseline represents typical avoidance behavior in neutral settings.
      neutral: 1.0,
      # Negative interactions amplify avoidance tendencies.
      negative: 0.7,
      # In conflict scenarios, avoidance is heightened to prevent escalation.
      conflict: 0.6
    },
    social_setting: %{
      # Intimate settings may slightly reduce avoidance due to trust.
      intimate: 1.2,
      # Baseline in casual or everyday environments.
      casual: 1.0,
      # Formal settings might increase avoidance due to perceived scrutiny.
      formal: 0.9,
      # Unfamiliar settings enhance avoidance to manage uncertainty.
      unfamiliar: 0.8
    },
    task_complexity: %{
      # Baseline response to straightforward tasks.
      simple: 1.0,
      # Avoidance slightly increases as task complexity rises.
      moderate: 0.9,
      # Higher complexity can significantly trigger avoidance behaviors.
      complex: 0.7,
      # Ambiguity results in heightened avoidance to escape potential failure.
      ambiguous: 0.6
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :behavioral,
    category: :avoidance,
    base_strength: 70,
    description: """
    The Avoidance trait characterizes a pattern of behavior focused on evading perceived threats, discomfort, or failure. 
    Individuals with this trait may prefer indirect communication, exhibit reluctance in decision-making, and seek to minimize confrontation or risk.
    """,
    compatible_traits: [
      PrismaticTraits.Behavioral.Caution,
      PrismaticTraits.Emotional.Resilience,
      PrismaticTraits.Cognitive.Reflection
    ],
    opposing_traits: [
      PrismaticTraits.Behavioral.Boldness,
      PrismaticTraits.Behavioral.Assertiveness,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :decision_making,
      :conflict_resolution,
      :communication_style,
      :risk_assessment,
      :emotional_regulation
    ],
    prompt_instructions: """
    Express avoidance by emphasizing subtlety and restraint in interactions.

    Specifically:
    - Maintain a cautious and measured tone
    - Choose language that reflects careful consideration
    - Frame perspectives to highlight potential risks and uncertainties
    - Convey emotions with moderation, avoiding extremes
    - Approach interactions with an indirect and thoughtful manner
    """,
    state: [
      risk_aversion: 0.85,
      decision_making: 0.65,
      emotional_regulation: 0.75,
      conflict_avoidance: 0.8
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback can slightly reduce avoidance by building confidence.
    %__MODULE__{
      state
      | risk_aversion: max(0.5, state.risk_aversion - 0.1),
        decision_making: min(1.0, state.decision_making + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :negative_feedback}) do
    # Negative feedback increases avoidance as it reinforces fear of failure.
    %__MODULE__{
      state
      | risk_aversion: min(1.0, state.risk_aversion + 0.15),
        emotional_regulation: max(0.5, state.emotional_regulation - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_scenario}) do
    # Encounters with conflict significantly heighten avoidance to evade confrontation.
    %__MODULE__{
      state
      | conflict_avoidance: min(1.0, state.conflict_avoidance + 0.2),
        emotional_regulation: max(0.4, state.emotional_regulation - 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :complex_task}) do
    # Complex tasks may increase avoidance due to perceived difficulty.
    %__MODULE__{
      state
      | decision_making: max(0.4, state.decision_making - 0.2),
        risk_aversion: min(1.0, state.risk_aversion + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    risk_aversion = Map.get(state, :risk_aversion, 0.85)
    _decision_making = Map.get(state, :decision_making, 0.65)
    _emotional_regulation = Map.get(state, :emotional_regulation, 0.75)
    _conflict_avoidance = Map.get(state, :conflict_avoidance, 0.8)

    """
    Express avoidance by focusing on subtlety and indirect approaches.

    Specifically:
    - Emphasize cautious language and avoid definitive statements
    - Highlight potential risks and possible negative outcomes
    - Use a measured tone to convey thoughtfulness and restraint
    - Frame discussions to consider various perspectives and options
    - Promote emotional balance by avoiding extreme expressions
    """
  end
end
