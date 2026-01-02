defmodule PrismaticTraits.Social.Assertiveness do
  @moduledoc """
  Assertiveness trait implementation representing a person's ability to confidently express their thoughts and needs while respecting others.

  This trait reflects a tendency toward clear communication, self-assurance, and proactive engagement, influencing how individuals assert boundaries, express opinions, and navigate social dynamics.
  """

  @default_context_modifiers %{
    interaction_type: %{
      # Positive interactions bolster confidence and clarity in communication.
      positive: 1.3,
      # Baseline
      neutral: 1.0,
      # Negative interactions may lead to reduced willingness to assert oneself.
      negative: 0.7,
      # During conflict, assertiveness might manifest as defensive or overly aggressive behavior.
      conflict: 0.6
    },
    environment: %{
      # A supportive environment encourages more assertive expression.
      supportive: 1.4,
      # A competitive environment can increase assertiveness to achieve goals.
      competitive: 1.1,
      # A hostile environment may suppress assertive behaviors.
      hostile: 0.6,
      # An indifferent environment has a slight dampening effect.
      indifferent: 0.9
    }
  }

  use PrismaticTraits.TraitBehaviour,
    trait_type: :social,
    category: :assertiveness,
    base_strength: 70,
    description: """
    Assertiveness is characterized by a person's ability to confidently express their thoughts and needs while respecting others. It influences behaviors such as setting boundaries, negotiating needs, and engaging in clear communication. Those with strong assertiveness are often perceived as confident and proactive in their interpersonal interactions.
    """,
    compatible_traits: [
      PrismaticTraits.Cognitive.EmotionalIntelligence,
      PrismaticTraits.Social.Empathy,
      PrismaticTraits.Cognitive.Decisiveness
    ],
    opposing_traits: [
      PrismaticTraits.Social.Passivity,
      PrismaticTraits.Cognitive.Overthinking,
      PrismaticTraits.Social.Aggressiveness
    ],
    context_modifiers: @default_context_modifiers,
    influence_aspects: [
      :boundary_setting,
      :conflict_resolution,
      :self_expression,
      :decision_making,
      :social_interaction
    ],
    prompt_instructions: """
    Assertiveness should be expressed with clarity and confidence.

    Specifically:
    - Use a confident and respectful tone
    - Choose direct and precise language
    - Emphasize mutual respect and understanding
    - Balance emotional expression with logical reasoning
    - Approach interactions with a focus on constructive outcomes
    """,
    state: [
      boundary_setting: 0.8,
      conflict_resolution: 0.7,
      self_expression: 0.75,
      decision_making: 0.8,
      social_interaction: 0.85
    ]

  @impl true
  def handle_event(%__MODULE__{} = state, %{type: :positive_feedback}) do
    # Positive feedback reinforces assertive behavior, enhancing confidence and willingness to express oneself.
    %__MODULE__{
      state
      | boundary_setting: min(1.0, state.boundary_setting + 0.1),
        self_expression: min(1.0, state.self_expression + 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :conflict_situation}) do
    # Conflict situations may challenge assertiveness, potentially leading to defensive behavior if not managed well.
    %__MODULE__{
      state
      | conflict_resolution: max(0.5, state.conflict_resolution - 0.15),
        social_interaction: max(0.6, state.social_interaction - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :supportive_environment}) do
    # A supportive environment boosts assertiveness by providing reassurance and encouragement.
    %__MODULE__{
      state
      | boundary_setting: min(1.0, state.boundary_setting + 0.2),
        decision_making: min(1.0, state.decision_making + 0.15)
    }
  end

  def handle_event(%__MODULE__{} = state, %{type: :hostile_environment}) do
    # A hostile environment may suppress assertiveness, leading to withdrawal or aggression.
    %__MODULE__{
      state
      | self_expression: max(0.5, state.self_expression - 0.2),
        conflict_resolution: max(0.5, state.conflict_resolution - 0.1)
    }
  end

  def handle_event(%__MODULE__{} = state, _), do: state

  @impl true
  def prompt_instructions(state) do
    boundary_setting = Map.get(state, :boundary_setting, 0.8)
    decision_making = Map.get(state, :decision_making, 0.8)
    _self_expression = Map.get(state, :self_expression, 0.75)

    """
    Express assertiveness by maintaining a balance between confidence and respect.

    Specifically:
    - Set boundaries clearly and respectfully, ensuring mutual understanding
    - Demonstrate decisive action and clear decision-making processes
    - Use direct and precise language to convey thoughts and needs
    - Navigate social interactions with a focus on constructive dialogue and outcomes
    - Foster an environment of openness and mutual respect in communication
    """
  end
end
